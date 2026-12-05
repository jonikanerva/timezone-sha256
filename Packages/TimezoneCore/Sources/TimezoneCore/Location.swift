import Foundation

/// A place in the list: an IANA time zone identifier and an optional custom name.
public struct Location: Sendable, Equatable, Identifiable, Codable {
    public let id: UUID
    public let timeZoneIdentifier: String

    /// The name that the user gave. `nil` means that the row shows the default name.
    public private(set) var customName: String?

    /// Creates a location. A custom name that is empty after trimming becomes `nil`.
    public init(id: UUID = UUID(), timeZoneIdentifier: String, customName: String? = nil) {
        self.id = id
        self.timeZoneIdentifier = timeZoneIdentifier
        self.customName = Self.normalizedName(customName)
    }

    /// The name that a row shows.
    public var name: String {
        customName ?? Self.defaultName(for: timeZoneIdentifier)
    }

    /// The time zone, or `nil` when the system does not know the identifier.
    public var timeZone: TimeZone? {
        TimeZone(identifier: timeZoneIdentifier)
    }

    /// Sets the custom name. A name that is empty after trimming returns to the default name.
    public mutating func rename(to newName: String) {
        customName = Self.normalizedName(newName)
    }

    /// The last path component of the identifier, with underscores as spaces.
    ///
    /// `America/New_York` gives `New York`.
    public static func defaultName(for timeZoneIdentifier: String) -> String {
        let lastComponent = timeZoneIdentifier.split(separator: "/").last.map(String.init)
        return (lastComponent ?? timeZoneIdentifier).replacing("_", with: " ")
    }

    private static func normalizedName(_ name: String?) -> String? {
        guard let trimmed = name?.trimmingCharacters(in: .whitespacesAndNewlines),
            !trimmed.isEmpty
        else { return nil }
        return trimmed
    }

    // The key names are part of the stored settings format. Do not rename them.
    private enum CodingKeys: String, CodingKey {
        case id
        case timeZoneIdentifier
        case customName
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        // The identifier is not validated: a location with an unknown zone stays in the list.
        self.init(
            id: try container.decode(UUID.self, forKey: .id),
            timeZoneIdentifier: try container.decode(String.self, forKey: .timeZoneIdentifier),
            customName: try container.decodeIfPresent(String.self, forKey: .customName)
        )
    }
}

extension Location {
    /// The locations of a new installation, in this order.
    ///
    /// The ids are fixed, so two loads before the first save give equal lists.
    public static let defaults: [Location] = [
        Location(
            id: defaultID(1), timeZoneIdentifier: "America/Los_Angeles", customName: "California"),
        Location(id: defaultID(2), timeZoneIdentifier: "America/New_York"),
        Location(id: defaultID(3), timeZoneIdentifier: "Europe/Lisbon"),
        Location(id: defaultID(4), timeZoneIdentifier: "Europe/Amsterdam"),
        Location(id: defaultID(5), timeZoneIdentifier: "Europe/Helsinki"),
        Location(id: defaultID(6), timeZoneIdentifier: "Asia/Bangkok"),
        Location(id: defaultID(7), timeZoneIdentifier: "Asia/Tokyo"),
    ]

    private static func defaultID(_ number: UInt8) -> UUID {
        UUID(uuid: (0, 0, 0, 0, 0, 0, 0x40, 0, 0x80, 0, 0, 0, 0, 0, 0, number))
    }
}
