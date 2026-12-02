import Foundation

/// What the user picked, saved as JSON in the app's Application Support folder.
public struct Config: Codable, Equatable, Sendable {
    /// ID of the chosen set; nil until the user picks one.
    public var setID: String?
    /// Custom times per set, so switching sets back and forth keeps each set's edits.
    public var schedules: [String: Schedule] = [:]
    public var scheduleMode: ScheduleMode = .fixed
    public var manualCoordinate: SolarCoordinate?
    public var systemCoordinate: SolarCoordinate?
    public var backgroundLocationUpdatesEnabled = false
    /// The manifest asset selected for each phase of the custom set.
    public var customAssignments: [DayPhase: String] = [:]
    /// Off: no switching, and the wallpaper from before the app is put back.
    public var enabled = true
    /// Paused: no switching, the wallpaper showing stays.
    public var paused = false

    public init(setID: String? = nil, schedules: [String: Schedule] = [:], enabled: Bool = true, paused: Bool = false) {
        self.setID = setID
        self.schedules = schedules
        self.enabled = enabled
        self.paused = paused
    }

    /// Settings saved by an older version may lack newer keys; those get their defaults.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        setID = try container.decodeIfPresent(String.self, forKey: .setID)
        schedules = try container.decodeIfPresent([String: Schedule].self, forKey: .schedules) ?? [:]
        scheduleMode = (try? container.decode(ScheduleMode.self, forKey: .scheduleMode)) ?? .fixed
        manualCoordinate = try? container.decode(SolarCoordinate.self, forKey: .manualCoordinate)
        systemCoordinate = try? container.decode(SolarCoordinate.self, forKey: .systemCoordinate)
        backgroundLocationUpdatesEnabled = try container.decodeIfPresent(Bool.self, forKey: .backgroundLocationUpdatesEnabled) ?? false
        customAssignments = try container.decodeIfPresent([DayPhase: String].self, forKey: .customAssignments) ?? [:]
        enabled = try container.decodeIfPresent(Bool.self, forKey: .enabled) ?? true
        paused = try container.decodeIfPresent(Bool.self, forKey: .paused) ?? false
    }

    public func schedule(for set: AerialSet) -> Schedule {
        guard let saved = schedules[set.id] else { return set.defaultSchedule }
        guard set.id == AerialSet.customID else { return saved }
        var schedule = set.defaultSchedule
        for phase in schedule.times.keys {
            if let override = saved.times[phase] { schedule.times[phase] = override }
        }
        return schedule
    }

    public func resolvedSchedule(for set: AerialSet, at date: Date, calendar: Calendar = .current) -> ResolvedSchedule {
        let coordinate: SolarCoordinate? = switch scheduleMode {
        case .fixed: nil
        case .manualLocation: manualCoordinate
        case .systemLocation: systemCoordinate
        }
        if let coordinate {
            return SolarSchedule(coordinate: coordinate, phases: set.aerials.map(\.phase)).resolve(at: date, calendar: calendar)
        }
        let fixed = schedule(for: set)
        return ResolvedSchedule(currentPhase: fixed.phase(at: date, calendar: calendar),
                                nextChange: fixed.nextChange(after: date, calendar: calendar), solarDay: nil)
    }

    public static func load(from url: URL) -> Config {
        guard let data = try? Data(contentsOf: url) else { return Config() }
        return (try? JSONDecoder().decode(Config.self, from: data)) ?? Config()
    }

    public func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(self).write(to: url, options: .atomic)
    }
}
