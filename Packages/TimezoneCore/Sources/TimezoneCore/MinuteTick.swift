import Foundation

/// Times for the panel's timer.
public enum MinuteTick {
    /// The first whole-minute boundary that is strictly after `instant`.
    ///
    /// The reference date of `Date` is on a minute boundary, and every current time zone
    /// offset is a whole number of minutes. So a minute boundary is the same instant in
    /// every time zone.
    public static func nextBoundary(after instant: Date) -> Date {
        let minutes = (instant.timeIntervalSinceReferenceDate / 60).rounded(.down)
        return Date(timeIntervalSinceReferenceDate: (minutes + 1) * 60)
    }
}
