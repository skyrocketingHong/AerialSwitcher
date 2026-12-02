import Foundation
import Testing
@testable import AerialCore

@Suite struct ScopeOwnershipTests {
    @Test func restoresOwnedDisplaysWithoutTouchingNewOrEditedDisplays() throws {
        let paths = try Fixtures.paths(store: ["Displays": [
            "external": scope(Fixtures.imageChoice),
            "builtIn": scope(Fixtures.defaultChoice),
        ]])
        let store = WallpaperStore(paths: paths)
        try store.setAerial("A")
        try Fixtures.write(["Displays": [
            "external": scope(aerial("A")),
            "builtIn": scope(aerial("MANUAL")),
            "new": scope(aerial("A")),
        ]], to: paths)

        #expect(try store.restoreBackup())
        #expect(try choice(in: paths, at: "Displays.external.Desktop") == "com.apple.wallpaper.choice.image")
        #expect(try choice(in: paths, at: "Displays.builtIn.Desktop") == "MANUAL")
        #expect(try choice(in: paths, at: "Displays.new.Desktop") == "A")
    }

    @Test func phaseChangesKeepPerScopeOriginalsAndRelinquishedScreenSavers() throws {
        let paths = try Fixtures.paths(store: ["Displays": [
            "external": scope(Fixtures.imageChoice, saver: aerial("ORIGINAL")),
            "builtIn": scope(Fixtures.defaultChoice),
        ]])
        let store = WallpaperStore(paths: paths)
        try store.setAerial("A")
        try Fixtures.write(["Displays": [
            "external": scope(aerial("A"), saver: aerial("B")),
            "builtIn": scope(aerial("MANUAL")),
            "new": scope(aerial("PREEXISTING"), saver: aerial("NEW-SAVER")),
        ]], to: paths)

        try store.setAerial("B")
        try store.setAerial("C") // Last-set desktop now happens to match the user's chosen screen saver.
        #expect(try choice(in: paths, at: "Displays.external.Idle") == "B")
        #expect(try store.restoreBackup())
        #expect(try choice(in: paths, at: "Displays.external.Desktop") == "com.apple.wallpaper.choice.image")
        #expect(try choice(in: paths, at: "Displays.external.Idle") == "B")
        #expect(try choice(in: paths, at: "Displays.builtIn.Desktop") == "MANUAL")
        #expect(try choice(in: paths, at: "Displays.new.Desktop") == "PREEXISTING")
        #expect(try choice(in: paths, at: "Displays.new.Idle") == "NEW-SAVER")
    }

    @Test func disconnectedDisplayKeepsItsOwnLastPhase() throws {
        let paths = try Fixtures.paths(store: ["Displays": [
            "external": scope(Fixtures.imageChoice),
            "builtIn": scope(Fixtures.defaultChoice),
        ]])
        let store = WallpaperStore(paths: paths)
        try store.setAerial("A")
        try Fixtures.write(["Displays": ["builtIn": scope(aerial("A"))]], to: paths)
        try store.setAerial("B")
        try Fixtures.write(["Displays": [
            "builtIn": scope(aerial("B")),
            "external": scope(aerial("A")),
        ]], to: paths)
        #expect(try store.restoreBackup())
        #expect(try choice(in: paths, at: "Displays.external.Desktop") == "com.apple.wallpaper.choice.image")
        #expect(try choice(in: paths, at: "Displays.builtIn.Desktop") == "default")
    }

    @Test func backupCanRestoreAfterAnInterruptedSwitch() throws {
        let paths = try Fixtures.paths(store: ["Displays": ["external": scope(Fixtures.imageChoice)]])
        let store = WallpaperStore(paths: paths)
        try store.setAerial("A")
        let priorLiveData = try Data(contentsOf: paths.store)
        try store.setAerial("B")
        // The backup for B is ready, but the live file is still the one written for A.
        try priorLiveData.write(to: paths.store, options: .atomic)
        #expect(try store.restoreBackup())
        #expect(try choice(in: paths, at: "Displays.external.Desktop") == "com.apple.wallpaper.choice.image")
    }

    private func aerial(_ id: String) -> [String: Any] {
        Fixtures.choice(provider: "com.apple.wallpaper.choice.aerials", config: ["assetID": id])
    }

    private func scope(_ desktop: [String: Any], saver: [String: Any]? = nil) -> [String: Any] {
        var result: [String: Any] = ["Desktop": ["Content": ["Choices": [desktop]]], "Type": "individual"]
        if let saver { result["Idle"] = ["Content": ["Choices": [saver]]] }
        return result
    }

    private func choice(in paths: Paths, at keyPath: String) throws -> String? {
        let store = try #require(NSDictionary(contentsOf: paths.store))
        let choices = try #require(store.value(forKeyPath: keyPath + ".Content.Choices") as? [NSDictionary])
        let choice = try #require(choices.first)
        if let data = choice["Configuration"] as? Data, !data.isEmpty,
           let config = try PropertyListSerialization.propertyList(from: data, format: nil) as? NSDictionary,
           let id = config["assetID"] as? String { return id }
        return choice["Provider"] as? String
    }
}
