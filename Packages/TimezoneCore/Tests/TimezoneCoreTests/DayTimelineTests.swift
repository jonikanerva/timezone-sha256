import Foundation
import Testing
import TimezoneCore

@Suite("Day timeline")
struct DayTimelineTests {
    private func timeline(_ now: Date, _ identifier: String) throws -> DayTimeline {
        try #require(DayTimeline(containing: now, in: try TestTime.zone(identifier)))
    }

    @Test("A normal day has 1440 minutes")
    func normalDay() throws {
        let now = try TestTime.instant(2026, 6, 10, 12, 0, in: "Europe/Helsinki")
        let day = try timeline(now, "Europe/Helsinki")
        #expect(day.minuteCount == 1440)
        #expect(day.minuteRange == 0...1439)
        #expect(day.day.start == (try TestTime.instant(2026, 6, 10, 0, 0, in: "Europe/Helsinki")))
        #expect(day.minute(containing: now) == 720)
    }

    @Test("The spring change in Helsinki gives a 23-hour day")
    func springDay() throws {
        let zone = try TestTime.zone("Europe/Helsinki")
        let now = try TestTime.instant(2026, 3, 29, 12, 0, in: "Europe/Helsinki")
        let day = try timeline(now, "Europe/Helsinki")
        #expect(!zone.isDaylightSavingTime(for: day.day.start))
        #expect(zone.isDaylightSavingTime(for: day.day.end.addingTimeInterval(-1)))
        #expect(day.minuteCount == 1380)
        #expect(day.minuteRange == 0...1379)
        // Local noon comes 11 hours after the start of the day.
        #expect(day.minute(containing: now) == 660)
    }

    @Test("The autumn change in Helsinki gives a 25-hour day")
    func autumnDay() throws {
        let zone = try TestTime.zone("Europe/Helsinki")
        let now = try TestTime.instant(2026, 10, 25, 12, 0, in: "Europe/Helsinki")
        let day = try timeline(now, "Europe/Helsinki")
        #expect(zone.isDaylightSavingTime(for: day.day.start))
        #expect(!zone.isDaylightSavingTime(for: day.day.end.addingTimeInterval(-1)))
        #expect(day.minuteCount == 1500)
        #expect(day.minuteRange == 0...1499)
        // Local noon comes 13 hours after the start of the day.
        #expect(day.minute(containing: now) == 780)
    }

    @Test("A day that starts at 01:00 in Havana has 1380 minutes")
    func dayWithoutMidnight() throws {
        let zone = try TestTime.zone("America/Havana")
        let calendar = try TestTime.calendar("America/Havana")
        let now = try TestTime.instant(2026, 3, 8, 12, 0, in: "America/Havana")
        let day = try timeline(now, "America/Havana")
        let start = calendar.dateComponents([.day, .hour, .minute], from: day.day.start)
        #expect(start.day == 8)
        #expect(start.hour == 1)
        #expect(start.minute == 0)
        #expect(!zone.isDaylightSavingTime(for: day.day.start.addingTimeInterval(-1)))
        #expect(zone.isDaylightSavingTime(for: day.day.start))
        #expect(day.minuteCount == 1380)
        #expect(day.minute(containing: now) == 660)
    }

    @Test("Instants increase strictly over the day and round-trip to their minute")
    func instantsIncrease() throws {
        let now = try TestTime.instant(2026, 10, 25, 12, 0, in: "Europe/Helsinki")
        let day = try timeline(now, "Europe/Helsinki")
        var previous: Date?
        for minute in day.minuteRange {
            let instant = day.instant(atMinute: minute)
            if let previous {
                #expect(instant > previous, "minute \(minute)")
            }
            #expect(day.minute(containing: instant) == minute)
            #expect(day.day.contains(instant))
            previous = instant
        }
        #expect(day.instant(atMinute: 0) == day.day.start)
        #expect(day.instant(atMinute: 1499) == day.day.end.addingTimeInterval(-60))
    }

    @Test("The resting position just before and just after midnight")
    func restingPositionAtMidnight() throws {
        let before = try TestTime.instant(2026, 6, 10, 23, 59, second: 30, in: "Europe/Helsinki")
        let beforeDay = try timeline(before, "Europe/Helsinki")
        #expect(beforeDay.minute(containing: before) == 1439)

        let after = try TestTime.instant(2026, 6, 11, 0, 0, second: 30, in: "Europe/Helsinki")
        let afterDay = try timeline(after, "Europe/Helsinki")
        #expect(afterDay.minute(containing: after) == 0)
        #expect(afterDay.day.start == beforeDay.day.end)
    }

    @Test("Values outside the day are clamped")
    func clamping() throws {
        let now = try TestTime.instant(2026, 6, 10, 12, 0, in: "Asia/Tokyo")
        let day = try timeline(now, "Asia/Tokyo")
        #expect(day.instant(atMinute: -5) == day.day.start)
        #expect(day.instant(atMinute: Int.max) == day.instant(atMinute: 1439))
        #expect(day.minute(containing: day.day.end) == 1439)
        #expect(day.minute(containing: .distantPast) == 0)
        #expect(day.minute(containing: .distantFuture) == 1439)
    }
}

@Suite("Minute tick")
struct MinuteTickTests {
    @Test("The next boundary is the start of the next minute")
    func nextBoundary() throws {
        let instant = try TestTime.instant(
            2026, 6, 10, 12, 34, second: 56, nanosecond: 700_000_000, in: "UTC")
        let expected = try TestTime.instant(2026, 6, 10, 12, 35, in: "UTC")
        #expect(MinuteTick.nextBoundary(after: instant) == expected)
    }

    @Test("An instant on a boundary gives the next boundary")
    func onBoundary() throws {
        let instant = try TestTime.instant(2026, 6, 10, 12, 35, in: "UTC")
        let expected = try TestTime.instant(2026, 6, 10, 12, 36, in: "UTC")
        #expect(MinuteTick.nextBoundary(after: instant) == expected)
    }

    @Test("The boundary has second zero in a zone with a 45-minute offset")
    func quarterHourZone() throws {
        let instant = try TestTime.instant(2026, 6, 10, 9, 10, second: 5, in: "Asia/Kathmandu")
        let boundary = MinuteTick.nextBoundary(after: instant)
        let calendar = try TestTime.calendar("Asia/Kathmandu")
        let components = calendar.dateComponents([.hour, .minute, .second], from: boundary)
        #expect(components.hour == 9)
        #expect(components.minute == 11)
        #expect(components.second == 0)
    }
}
