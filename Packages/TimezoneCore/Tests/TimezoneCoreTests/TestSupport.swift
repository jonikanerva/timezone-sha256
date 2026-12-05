import Foundation
import Testing

/// Builds fixed instants and zones, so no test reads the host clock, zone or locale.
enum TestTime {
    static func zone(_ identifier: String) throws -> TimeZone {
        try #require(TimeZone(identifier: identifier))
    }

    static func calendar(_ identifier: String) throws -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try zone(identifier)
        return calendar
    }

    /// The instant of a local wall-clock time in a zone.
    static func instant(
        _ year: Int, _ month: Int, _ day: Int, _ hour: Int, _ minute: Int,
        second: Int = 0, nanosecond: Int = 0, in identifier: String
    ) throws -> Date {
        let components = DateComponents(
            year: year, month: month, day: day,
            hour: hour, minute: minute, second: second, nanosecond: nanosecond)
        return try #require(calendar(identifier).date(from: components))
    }
}

/// An identifier that the system does not know.
let unknownIdentifier = "Mars/Olympus_Mons"

func fixedID(_ text: String) throws -> UUID {
    try #require(UUID(uuidString: text))
}
