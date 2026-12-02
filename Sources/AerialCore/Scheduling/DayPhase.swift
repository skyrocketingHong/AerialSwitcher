import Foundation

/// A wallpaper schedule slot, in the order the phases occur in a day.
public enum DayPhase: String, CaseIterable, Codable, CodingKeyRepresentable, Comparable, Sendable {
    case sunrise, morning, day, sunset, evening, night

    public static func < (lhs: DayPhase, rhs: DayPhase) -> Bool {
        allCases.firstIndex(of: lhs)! < allCases.firstIndex(of: rhs)!
    }

    /// Suggested start time when the user hasn't picked one.
    var suggestedStart: TimeOfDay {
        switch self {
        case .sunrise: TimeOfDay(hour: 6)
        case .morning: TimeOfDay(hour: 8)
        case .day: TimeOfDay(hour: 12)
        case .sunset: TimeOfDay(hour: 17)
        case .evening: TimeOfDay(hour: 18)
        case .night: TimeOfDay(hour: 21)
        }
    }

    public var title: String { rawValue.capitalized }
}
