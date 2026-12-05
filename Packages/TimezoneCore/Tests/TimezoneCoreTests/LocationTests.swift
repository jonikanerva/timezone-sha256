import Foundation
import Testing
import TimezoneCore

@Suite("Location")
struct LocationTests {
    @Test("The default identifiers exist in the system list")
    func defaultIdentifiersExist() {
        let known = Set(TimeZone.knownTimeZoneIdentifiers)
        for location in Location.defaults {
            #expect(known.contains(location.timeZoneIdentifier), "\(location.timeZoneIdentifier)")
        }
    }

    @Test("The defaults have the agreed names, order and unique fixed ids")
    func defaultsOrderAndNames() {
        let defaults = Location.defaults
        #expect(
            defaults.map(\.name) == [
                "California", "New York", "Lisbon", "Amsterdam", "Helsinki", "Bangkok", "Tokyo",
            ])
        #expect(
            defaults.map(\.timeZoneIdentifier) == [
                "America/Los_Angeles", "America/New_York", "Europe/Lisbon", "Europe/Amsterdam",
                "Europe/Helsinki", "Asia/Bangkok", "Asia/Tokyo",
            ])
        #expect(Set(defaults.map(\.id)).count == defaults.count)
        #expect(Location.defaults == defaults)
    }

    @Test(
        "The default name is the last path component with spaces",
        arguments: [
            ("America/New_York", "New York"),
            ("America/Argentina/Buenos_Aires", "Buenos Aires"),
            ("Europe/Helsinki", "Helsinki"),
            ("UTC", "UTC"),
            ("Etc/GMT+5", "GMT+5"),
        ])
    func defaultName(identifier: String, expected: String) {
        #expect(Location.defaultName(for: identifier) == expected)
    }

    @Test("A location without a custom name shows the default name")
    func nameFallsBackToDefault() {
        let location = Location(timeZoneIdentifier: "America/New_York", customName: "  ")
        #expect(location.customName == nil)
        #expect(location.name == "New York")
    }

    @Test("The test identifier is unknown to the system")
    func unknownIdentifierIsUnknown() {
        #expect(TimeZone(identifier: unknownIdentifier) == nil)
        #expect(Location(timeZoneIdentifier: unknownIdentifier).timeZone == nil)
    }

    @Test("Append accepts the same time zone twice and rejects an unknown identifier")
    func append() throws {
        var list: [Location] = []
        let firstAdded = list.appendLocation(timeZoneIdentifier: "Europe/Helsinki")
        let first = try #require(firstAdded)
        let secondAdded = list.appendLocation(timeZoneIdentifier: "Europe/Helsinki")
        let second = try #require(secondAdded)
        #expect(list == [first, second])
        #expect(first.id != second.id)
        #expect(first.name == "Helsinki")

        #expect(list.appendLocation(timeZoneIdentifier: unknownIdentifier) == nil)
        #expect(list.count == 2)
    }

    @Test("Rename trims the name, and an empty name returns to the default name")
    func rename() throws {
        var list = Location.defaults
        let helsinki = list[4].id

        list.renameLocation(id: helsinki, to: "  Home \n")
        #expect(list[4].name == "Home")
        #expect(list[4].customName == "Home")

        list.renameLocation(id: helsinki, to: " \t ")
        #expect(list[4].customName == nil)
        #expect(list[4].name == "Helsinki")

        list.renameLocation(id: list[0].id, to: "")
        #expect(list[0].name == "Los Angeles")

        let before = list
        list.renameLocation(id: try fixedID("00000000-0000-4000-8000-0000000000FF"), to: "X")
        #expect(list == before)
    }

    @Test("Remove deletes only the location with the id")
    func remove() throws {
        var list: [Location] = []
        let firstAdded = list.appendLocation(timeZoneIdentifier: "Asia/Tokyo")
        let first = try #require(firstAdded)
        let secondAdded = list.appendLocation(timeZoneIdentifier: "Asia/Tokyo")
        let second = try #require(secondAdded)
        list.removeLocation(id: first.id)
        #expect(list == [second])
        list.removeLocation(id: first.id)
        #expect(list == [second])
    }
}

@Suite("Display order")
struct DisplayOrderTests {
    @Test("The defaults sort from west to east")
    func defaultsSortWestToEast() throws {
        let instant = try TestTime.instant(2026, 6, 10, 12, 0, in: "UTC")
        let names = Location.defaults.reversed().sortedForDisplay(at: instant).map(\.name)
        #expect(
            names == [
                "California", "New York", "Lisbon", "Amsterdam", "Helsinki", "Bangkok", "Tokyo",
            ])
    }

    @Test("Equal offsets sort by name without case, then by id")
    func ties() throws {
        let instant = try TestTime.instant(2026, 6, 10, 12, 0, in: "UTC")
        let lowID = try fixedID("00000000-0000-4000-8000-000000000001")
        let highID = try fixedID("00000000-0000-4000-8000-000000000002")
        let list = [
            Location(id: highID, timeZoneIdentifier: "Europe/Helsinki", customName: "alpha"),
            Location(timeZoneIdentifier: "Europe/Helsinki", customName: "beta"),
            Location(id: lowID, timeZoneIdentifier: "Europe/Helsinki", customName: "Alpha"),
            Location(timeZoneIdentifier: "Europe/Tallinn", customName: "Zulu"),
            Location(timeZoneIdentifier: "Europe/Helsinki", customName: "Gamma"),
        ]
        let sorted = list.sortedForDisplay(at: instant)
        #expect(sorted.map(\.name) == ["Alpha", "alpha", "beta", "Gamma", "Zulu"])
        #expect(sorted[0].id == lowID)
        #expect(sorted[1].id == highID)
        #expect(list.reversed().sortedForDisplay(at: instant) == sorted)
    }

    @Test("Locations with an unknown time zone sort last, by name")
    func unknownSortsLast() throws {
        let instant = try TestTime.instant(2026, 6, 10, 12, 0, in: "UTC")
        let list = [
            Location(timeZoneIdentifier: unknownIdentifier, customName: "Base"),
            Location(timeZoneIdentifier: "Asia/Tokyo"),
            Location(timeZoneIdentifier: "Nowhere/Place", customName: "Attic"),
            Location(timeZoneIdentifier: "Pacific/Honolulu"),
        ]
        let names = list.sortedForDisplay(at: instant).map(\.name)
        #expect(names == ["Honolulu", "Tokyo", "Attic", "Base"])
    }

    @Test("A daylight saving change alters the offsets and the order")
    func daylightSavingChangesOrder() throws {
        let london = Location(timeZoneIdentifier: "Europe/London")
        let lagos = Location(timeZoneIdentifier: "Africa/Lagos")
        let winter = try TestTime.instant(2026, 1, 15, 12, 0, in: "UTC")
        let summer = try TestTime.instant(2026, 7, 15, 12, 0, in: "UTC")

        #expect(try TestTime.zone("Europe/London").secondsFromGMT(for: winter) == 0)
        #expect(try TestTime.zone("Europe/London").secondsFromGMT(for: summer) == 3600)
        #expect(try TestTime.zone("Africa/Lagos").secondsFromGMT(for: summer) == 3600)

        #expect([lagos, london].sortedForDisplay(at: winter).map(\.name) == ["London", "Lagos"])
        #expect([london, lagos].sortedForDisplay(at: summer).map(\.name) == ["Lagos", "London"])
    }
}
