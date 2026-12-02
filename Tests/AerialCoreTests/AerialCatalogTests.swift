import Foundation
import Testing
@testable import AerialCore

@Suite struct AerialCatalogTests {
    @Test func customSetCanUseAnyManifestVideo() throws {
        let catalog = try Manifest.catalog(from: Fixtures.manifest, strings: Fixtures.strings)
        #expect(catalog.assets.count == 11)
        #expect(catalog.sets.map(\.id) == ["gg", "tahoe"])

        // The one-word label and non-time-labeled Sonoma clip aren't part of any built-in cycle.
        let set = try #require(catalog.customSet(assignments: [
            .night: "SO-CLOUDS", .morning: "SO-CLOUDS", .day: "MAC", .sunset: "retired-asset",
        ], name: "Custom"))
        #expect(set.id == AerialSet.customID)
        #expect(set.aerials.map(\.phase) == [.morning, .day, .night])
        #expect(set.aerials.map(\.id) == ["SO-CLOUDS", "MAC", "SO-CLOUDS"])
        #expect(set.aerial(for: .day)?.label == "macOS")
        #expect(set.aerial(for: .night)?.videoURL?.lastPathComponent == "SO-CLOUDS.mov")
        #expect(set.defaultSchedule.phase(at: Fixtures.date(3), calendar: Fixtures.calendar) == .night)
        #expect(catalog.customSet(assignments: [:], name: "Custom") == nil)
        #expect(catalog.customSet(assignments: [.day: "retired-asset"], name: "Custom") == nil)
    }

    @Test func catalogIncludesUncategorizedVideosAndDistinguishesVariants() throws {
        let data = try JSONSerialization.data(withJSONObject: ["assets": [
            ["id": "horizontal", "accessibilityLabel": "Light", "shotID": "Light-H"],
            ["id": "vertical", "accessibilityLabel": "Light", "shotID": "Light-V"],
            ["id": "vertical", "accessibilityLabel": "Duplicate record"],
            ["id": "../bad", "accessibilityLabel": "Invalid filename"],
        ]])
        let catalog = try Manifest.catalog(from: data)
        #expect(catalog.assets.map(\.pickerLabel) == ["Light (Light-H)", "Light (Light-V)"])
        #expect(catalog.sets.isEmpty)
        let set = try #require(catalog.customSet(assignments: [.evening: "vertical"], name: "Custom"))
        #expect(set.aerials.map(\.id) == ["vertical"])
    }
}
