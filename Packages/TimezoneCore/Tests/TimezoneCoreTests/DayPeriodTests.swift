import Testing
import TimezoneCore

@Suite("DayPeriod")
struct DayPeriodTests {
    @Test("Hours from 4 to 20 are day", arguments: [4, 12, 20])
    func dayHours(hour: Int) {
        #expect(DayPeriod(hour: hour) == .day)
    }

    @Test("Hours from 21 to 3 are night", arguments: [21, 23, 0, 3])
    func nightHours(hour: Int) {
        #expect(DayPeriod(hour: hour) == .night)
    }

    @Test("Every hour of the day maps to the rule")
    func allHours() {
        for hour in 0...23 {
            let expected: DayPeriod = (4..<21).contains(hour) ? .day : .night
            #expect(DayPeriod(hour: hour) == expected, "hour \(hour)")
        }
    }
}
