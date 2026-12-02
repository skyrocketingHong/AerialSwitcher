import Foundation
import Testing
@testable import AerialCore
@testable import AerialSwitcher

@Suite struct ScheduleTimelineTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/New_York")!
        return calendar
    }()
    private let locale = Locale(identifier: "en_US")

    @Test func fixedCarryAndTiedStartsKeepDistinctIdentities() {
        let fixed = ScheduleTimeline(fixed: Schedule([.day: TimeOfDay(hour: 6), .morning: TimeOfDay(hour: 6),
                                                       .night: TimeOfDay(hour: 21)]))
        #expect(fixed.segments.map(\.phase) == [.night, .day, .night])
        #expect(fixed.segments.map(\.start) == [0, 0.25, 0.875])
        #expect(fixed.segments.map(\.end) == [0.25, 0.875, 1])
        #expect(fixed.segments.map(\.id.occurrence) == [-1, 0, 0])
        #expect(fixed.legend.map(\.phase) == [.morning, .day, .night])
        #expect(fixed.legend.map(\.timeText) == ["06:00", "06:00", "21:00"])
        #expect(fixed.ticks.map(\.position) == [0, 0.25, 0.5, 0.75, 1])
    }

    @Test func repeatedWallClockTimeUsesElapsedPositionAndZone() throws {
        let start = try #require(calendar.date(from: DateComponents(year: 2024, month: 11, day: 3)))
        let solar = SolarDay(sunrises: [], sunsets: [], phases: [
            .init(date: start, phase: .night, continuesFromPreviousDay: true),
            .init(date: start.addingTimeInterval(5_400), phase: .day, continuesFromPreviousDay: false),
            .init(date: start.addingTimeInterval(7_200), phase: .night, continuesFromPreviousDay: false),
            .init(date: start.addingTimeInterval(9_000), phase: .day, continuesFromPreviousDay: false),
        ], condition: .normal)
        let timeline = ScheduleTimeline(solar: solar, calendar: calendar, locale: locale)
        let daylight = timeline.legend.filter { $0.phase == .day }
        #expect(daylight.map(\.start) == [1.5 / 25, 2.5 / 25])
        #expect(daylight.map(\.id.occurrence) == [0, 1])
        #expect(daylight.map(\.timeText) == ["01:30 EDT", "01:30 EST"])
        #expect(timeline.legend.map(\.phase) == [.day, .night, .day])
        #expect(timeline.segments.last?.end == 1)
        let expectedTicks = [0.0, 7, 13, 19, 25].map { $0 / 25 }
        #expect(timeline.ticks.map(\.position) == expectedTicks)
        #expect(timeline.ticks.map(\.label) == ["00:00", "06:00", "12:00", "18:00", "24:00"])

        let fixed = ScheduleTimeline(fixed: Schedule([.day: TimeOfDay(hour: 8), .night: TimeOfDay(hour: 20)]))
        #expect(timeline.segments.prefix(3).map(\.id) == fixed.segments.map(\.id))
    }

    @Test func springTicksAndMidnightEntriesRespectTheCivilDay() throws {
        let start = try #require(calendar.date(from: DateComponents(year: 2024, month: 3, day: 10)))
        for continues in [true, false] {
            let day = SolarDay(sunrises: [], sunsets: [], phases: [
                .init(date: start, phase: .day, continuesFromPreviousDay: continues),
            ], condition: .polarDay)
            let solar = ScheduleTimeline(solar: day, calendar: calendar, locale: locale)
            let expectedTicks = [0.0, 5, 11, 17, 23].map { $0 / 23 }
            #expect(solar.ticks.map(\.position) == expectedTicks)
            #expect(solar.segments.map(\.start) == [0])
            #expect(solar.segments.map(\.end) == [1])
            #expect(solar.legend.map(\.phase) == [.day])
            #expect(solar.legend.first?.id.occurrence == (continues ? -1 : 0))
        }
    }
}
