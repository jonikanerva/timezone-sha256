import Foundation

/// The slider range: the calendar day that contains an instant, in the user's time zone.
///
/// A slider value is a count of whole minutes since the start of that day. Minute 0 is
/// the start of the day. The last minute is `minuteCount - 1`. A day with a daylight
/// saving change has fewer or more than 1440 minutes, for example 1380 or 1500.
public struct DayTimeline: Sendable, Equatable {
    /// The day, from its first instant to the first instant of the next day.
    public let day: DateInterval

    /// The user's time zone.
    public let timeZone: TimeZone

    /// Creates the timeline of the day that contains `now` in `timeZone`.
    ///
    /// Returns `nil` only when `Calendar` cannot find the day.
    public init?(containing now: Date, in timeZone: TimeZone) {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let day = calendar.dateInterval(of: .day, for: now) else { return nil }
        self.day = day
        self.timeZone = timeZone
    }

    /// The number of minute values in the day.
    public var minuteCount: Int {
        Int((day.duration / 60).rounded(.down))
    }

    /// All minute values, from 0 to the last whole minute of the day.
    public var minuteRange: ClosedRange<Int> {
        0...max(0, minuteCount - 1)
    }

    /// The instant of a minute value. A value outside `minuteRange` is clamped to it.
    public func instant(atMinute minute: Int) -> Date {
        let clamped = minuteRange.clamp(minute)
        return day.start.addingTimeInterval(TimeInterval(clamped) * 60)
    }

    /// The minute value that contains an instant. An instant outside the day is clamped.
    ///
    /// For `now`, this is the resting position of the slider.
    public func minute(containing instant: Date) -> Int {
        let elapsedMinutes = (instant.timeIntervalSince(day.start) / 60).rounded(.down)
        // Clamp before the conversion to Int, because Int(_:) traps on a value out of range.
        let clamped = min(max(elapsedMinutes, 0), Double(minuteRange.upperBound))
        return Int(clamped)
    }
}

extension ClosedRange where Bound == Int {
    fileprivate func clamp(_ value: Int) -> Int {
        Swift.min(Swift.max(value, lowerBound), upperBound)
    }
}
