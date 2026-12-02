import Foundation

public enum Manifest {
    /// Names are in the first of `preferredLanguages` that macOS has them in.
    public static func loadCatalog(from url: URL, preferredLanguages: [String] = Locale.preferredLanguages) throws -> AerialCatalog {
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw AerialError("Couldn't read the Aerial manifest. Open System Settings › Wallpaper once so macOS downloads it.")
        }
        let tableURL = url.deletingLastPathComponent()
            .appendingPathComponent("TVIdleScreenStrings.bundle/Contents/Resources/Localizable.nocache.loctable")
        return try catalog(from: data, strings: Strings(contentsOf: tableURL, preferredLanguages: preferredLanguages))
    }

    public static func load(from url: URL, preferredLanguages: [String] = Locale.preferredLanguages) throws -> [AerialSet] {
        try loadCatalog(from: url, preferredLanguages: preferredLanguages).sets
    }

    public static func sets(from data: Data, strings: Strings = Strings()) throws -> [AerialSet] {
        try catalog(from: data, strings: strings).sets
    }

    public static func catalog(from data: Data, strings: Strings = Strings()) throws -> AerialCatalog {
        guard
            let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
            let assets = json["assets"] as? [[String: Any]]
        else {
            throw AerialError("The Aerial manifest has an unexpected format.")
        }

        var subcategoryNames: [String: String] = [:]
        for category in json["categories"] as? [[String: Any]] ?? [] {
            for subcategory in category["subcategories"] as? [[String: Any]] ?? [] {
                if let id = subcategory["id"] as? String, let key = subcategory["localizedNameKey"] as? String {
                    subcategoryNames[id] = strings.localized(key)
                }
            }
        }

        var seenIDs = Set<String>()
        let records = assets.compactMap { raw -> Record? in
            guard let record = Record(raw, strings: strings), seenIDs.insert(record.id).inserted else { return nil }
            return record
        }
        let nameCounts = Dictionary(grouping: records, by: \.label).mapValues(\.count)
        var allAssets: [AerialAsset] = []
        var groups: [String: [(record: Record, asset: AerialAsset)]] = [:]
        var order: [String] = []
        for record in records {
            let pickerLabel = nameCounts[record.label] == 1 ? record.label : "\(record.label) (\(record.shotID ?? record.id))"
            let asset = AerialAsset(id: record.id, label: record.label, pickerLabel: pickerLabel, videoURL: record.videoURL)
            allAssets.append(asset)
            for subcategory in record.subcategories {
                if groups[subcategory] == nil { order.append(subcategory) }
                groups[subcategory, default: []].append((record, asset))
            }
        }

        // Built-in sets contain one place and distinct explicitly named phases. Other footage
        // (e.g. Sonoma Clouds and Sonoma River) stays available for custom assignments.
        let sets = order.compactMap { subcategory -> AerialSet? in
            guard let members = groups[subcategory], members.count > 1 else { return nil }
            var placeName: String?
            var phases = Set<DayPhase>()
            var aerials: [Aerial] = []
            for (record, asset) in members {
                var words = record.english.split(separator: " ")
                guard words.count > 1, let phase = DayPhase(rawValue: words.removeLast().lowercased()),
                      phases.insert(phase).inserted else { return nil }
                let place = words.joined(separator: " ")
                guard placeName == nil || placeName == place else { return nil }
                placeName = place
                aerials.append(Aerial(asset: asset, phase: phase))
            }
            guard let name = subcategoryNames[subcategory] ?? placeName else { return nil }
            return AerialSet(id: subcategory, name: name, aerials: aerials.sorted { $0.phase < $1.phase })
        }
        return AerialCatalog(assets: allAssets, sets: sets)
    }

    private struct Record {
        let id: String
        let label: String
        let english: String
        let subcategories: [String]
        let videoURL: URL?
        let shotID: String?

        init?(_ raw: [String: Any], strings: Strings) {
            // Asset IDs also become video filenames.
            guard let id = raw["id"] as? String, !id.isEmpty, id != ".", id != "..",
                  !id.contains("/"), !id.utf8.contains(0) else { return nil }
            self.id = id
            let key = raw["localizedNameKey"] as? String
            // accessibilityLabel can be a raw shot name; the strings table holds the name
            // displayed by System Settings and the English name used to identify day cycles.
            self.english = key.flatMap(strings.english) ?? raw["accessibilityLabel"] as? String ?? ""
            self.label = key.flatMap(strings.localized) ?? (english.isEmpty ? id : english)
            self.subcategories = raw["subcategories"] as? [String] ?? []
            self.videoURL = (raw["url-4K-SDR-240FPS"] as? String).flatMap(URL.init(string:))
            self.shotID = raw["shotID"] as? String
        }
    }
}
