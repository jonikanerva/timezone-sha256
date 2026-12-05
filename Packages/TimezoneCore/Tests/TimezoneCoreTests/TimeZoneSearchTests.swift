import Foundation
import Testing
import TimezoneCore

@Suite("Time zone search")
struct TimeZoneSearchTests {
    private let rankingSearch = TimeZoneSearch(identifiers: [
        "Region/Renewal",
        "Region/Other",
        "Region/Old_Newtown",
        "Region/Newark",
        "Newland/Capital",
        "Region/Anew",
        "Region/New_York",
    ])

    @Test("City prefix, then word prefix, then substring, alphabetical within a rank")
    func ranking() {
        let results = rankingSearch.results(for: "new", limit: 10)
        #expect(
            results.map(\.identifier) == [
                "Region/New_York",
                "Region/Newark",
                "Newland/Capital",
                "Region/Old_Newtown",
                "Region/Anew",
                "Region/Renewal",
            ])
    }

    @Test("The result count has a limit")
    func limit() {
        #expect(rankingSearch.results(for: "new").count == TimeZoneSearch.defaultLimit)
        #expect(TimeZoneSearch.defaultLimit == 5)
        #expect(
            rankingSearch.results(for: "new", limit: 2).map(\.identifier) == [
                "Region/New_York", "Region/Newark",
            ])
        #expect(rankingSearch.results(for: "new", limit: 0).isEmpty)
    }

    @Test("Empty or whitespace text gives no results", arguments: ["", "   ", "\n\t"])
    func emptyText(text: String) {
        #expect(rankingSearch.results(for: text).isEmpty)
    }

    @Test("Text that matches nothing gives no results")
    func noMatch() {
        #expect(TimeZoneSearch().results(for: "qwxzv").isEmpty)
    }

    @Test(
        "Case, diacritics, spaces and underscores do not matter",
        arguments: [
            ("Zürich", "Europe/Zurich"),
            ("ZURICH", "Europe/Zurich"),
            ("são paulo", "America/Sao_Paulo"),
            ("Sao_Paulo", "America/Sao_Paulo"),
            ("new_york", "America/New_York"),
            ("New York", "America/New_York"),
            ("america/sao", "America/Sao_Paulo"),
            ("  helsinki ", "Europe/Helsinki"),
        ])
    func normalization(text: String, expected: String) {
        #expect(TimeZoneSearch().results(for: text).first?.identifier == expected)
    }

    @Test("A result has the city name and the region")
    func resultTexts() throws {
        let search = TimeZoneSearch(identifiers: ["America/Argentina/Buenos_Aires", "UTC"])
        let buenosAires = try #require(search.results(for: "buenos").first)
        #expect(buenosAires.cityName == "Buenos Aires")
        #expect(buenosAires.secondaryText == "America/Argentina")
        let utc = try #require(search.results(for: "utc").first)
        #expect(utc.cityName == "UTC")
        #expect(utc.secondaryText == "UTC")
    }

    @Test(
        "Special characters match only as literal text",
        arguments: ["%", "*", "(", "\\", ".*", "[a-z]", "%@", "^", "$"])
    func specialCharactersInSystemList(text: String) {
        #expect(TimeZoneSearch().results(for: text).isEmpty)
    }

    @Test("Special characters in an identifier match literally")
    func literalMatch() {
        let search = TimeZoneSearch(identifiers: [
            "Test/A(B)", "Test/Back\\Slash", "Test/Star*", "Test/Plain", "Etc/GMT+5",
        ])
        #expect(search.results(for: "a(b").map(\.identifier) == ["Test/A(B)"])
        #expect(search.results(for: "\\").map(\.identifier) == ["Test/Back\\Slash"])
        #expect(search.results(for: "*").map(\.identifier) == ["Test/Star*"])
        #expect(search.results(for: "gmt+5").map(\.identifier) == ["Etc/GMT+5"])
        #expect(search.results(for: ".").isEmpty)
    }
}
