import Foundation
import Testing
@testable import AerialCore

@Suite struct ScheduleTests {
    let schedule = Fixtures.tahoe.defaultSchedule  // 06:00 morning, 12:00 day, 18:00 evening, 21:00 night
    let calendar = Fixtures.calendar

    @Test(arguments: [
        (5, 59, DayPhase.night), (6, 0, .morning), (11, 59, .morning), (12, 0, .day),
        (18, 30, .evening), (21, 0, .night), (23, 59, .night), (0, 0, .night),
    ])
    func phaseWrapsAroundMidnight(hour: Int, minute: Int, expected: DayPhase) {
        #expect(schedule.phase(at: Fixtures.date(hour, minute), calendar: calendar) == expected)
    }

    @Test func nextChangeIsLaterToday() throws {
        let next = try #require(schedule.nextChange(after: Fixtures.date(13), calendar: calendar))
        #expect(next.date == Fixtures.date(18))
        #expect(next.phase == .evening)
    }

    @Test func nextChangeRollsOverToTomorrow() throws {
        let next = try #require(schedule.nextChange(after: Fixtures.date(22), calendar: calendar))
        #expect(next.date == Fixtures.date(6).addingTimeInterval(86_400))
        #expect(next.phase == .morning)
    }

    @Test func tiedTimesShowTheLaterPhase() {
        let tied = Schedule([.morning: TimeOfDay(hour: 6), .day: TimeOfDay(hour: 6), .night: TimeOfDay(hour: 20)])
        #expect(tied.phase(at: Fixtures.date(7), calendar: calendar) == .day)
        #expect(tied.nextChange(after: Fixtures.date(21), calendar: calendar)?.phase == .day)
    }

    @Test func emptyScheduleHasNoPhase() {
        #expect(Schedule([:]).phase(at: Fixtures.date(12), calendar: calendar) == nil)
    }
}
