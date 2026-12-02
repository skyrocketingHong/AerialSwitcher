import Foundation

/// A video from the macOS manifest, independent of the time it will be shown.
public struct AerialAsset: Identifiable, Hashable, Sendable {
    public let id: String
    public let label: String
    /// Includes Apple's shot identifier when multiple videos share a localized name.
    public let pickerLabel: String
    public let videoURL: URL?
}

/// A video assigned to a phase in a built-in or user-defined set.
public struct Aerial: Identifiable, Hashable, Sendable {
    public let asset: AerialAsset
    public let phase: DayPhase
    public var id: String { asset.id }
    public var label: String { asset.label }
    public var videoURL: URL? { asset.videoURL }
}

public struct AerialSet: Identifiable, Hashable, Sendable {
    public static let customID = "aerial-switcher.custom"

    /// The manifest subcategory ID for a built-in set, or `customID`.
    public let id: String
    public let name: String
    /// At most one assignment per phase, sorted in day order.
    public let aerials: [Aerial]

    public func aerial(for phase: DayPhase) -> Aerial? {
        aerials.first { $0.phase == phase }
    }

    /// Default schedule: suggested times, with the earliest phase moved to 06:00 so a set
    /// without a sunrise/morning shot doesn't keep showing night until noon.
    public var defaultSchedule: Schedule {
        let times = Dictionary(uniqueKeysWithValues: aerials.enumerated().map { index, aerial in
            (aerial.phase, index == 0 ? TimeOfDay(hour: 6) : aerial.phase.suggestedStart)
        })
        return Schedule(times)
    }
}

public struct AerialCatalog: Sendable {
    public let assets: [AerialAsset]
    public let sets: [AerialSet]
    private let assetsByID: [String: AerialAsset]

    init(assets: [AerialAsset], sets: [AerialSet]) {
        self.assets = assets
        self.sets = sets
        self.assetsByID = Dictionary(uniqueKeysWithValues: assets.map { ($0.id, $0) })
    }

    /// A missing or retired asset leaves its slot unassigned. One video may occupy several slots.
    public func customSet(assignments: [DayPhase: String], name: String) -> AerialSet? {
        let aerials = DayPhase.allCases.compactMap { phase -> Aerial? in
            guard let id = assignments[phase], let asset = assetsByID[id] else { return nil }
            return Aerial(asset: asset, phase: phase)
        }
        return aerials.isEmpty ? nil : AerialSet(id: AerialSet.customID, name: name, aerials: aerials)
    }
}
