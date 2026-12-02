import Foundation

public enum ScheduleMode: String, Codable, CaseIterable, Sendable {
    case fixed, systemLocation, manualLocation
}

public struct SolarDay: Sendable {
    public enum Condition: Sendable { case normal, polarDay, polarNight }
    public struct PhaseStart: Sendable {
        public let date: Date
        public let phase: DayPhase
        /// The opening span may have started on the previous calendar day.
        public let continuesFromPreviousDay: Bool
    }

    /// Events falling on the displayed civil date, in the Mac's calendar.
    public let sunrises: [Date]
    public let sunsets: [Date]
    /// The phase at the start of the civil day, followed by its actual transitions.
    public let phases: [PhaseStart]
    public let condition: Condition
}

public struct ResolvedSchedule: Sendable {
    public let currentPhase: DayPhase?
    public let nextChange: (date: Date, phase: DayPhase)?
    public let solarDay: SolarDay?
}

struct SolarSchedule {
    private typealias Change = (date: Date, phase: DayPhase)
    private let ephemeris: SolarEphemeris
    private let daylightPhases: [DayPhase]
    private let eveningPhases: [DayPhase]

    init(coordinate: SolarCoordinate, phases: [DayPhase]) {
        ephemeris = SolarEphemeris(coordinate: coordinate)
        let ordered = Set(phases).sorted()
        let daylight = ordered.filter { $0 <= .day }
        let evening = ordered.filter { $0 >= .sunset }
        daylightPhases = daylight.isEmpty ? Array(ordered.prefix(1)) : daylight
        eveningPhases = evening.isEmpty ? Array(ordered.suffix(1)) : evening
    }

    func resolve(at date: Date, calendar: Calendar) -> ResolvedSchedule {
        let index = ephemeris.cycleIndex(at: date)
        // Adjacent solar cycles may rise or set on the same civil date, especially
        // when the chosen longitude is far from the Mac's time zone.
        let cycles = (index - 2...index + 2).map(ephemeris.cycle)
        let interval = calendar.dateInterval(of: .day, for: date)!
        let dayStart = interval.start
        let dayEnd = interval.end
        let today = dayStart..<dayEnd
        let rises = cycles.compactMap(\.sunrise).map(roundedMinute).filter(today.contains)
        let sets = cycles.compactMap(\.sunset).map(roundedMinute).filter(today.contains)
        let condition: SolarDay.Condition = rises.isEmpty && sets.isEmpty ? (ephemeris.isDaylight(at: date) ? .polarDay : .polarNight) : .normal

        let timeline = cycles.flatMap(changes(in:))
        let current = timeline.last { $0.date <= date }?.phase
        var next = timeline.first { $0.date > date && $0.phase != current }
        // In the polar regions the next visible change may be a season away.
        if next == nil, Set(daylightPhases + eveningPhases).count > 1 {
            for future in (index + 3)...(index + 370) {
                if let change = changes(in: ephemeris.cycle(future)).first(where: { $0.phase != current }) {
                    next = change
                    break
                }
            }
        }

        var phases: [SolarDay.PhaseStart] = []
        if let previous = timeline.last(where: { $0.date < dayStart }) {
            phases.append(.init(date: dayStart, phase: previous.phase, continuesFromPreviousDay: true))
        }
        for change in timeline where today.contains(change.date) && change.phase != phases.last?.phase {
            if phases.last?.date == change.date { phases.removeLast() }
            phases.append(.init(date: change.date, phase: change.phase, continuesFromPreviousDay: false))
        }
        let solarDay = SolarDay(sunrises: rises, sunsets: sets, phases: phases, condition: condition)
        return ResolvedSchedule(currentPhase: current, nextChange: next, solarDay: solarDay)
    }

    private func changes(in cycle: SolarEphemeris.Cycle) -> [Change] {
        var events: [Change] = []
        if let sunrise = cycle.sunrise {
            let morningLength = max(0, cycle.noon.timeIntervalSince(sunrise))
            for (index, phase) in daylightPhases.enumerated() {
                let offset = index == 0 ? 0 : (phase == .day ? morningLength : morningLength / 3)
                events.append((sunrise.addingTimeInterval(offset), phase))
            }
        }
        if let sunset = cycle.sunset {
            // Leave time for a night shot even during a short summer night.
            let dusk = min(3_600, max(0, cycle.midnightAfter.timeIntervalSince(sunset) / 2))
            for (index, phase) in eveningPhases.enumerated() {
                let offset = index == 0 ? 0 : (phase == .night ? dusk : dusk / 2)
                events.append((sunset.addingTimeInterval(offset), phase))
            }
        }
        if cycle.sunrise == nil, cycle.sunset == nil,
           let phase = cycle.daylightAtNoon ? daylightPhases.last : eveningPhases.last {
            events.append((cycle.noon, phase))
        }
        // Several short phases can round to one minute near a seasonal polar crossing.
        var rounded: [Change] = []
        for event in events.sorted(by: { ($0.date, $0.phase) < ($1.date, $1.phase) }) {
            let time = roundedMinute(event.date)
            if rounded.last?.date == time { rounded.removeLast() }
            rounded.append((time, event.phase))
        }
        return rounded
    }

    private func roundedMinute(_ date: Date) -> Date {
        Date(timeIntervalSince1970: (date.timeIntervalSince1970 / 60).rounded() * 60)
    }
}
