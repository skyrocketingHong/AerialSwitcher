import AerialCore
import Foundation

/// Fixed schedules use wall-clock minutes; solar schedules use elapsed time in the civil day.
struct ScheduleTimeline: Equatable {
    struct Entry: Identifiable, Equatable {
        struct ID: Hashable {
            let phase: DayPhase
            /// -1 continues from yesterday; other values count today's starts of this phase.
            let occurrence: Int
        }

        let id: ID
        var phase: DayPhase { id.phase }
        let start: Double
        let end: Double
        let timeText: String
        let date: Date?
    }

    struct Tick: Identifiable, Equatable {
        let hour: Int
        let position: Double
        let label: String
        var id: Int { hour }
    }

    let segments: [Entry]
    let legend: [Entry]
    let ticks: [Tick]

    init(fixed schedule: Schedule) {
        let starts = schedule.entries
        let entries = starts.enumerated().map { index, entry in
            let end = index + 1 < starts.count ? starts[index + 1].start.minutes : 1_440
            return Entry(id: .init(phase: entry.phase, occurrence: 0),
                         start: Double(entry.start.minutes) / 1_440, end: Double(end) / 1_440,
                         timeText: entry.start.description, date: nil)
        }
        var spans = entries.filter { $0.end > $0.start }
        if let first = entries.first, let last = entries.last, first.start > 0 {
            spans.insert(Entry(id: .init(phase: last.phase, occurrence: -1), start: 0, end: first.start,
                               timeText: "00:00", date: nil), at: 0)
        }
        segments = spans
        legend = entries
        ticks = Self.fixedTicks
    }

    init(solar: SolarDay, calendar: Calendar = .current, locale: Locale = .current) {
        guard let first = solar.phases.first,
              let day = calendar.dateInterval(of: .day, for: first.date) else {
            segments = []
            legend = []
            ticks = Self.fixedTicks
            return
        }
        var occurrences: [DayPhase: Int] = [:]
        var entries: [Entry] = []
        for (index, entry) in solar.phases.enumerated() {
            let occurrence = entry.continuesFromPreviousDay ? -1 : occurrences[entry.phase, default: 0]
            if !entry.continuesFromPreviousDay { occurrences[entry.phase] = occurrence + 1 }
            let end = index + 1 < solar.phases.count ? solar.phases[index + 1].date : day.end
            entries.append(Entry(id: .init(phase: entry.phase, occurrence: occurrence),
                                 start: entry.date.timeIntervalSince(day.start) / day.duration,
                                 end: end.timeIntervalSince(day.start) / day.duration,
                                 timeText: Self.timeText(for: entry.date, calendar: calendar, locale: locale), date: entry.date))
        }
        // Keep a midnight-only phase (including polar day/night), but avoid listing a
        // continuation twice when today's actual start is already in the legend.
        segments = entries
        legend = entries.filter { $0.id.occurrence >= 0 || occurrences[$0.phase] == nil }
        ticks = Self.solarTicks(in: day, calendar: calendar)
    }

    static func timeText(for date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        let clock = TimeOfDay(date, calendar: calendar).description
        guard let day = calendar.dateInterval(of: .day, for: date), day.duration != 86_400 else { return clock }
        let zone = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone).timeZone(.specificName(.short))
        return "\(clock) \(date.formatted(zone))"
    }

    private static let fixedTicks = [0, 6, 12, 18, 24].map { hour in
        Tick(hour: hour, position: Double(hour) / 24, label: String(format: "%02d:00", hour))
    }

    private static func solarTicks(in day: DateInterval, calendar: Calendar) -> [Tick] {
        fixedTicks.compactMap { tick in
            if tick.hour == 24 { return tick }
            if tick.hour == 0 {
                return Tick(hour: 0, position: 0, label: TimeOfDay(day.start, calendar: calendar).description)
            }
            guard let date = calendar.date(bySettingHour: tick.hour, minute: 0, second: 0, of: day.start,
                                           matchingPolicy: .strict, repeatedTimePolicy: .first, direction: .forward),
                  date < day.end else { return nil }
            return Tick(hour: tick.hour, position: date.timeIntervalSince(day.start) / day.duration, label: tick.label)
        }
    }
}
