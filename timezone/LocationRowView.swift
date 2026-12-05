import SwiftUI
import TimezoneCore

/// One location: the time pill, the name, and a remove button on hover.
struct LocationRowView: View {
    let row: LocationRow
    let pillWidth: CGFloat
    let isRenaming: Bool
    @Binding var renameDraft: String
    let onBeginRename: () -> Void
    let onCommitRename: () -> Void
    let onRemove: () -> Void

    @State private var isHovered = false
    @FocusState private var isRemoveFocused: Bool

    var body: some View {
        HStack(spacing: 14) {
            Group {
                if let clock = row.clock {
                    TimePill(clock: clock)
                } else {
                    UnknownZonePill()
                }
            }
            .frame(width: pillWidth)
            .accessibilityHidden(true)

            if isRenaming {
                RenameField(draft: $renameDraft, onCommit: onCommitRename)
            } else {
                nameButton
            }

            Spacer(minLength: 0)

            Button(action: onRemove) {
                Image(systemName: "trash")
            }
            .buttonStyle(.borderless)
            .focused($isRemoveFocused)
            .opacity(isHovered || isRemoveFocused ? 1 : 0)
            .help(Text("Remove"))
            .accessibilityLabel(Text("Remove \(row.name)"))
        }
        .frame(minHeight: 24)
        .contentShape(Rectangle())
        .onHover { isHovered = $0 }
    }

    private var nameButton: some View {
        Button(action: onBeginRename) {
            VStack(alignment: .leading, spacing: 1) {
                Text(row.name)
                    .lineLimit(1)
                    .truncationMode(.tail)
                if !row.isTimeZoneValid {
                    Text("Unknown time zone")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, 4)
            .padding(.vertical, 2)
            .background {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(.quaternary, lineWidth: isHovered ? 1 : 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(Text("Rename"))
        .accessibilityLabel(accessibilityLabel)
        .accessibilityHint(Text("Rename"))
        .accessibilityAction(named: Text("Remove"), onRemove)
    }

    private var accessibilityLabel: Text {
        guard let clock = row.clock else {
            return Text("\(row.name), unknown time zone")
        }
        switch clock.dayPeriod {
        case .day:
            return Text("\(row.name), \(clock.text), day")
        case .night:
            return Text("\(row.name), \(clock.text), night")
        }
    }
}

/// The rounded pill with a sun or moon symbol and the time. The two colours are fixed
/// in light and dark appearance.
struct TimePill: View {
    static let dayFill = Color(red: 249 / 255, green: 193 / 255, blue: 51 / 255)
    static let nightFill = Color(red: 43 / 255, green: 46 / 255, blue: 117 / 255)
    static let dayText = Color(red: 0.1, green: 0.08, blue: 0.02)
    static let nightText = Color.white

    let clock: ClockReading

    private var isDay: Bool { clock.dayPeriod == .day }

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: isDay ? "sun.max.fill" : "moon.stars.fill")
                .opacity(isDay ? 0.75 : 0.85)
            Spacer(minLength: 0)
            Text(clock.text)
                .monospacedDigit()
                .lineLimit(1)
                .fixedSize()
        }
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(isDay ? Self.dayText : Self.nightText)
        .padding(.leading, 7)
        .padding(.trailing, 8)
        .frame(height: 22)
        .background(Capsule().fill(isDay ? Self.dayFill : Self.nightFill))
    }
}

/// The pill of a location whose time zone the system does not know. It shows no time.
struct UnknownZonePill: View {
    var body: some View {
        Image(systemName: "questionmark")
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .frame(height: 22)
            .background(Capsule().fill(.quaternary))
    }
}

/// The text field that replaces the name during a rename. Enter saves. The status item
/// controller handles Escape, which cancels.
private struct RenameField: View {
    @Binding var draft: String
    let onCommit: () -> Void

    @FocusState private var isFocused: Bool

    var body: some View {
        TextField(text: $draft) {
            Text("Name")
        }
        .textFieldStyle(.roundedBorder)
        .focused($isFocused)
        .onSubmit(onCommit)
        .onAppear { isFocused = true }
        .onChange(of: isFocused) { _, focused in
            // A click elsewhere in the panel saves the name, as in Finder.
            if !focused { onCommit() }
        }
        .accessibilityLabel(Text("Location name"))
    }
}

#if DEBUG
    private let previewInstant = Date(timeIntervalSinceReferenceDate: 818_137_920)

    private func previewRow(_ identifier: String, uses24HourClock: Bool = true) -> LocationRow {
        LocationRow(
            location: Location(timeZoneIdentifier: identifier), instant: previewInstant,
            uses24HourClock: uses24HourClock)
    }

    #Preview("Day row") {
        LocationRowView(
            row: previewRow("Asia/Tokyo"), pillWidth: 82, isRenaming: false,
            renameDraft: .constant(""), onBeginRename: {}, onCommitRename: {}, onRemove: {}
        )
        .padding()
        .frame(width: 320)
    }

    #Preview("Night row") {
        LocationRowView(
            row: previewRow("America/New_York"), pillWidth: 82, isRenaming: false,
            renameDraft: .constant(""), onBeginRename: {}, onCommitRename: {}, onRemove: {}
        )
        .padding()
        .frame(width: 320)
    }
#endif
