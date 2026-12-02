import Foundation

public enum WallpaperState: Hashable, Sendable {
    case aerial(assetID: String)
    /// The macOS default wallpaper. It is itself an Aerial, but stored without an asset ID.
    case systemDefault
    /// A picture, color, or anything else.
    case other
}

/// Reads and rewrites macOS's wallpaper store (Index.plist).
///
/// The store holds scopes (all displays, per display, per space), each with entries
/// (Linked, Desktop, Idle, ScreenSaver) whose Choices name a provider and its configuration.
/// An Aerial choice is provider `com.apple.wallpaper.choice.aerials` with `{assetID}` as config.
public struct WallpaperStore: Sendable {
    static let aerialProvider = "com.apple.wallpaper.choice.aerials"
    static let desktopEntries = ["Linked", "Desktop"]
    static let screenSaverEntries = ["Idle", "ScreenSaver"]

    let paths: Paths

    public init(paths: Paths = .live) {
        self.paths = paths
    }

    /// What every desktop shows. Scopes that disagree, as when one display was set on its
    /// own in System Settings, count as `.other`: the system default scope alone can name
    /// an Aerial that no display shows.
    public func state() throws -> WallpaperState {
        let states = Set(desktopChoices(in: try load()).map { choice -> WallpaperState in
            if let assetID = Self.assetID(of: choice) { return .aerial(assetID: assetID) }
            return choice["Provider"] as? String == "default" ? .systemDefault : .other
        })
        return states.count == 1 ? states.first! : .other
    }

    /// Shows `assetID` on every display and space. Desktop entries that aren't an Aerial are
    /// replaced; screen saver entries are only updated if they already show an Aerial (and,
    /// once the app has taken over, haven't been changed to a different Aerial since).
    /// The user's own wallpaper is kept so it can be restored: the store as it was before
    /// the first change, refreshed whenever the user has picked something else since.
    @discardableResult
    public func setAerial(_ assetID: String, now: Date = Date()) throws -> Int {
        let source = try? Data(contentsOf: paths.store)
        let store = try decode(source)
        let continuing = hasBackup
        let backup = continuing ? try load(from: paths.storeBackup) : try decode(source)
        let previousAssetID = lastSetAssetID
        var updates: [(entry: NSMutableDictionary, content: NSMutableDictionary, choices: NSMutableArray)] = []
        for (path, scope) in scopedPaths(in: store) {
            let original = continuing ? self.scope(at: path, in: backup) : nil
            let saved = scope.mutableCopy() as! NSMutableDictionary
            var ignoredSavers = Set(original?[Self.ignoredSaversKey] as? [String] ?? [])
            var previousWrites: [String: [String: Any]] = [:]

            for key in Self.desktopEntries + Self.screenSaverEntries {
                guard let entry = scope[key] as? NSMutableDictionary,
                      let content = entry["Content"] as? NSMutableDictionary,
                      let choices = content["Choices"] as? NSMutableArray else { continue }

                let previousEntry = Self.originalEntry(for: key, in: original)
                let stillOwned = previousEntry != nil && Self.owns(entry, key: key, in: original, legacyID: previousAssetID)
                if Self.screenSaverEntries.contains(key) {
                    let eligible = continuing ? stillOwned : Self.entryShowsOwnChange(entry, ownAssetID: nil)
                    guard eligible, !ignoredSavers.contains(key) else {
                        ignoredSavers.insert(key)
                        continue
                    }
                }
                // Carry only this entry's original across a switch. A newly added scope or
                // independently changed desktop starts with its own current configuration.
                if stillOwned, let previousEntry {
                    saved[key] = previousEntry
                    if let choice = choices.firstObject as? NSDictionary,
                       let previous = Self.assetID(of: choice), let date = entry["LastSet"] as? Date {
                        previousWrites[key] = ["id": previous, "date": date]
                    }
                }
                updates.append((entry, content, choices))
            }
            saved[Self.ownedAssetKey] = assetID
            if !previousWrites.isEmpty { saved[Self.previousWritesKey] = previousWrites }
            if !ignoredSavers.isEmpty { saved[Self.ignoredSaversKey] = ignoredSavers.sorted() }
            setScope(saved, at: path, in: backup)
        }
        guard !updates.isEmpty else { throw AerialError("No wallpaper entries were found in the wallpaper store.") }
        // Capture the baseline before mutating the live entries they were read from.
        let backupData = try PropertyListSerialization.data(fromPropertyList: backup, format: .binary, options: 0)
        let config = try PropertyListSerialization.data(fromPropertyList: ["assetID": assetID], format: .binary, options: 0)
        for (entry, content, choices) in updates {
            let aerialChoices = choices.compactMap { $0 as? NSMutableDictionary }.filter {
                $0["Provider"] as? String == Self.aerialProvider
            }
            if !aerialChoices.isEmpty && aerialChoices.count == choices.count {
                for choice in aerialChoices {
                    choice["Configuration"] = try Self.configuration(of: choice, settingAssetID: assetID)
                }
            } else {
                content["Choices"] = NSMutableArray(object: NSMutableDictionary(dictionary: [
                    "Provider": Self.aerialProvider,
                    "Configuration": config,
                    "Files": NSMutableArray(),
                ]))
                content["Shuffle"] = "$null"
            }
            entry["LastSet"] = now
            entry["LastUse"] = now
        }
        let data = try PropertyListSerialization.data(fromPropertyList: store, format: .binary, options: 0)
        try FileManager.default.createDirectory(at: paths.appSupport, withIntermediateDirectories: true)
        try backupData.write(to: paths.storeBackup, options: .atomic)
        try data.write(to: paths.store, options: .atomic)
        try Data(assetID.utf8).write(to: paths.lastSet, options: .atomic)
        return updates.count
    }

    public var hasBackup: Bool { FileManager.default.fileExists(atPath: paths.storeBackup.path) }

    /// Whether the wallpaper showing is the one this app last set, not one the user picked since.
    public var isShowingOwnChange: Bool {
        guard let assetID = lastSetAssetID else {
            // 1.0.0 kept a backup but didn't record its change; any Aerial counts as its own.
            guard hasBackup, case .aerial = try? state() else { return false }
            return true
        }
        return (try? state()) == .aerial(assetID: assetID)
    }

    /// Puts back the user's wallpaper, unless they have already picked another one since
    /// this app's last change. Screen saver edits and newly added display/space scopes made
    /// in the meantime are preserved. Returns whether the store was changed.
    @discardableResult
    public func restoreBackup() throws -> Bool {
        guard hasBackup else { return false }
        let current = try load()
        let backup = try load(from: paths.storeBackup)
        let scopes = scopedPaths(in: current)
        guard !scopes.isEmpty else { throw AerialError("No wallpaper entries were found in the wallpaper store.") }
        let ownAssetID = lastSetAssetID
        var changed = false
        for (path, scope) in scopes {
            // A display or Space created since the last switch has no original in our backup.
            guard let original = self.scope(at: path, in: backup) else { continue }
            let ignored = original[Self.ignoredSaversKey] as? [String] ?? []
            for key in Self.desktopEntries + Self.screenSaverEntries where !ignored.contains(key) {
                guard let entry = scope[key] as? NSDictionary,
                      Self.owns(entry, key: key, in: original, legacyID: ownAssetID),
                      let originalEntry = Self.originalEntry(for: key, in: original) else { continue }
                scope[key] = originalEntry
                changed = true
            }
        }
        if changed {
            let data = try PropertyListSerialization.data(fromPropertyList: current, format: .binary, options: 0)
            try data.write(to: paths.store, options: .atomic)
        }
        try FileManager.default.removeItem(at: paths.storeBackup)
        try? FileManager.default.removeItem(at: paths.lastSet)
        return changed
    }

    /// WallpaperAgent only picks up store changes when it restarts.
    public static func reloadAgent() {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/killall")
        process.arguments = ["WallpaperAgent"]
        try? process.run()
        process.waitUntilExit()
    }

    // MARK: - Helpers

    private var lastSetAssetID: String? {
        (try? Data(contentsOf: paths.lastSet)).map { String(decoding: $0, as: UTF8.self) }
    }

    private func load(from url: URL? = nil) throws -> NSMutableDictionary {
        try decode(try? Data(contentsOf: url ?? paths.store))
    }

    private func decode(_ source: Data?) throws -> NSMutableDictionary {
        guard
            let data = source,
            let plist = try? PropertyListSerialization.propertyList(from: data, options: .mutableContainersAndLeaves, format: nil),
            let store = plist as? NSMutableDictionary
        else {
            throw AerialError("Couldn't read the wallpaper store.")
        }
        return store
    }

    // Only written to the backup. A user-picked screen saver may later coincide with a
    // scheduled desktop ID; once observed, it stays under the user's control.
    private static let ignoredSaversKey = "AerialSwitcherIgnoredScreenSavers"
    private static let ownedAssetKey = "AerialSwitcherAssetID"
    private static let previousWritesKey = "AerialSwitcherPreviousWrites"

    private static func owns(_ entry: NSDictionary, key: String, in original: NSDictionary?, legacyID: String?) -> Bool {
        guard let original else { return false }
        // Each display/Space keeps its own last target across disconnects. Older backups
        // used LastSet.txt, or treated an Aerial as owned when there was no marker (1.0.0).
        guard let target = original[ownedAssetKey] as? String else {
            return entryShowsOwnChange(entry, ownAssetID: legacyID)
        }
        if entryShowsOwnChange(entry, ownAssetID: target) { return true }
        // The atomic backup is written first. If writing the live plist was interrupted,
        // match the exact prior write which is still on disk.
        guard let writes = original[previousWritesKey] as? NSDictionary,
              let write = originalEntry(for: key, in: writes),
              let priorID = write["id"] as? String, let priorDate = write["date"] as? Date,
              entry["LastSet"] as? Date == priorDate else { return false }
        return entryShowsOwnChange(entry, ownAssetID: priorID)
    }

    private static func originalEntry(for key: String, in scope: NSDictionary?) -> NSDictionary? {
        if let entry = scope?[key] as? NSDictionary { return entry }
        // System Settings splits a linked desktop/saver into Desktop + Idle on first edit.
        if key == "Linked" { return scope?["Desktop"] as? NSDictionary }
        return scope?["Linked"] as? NSDictionary
    }

    /// Every dictionary holding entries, along with its key path in the store. Per-display and
    /// per-space scopes nest: with "Show on all Spaces" off, a space keeps its own `Default`
    /// and `Displays.<display>`.
    private func scopedPaths(in store: NSDictionary) -> [(path: [String], scope: NSMutableDictionary)] {
        let entryKeys = Self.desktopEntries + Self.screenSaverEntries
        func collect(_ value: Any, at path: [String]) -> [([String], NSMutableDictionary)] {
            guard let dictionary = value as? NSMutableDictionary else { return [] }
            if entryKeys.contains(where: { dictionary[$0] != nil }) { return [(path, dictionary)] }
            return dictionary.compactMap { key, child -> [([String], NSMutableDictionary)]? in
                guard let key = key as? String else { return nil }
                return collect(child, at: path + [key])
            }.flatMap { $0 }
        }
        return ["AllSpacesAndDisplays", "SystemDefault", "Displays", "Spaces"].flatMap { key in
            store[key].map { collect($0, at: [key]) } ?? []
        }
    }

    private func scope(at path: [String], in store: NSDictionary) -> NSMutableDictionary? {
        var current: Any = store
        for key in path {
            guard let dictionary = current as? NSDictionary, let next = dictionary[key] else { return nil }
            current = next
        }
        return current as? NSMutableDictionary
    }

    private func setScope(_ scope: NSDictionary, at path: [String], in store: NSMutableDictionary) {
        guard let key = path.last else { return }
        var parent = store
        for part in path.dropLast() {
            if let child = parent[part] as? NSMutableDictionary {
                parent = child
            } else {
                let child = NSMutableDictionary()
                parent[part] = child
                parent = child
            }
        }
        parent[key] = scope
    }

    private func desktopChoices(in store: NSDictionary) -> [NSDictionary] {
        scopedPaths(in: store).flatMap { _, scope in
            Self.desktopEntries.flatMap { key -> [NSDictionary] in
                let content = (scope[key] as? NSDictionary)?["Content"] as? NSDictionary
                return (content?["Choices"] as? [NSDictionary]) ?? []
            }
        }
    }

    private static func entryShowsOwnChange(_ entry: NSDictionary, ownAssetID: String?) -> Bool {
        guard
            let content = entry["Content"] as? NSDictionary,
            let choices = content["Choices"] as? [NSDictionary],
            !choices.isEmpty
        else { return false }
        if let ownAssetID {
            return choices.allSatisfy { assetID(of: $0) == ownAssetID }
        }
        return choices.allSatisfy { assetID(of: $0) != nil }
    }

    private static func assetID(of choice: NSDictionary) -> String? {
        guard
            choice["Provider"] as? String == aerialProvider,
            let data = choice["Configuration"] as? Data,
            let config = try? PropertyListSerialization.propertyList(from: data, format: nil) as? NSDictionary
        else { return nil }
        return config["assetID"] as? String
    }

    /// Keeps any other keys an existing Aerial configuration has.
    private static func configuration(of choice: NSDictionary, settingAssetID assetID: String) throws -> Data {
        let existing = (choice["Configuration"] as? Data).flatMap {
            try? PropertyListSerialization.propertyList(from: $0, format: nil) as? NSDictionary
        }
        let config = NSMutableDictionary(dictionary: existing ?? [:])
        config["assetID"] = assetID
        return try PropertyListSerialization.data(fromPropertyList: config, format: .binary, options: 0)
    }
}
