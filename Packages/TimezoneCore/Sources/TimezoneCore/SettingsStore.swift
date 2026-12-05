import Foundation

/// The settings that the app stores: the location list and the 24-hour switch.
///
/// The login item state is not part of the settings. The system owns it.
public struct AppSettings: Sendable, Equatable {
    public var locations: [Location]
    public var uses24HourClock: Bool

    public init(locations: [Location], uses24HourClock: Bool) {
        self.locations = locations
        self.uses24HourClock = uses24HourClock
    }
}

/// A problem with the stored settings. The stored data is kept in the backup key.
public enum SettingsLoadIssue: Error, Equatable {
    /// The stored value does not decode.
    case unreadable

    /// The stored value has a format version that is newer than this app knows.
    case newerVersion(Int)
}

/// The result of a load: the settings to use, and a problem to show, if any.
public struct SettingsLoadResult: Sendable, Equatable {
    public let settings: AppSettings
    public let issue: SettingsLoadIssue?
}

/// Reads and writes `AppSettings` as one versioned JSON value in `UserDefaults`.
///
/// The store is not `Sendable`, because `UserDefaults` is not. Use it on one actor.
public struct SettingsStore {
    /// The format version that this code writes.
    public static let currentVersion = 1

    /// The key of the stored settings.
    ///
    /// The key has the bundle identifier as a prefix, because `UserDefaults` also reads
    /// launch arguments and the global domain. A short key such as `settings` can match a
    /// value there and give a false load issue.
    public static let defaultKey = "com.calmdonut.timezone.settings"

    public let defaults: UserDefaults
    public let key: String

    /// The key that keeps a copy of stored data that did not load.
    public var backupKey: String { key + ".backup" }

    /// The key that keeps the older backup when a different value replaces the backup.
    public var previousBackupKey: String { backupKey + ".previous" }

    public init(defaults: UserDefaults, key: String = defaultKey) {
        self.defaults = defaults
        self.key = key
    }

    /// Loads the settings.
    ///
    /// With no stored value, the result has the default locations and
    /// `default24HourClock`. When the stored value does not load, the store copies it to
    /// `backupKey` first, and the result has the defaults and an issue. A load never
    /// writes `key`.
    public func load(default24HourClock: Bool) -> SettingsLoadResult {
        let fallback = AppSettings(
            locations: Location.defaults, uses24HourClock: default24HourClock)
        guard let stored = defaults.object(forKey: key) else {
            return SettingsLoadResult(settings: fallback, issue: nil)
        }
        switch Self.decode(stored) {
        case .success(let settings):
            return SettingsLoadResult(settings: settings, issue: nil)
        case .failure(let issue):
            backUp(stored)
            return SettingsLoadResult(settings: fallback, issue: issue)
        }
    }

    /// Saves the settings to `key`.
    ///
    /// When `key` holds data that does not load, the store copies that data to
    /// `backupKey` before it writes. A save never removes `backupKey`.
    public func save(_ settings: AppSettings) throws {
        if let stored = defaults.object(forKey: key), case .failure = Self.decode(stored) {
            backUp(stored)
        }
        let value = StoredSettings(
            version: Self.currentVersion,
            locations: settings.locations,
            uses24HourClock: settings.uses24HourClock
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        defaults.set(try encoder.encode(value), forKey: key)
    }

    // The app can save over an unreadable value without a user decision. So a different
    // older backup moves to `previousBackupKey` and is not lost. The same unreadable
    // value, loaded again, does not move the backup.
    private func backUp(_ stored: Any) {
        if let existing = defaults.object(forKey: backupKey) {
            let isSame = (existing as? NSObject)?.isEqual(stored) ?? false
            if !isSame {
                defaults.set(existing, forKey: previousBackupKey)
            }
        }
        defaults.set(stored, forKey: backupKey)
    }

    private static func decode(_ stored: Any) -> Result<AppSettings, SettingsLoadIssue> {
        guard let data = stored as? Data else { return .failure(.unreadable) }
        let decoder = JSONDecoder()
        guard let envelope = try? decoder.decode(VersionEnvelope.self, from: data),
            envelope.version >= 1
        else { return .failure(.unreadable) }
        guard envelope.version <= currentVersion else {
            return .failure(.newerVersion(envelope.version))
        }
        guard let value = try? decoder.decode(StoredSettings.self, from: data) else {
            return .failure(.unreadable)
        }
        return .success(
            AppSettings(locations: value.locations, uses24HourClock: value.uses24HourClock))
    }
}

// The key names are the stored format. A change needs a new version.
private struct VersionEnvelope: Decodable {
    let version: Int

    private enum CodingKeys: String, CodingKey {
        case version
    }
}

private struct StoredSettings: Codable {
    let version: Int
    let locations: [Location]
    let uses24HourClock: Bool

    private enum CodingKeys: String, CodingKey {
        case version
        case locations
        case uses24HourClock
    }
}
