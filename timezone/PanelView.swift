import SwiftUI
import TimezoneCore

/// The popover content, top to bottom: the slider, the locations, and the settings
/// section, which holds the search. The panel never scrolls. Its height follows the
/// content.
struct PanelView: View {
    static let width: CGFloat = 320

    @Bindable var model: PanelModel
    let quit: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TimeSliderView(model: model)
            LocationListView(model: model)
            if let notice = model.notice {
                NoticeView(notice: notice)
            }
            Divider()
            SettingsSection(model: model, quit: quit)
        }
        .padding(16)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The slider over the current day and a label with the slider time in the user's zone.
private struct TimeSliderView: View {
    @Bindable var model: PanelModel

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(verbatim: model.userZoneName)
                Spacer()
                Text(model.sliderTimeText)
                    .monospacedDigit()
                    .fontWeight(model.isScrubbing ? .semibold : .regular)
            }
            .font(.callout)
            .foregroundStyle(model.isScrubbing ? .primary : .secondary)
            .accessibilityHidden(true)

            Slider(
                value: $model.sliderValue, in: model.sliderBounds,
                label: { Text("Time") },
                onEditingChanged: model.sliderEditingChanged
            )
            .labelsHidden()
            .accessibilityLabel(Text("Time in \(model.userZoneName)"))
            .accessibilityValue(Text(model.sliderTimeText))
        }
    }
}

private struct LocationListView: View {
    @Bindable var model: PanelModel

    private var pillWidth: CGFloat {
        model.settings.uses24HourClock ? 82 : 104
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ForEach(model.rows) { row in
                LocationRowView(
                    row: row,
                    pillWidth: pillWidth,
                    isRenaming: model.renamingID == row.id,
                    renameDraft: $model.renameDraft,
                    onBeginRename: { model.beginRename(row.id) },
                    onCommitRename: { model.commitRename(row.id) },
                    onRemove: { model.remove(row.id) }
                )
            }
        }
    }
}

private struct NoticeView: View {
    let notice: PanelNotice

    var body: some View {
        Label {
            switch notice {
            case .settingsUnreadable:
                Text("The saved settings could not be read. The app uses the default settings.")
            case .settingsFromNewerVersion:
                Text(
                    "The saved settings come from a newer version of the app. The app uses the default settings."
                )
            case .saveFailed:
                Text("The settings could not be saved.")
            }
        } icon: {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(.orange)
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// The search field and at most five results under it. The field takes focus when it
/// appears, that is when the settings section opens.
private struct SearchSection: View {
    @Bindable var model: PanelModel

    @FocusState private var isFocused: Bool

    private var hasQuery: Bool {
        !model.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(text: $model.searchText, prompt: Text("Add a time zone")) {
                Text("Search")
            }
            .textFieldStyle(.roundedBorder)
            .focused($isFocused)
            .onSubmit(model.addFirstResult)
            .onAppear { isFocused = true }
            .onChange(of: model.searchFocusRequest) { isFocused = true }
            .accessibilityLabel(Text("Search time zones"))

            if hasQuery {
                if model.searchResults.isEmpty {
                    Text("No match")
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                } else {
                    ForEach(model.searchResults) { result in
                        SearchResultRow(result: result) { model.add(result) }
                    }
                }
            }
        }
    }
}

private struct SearchResultRow: View {
    let result: TimeZoneSearchResult
    let onAdd: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: onAdd) {
            HStack(spacing: 6) {
                Text(verbatim: result.cityName)
                Text(verbatim: result.secondaryText)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background {
                RoundedRectangle(cornerRadius: 5)
                    .fill(isHovered ? AnyShapeStyle(.selection) : AnyShapeStyle(.clear))
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(Text("Add \(result.cityName), \(result.secondaryText)"))
    }
}

/// The settings section: a chevron button with no visible text, and under it the
/// search, the 24-hour switch, the open at login switch, Quit, and the version text.
/// The section is closed each time the popover opens.
private struct SettingsSection: View {
    @Bindable var model: PanelModel
    let quit: () -> Void

    private var versionText: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Button {
                model.setSettingsExpanded(!model.isSettingsExpanded)
            } label: {
                Image(systemName: model.isSettingsExpanded ? "chevron.up" : "chevron.down")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 16)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Settings"))
            .accessibilityValue(
                model.isSettingsExpanded ? Text("Expanded") : Text("Collapsed"))

            if model.isSettingsExpanded {
                SearchSection(model: model)

                SwitchRow(isOn: $model.uses24HourClock) {
                    Text("24-hour clock")
                }

                VStack(alignment: .leading, spacing: 4) {
                    SwitchRow(isOn: $model.opensAtLogin) {
                        Text("Open at login")
                    }
                    // A new identity after each attempt rebuilds the switch from
                    // the real status, also when the state did not change.
                    .id(model.loginItemRevision)
                    if let message = model.loginItem.message {
                        LoginItemMessageView(message: message)
                    }
                }
                .onChange(of: model.loginItemRevision) {
                    // VoiceOver does not read a text that appears by itself.
                    if let message = model.loginItem.message {
                        AccessibilityNotification.Announcement(message.text).post()
                    }
                }

                HStack {
                    Button(action: quit) {
                        Text("Quit")
                    }
                    Spacer()
                    Text("v\(versionText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel(Text("Version \(versionText)"))
                }
            }
        }
    }
}

/// A text at the leading edge and a small switch at the trailing edge. VoiceOver
/// reads the switch with the same text as its label, and the visible text only once.
private struct SwitchRow<Label: View>: View {
    @Binding var isOn: Bool
    @ViewBuilder let label: () -> Label

    var body: some View {
        HStack {
            label()
                .accessibilityHidden(true)
            Spacer()
            Toggle(isOn: $isOn, label: label)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
    }
}

/// The text under the open at login switch.
private struct LoginItemMessageView: View {
    let message: LoginItemMessage

    var body: some View {
        Text(message.text)
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

extension LoginItemMessage {
    /// The text under the open at login switch, also for the VoiceOver announcement.
    fileprivate var text: String {
        switch self {
        case .needsApproval:
            String(
                localized: "Allow the app in System Settings > General > Login Items.",
                comment: "Text under the open at login switch")
        case .changeFailed:
            String(
                localized: "The login item could not be changed.",
                comment: "Text under the open at login switch")
        }
    }
}

#if DEBUG
    extension PanelModel {
        /// A model with a fixed time and zone, which writes to a preview key only.
        static func preview(loginItemStatus: LoginItemStatus = .notRegistered) -> PanelModel {
            let suite = "com.calmdonut.timezone.preview"
            let defaults = UserDefaults(suiteName: suite) ?? UserDefaults()
            let key = "com.calmdonut.timezone.preview.settings"
            defaults.removeObject(forKey: key)
            let instant = Date(timeIntervalSinceReferenceDate: 818_137_920)
            let zone = TimeZone(identifier: "Europe/Helsinki") ?? .gmt
            return PanelModel(
                store: SettingsStore(defaults: defaults, key: key),
                default24HourClock: true,
                currentDate: { instant },
                currentTimeZone: { zone },
                loginItemClient: .preview(status: loginItemStatus))
        }
    }

    #Preview("Panel, section closed") {
        PanelView(model: .preview(), quit: {})
            .background(.background)
    }

    #Preview("Panel, section open, 12-hour clock") {
        let model = PanelModel.preview(loginItemStatus: .requiresApproval)
        model.uses24HourClock = false
        model.setSettingsExpanded(true)
        model.searchText = "san"
        return PanelView(model: model, quit: {})
            .background(.background)
    }
#endif
