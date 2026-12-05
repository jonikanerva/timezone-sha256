import Foundation
import Observation
import TimezoneCore
import os

/// A short problem text that the panel shows.
enum PanelNotice: Equatable {
    case settingsUnreadable
    case settingsFromNewerVersion
    case saveFailed
}

/// The state of the panel: the settings, the displayed instant, and the state of the
/// text fields. The status item controller tells the model when the popover opens and
/// closes. The model saves the settings after each change.
@Observable
final class PanelModel {
    private static let logger = Logger(subsystem: "com.calmdonut.timezone", category: "Panel")

    private(set) var settings: AppSettings
    private(set) var notice: PanelNotice?

    /// The current time, updated at each whole-minute boundary while the popover is open.
    private(set) var now: Date
    /// The user's time zone, read again with each update of `now`.
    private(set) var timeZone: TimeZone
    /// The slider minute while the user drags the slider, otherwise `nil`.
    private(set) var scrubMinute: Int?

    var searchText = "" {
        didSet { searchResults = search.results(for: searchText) }
    }
    private(set) var searchResults: [TimeZoneSearchResult] = []

    private(set) var renamingID: Location.ID?
    var renameDraft = ""

    /// The settings section, which also holds the search. Use `setSettingsExpanded(_:)`.
    private(set) var isSettingsExpanded = false

    /// Changes each time the search field must take keyboard focus.
    private(set) var searchFocusRequest = 0

    /// The open at login switch and its text. The model reads the system status
    /// each time the popover opens and after each change. Use `opensAtLogin`.
    private(set) var loginItem: LoginItemState

    /// Goes up at each change attempt of the login item. The view rebuilds the
    /// switch with this value, because `@Observable` sends no update when a new
    /// state equals the old state, for example after two failed attempts.
    private(set) var loginItemRevision = 0

    @ObservationIgnored private let store: SettingsStore
    @ObservationIgnored private let loginItemClient: LoginItemClient
    @ObservationIgnored private let currentDate: () -> Date
    @ObservationIgnored private let currentTimeZone: () -> TimeZone
    @ObservationIgnored private let search = TimeZoneSearch()
    @ObservationIgnored private var tickTask: Task<Void, Never>?

    /// - Parameters:
    ///   - store: Loads the settings now and saves them after each change.
    ///   - default24HourClock: The 24-hour switch when no settings are stored.
    ///   - currentDate: The time source.
    ///   - currentTimeZone: The user's time zone.
    ///   - loginItemClient: Reads and changes the login item of the app.
    init(
        store: SettingsStore,
        default24HourClock: Bool,
        currentDate: @escaping () -> Date,
        currentTimeZone: @escaping () -> TimeZone,
        loginItemClient: LoginItemClient
    ) {
        self.store = store
        self.loginItemClient = loginItemClient
        loginItem = LoginItemState(status: loginItemClient.status())
        self.currentDate = currentDate
        self.currentTimeZone = currentTimeZone
        let result = store.load(default24HourClock: default24HourClock)
        settings = result.settings
        now = currentDate()
        timeZone = currentTimeZone()
        switch result.issue {
        case nil:
            notice = nil
        case .unreadable:
            notice = .settingsUnreadable
        case .newerVersion:
            notice = .settingsFromNewerVersion
        }
        if let issue = result.issue {
            Self.logger.error(
                "Settings did not load: \(String(describing: issue), privacy: .public)")
        }
    }

    // MARK: - Displayed time

    /// The current day in the user's time zone. A new value at midnight.
    var timeline: DayTimeline? {
        DayTimeline(containing: now, in: timeZone)
    }

    /// The instant that the rows show: the slider instant while the user drags,
    /// otherwise the current time.
    var displayedInstant: Date {
        timeline?.displayedInstant(now: now, scrubMinute: scrubMinute) ?? now
    }

    var isScrubbing: Bool { scrubMinute != nil }

    var rows: [LocationRow] {
        settings.locations.rows(
            at: displayedInstant, uses24HourClock: settings.uses24HourClock)
    }

    /// The displayed instant in the user's time zone, as the slider label shows it.
    var sliderTimeText: String {
        ClockReading(
            instant: displayedInstant, timeZone: timeZone,
            uses24HourClock: settings.uses24HourClock
        ).text
    }

    /// The name of the user's time zone, for example `Helsinki`.
    var userZoneName: String {
        Location.defaultName(for: timeZone.identifier)
    }

    var sliderBounds: ClosedRange<Double> {
        timeline?.sliderBounds ?? 0...1
    }

    var sliderValue: Double {
        get {
            guard let timeline else { return 0 }
            return Double(scrubMinute ?? timeline.minute(containing: now))
        }
        set {
            // An arrow key or VoiceOver change sends no release. The chosen value
            // then stays while the popover is open. A close returns it to now.
            guard let timeline else { return }
            scrubMinute = timeline.minute(forSliderValue: newValue)
        }
    }

    /// The slider calls this when a drag begins and ends. On release the panel returns
    /// to the current time.
    func sliderEditingChanged(_ isEditing: Bool) {
        if !isEditing {
            scrubMinute = nil
        }
    }

    // MARK: - Popover life cycle

    /// No text field takes focus on open. The search field takes focus when the
    /// settings section opens.
    func popoverDidOpen() {
        isSettingsExpanded = false
        renamingID = nil
        scrubMinute = nil
        searchText = ""
        refreshNow()
        refreshLoginItem()
        startMinuteTicks()
    }

    /// A close saves an active rename, returns the slider to now, and clears the search.
    func popoverDidClose() {
        tickTask?.cancel()
        tickTask = nil
        saveActiveRename()
        scrubMinute = nil
        isSettingsExpanded = false
        searchText = ""
    }

    /// Opens or closes the settings section. A close clears the search text.
    func setSettingsExpanded(_ expanded: Bool) {
        isSettingsExpanded = expanded
        if expanded {
            requestSearchFocus()
        } else {
            searchText = ""
        }
    }

    /// Asks the search field for focus. Does nothing while the settings section,
    /// which holds the search field, is closed.
    func requestSearchFocus() {
        guard isSettingsExpanded else { return }
        searchFocusRequest &+= 1
    }

    /// Handles the Escape key. Returns `false` when the popover must close.
    func handleEscape() -> Bool {
        switch EscapeAction(isRenaming: renamingID != nil, searchText: searchText) {
        case .cancelRename:
            cancelRename()
            return true
        case .clearSearch:
            searchText = ""
            return true
        case .closePanel:
            return false
        }
    }

    private func refreshNow() {
        let previousDay = timeline?.day
        now = currentDate()
        timeZone = currentTimeZone()
        // At midnight a slider minute belongs to the old day. Return to now.
        if timeline?.day != previousDay {
            scrubMinute = nil
        }
    }

    private func startMinuteTicks() {
        tickTask?.cancel()
        tickTask = Task { [weak self] in
            while let delay = self?.delayUntilNextMinute() {
                do {
                    try await Task.sleep(for: delay, tolerance: .milliseconds(50))
                } catch {
                    return
                }
                self?.refreshNow()
            }
        }
    }

    private func delayUntilNextMinute() -> Duration {
        let current = currentDate()
        let boundary = MinuteTick.nextBoundary(after: current)
        // A short margin makes sure that the wake-up is after the boundary.
        return .seconds(boundary.timeIntervalSince(current)) + .milliseconds(20)
    }

    // MARK: - Locations

    func add(_ result: TimeZoneSearchResult) {
        guard settings.locations.appendLocation(timeZoneIdentifier: result.identifier) != nil
        else { return }
        searchText = ""
        save()
    }

    /// Adds the first search result. The search field calls this on Enter.
    func addFirstResult() {
        guard let first = searchResults.first else { return }
        add(first)
    }

    func remove(_ id: Location.ID) {
        if renamingID == id {
            renamingID = nil
        }
        settings.locations.removeLocation(id: id)
        save()
        requestSearchFocus()
    }

    /// Starts a rename. An active rename of another row is saved first.
    func beginRename(_ id: Location.ID) {
        saveActiveRename()
        guard let location = settings.locations.first(where: { $0.id == id }) else { return }
        renameDraft = location.name
        renamingID = id
    }

    /// Saves the draft name. Does nothing when the rename of `id` is not active, for
    /// example after Escape.
    func commitRename(_ id: Location.ID) {
        guard renamingID == id else { return }
        saveActiveRename()
        requestSearchFocus()
    }

    /// Saves the draft of the active rename and ends the rename. Moves no focus.
    /// Only Escape discards a draft; every other way out of the field saves it.
    private func saveActiveRename() {
        guard let id = renamingID else { return }
        renamingID = nil
        if settings.locations.applyRenameDraft(id: id, draft: renameDraft) {
            save()
        }
    }

    /// Discards the draft. Only the Escape key calls this.
    func cancelRename() {
        renamingID = nil
        requestSearchFocus()
    }

    // MARK: - Settings

    var uses24HourClock: Bool {
        get { settings.uses24HourClock }
        set {
            guard newValue != settings.uses24HourClock else { return }
            settings.uses24HourClock = newValue
            save()
        }
    }

    // MARK: - Login item

    /// The open at login switch. On registers the app as a login item, off
    /// unregisters it. The switch then shows the status that the system reports.
    var opensAtLogin: Bool {
        get { loginItem.isOn }
        set { setOpensAtLogin(newValue) }
    }

    /// A call that returns without an error but leaves the status counts as a
    /// failed change too. `LoginItemState` holds that rule.
    private func setOpensAtLogin(_ enabled: Bool) {
        do {
            try loginItemClient.setEnabled(enabled)
        } catch {
            Self.logger.error(
                "Login item change to \(enabled, privacy: .public) failed: \(error.localizedDescription, privacy: .public)"
            )
        }
        loginItem = LoginItemState(status: loginItemClient.status(), afterChangeTo: enabled)
        loginItemRevision &+= 1
    }

    /// Reads the login item status from the system again.
    private func refreshLoginItem() {
        loginItem = LoginItemState(status: loginItemClient.status())
    }

    private func save() {
        do {
            try store.save(settings)
            if notice == .saveFailed {
                notice = nil
            }
        } catch {
            notice = .saveFailed
            Self.logger.error(
                "Settings did not save: \(error.localizedDescription, privacy: .public)")
        }
    }
}
