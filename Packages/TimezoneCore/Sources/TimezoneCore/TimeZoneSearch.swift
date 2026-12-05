import Foundation

/// One search result: a time zone that the user can add.
public struct TimeZoneSearchResult: Sendable, Equatable, Identifiable {
    public let identifier: String

    /// The default name of the identifier, for example `New York`.
    public let cityName: String

    /// The region part of the identifier, for example `America`, or the full identifier
    /// when it has no region.
    public let secondaryText: String

    public var id: String { identifier }
}

/// A search over time zone identifiers.
///
/// Matching ignores case and diacritics, and treats spaces and underscores as equal.
/// The query is a literal text. The search builds no pattern, predicate or format from it.
public struct TimeZoneSearch: Sendable {
    /// The number of results that the panel shows.
    public static let defaultLimit = 5

    private struct Entry: Sendable {
        let result: TimeZoneSearchResult
        let cityKey: String
        let identifierKey: String
        let words: [Substring]
    }

    private enum Rank: Int, Comparable {
        case cityPrefix
        case wordPrefix
        case substring

        static func < (lhs: Rank, rhs: Rank) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    private let entries: [Entry]

    /// Creates a search over `identifiers`. The app uses the system list.
    public init(identifiers: [String] = TimeZone.knownTimeZoneIdentifiers) {
        entries = identifiers.map { identifier in
            let cityName = Location.defaultName(for: identifier)
            let regionComponents = identifier.split(separator: "/").dropLast()
            let region = regionComponents.joined(separator: "/").replacing("_", with: " ")
            let cityKey = Self.searchKey(cityName)
            let identifierKey = Self.searchKey(identifier)
            let separators: Set<Character> = [" ", "/", "-"]
            return Entry(
                result: TimeZoneSearchResult(
                    identifier: identifier,
                    cityName: cityName,
                    secondaryText: region.isEmpty ? identifier : region
                ),
                cityKey: cityKey,
                identifierKey: identifierKey,
                words: (cityKey + " " + identifierKey).split(whereSeparator: separators.contains)
            )
        }
    }

    /// Returns at most `limit` results for a free text, best match first.
    ///
    /// The order is: the city name starts with the text, then a word or the identifier
    /// starts with the text, then the city name or the identifier contains the text. Equal
    /// ranks sort by city name, then by identifier. An empty text gives no results.
    public func results(for text: String, limit: Int = defaultLimit) -> [TimeZoneSearchResult] {
        let query = Self.searchKey(text.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !query.isEmpty, limit > 0 else { return [] }
        let ranked = entries.compactMap { entry in
            Self.rank(of: entry, for: query).map { (entry: entry, rank: $0) }
        }
        return
            ranked
            .sorted { lhs, rhs in
                if lhs.rank != rhs.rank { return lhs.rank < rhs.rank }
                if lhs.entry.cityKey != rhs.entry.cityKey {
                    return lhs.entry.cityKey < rhs.entry.cityKey
                }
                return lhs.entry.result.identifier < rhs.entry.result.identifier
            }
            .prefix(limit)
            .map(\.entry.result)
    }

    private static func rank(of entry: Entry, for query: String) -> Rank? {
        if entry.cityKey.hasPrefix(query) {
            return .cityPrefix
        }
        if entry.identifierKey.hasPrefix(query)
            || entry.words.contains(where: { $0.hasPrefix(query) })
        {
            return .wordPrefix
        }
        if entry.cityKey.contains(query) || entry.identifierKey.contains(query) {
            return .substring
        }
        return nil
    }

    private static func searchKey(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
            .replacing("_", with: " ")
    }
}
