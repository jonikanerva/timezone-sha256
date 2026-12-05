import Foundation

extension DayTimeline {
    /// The bounds of the slider control.
    ///
    /// The upper bound is at least 1, because a slider with equal bounds has no track.
    public var sliderBounds: ClosedRange<Double> {
        0...Double(max(1, minuteRange.upperBound))
    }

    /// The minute value of a slider position: the nearest whole minute, clamped to
    /// `minuteRange`. A value that is not a number gives minute 0.
    public func minute(forSliderValue value: Double) -> Int {
        guard value.isFinite else { return value == .infinity ? minuteRange.upperBound : 0 }
        let clamped = min(max(value.rounded(), 0), Double(minuteRange.upperBound))
        return Int(clamped)
    }

    /// The instant that the panel shows.
    ///
    /// While the user drags the slider, `scrubMinute` is the slider minute and the
    /// result is its instant. At rest, `scrubMinute` is `nil` and the result is `now`.
    public func displayedInstant(now: Date, scrubMinute: Int?) -> Date {
        guard let scrubMinute else { return now }
        return instant(atMinute: scrubMinute)
    }
}

/// The default of the 24-hour switch on a new installation.
public enum ClockPreference {
    /// `true` when the hour cycle counts to 23 or 24. Pass the hour cycle of
    /// `Locale.current`, which includes the choice of the user in System Settings.
    public static func uses24HourClock(for hourCycle: Locale.HourCycle) -> Bool {
        hourCycle == .zeroToTwentyThree || hourCycle == .oneToTwentyFour
    }
}
