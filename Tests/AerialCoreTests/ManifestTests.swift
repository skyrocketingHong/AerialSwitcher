import Foundation
import Testing
@testable import AerialCore

@Suite struct ManifestTests {
    @Test func findsOnlyDayCycleSets() {
        #expect(Fixtures.sets.map(\.name) == ["Golden Gate", "Tahoe"])
    }

    @Test func sortsAerialsByTimeOfDay() {
        #expect(Fixtures.tahoe.aerials.map(\.phase) == [.morning, .day, .evening, .night])
        #expect(Fixtures.sets[0].aerials.map(\.phase) == [.day, .sunset, .night])
    }

    @Test func usesNamesFromTheStringsTable() throws {
        let chinese = Strings(Fixtures.strings.tables, preferredLanguages: ["zh-Hans-CN"])
        let goldenGate = try #require(Manifest.sets(from: Fixtures.manifest, strings: chinese).first)
        #expect(goldenGate.name == "金门海峡")
        #expect(goldenGate.aerials.map(\.label) == ["金门海峡白天", "Golden Gate Sunset", "Golden Gate Night"])
    }

    @Test func defaultScheduleStartsTheFirstPhaseAtSix() {
        let goldenGate = Fixtures.sets[0].defaultSchedule
        #expect(goldenGate.times == [.day: TimeOfDay(hour: 6), .sunset: TimeOfDay(hour: 17), .night: TimeOfDay(hour: 21)])
    }

    @Test(.enabled(if: FileManager.default.fileExists(atPath: Paths.live.manifest.path)))
    func readsTheRealManifest() throws {
        let ids = try Manifest.load(from: Paths.live.manifest).map(\.id)
        // Golden Gate, Tahoe, Sequoia; Sonoma is not a day cycle.
        #expect(ids.contains { $0.hasPrefix("67512508") })
        #expect(ids.contains { $0.hasPrefix("0DC99DD8") })
        #expect(ids.contains { $0.hasPrefix("78D1B993") })
        #expect(!ids.contains { $0.hasPrefix("3CC63110") })
    }

    @Test func fallsBackToTheBundledManifestUntilDownloaded() throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let home = root.appendingPathComponent("home")
        let bundled = root.appendingPathComponent("bundled/entries.json")
        try FileManager.default.createDirectory(at: bundled.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Fixtures.manifest.write(to: bundled)

        let fallbackPaths = Paths(home: home, bundledManifest: bundled)
        #expect(fallbackPaths.manifest == bundled)

        let downloaded = Paths(home: home).manifest
        try FileManager.default.createDirectory(at: downloaded.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Fixtures.manifest.write(to: downloaded)
        #expect(Paths(home: home, bundledManifest: bundled).manifest == downloaded)
    }
}
