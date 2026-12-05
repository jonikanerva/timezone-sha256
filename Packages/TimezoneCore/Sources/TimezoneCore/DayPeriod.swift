/// The part of the day that a location row shows with a sun or a moon symbol.
public enum DayPeriod: Sendable, Equatable {
    case day
    case night

    /// The first hour of the day period.
    public static let dayStartHour = 4

    /// The first hour of the night period.
    public static let nightStartHour = 21

    /// Returns the period for an hour of the day.
    ///
    /// The period is `day` when `4 <= hour < 21`. Every other hour is `night`.
    /// - Parameter hour: The hour of the day, from 0 to 23.
    public init(hour: Int) {
        precondition((0...23).contains(hour), "hour must be in 0...23")
        if hour >= Self.dayStartHour && hour < Self.nightStartHour {
            self = .day
        } else {
            self = .night
        }
    }
}
