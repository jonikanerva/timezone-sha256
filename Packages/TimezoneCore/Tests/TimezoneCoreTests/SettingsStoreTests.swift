import Foundation
import Testing
import TimezoneCore

@Suite("Settings store")
struct SettingsStoreTests {
    /// Runs `body` with a store on a private defaults suite, and removes the suite after.
    private func withStore(_ body: (SettingsStore, UserDefaults) throws -> Void) throws {
        let suiteName = "TimezoneCoreTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }
        try body(SettingsStore(defaults: defaults), defaults)
    }

    @Test("No stored value gives the defaults and the injected clock setting")
    func noStoredValue() throws {
        try withStore { store, defaults in
            for clockDefault in [true, false] {
                let result = store.load(default24HourClock: clockDefault)
                #expect(result.issue == nil)
                #expect(result.settings.locations == Location.defaults)
                #expect(result.settings.uses24HourClock == clockDefault)
            }
            #expect(defaults.object(forKey: store.key) == nil)
            #expect(defaults.object(forKey: store.backupKey) == nil)
        }
    }

    @Test("Saved settings load back unchanged")
    func roundTrip() throws {
        try withStore { store, _ in
            var locations = Location.defaults
            locations.renameLocation(id: locations[4].id, to: "Home")
            locations.appendLocation(timeZoneIdentifier: "Europe/Helsinki")
            let settings = AppSettings(locations: locations, uses24HourClock: false)
            try store.save(settings)

            let result = store.load(default24HourClock: true)
            #expect(result.issue == nil)
            #expect(result.settings == settings)
        }
    }

    @Test("A stored empty list stays empty")
    func emptyList() throws {
        try withStore { store, _ in
            try store.save(AppSettings(locations: [], uses24HourClock: true))
            let result = store.load(default24HourClock: false)
            #expect(result.issue == nil)
            #expect(result.settings.locations.isEmpty)
            #expect(result.settings.uses24HourClock)
        }
    }

    @Test("A version 1 value written by hand decodes and keeps an unknown time zone")
    func versionOneFixture() throws {
        let json = """
            {"locations":[\
            {"customName":"Home","id":"00000000-0000-4000-8000-000000000011",\
            "timeZoneIdentifier":"Europe/Helsinki"},\
            {"id":"00000000-0000-4000-8000-000000000012","timeZoneIdentifier":"Mars/Olympus_Mons"}\
            ],"uses24HourClock":false,"version":1}
            """
        let expected = AppSettings(
            locations: [
                Location(
                    id: try fixedID("00000000-0000-4000-8000-000000000011"),
                    timeZoneIdentifier: "Europe/Helsinki", customName: "Home"),
                Location(
                    id: try fixedID("00000000-0000-4000-8000-000000000012"),
                    timeZoneIdentifier: unknownIdentifier),
            ],
            uses24HourClock: false)
        try withStore { store, defaults in
            defaults.set(Data(json.utf8), forKey: store.key)
            let result = store.load(default24HourClock: true)
            #expect(result.issue == nil)
            #expect(result.settings == expected)
        }
    }

    @Test("The stored value has the version 1 keys")
    func storedKeys() throws {
        try withStore { store, defaults in
            let locations = [
                Location(timeZoneIdentifier: "Asia/Tokyo", customName: "Office"),
                Location(timeZoneIdentifier: "Asia/Bangkok"),
            ]
            try store.save(AppSettings(locations: locations, uses24HourClock: true))
            let data = try #require(defaults.data(forKey: store.key))
            let object = try #require(
                try JSONSerialization.jsonObject(with: data) as? [String: Any])
            #expect(Set(object.keys) == ["version", "locations", "uses24HourClock"])
            #expect(object["version"] as? Int == SettingsStore.currentVersion)
            #expect(SettingsStore.currentVersion == 1)
            let stored = try #require(object["locations"] as? [[String: Any]])
            #expect(Set(stored[0].keys) == ["id", "timeZoneIdentifier", "customName"])
            #expect(Set(stored[1].keys) == ["id", "timeZoneIdentifier"])
            #expect(stored[0]["id"] as? String == locations[0].id.uuidString)
        }
    }

    @Test("Corrupt data is kept in the backup, also after a later save")
    func corruptData() throws {
        try withStore { store, defaults in
            let corrupt = Data("{not json".utf8)
            defaults.set(corrupt, forKey: store.key)

            let result = store.load(default24HourClock: true)
            #expect(result.issue == .unreadable)
            #expect(result.settings.locations == Location.defaults)
            #expect(defaults.data(forKey: store.backupKey) == corrupt)
            #expect(defaults.data(forKey: store.key) == corrupt)

            try store.save(AppSettings(locations: [], uses24HourClock: false))
            #expect(defaults.data(forKey: store.backupKey) == corrupt)
            let reloaded = store.load(default24HourClock: true)
            #expect(reloaded.issue == nil)
            #expect(reloaded.settings.locations.isEmpty)
            #expect(defaults.data(forKey: store.backupKey) == corrupt)
        }
    }

    @Test("A newer version is kept in the backup")
    func newerVersion() throws {
        try withStore { store, defaults in
            let newer = Data(#"{"version":2,"places":[]}"#.utf8)
            defaults.set(newer, forKey: store.key)

            let result = store.load(default24HourClock: false)
            #expect(result.issue == .newerVersion(2))
            #expect(result.settings.locations == Location.defaults)
            #expect(result.settings.uses24HourClock == false)
            #expect(defaults.data(forKey: store.backupKey) == newer)
            #expect(defaults.data(forKey: store.key) == newer)
        }
    }

    @Test(
        "A broken envelope is unreadable",
        arguments: [
            #"{"locations":[],"uses24HourClock":true}"#,
            #"{"version":0,"locations":[],"uses24HourClock":true}"#,
            #"{"version":1,"uses24HourClock":true}"#,
            #"{"version":1,"locations":[{"id":"x","timeZoneIdentifier":"UTC"}],"uses24HourClock":true}"#,
            #"[]"#,
        ])
    func brokenEnvelope(json: String) throws {
        try withStore { store, defaults in
            defaults.set(Data(json.utf8), forKey: store.key)
            let result = store.load(default24HourClock: true)
            #expect(result.issue == .unreadable)
            #expect(defaults.data(forKey: store.backupKey) == Data(json.utf8))
        }
    }

    @Test("A stored value that is not data is kept in the backup")
    func notData() throws {
        try withStore { store, defaults in
            defaults.set("text", forKey: store.key)
            let result = store.load(default24HourClock: true)
            #expect(result.issue == .unreadable)
            #expect(defaults.string(forKey: store.backupKey) == "text")
        }
    }

    @Test("A save without a load first still keeps corrupt data")
    func saveWithoutLoad() throws {
        try withStore { store, defaults in
            let corrupt = Data("corrupt".utf8)
            defaults.set(corrupt, forKey: store.key)
            try store.save(AppSettings(locations: Location.defaults, uses24HourClock: true))
            #expect(defaults.data(forKey: store.backupKey) == corrupt)
            #expect(store.load(default24HourClock: false).issue == nil)
        }
    }

    @Test("The backup key follows the store key")
    func keys() throws {
        try withStore { _, defaults in
            let store = SettingsStore(defaults: defaults, key: "custom")
            #expect(store.key == "custom")
            #expect(store.backupKey == "custom.backup")
            #expect(SettingsStore(defaults: defaults).key == SettingsStore.defaultKey)
        }
    }
}
