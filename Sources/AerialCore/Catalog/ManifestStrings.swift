import Foundation

/// The Aerial names macOS shows, from the strings table that ships next to the manifest:
/// a plist of `[localization: [key: name]]`.
public struct Strings: Sendable {
    let tables: [String: [String: String]]
    let preferred: String?

    public init(_ tables: [String: [String: String]] = [:], preferredLanguages: [String] = Locale.preferredLanguages) {
        self.tables = tables
        preferred = Bundle.preferredLocalizations(from: Array(tables.keys), forPreferences: preferredLanguages).first
    }

    init(contentsOf url: URL, preferredLanguages: [String]) {
        let plist = (try? Data(contentsOf: url)).flatMap { try? PropertyListSerialization.propertyList(from: $0, format: nil) }
        // Tables can hold non-string entries (plural rules, metadata); keep only the names.
        let tables = (plist as? [String: Any] ?? [:]).compactMapValues { table in
            (table as? [String: Any])?.compactMapValues { $0 as? String }
        }
        self.init(tables, preferredLanguages: preferredLanguages)
    }

    func english(_ key: String) -> String? { tables["en"]?[key] }
    func localized(_ key: String) -> String? { preferred.flatMap { tables[$0]?[key] } ?? english(key) }
}
