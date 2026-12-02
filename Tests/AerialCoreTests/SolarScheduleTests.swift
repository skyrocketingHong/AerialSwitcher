import Foundation
import Testing
@testable import AerialCore

@Suite struct SolarScheduleTests {
    func calendar(_ zone: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: zone)!
        return calendar
    }

    func config(_ latitude: Double, _ longitude: Double) -> Config {
        var config = Config(setID: Fixtures.tahoe.id)
        config.scheduleMode = .manualLocation
        config.manualCoordinate = SolarCoordinate(latitude: latitude, longitude: longitude)
        return config
    }

    @Test func resolvesBothSidesOfTheDSTChange() throws {
        let calendar = calendar("America/New_York")
        let config = config(40.71, -74.01)
        let beforeDST = calendar.date(from: DateComponents(year: 2024, month: 3, day: 9, hour: 22))!
        let afterDST = calendar.date(byAdding: .day, value: 1, to: beforeDST)!
        let tonight = config.resolvedSchedule(for: Fixtures.tahoe, at: beforeDST, calendar: calendar)
        let tomorrow = config.resolvedSchedule(for: Fixtures.tahoe, at: afterDST, calendar: calendar)
        let sunrise = try #require(tomorrow.solarDay?.sunrises.first)
        let sunset = try #require(tomorrow.solarDay?.sunsets.first)
        #expect(abs(TimeOfDay(sunrise, calendar: calendar).minutes - (7 * 60 + 15)) <= 3)
        #expect(abs(TimeOfDay(sunset, calendar: calendar).minutes - (18 * 60 + 58)) <= 3)
        #expect(tonight.nextChange?.date == sunrise)
        #expect(tonight.nextChange?.phase == .morning)
        #expect(config.resolvedSchedule(for: Fixtures.tahoe, at: sunrise, calendar: calendar).currentPhase == .morning)
        #expect(config.resolvedSchedule(for: Fixtures.tahoe, at: sunset, calendar: calendar).currentPhase == .evening)
        #expect(tomorrow.currentPhase == .night)
    }

    @Test func preservesBothSunrisesOnALongCivilDay() throws {
        let zone = calendar("America/New_York")
        let beforeFirstRise = zone.date(from: DateComponents(year: 2024, month: 11, day: 3, hour: 0, minute: 5))!
        let schedule = SolarSchedule(coordinate: try #require(SolarCoordinate(latitude: 0, longitude: 18.45)), phases: [.day, .night])
        let plan = schedule.resolve(at: beforeFirstRise, calendar: zone)
        let day = try #require(plan.solarDay)
        #expect(plan.currentPhase == .night)
        #expect(day.sunrises.count == 2)
        #expect(day.phases.map(\.phase) == [.night, .day, .night, .day])
        #expect(day.phases.filter { $0.phase == .day }.map(\.date) == day.sunrises)
        #expect(day.sunrises.map { zone.timeZone.secondsFromGMT(for: $0) } == [-14_400, -18_000])
        for start in day.phases {
            #expect(schedule.resolve(at: start.date, calendar: zone).currentPhase == start.phase)
        }
    }

    @Test func honorsTheSelectedLongitudeAcrossTheDateLine() throws {
        // Kiritimati is on UTC+14, despite its western longitude.
        let zone = calendar("Pacific/Kiritimati")
        let noon = zone.date(from: DateComponents(year: 2026, month: 12, day: 2, hour: 12))!
        let config = config(1.87, -157.43)
        let plan = config.resolvedSchedule(for: Fixtures.tahoe, at: noon, calendar: zone)
        let sunrise = try #require(plan.solarDay?.sunrises.first)
        #expect(zone.isDate(sunrise, inSameDayAs: noon))
        #expect(TimeOfDay(sunrise, calendar: zone).hour == 6)

        let remoteClock = calendar("Asia/Tokyo")
        let remote = config.resolvedSchedule(for: Fixtures.tahoe, at: noon, calendar: remoteClock)
        #expect(remote.currentPhase == plan.currentPhase)
        #expect(remote.nextChange?.date == plan.nextChange?.date)
        let overnight = self.config(35.68, 139.69).resolvedSchedule(for: Fixtures.tahoe, at: noon, calendar: calendar("America/New_York"))
        #expect(try #require(overnight.solarDay?.sunsets.first) < #require(overnight.solarDay?.sunrises.first))
    }

    @Test func polarDayAndNightStayOnTheAvailablePhase() throws {
        let zone = calendar("Europe/Oslo")
        let config = config(69.65, 18.96)
        for (month, expected) in [(6, DayPhase.day), (12, .night)] {
            let date = zone.date(from: DateComponents(year: 2026, month: month, day: 21, hour: 2))!
            let plan = config.resolvedSchedule(for: Fixtures.tahoe, at: date, calendar: zone)
            #expect(plan.solarDay?.condition == (month == 6 ? .polarDay : .polarNight))
            #expect(plan.solarDay?.sunrises.first == nil)
            #expect(plan.solarDay?.sunsets.first == nil)
            #expect(plan.currentPhase == expected)
            #expect(plan.solarDay?.phases.map(\.phase) == [expected])
            #expect(plan.solarDay?.phases.first?.date == zone.startOfDay(for: date))
            let next = try #require(plan.nextChange)
            #expect(next.date.timeIntervalSince(date) > 86_400)
            #expect(config.resolvedSchedule(for: Fixtures.tahoe, at: next.date, calendar: zone).currentPhase == next.phase)
        }
    }

    @Test func coordinateSourcePreservesFixedTimesAndValidatesSavedCoordinates() throws {
        #expect(SolarCoordinate(latitude: .nan, longitude: 0) == nil)
        #expect(SolarCoordinate(latitude: 0, longitude: 181) == nil)
        let json = #"{"setID":"tahoe","scheduleMode":"manualLocation","manualCoordinate":{"latitude":91,"longitude":0},"schedules":{"tahoe":{"times":{"day":"01:00","night":"02:00"}}}}"#
        var config = try JSONDecoder().decode(Config.self, from: Data(json.utf8))
        #expect(config.manualCoordinate == nil)
        let fixed = config.resolvedSchedule(for: Fixtures.tahoe, at: Fixtures.date(13), calendar: Fixtures.calendar)
        #expect(fixed.currentPhase == .night)
        #expect(fixed.solarDay == nil)
        config.systemCoordinate = SolarCoordinate(latitude: 31.23, longitude: 121.47)
        config.scheduleMode = .systemLocation
        let solar = config.resolvedSchedule(for: Fixtures.tahoe, at: Fixtures.date(13), calendar: Fixtures.calendar)
        #expect(solar.currentPhase == .day)
        #expect(solar.solarDay != nil)
        #expect(config.schedule(for: Fixtures.tahoe).times == [.day: TimeOfDay(hour: 1), .night: TimeOfDay(hour: 2)])
        #expect(try JSONDecoder().decode(Config.self, from: JSONEncoder().encode(config)) == config)
    }

    @Test func customScheduleFollowsCurrentlyAssignedPhases() throws {
        let catalog = try Manifest.catalog(from: Fixtures.manifest)
        let saved = Schedule([.morning: TimeOfDay(hour: 5), .night: TimeOfDay(hour: 22)])
        var config = Config(setID: AerialSet.customID, schedules: [AerialSet.customID: saved])
        config.customAssignments = [.day: "MAC", .night: "SO-CLOUDS"]
        let set = try #require(catalog.customSet(assignments: config.customAssignments, name: "Custom"))
        #expect(config.schedule(for: set).times == [.day: TimeOfDay(hour: 6), .night: TimeOfDay(hour: 22)])
        config.manualCoordinate = SolarCoordinate(latitude: 31.23, longitude: 121.47)
        config.scheduleMode = .manualLocation
        let solar = config.resolvedSchedule(for: set, at: Fixtures.date(13), calendar: Fixtures.calendar)
        let sunset = try #require(solar.solarDay?.sunsets.first)
        #expect(solar.nextChange?.date == sunset)
        #expect(solar.nextChange?.phase == .night)
    }
}
