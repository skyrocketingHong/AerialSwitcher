import CoreLocation
import Foundation
import Testing
@testable import AerialCore
@testable import AerialSwitcher

@MainActor
@Suite struct AppModelTests {
    private func makePaths(withManifest: Bool = true) throws -> Paths {
        let paths = try Fixtures.paths(store: Fixtures.store(Fixtures.imageChoice))
        if withManifest {
            try FileManager.default.createDirectory(at: paths.manifest.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Fixtures.manifest.write(to: paths.manifest)
            let loctable = paths.manifest.deletingLastPathComponent()
                .appendingPathComponent("TVIdleScreenStrings.bundle/Contents/Resources/Localizable.nocache.loctable")
            try FileManager.default.createDirectory(at: loctable.deletingLastPathComponent(), withIntermediateDirectories: true)
            try PropertyListSerialization.data(fromPropertyList: Fixtures.strings.tables, format: .binary, options: 0).write(to: loctable)
        }
        return paths
    }

    @Test func customSolarSetDownloadsEachChosenVideoOnceAndSurvivesRelaunch() async throws {
        let paths = try makePaths()
        var requested: [String] = []
        let model = AppModel(
            paths: { paths },
            reload: {},
            downloadVideo: { aerial, _ in
                requested.append(aerial.id)
                try Fixtures.download([aerial.id], into: paths)
            },
            fetchDownloadSize: { _ in 0 },
            startBackgroundTasks: false
        )
        model.setManualCoordinate(try #require(SolarCoordinate(latitude: 31.23, longitude: 121.47)))
        model.setScheduleMode(.manualLocation)
        model.applyCustomSet([.day: "SO-CLOUDS", .night: "SO-CLOUDS"])
        while model.download != nil { await Task.yield() }
        #expect(requested == ["SO-CLOUDS"])
        #expect(model.plan?.solarDay != nil)
        #expect(try WallpaperStore(paths: paths).state() == .aerial(assetID: "SO-CLOUDS"))

        let reopened = AppModel(paths: { paths }, reload: {}, startBackgroundTasks: false)
        #expect(reopened.config == model.config)
        let phase = try #require(reopened.currentPhase)
        let target = try #require(reopened.selectedSet?.aerial(for: phase))
        #expect(reopened.result == .alreadyShowing(target))
        reopened.setEnabled(false)
        #expect(try WallpaperStore(paths: paths).state() == .other)
    }

    @Test func backgroundLocationUpdateKeepsManualWallpaperWithinTheSamePhase() throws {
        let paths = try makePaths()
        try Fixtures.download(["SO-CLOUDS"], into: paths)
        var config = Config(setID: AerialSet.customID)
        config.customAssignments = [.day: "SO-CLOUDS"]
        config.scheduleMode = .systemLocation
        config.systemCoordinate = SolarCoordinate(latitude: 31, longitude: 121)
        try config.save(to: paths.config)
        let model = AppModel(paths: { paths }, reload: {}, startBackgroundTasks: false)
        try Fixtures.write(Fixtures.store(Fixtures.imageChoice), to: paths)

        model.setBackgroundLocationUpdatesEnabled(true)
        #expect(Config.load(from: paths.config).backgroundLocationUpdatesEnabled)
        #expect(try WallpaperStore(paths: paths).state() == .other)

        let nearby = try #require(SolarCoordinate(latitude: 31.1, longitude: 121))
        model.location.didLocate?(nearby)
        #expect(Config.load(from: paths.config).systemCoordinate == nearby)
        #expect(try WallpaperStore(paths: paths).state() == .other)
    }

    @Test func backgroundLocationRefreshUsesThirtyMinuteIntervals() throws {
        let paths = try makePaths()
        let manager = LocationManagerStub()
        let location = SystemLocation(makeManager: { manager })
        var now = ContinuousClock.now
        let model = AppModel(paths: { paths }, reload: {}, location: location,
                             locationClock: { now }, startBackgroundTasks: false)

        func tick(after seconds: Int) -> Int {
            now = now.advanced(by: .seconds(seconds))
            model.refreshSystemLocationIfDue()
            return manager.locationRequests
        }
        func deliverFix() {
            location.locationManager(manager, didUpdateLocations: [CLLocation(latitude: 31, longitude: 121)])
        }

        model.setScheduleMode(.systemLocation)
        #expect(manager.locationRequests == 1)
        deliverFix()
        #expect(tick(after: 3_600) == 1)

        model.setBackgroundLocationUpdatesEnabled(true)
        #expect(tick(after: 1_799) == 1)
        #expect(tick(after: 1) == 2)
        deliverFix()
        #expect(tick(after: 7_200) == 3)
        deliverFix()
        #expect(tick(after: 0) == 3)

        #expect(tick(after: 1_200) == 3)
        model.refreshSystemLocation()
        #expect(manager.locationRequests == 4)
        deliverFix()
        #expect(tick(after: 600) == 4)

        model.setBackgroundLocationUpdatesEnabled(false)
        #expect(tick(after: 3_600) == 4)
        model.setBackgroundLocationUpdatesEnabled(true)
        model.setScheduleMode(.manualLocation)
        #expect(tick(after: 3_600) == 4)
        model.refreshSystemLocation()
        #expect(manager.locationRequests == 4)
        model.setScheduleMode(.systemLocation)
        #expect(manager.locationRequests == 5)
        deliverFix()
        #expect(tick(after: 1_800) == 6)
    }

    @Test func keepsManifestErrorAcrossSyncsUntilManifestAppears() throws {
        let paths = try makePaths(withManifest: false)
        let model = AppModel(paths: { paths }, reload: {}, startBackgroundTasks: false)
        #expect(model.sets.isEmpty)
        #expect(model.error != nil)

        model.sync(force: true)
        #expect(model.error != nil)

        try FileManager.default.createDirectory(at: paths.manifest.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Fixtures.manifest.write(to: paths.manifest)
        model.sync(force: true)
        #expect(!model.sets.isEmpty)
        #expect(model.error == nil)
    }

    @Test func keepsSaveErrorAfterSync() throws {
        let paths = try makePaths()
        try Fixtures.download(Fixtures.tahoe.aerials.map(\.id), into: paths)
        // Block config directory creation with a plain file at appSupport.
        try Data([0]).write(to: paths.appSupport)

        let model = AppModel(paths: { paths }, reload: {}, startBackgroundTasks: false)
        model.selectSet("tahoe")
        #expect(model.error != nil)
    }

    @Test func keepsDownloadErrorAcrossSyncsAndRetriesCleanly() async throws {
        let paths = try makePaths()
        var shouldFail = true
        let model = AppModel(
            paths: { paths },
            reload: {},
            downloadVideo: { aerial, _ in
                if shouldFail { throw AerialError("HTTP 503") }
                try Fixtures.download([aerial.id], into: paths)
            },
            fetchDownloadSize: { _ in 1024 },
            startBackgroundTasks: false
        )

        model.selectSet("tahoe")
        while model.download != nil { await Task.yield() }

        #expect(model.error?.contains("HTTP 503") == true)
        #expect(model.canRetryDownload)

        // Periodic / forced syncs must not wipe out the download error or loop retries.
        model.sync()
        model.sync(force: true)
        #expect(model.error?.contains("HTTP 503") == true)

        // Manual retry succeeds, clears the error, and switches wallpaper.
        shouldFail = false
        model.downloadMissing()
        while model.download != nil { await Task.yield() }

        #expect(model.error == nil)
        #expect(!model.canRetryDownload)
        if case .aerial = try WallpaperStore(paths: paths).state() {} else {
            Issue.record("Expected wallpaper to switch after retry succeeded")
        }
    }
}
