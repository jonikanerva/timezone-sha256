import Foundation

/// The local time of an instant in one time zone, ready for display.
public struct ClockReading: Sendable, Equatable {
    /// The time text: `04:32` on the 24-hour clock, `4:32 AM` on the 12-hour clock.
    public let text: String

    /// The day period of the local hour.
    public let dayPeriod: DayPeriod

    /// Reads the local time of `instant` in `timeZone`.
    ///
    /// The format is fixed and does not depend on the locale or on the system clock
    /// setting. `uses24HourClock` alone selects the format.
    public init(instant: Date, timeZone: TimeZone, uses24HourClock: Bool) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let components = calendar.dateComponents([.hour, .minute], from: instant)
        let hour = components.hour ?? 0
        let minute = components.minute ?? 0
        self.dayPeriod = DayPeriod(hour: hour)
        self.text = Self.text(hour: hour, minute: minute, uses24HourClock: uses24HourClock)
    }

    private static func text(hour: Int, minute: Int, uses24HourClock: Bool) -> String {
        let minuteText = twoDigits(minute)
        if uses24HourClock {
            return "\(twoDigits(hour)):\(minuteText)"
        }
        let twelveHour = hour % 12 == 0 ? 12 : hour % 12
        let suffix = hour < 12 ? "AM" : "PM"
        return "\(twelveHour):\(minuteText) \(suffix)"
    }

    private static func twoDigits(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}

/// The content of one location row at a displayed instant.
public struct LocationRow: Sendable, Equatable, Identifiable {
    public let id: Location.ID
    public let name: String
    public let timeZoneIdentifier: String

    /// The local time, or `nil` when the system does not know the time zone identifier.
    public let clock: ClockReading?

    /// `false` when the system does not know the time zone identifier.
    public var isTimeZoneValid: Bool { clock != nil }

    public init(location: Location, instant: Date, uses24HourClock: Bool) {
        self.id = location.id
        self.name = location.name
        self.timeZoneIdentifier = location.timeZoneIdentifier
        self.clock = location.timeZone.map {
            ClockReading(instant: instant, timeZone: $0, uses24HourClock: uses24HourClock)
        }
    }
}

extension [Location] {
    /// The rows at an instant, in display order.
    public func rows(at instant: Date, uses24HourClock: Bool) -> [LocationRow] {
        sortedForDisplay(at: instant).map {
            LocationRow(location: $0, instant: instant, uses24HourClock: uses24HourClock)
        }
    }
}
