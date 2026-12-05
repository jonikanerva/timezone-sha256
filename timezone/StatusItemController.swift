import AppKit
import os

/// Owns the menu bar item. The item opens the popover only through the
/// expanded interface session of AppKit. The button has no target and no
/// action, and the item has no menu.
///
/// While a session is open, event monitors watch for a mouse-down outside the
/// popover and for the Escape key. On such an event the controller cancels the
/// session, and the session end callback closes the popover. The panel uses the
/// Escape key first, to cancel a rename or to clear the search field. The header of
/// `NSStatusItemExpandedInterfaceDelegate` assigns this job to the app.
final class StatusItemController: NSObject {
    private static let logger = Logger(
        subsystem: "com.calmdonut.timezone", category: "StatusItem")

    /// A session that begins this soon after a mouse-down that the monitors
    /// saw comes from that same click, for example a click on the item that
    /// closed the popover. The controller cancels such a session.
    private static let sameClickInterval: TimeInterval = 0.4

    /// After a click on the item, AppKit has this much time to end the
    /// session itself. After that, the controller cancels the session.
    private static let itemClickGraceInterval: Duration = .milliseconds(300)

    private static let escapeKeyCode: UInt16 = 53

    private let statusItem: NSStatusItem
    private let model: PanelModel
    private let presenter: PopoverPresenter
    private var eventMonitors: [Any] = []
    /// System uptime when the current session began. Events with an earlier
    /// timestamp belong to the click that began the session.
    private var sessionBeganAt: TimeInterval = 0
    /// Timestamp of the last mouse-down that the monitors handled.
    private var lastMonitoredClickAt: TimeInterval = -.infinity
    /// The app that was active before the popover opened.
    private var previousApplication: NSRunningApplication?
    /// False when a click in another app closes the popover. That app then
    /// becomes active itself.
    private var returnsActivationOnEnd = true

    init(model: PanelModel) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        self.model = model
        presenter = PopoverPresenter(model: model)
        super.init()

        statusItem.autosaveName = "TimezoneStatusItem"
        if let button = statusItem.button {
            let label = "Time zones"
            let image = NSImage(systemSymbolName: "clock", accessibilityDescription: label)
            image?.isTemplate = true
            button.image = image
            button.setAccessibilityLabel(label)
        }
        statusItem.expandedInterfaceDelegate = self
        presenter.onClose = { [weak self] in
            self?.popoverDidClose()
        }

        Self.logger.notice(
            "Status item created, isVisible: \(self.statusItem.isVisible, privacy: .public)")
    }

    /// Called by the app delegate. Activation is asynchronous, so the popover
    /// window can become key only after this point.
    func applicationDidBecomeActive() {
        guard statusItem.expandedInterfaceSession != nil else { return }
        presenter.makeKey()
        // The search field can take focus only after the window becomes key.
        model.requestSearchFocus()
        Self.logger.notice(
            "App became active, popover key: \(self.presenter.window?.isKeyWindow ?? false, privacy: .public)"
        )
    }

    private var itemScreenFrame: NSRect? {
        guard let button = statusItem.button, let window = button.window else { return nil }
        return window.convertToScreen(button.convert(button.bounds, to: nil))
    }

    private func popoverDidClose() {
        // A session end closes the popover after AppKit clears the session,
        // so this guard stops a loop between the two paths.
        guard let session = statusItem.expandedInterfaceSession else { return }
        Self.logger.notice("Popover closed by the user, cancel requested")
        session.cancel()
    }

    // MARK: - Event monitors

    private func installEventMonitors() {
        let mouseDown: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        // Events that go to other processes: other apps, the desktop, and
        // the menu bar.
        let globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: mouseDown) {
            [weak self] event in
            self?.handleMouseDown(event, source: "global")
        }
        // Events in this app, before AppKit dispatches them.
        let localMonitor = NSEvent.addLocalMonitorForEvents(matching: mouseDown.union(.keyDown)) {
            [weak self] event in
            guard let self else { return event }
            return self.handleLocalEvent(event)
        }
        eventMonitors = [globalMonitor, localMonitor].compactMap { $0 }
        Self.logger.notice(
            "Event monitors installed: \(self.eventMonitors.count, privacy: .public) of 2")
    }

    private func removeEventMonitors() {
        eventMonitors.forEach(NSEvent.removeMonitor)
        eventMonitors = []
    }

    private func handleLocalEvent(_ event: NSEvent) -> NSEvent? {
        guard let session = statusItem.expandedInterfaceSession else { return event }
        if event.type == .keyDown {
            guard event.keyCode == Self.escapeKeyCode else { return event }
            // The panel uses Escape first to cancel a rename or to clear the
            // search field. The key never reaches the text fields.
            if model.handleEscape() {
                Self.logger.notice("Escape key, handled by the panel")
                return nil
            }
            Self.logger.notice("Escape key, cancel requested")
            returnsActivationOnEnd = true
            session.cancel()
            return nil
        }
        if let window = event.window, window === presenter.window {
            return event
        }
        handleMouseDown(event, source: "local")
        return event
    }

    private func handleMouseDown(_ event: NSEvent, source: StaticString) {
        guard let session = statusItem.expandedInterfaceSession else { return }
        let location = NSEvent.mouseLocation
        let insideItem = itemScreenFrame?.contains(location) ?? false
        Self.logger.notice(
            """
            Mouse-down monitor fired, source: \(source, privacy: .public), \
            x: \(location.x, privacy: .public), y: \(location.y, privacy: .public), \
            inside item: \(insideItem, privacy: .public), \
            event time: \(event.timestamp, privacy: .public), \
            session began: \(self.sessionBeganAt, privacy: .public)
            """)
        guard event.timestamp >= sessionBeganAt else {
            Self.logger.notice("Mouse-down is older than the session, ignored")
            return
        }
        lastMonitoredClickAt = event.timestamp
        if insideItem {
            // AppKit normally ends the session for a click on the item, as
            // for a menu. Cancel the session only if AppKit does not end it.
            returnsActivationOnEnd = true
            let sessionID = ObjectIdentifier(session)
            Task { [weak self] in
                try? await Task.sleep(for: Self.itemClickGraceInterval)
                self?.cancelSession(ifStillOpen: sessionID)
            }
        } else {
            Self.logger.notice("Click outside the popover, cancel requested")
            returnsActivationOnEnd = false
            session.cancel()
        }
    }

    private func cancelSession(ifStillOpen sessionID: ObjectIdentifier) {
        guard let session = statusItem.expandedInterfaceSession,
            ObjectIdentifier(session) == sessionID
        else { return }
        Self.logger.notice("Session still open after a click on the item, cancel requested")
        session.cancel()
    }

    // MARK: - Activation

    private func activate() {
        let frontmost = NSWorkspace.shared.frontmostApplication
        let isSelf = frontmost?.processIdentifier == ProcessInfo.processInfo.processIdentifier
        previousApplication = isSelf ? nil : frontmost
        returnsActivationOnEnd = true
        NSApp.activate()
    }

    /// Gives activation back to the app that was active before the popover
    /// opened, so that typing goes to that app again.
    private func returnActivation() {
        defer { previousApplication = nil }
        guard returnsActivationOnEnd, NSApp.isActive,
            let previous = previousApplication, !previous.isTerminated
        else { return }
        NSApp.yieldActivation(to: previous)
        let requestSent = previous.activate(options: [])
        Self.logger.notice(
            "Activation returned to the previous app, request sent: \(requestSent, privacy: .public)"
        )
    }
}

extension StatusItemController: NSStatusItemExpandedInterfaceDelegate {
    func statusItem(
        _ statusItem: NSStatusItem,
        didBegin expandedInterfaceSession: NSStatusItemExpandedInterfaceSession
    ) {
        let now = ProcessInfo.processInfo.systemUptime
        Self.logger.notice(
            "Expanded interface session began, \(now - self.lastMonitoredClickAt, privacy: .public) s after the last monitored click"
        )
        if now - lastMonitoredClickAt < Self.sameClickInterval {
            Self.logger.notice(
                "Session comes from the click that closed the last one, cancel requested")
            expandedInterfaceSession.cancel()
            return
        }
        guard let button = statusItem.button else {
            expandedInterfaceSession.cancel()
            return
        }
        sessionBeganAt = now
        model.popoverDidOpen()
        installEventMonitors()
        activate()
        presenter.show(relativeTo: button)
        Self.logger.notice(
            """
            Popover shown, app active: \(NSApp.isActive, privacy: .public), \
            popover key: \(self.presenter.window?.isKeyWindow ?? false, privacy: .public)
            """)
    }

    func statusItemDidEndExpandedInterfaceSession(_ statusItem: NSStatusItem, animated: Bool) {
        Self.logger.notice(
            "Expanded interface session ended, animated: \(animated, privacy: .public)")
        removeEventMonitors()
        model.popoverDidClose()
        presenter.close(animated: animated)
        returnActivation()
    }
}
