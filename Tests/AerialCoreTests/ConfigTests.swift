import Foundation
import Testing
@testable import AerialCore

@Suite struct ConfigTests {
    @Test func roundTripsAsReadableJSON() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        let config = Config(setID: "tahoe", schedules: ["tahoe": Schedule([.morning: TimeOfDay(hour: 6, minute: 30)])])
        try config.save(to: url)
        #expect(Config.load(from: url) == config)
        #expect(try String(contentsOf: url, encoding: .utf8).contains("\"morning\" : \"06:30\""))
    }

    @Test func readsSettingsFromVersion1_0_0() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID()).json")
        try Data(#"{"paused": true, "schedules": {}, "setID": "tahoe"}"#.utf8).write(to: url)
        #expect(Config.load(from: url) == Config(setID: "tahoe", enabled: true, paused: true))
    }

    @Test func missingFileGivesDefaults() {
        #expect(Config.load(from: URL(fileURLWithPath: "/nonexistent.json")) == Config())
    }
}
