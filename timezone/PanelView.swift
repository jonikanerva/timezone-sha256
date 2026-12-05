import SwiftUI
import TimezoneCore

/// The popover content, top to bottom: the slider, the locations, the search, and the
/// settings. The panel never scrolls. Its height follows the content.
struct PanelView: View {
    static let width: CGFloat = 320

    @Bindable var model: PanelModel
    let quit: () -> Void

    @FocusState private var isSearchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            TimeSliderView(model: model)
            LocationListView(model: model)
            if let notice = model.notice {
                NoticeView(notice: notice)
            }
            SearchSection(model: model, isFocused: $isSearchFocused)
            Divider()
            SettingsSection(model: model, quit: quit)
        }
        .padding(16)
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .defaultFocus($isSearchFocused, true)
        .onChange(of: model.searchFocusRequest) {
            isSearchFocused = true
        }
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

/// The search field and at most five results under it.
private struct SearchSection: View {
    @Bindable var model: PanelModel
    var isFocused: FocusState<Bool>.Binding

    private var hasQuery: Bool {
        !model.searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            TextField(text: $model.searchText, prompt: Text("Add a time zone")) {
                Text("Search")
            }
            .textFieldStyle(.roundedBorder)
            .focused(isFocused)
            .onSubmit(model.addFirstResult)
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

/// The settings section. It is collapsed each time the popover opens.
private struct SettingsSection: View {
    @Bindable var model: PanelModel
    let quit: () -> Void

    private var versionText: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                model.isSettingsExpanded.toggle()
            } label: {
                HStack {
                    Text("Settings")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .rotationEffect(.degrees(model.isSettingsExpanded ? 90 : 0))
                        .foregroundStyle(.secondary)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text("Settings"))
            .accessibilityValue(
                model.isSettingsExpanded ? Text("Expanded") : Text("Collapsed"))

            if model.isSettingsExpanded {
                HStack {
                    Text("24-hour clock")
                    Spacer()
                    Toggle(isOn: $model.uses24HourClock) {
                        Text("24-hour clock")
                    }
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                }

                // The open at login switch comes here in the next slice.

                HStack {
                    Text("v\(versionText)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(action: quit) {
                        Text("Quit")
                    }
                }
            }
        }
    }
}

#if DEBUG
    extension PanelModel {
        /// A model with a fixed time and zone, which writes to a preview key only.
        static func preview() -> PanelModel {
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
                currentTimeZone: { zone })
        }
    }

    #Preview("Panel, light") {
        PanelView(model: .preview(), quit: {})
            .background(.background)
            .environment(\.colorScheme, .light)
    }

    #Preview("Panel, dark, search and settings") {
        let model = PanelModel.preview()
        model.searchText = "san"
        model.isSettingsExpanded = true
        return PanelView(model: model, quit: {})
            .background(.background)
            .environment(\.colorScheme, .dark)
    }
#endif
