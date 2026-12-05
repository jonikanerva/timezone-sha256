import Foundation
import Testing
import TimezoneCore

@Suite("Clock reading and rows")
struct ClockReadingTests {
    struct Case: Sendable, CustomTestStringConvertible {
        let hour: Int
        let minute: Int
        let text24: String
        let text12: String
        let period: DayPeriod

        var testDescription: String { text24 }
    }

    @Test(
        "Both clock formats and the day period boundaries",
        arguments: [
            Case(hour: 0, minute: 0, text24: "00:00", text12: "12:00 AM", period: .night),
            Case(hour: 3, minute: 59, text24: "03:59", text12: "3:59 AM", period: .night),
            Case(hour: 4, minute: 0, text24: "04:00", text12: "4:00 AM", period: .day),
            Case(hour: 4, minute: 32, text24: "04:32", text12: "4:32 AM", period: .day),
            Case(hour: 11, minute: 59, text24: "11:59", text12: "11:59 AM", period: .day),
            Case(hour: 12, minute: 0, text24: "12:00", text12: "12:00 PM", period: .day),
            Case(hour: 20, minute: 59, text24: "20:59", text12: "8:59 PM", period: .day),
            Case(hour: 21, minute: 0, text24: "21:00", text12: "9:00 PM", period: .night),
            Case(hour: 23, minute: 5, text24: "23:05", text12: "11:05 PM", period: .night),
        ])
    func formats(testCase: Case) throws {
        let zone = try TestTime.zone("Asia/Tokyo")
        let instant = try TestTime.instant(
            2026, 6, 10, testCase.hour, testCase.minute, second: 59, in: "Asia/Tokyo")

        let reading24 = ClockReading(instant: instant, timeZone: zone, uses24HourClock: true)
        #expect(reading24.text == testCase.text24)
        #expect(reading24.dayPeriod == testCase.period)

        let reading12 = ClockReading(instant: instant, timeZone: zone, uses24HourClock: false)
        #expect(reading12.text == testCase.text12)
        #expect(reading12.dayPeriod == testCase.period)
    }

    @Test("A row shows the local time of its own zone")
    func rowInOtherZone() throws {
        let instant = try TestTime.instant(2026, 6, 10, 3, 30, in: "Europe/Helsinki")
        let tokyo = Location(timeZoneIdentifier: "Asia/Tokyo", customName: "Office")
        let row = LocationRow(location: tokyo, instant: instant, uses24HourClock: true)
        #expect(row.id == tokyo.id)
        #expect(row.name == "Office")
        #expect(row.isTimeZoneValid)
        #expect(row.clock?.text == "09:30")
        #expect(row.clock?.dayPeriod == .day)
    }

    @Test("A row with an unknown zone has no time and no day period")
    func rowWithUnknownZone() throws {
        let instant = try TestTime.instant(2026, 6, 10, 12, 0, in: "UTC")
        let location = Location(timeZoneIdentifier: unknownIdentifier)
        let row = LocationRow(location: location, instant: instant, uses24HourClock: true)
        #expect(!row.isTimeZoneValid)
        #expect(row.clock == nil)
        #expect(row.name == "Olympus Mons")
        #expect(row.timeZoneIdentifier == unknownIdentifier)
    }

    @Test("Rows come in display order")
    func rowsInOrder() throws {
        let instant = try TestTime.instant(2026, 6, 10, 12, 0, in: "UTC")
        let rows = Location.defaults.reversed().rows(at: instant, uses24HourClock: false)
        #expect(rows.map(\.name).first == "California")
        #expect(rows.map(\.name).last == "Tokyo")
        #expect(rows.first?.clock?.text == "5:00 AM")
        #expect(rows.last?.clock?.text == "9:00 PM")
        #expect(rows.last?.clock?.dayPeriod == .night)
    }

    @Test("Offsets of 5:30 and 5:45 hours sort and show correctly")
    func partHourOffsets() throws {
        // The system knows one or both of these names for the India zone.
        let india = try #require(
            ["Asia/Kolkata", "Asia/Calcutta"].first { TimeZone(identifier: $0) != nil })
        let instant = try TestTime.instant(2026, 6, 10, 12, 0, in: "UTC")
        let list = [
            Location(timeZoneIdentifier: "Asia/Kathmandu", customName: "A Kathmandu"),
            Location(timeZoneIdentifier: india, customName: "B India"),
        ]
        let rows = list.rows(at: instant, uses24HourClock: false)
        #expect(rows.map(\.name) == ["B India", "A Kathmandu"])
        #expect(rows.map(\.clock?.text) == ["5:30 PM", "5:45 PM"])
    }
}
