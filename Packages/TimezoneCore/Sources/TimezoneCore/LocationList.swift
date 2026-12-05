import Foundation

extension [Location] {
    /// Appends a new location for a time zone identifier and returns it.
    ///
    /// The same time zone can appear more than once. Returns `nil` and changes nothing
    /// when the system does not know the identifier.
    @discardableResult
    public mutating func appendLocation(timeZoneIdentifier: String) -> Location? {
        guard TimeZone(identifier: timeZoneIdentifier) != nil else { return nil }
        let location = Location(timeZoneIdentifier: timeZoneIdentifier)
        append(location)
        return location
    }

    /// Renames the location with the id. An empty name returns to the default name.
    public mutating func renameLocation(id: Location.ID, to newName: String) {
        guard let index = firstIndex(where: { $0.id == id }) else { return }
        self[index].rename(to: newName)
    }

    /// Applies the draft of a rename and returns `true` when the list changed.
    ///
    /// A draft that gives the same shown name changes nothing, so an unchanged default
    /// name does not become a custom name. An empty draft returns to the default name.
    @discardableResult
    public mutating func applyRenameDraft(id: Location.ID, draft: String) -> Bool {
        guard let location = first(where: { $0.id == id }) else { return false }
        var renamed = location
        renamed.rename(to: draft)
        guard renamed.name != location.name else { return false }
        renameLocation(id: id, to: draft)
        return true
    }

    /// Removes the location with the id.
    public mutating func removeLocation(id: Location.ID) {
        removeAll { $0.id == id }
    }

    /// The display order at an instant.
    ///
    /// The order is ascending UTC offset at the instant (west to east), then the name
    /// without case, then the id. Locations with an unknown time zone come last.
    public func sortedForDisplay(at instant: Date) -> [Location] {
        let keyed = map { location in
            (location: location, offset: location.timeZone?.secondsFromGMT(for: instant))
        }
        return keyed.sorted { lhs, rhs in
            switch (lhs.offset, rhs.offset) {
            case (let left?, let right?) where left != right:
                return left < right
            case (.some, nil):
                return true
            case (nil, .some):
                return false
            default:
                break
            }
            switch lhs.location.name.compare(rhs.location.name, options: .caseInsensitive) {
            case .orderedAscending:
                return true
            case .orderedDescending:
                return false
            case .orderedSame:
                return lhs.location.id.uuidString < rhs.location.id.uuidString
            }
        }
        .map(\.location)
    }
}
