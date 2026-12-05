import Foundation
import Testing
import TimezoneCore

@Suite("Escape key")
struct EscapeActionTests {
    @Test("A rename comes first, also with search text")
    func renameFirst() {
        #expect(EscapeAction(isRenaming: true, searchText: "") == .cancelRename)
        #expect(EscapeAction(isRenaming: true, searchText: "tok") == .cancelRename)
    }

    @Test("Search text comes second, also only spaces")
    func searchSecond() {
        #expect(EscapeAction(isRenaming: false, searchText: "tok") == .clearSearch)
        #expect(EscapeAction(isRenaming: false, searchText: " ") == .clearSearch)
    }

    @Test("Otherwise the popover closes")
    func closeLast() {
        #expect(EscapeAction(isRenaming: false, searchText: "") == .closePanel)
    }
}

@Suite("Slider mapping")
struct SliderMappingTests {
    private func timeline(_ now: Date, _ identifier: String) throws -> DayTimeline {
        try #require(DayTimeline(containing: now, in: try TestTime.zone(identifier)))
    }

    @Test("A slider value rounds to the nearest minute and stays in the day")
    func roundAndClamp() throws {
        let now = try TestTime.instant(2026, 6, 10, 12, 0, in: "Europe/Helsinki")
        let day = try timeline(now, "Europe/Helsinki")
        #expect(day.sliderBounds == 0...1439)
        #expect(day.minute(forSliderValue: 0) == 0)
        #expect(day.minute(forSliderValue: 719.4) == 719)
        #expect(day.minute(forSliderValue: 719.5) == 720)
        #expect(day.minute(forSliderValue: -3) == 0)
        #expect(day.minute(forSliderValue: 5000) == 1439)
        #expect(day.minute(forSliderValue: .infinity) == 1439)
        #expect(day.minute(forSliderValue: -.infinity) == 0)
        #expect(day.minute(forSliderValue: .nan) == 0)
    }

    @Test("The slider range follows a 23-hour day")
    func shortDay() throws {
        let now = try TestTime.instant(2026, 3, 29, 12, 0, in: "Europe/Helsinki")
        let day = try timeline(now, "Europe/Helsinki")
        #expect(day.sliderBounds == 0...1379)
        #expect(day.minute(forSliderValue: 1400) == 1379)
    }

    @Test("At rest the panel shows now, while dragging the slider minute")
    func displayedInstant() throws {
        let now = try TestTime.instant(2026, 6, 10, 12, 34, second: 56, in: "Europe/Helsinki")
        let day = try timeline(now, "Europe/Helsinki")
        #expect(day.displayedInstant(now: now, scrubMinute: nil) == now)
        let scrubbed = try TestTime.instant(2026, 6, 10, 18, 30, in: "Europe/Helsinki")
        #expect(day.displayedInstant(now: now, scrubMinute: 1110) == scrubbed)
    }

    @Test("A new day gives a new timeline at midnight")
    func rollover() throws {
        let beforeMidnight = try TestTime.instant(2026, 6, 10, 23, 59, in: "Europe/Helsinki")
        let afterMidnight = try TestTime.instant(2026, 6, 11, 0, 0, in: "Europe/Helsinki")
        let first = try timeline(beforeMidnight, "Europe/Helsinki")
        let second = try timeline(afterMidnight, "Europe/Helsinki")
        #expect(first.minute(containing: beforeMidnight) == 1439)
        #expect(second.minute(containing: afterMidnight) == 0)
        #expect(second.day.start == first.day.end)
    }
}

@Suite("Clock preference")
struct ClockPreferenceTests {
    @Test("Hour cycles to 23 or 24 use the 24-hour clock")
    func hourCycles() {
        #expect(ClockPreference.uses24HourClock(for: .zeroToTwentyThree))
        #expect(ClockPreference.uses24HourClock(for: .oneToTwentyFour))
        #expect(!ClockPreference.uses24HourClock(for: .oneToTwelve))
        #expect(!ClockPreference.uses24HourClock(for: .zeroToEleven))
    }

    @Test("A locale with a fixed hour cycle maps as expected")
    func locales() {
        let finnish = Locale(identifier: "fi_FI")
        let american = Locale(identifier: "en_US")
        #expect(ClockPreference.uses24HourClock(for: finnish.hourCycle))
        #expect(!ClockPreference.uses24HourClock(for: american.hourCycle))
    }
}

@Suite("Rename draft")
struct RenameDraftTests {
    private let newYork = Location(timeZoneIdentifier: "America/New_York")
    private let california = Location(
        timeZoneIdentifier: "America/Los_Angeles", customName: "California")

    @Test("A new name changes the list")
    func newName() {
        var list = [newYork]
        let changed1 = list.applyRenameDraft(id: newYork.id, draft: " Office ")
        #expect(changed1)
        #expect(list[0].name == "Office")
        #expect(list[0].customName == "Office")
    }

    @Test("An unchanged default name stays a default name")
    func unchangedDefault() {
        var list = [newYork]
        let changed2 = list.applyRenameDraft(id: newYork.id, draft: "New York")
        #expect(!changed2)
        let changed3 = list.applyRenameDraft(id: newYork.id, draft: " New York ")
        #expect(!changed3)
        #expect(list[0].customName == nil)
    }

    @Test("An empty draft returns a custom name to the default name")
    func emptyDraft() {
        var list = [california]
        let changed4 = list.applyRenameDraft(id: california.id, draft: "  ")
        #expect(changed4)
        #expect(list[0].customName == nil)
        #expect(list[0].name == "Los Angeles")
    }

    @Test("An unknown id changes nothing")
    func unknownID() {
        var list = [newYork]
        let changed5 = list.applyRenameDraft(id: california.id, draft: "Office")
        #expect(!changed5)
        #expect(list == [newYork])
    }
}

@Suite("Slider mapping, long day")
struct LongDaySliderTests {
    @Test("The slider range follows a 25-hour day")
    func longDay() throws {
        let now = try TestTime.instant(2026, 10, 25, 12, 0, in: "Europe/Helsinki")
        let day = try #require(
            DayTimeline(containing: now, in: try TestTime.zone("Europe/Helsinki")))
        #expect(day.sliderBounds == 0...1499)
        #expect(day.minute(forSliderValue: 1499.4) == 1499)
        #expect(day.minute(forSliderValue: 1600) == 1499)
        // Minute 1499 is 23:59 local time, after the extra hour.
        let lastMinute = try TestTime.instant(2026, 10, 25, 23, 59, in: "Europe/Helsinki")
        #expect(day.displayedInstant(now: now, scrubMinute: 1499) == lastMinute)
    }
}
