import Foundation
import Testing
@testable import AerialCore

@Suite struct WallpaperStoreTests {
    @Test func readsState() throws {
        #expect(try WallpaperStore(paths: Fixtures.paths(store: Fixtures.store(Fixtures.aerialChoice))).state() == .aerial(assetID: "OLD"))
        #expect(try WallpaperStore(paths: Fixtures.paths(store: Fixtures.store(Fixtures.defaultChoice))).state() == .systemDefault)
        #expect(try WallpaperStore(paths: Fixtures.paths(store: Fixtures.store(Fixtures.imageChoice))).state() == .other)
    }

    @Test func setsAnyWallpaperToTheAerial() throws {
        for choice in [Fixtures.aerialChoice, Fixtures.imageChoice, Fixtures.defaultChoice] {
            let store = WallpaperStore(paths: try Fixtures.paths(store: Fixtures.store(choice)))
            #expect(try store.setAerial("NEW") == 2)
            #expect(try store.state() == .aerial(assetID: "NEW"))
        }
    }

    @Test func keepsTheOriginalForRestore() throws {
        let store = WallpaperStore(paths: try Fixtures.paths(store: Fixtures.store(Fixtures.imageChoice)))
        try store.setAerial("A")
        try store.setAerial("B")
        try store.restoreBackup()
        #expect(try store.state() == .other)
        #expect(!store.hasBackup)
    }

    @Test func backsUpAWallpaperPickedSince() throws {
        let paths = try Fixtures.paths(store: Fixtures.store(Fixtures.imageChoice))
        let store = WallpaperStore(paths: paths)
        try store.setAerial("A")
        // The user picks the system default by hand; the next switch keeps that instead.
        try Fixtures.write(Fixtures.store(Fixtures.defaultChoice), to: paths)
        try store.setAerial("B")
        try store.restoreBackup()
        #expect(try store.state() == .systemDefault)
    }

    @Test func leavesAWallpaperPickedSinceOnRestore() throws {
        let paths = try Fixtures.paths(store: Fixtures.store(Fixtures.imageChoice))
        let store = WallpaperStore(paths: paths)
        try store.setAerial("A")
        try Fixtures.write(Fixtures.store(Fixtures.defaultChoice), to: paths)
        #expect(try store.restoreBackup() == false)
        #expect(try store.state() == .systemDefault)
        #expect(!store.hasBackup)
    }

    @Test func restoresABackupFromVersion1_0_0() throws {
        let paths = try Fixtures.paths(store: Fixtures.store(Fixtures.imageChoice))
        let store = WallpaperStore(paths: paths)
        try store.setAerial("A")
        try FileManager.default.removeItem(at: paths.lastSet)
        #expect(try store.restoreBackup())
        #expect(try store.state() == .other)
    }

    @Test func leavesAnImageScreenSaverAlone() throws {
        var scope = Fixtures.store(Fixtures.imageChoice)["AllSpacesAndDisplays"] as! [String: Any]
        scope["Idle"] = ["Content": ["Choices": [Fixtures.imageChoice]]]
        let paths = try Fixtures.paths(store: ["AllSpacesAndDisplays": scope])
        #expect(try WallpaperStore(paths: paths).setAerial("NEW") == 1)
        let saved = NSDictionary(contentsOf: paths.store)!
        let idle = (saved.value(forKeyPath: "AllSpacesAndDisplays.Idle.Content.Choices") as! [NSDictionary])[0]
        #expect(idle["Provider"] as? String == "com.apple.wallpaper.choice.image")
    }

    @Test func missingStoreThrows() {
        let paths = Paths(home: URL(fileURLWithPath: "/nonexistent"))
        #expect(throws: AerialError.self) { try WallpaperStore(paths: paths).state() }
    }

    @Test func preservesScreenSaverUnlinkedAfterTakeover() throws {
        let aerial = { (id: String) in Fixtures.choice(provider: "com.apple.wallpaper.choice.aerials", config: ["assetID": id]) }
        let paths = try Fixtures.paths(store: Fixtures.store(Fixtures.imageChoice))
        let store = WallpaperStore(paths: paths)
        try store.setAerial("TA-DAY")

        // User picks a separate screen saver in System Settings while desktop stays on TA-DAY:
        // macOS splits Linked into Desktop + Idle.
        let splitScope: [String: Any] = [
            "Desktop": ["Content": ["Choices": [aerial("TA-DAY")], "Shuffle": "$null"]],
            "Idle": ["Content": ["Choices": [aerial("USER-SAVER")], "Shuffle": "$null"]],
            "Type": "individual",
        ]
        try Fixtures.write(["AllSpacesAndDisplays": splitScope, "SystemDefault": splitScope, "Displays": [String: Any](), "Spaces": [String: Any]()], to: paths)

        // Subsequent scheduled switches leave the user's new Aerial screen saver alone.
        try store.setAerial("TA-EVENING")
        let afterSwitch = NSDictionary(contentsOf: paths.store)!
        let saverDuringRun = (afterSwitch.value(forKeyPath: "AllSpacesAndDisplays.Idle.Content.Choices") as! [NSDictionary])[0]
        let saverConfig = try PropertyListSerialization.propertyList(from: saverDuringRun["Configuration"] as! Data, format: nil) as! NSDictionary
        #expect(saverConfig["assetID"] as? String == "USER-SAVER")

        // Turning off restores the original image desktop while keeping the user's screen saver.
        #expect(try store.restoreBackup())
        #expect(try store.state() == .other)
        let afterRestore = NSDictionary(contentsOf: paths.store)!
        let saverAfterRestore = (afterRestore.value(forKeyPath: "AllSpacesAndDisplays.Idle.Content.Choices") as! [NSDictionary])[0]
        let restoredConfig = try PropertyListSerialization.propertyList(from: saverAfterRestore["Configuration"] as! Data, format: nil) as! NSDictionary
        #expect(restoredConfig["assetID"] as? String == "USER-SAVER")
    }

    @Test func restoresUntouchedAerialScreenSaverButKeepsEditedOne() throws {
        let aerial = { (id: String) in Fixtures.choice(provider: "com.apple.wallpaper.choice.aerials", config: ["assetID": id]) }
        let initialScope: [String: Any] = [
            "Desktop": ["Content": ["Choices": [Fixtures.imageChoice], "Shuffle": "$null"]],
            "Idle": ["Content": ["Choices": [aerial("ORIG-SAVER")], "Shuffle": "$null"]],
            "Type": "individual",
        ]
        let initialStore: [String: Any] = ["AllSpacesAndDisplays": initialScope, "SystemDefault": initialScope, "Displays": [String: Any](), "Spaces": [String: Any]()]

        // Case 1: screen saver untouched -> restored back to ORIG-SAVER.
        let untouchedPaths = try Fixtures.paths(store: initialStore)
        let untouchedStore = WallpaperStore(paths: untouchedPaths)
        try untouchedStore.setAerial("TA-DAY")
        #expect(try untouchedStore.restoreBackup())
        let restoredIdle = (NSDictionary(contentsOf: untouchedPaths.store)!.value(forKeyPath: "AllSpacesAndDisplays.Idle.Content.Choices") as! [NSDictionary])[0]
        let restoredConfig = try PropertyListSerialization.propertyList(from: restoredIdle["Configuration"] as! Data, format: nil) as! NSDictionary
        #expect(restoredConfig["assetID"] as? String == "ORIG-SAVER")

        // Case 2: user changes screen saver to defaultChoice -> preserved on restore.
        let editedPaths = try Fixtures.paths(store: initialStore)
        let editedStore = WallpaperStore(paths: editedPaths)
        try editedStore.setAerial("TA-DAY")
        let editedScope: [String: Any] = [
            "Desktop": ["Content": ["Choices": [aerial("TA-DAY")], "Shuffle": "$null"]],
            "Idle": ["Content": ["Choices": [Fixtures.defaultChoice], "Shuffle": "$null"]],
            "Type": "individual",
        ]
        try Fixtures.write(["AllSpacesAndDisplays": editedScope, "SystemDefault": editedScope, "Displays": [String: Any](), "Spaces": [String: Any]()], to: editedPaths)
        #expect(try editedStore.restoreBackup())
        #expect(try editedStore.state() == .other)
        let keptIdle = (NSDictionary(contentsOf: editedPaths.store)!.value(forKeyPath: "AllSpacesAndDisplays.Idle.Content.Choices") as! [NSDictionary])[0]
        #expect(keptIdle["Provider"] as? String == "default")
    }
}
