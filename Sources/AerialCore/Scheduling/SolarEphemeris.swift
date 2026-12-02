import Foundation

public struct SolarCoordinate: Codable, Equatable, Sendable {
    public let latitude: Double
    public let longitude: Double

    public init?(latitude: Double, longitude: Double) {
        guard (-90...90).contains(latitude), (-180...180).contains(longitude) else { return nil }
        self.latitude = latitude
        self.longitude = longitude
    }

    public init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let latitude = try values.decode(Double.self, forKey: .latitude)
        let longitude = try values.decode(Double.self, forKey: .longitude)
        guard let coordinate = Self(latitude: latitude, longitude: longitude) else {
            throw DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath, debugDescription: "Invalid coordinates"))
        }
        self = coordinate
    }
}

/// Low-precision apparent solar position, following the US Naval Observatory's
/// https://aa.usno.navy.mil/faq/sun_approx . Times are absolute, including at the date line.
struct SolarEphemeris {
    struct Cycle {
        let noon: Date
        let midnightAfter: Date
        let sunrise: Date?
        let sunset: Date?
        let daylightAtNoon: Bool
    }

    let coordinate: SolarCoordinate
    private let radians = Double.pi / 180

    /// Index in local mean solar time, independent of the Mac's time zone.
    func cycleIndex(at date: Date) -> Int {
        Int(floor((date.timeIntervalSince1970 + coordinate.longitude * 240) / 86_400))
    }

    func cycle(_ index: Int) -> Cycle {
        let meanMidnight = Double(index) * 86_400 - coordinate.longitude * 240
        func apparentTime(offset: Double) -> Date {
            let meanTime = meanMidnight + offset
            return Date(timeIntervalSince1970: meanTime - position(at: meanTime).equationOfTime * 240)
        }
        let start = apparentTime(offset: 0)
        let noon = apparentTime(offset: 43_200)
        let end = apparentTime(offset: 86_400)
        let startIsLight = isDaylight(at: start)
        let noonIsLight = isDaylight(at: noon)
        let endIsLight = isDaylight(at: end)

        // At a pole the seasonal crossing can have either direction in either half-cycle.
        var rise: Date?
        var set: Date?
        for (lower, upper, wasLight, isLight) in [(start, noon, startIsLight, noonIsLight), (noon, end, noonIsLight, endIsLight)] where wasLight != isLight {
            var low = lower
            var high = upper
            while high.timeIntervalSince(low) > 1 {
                let middle = low.addingTimeInterval(high.timeIntervalSince(low) / 2)
                if isDaylight(at: middle) == wasLight { low = middle } else { high = middle }
            }
            if isLight { rise = high } else { set = high }
        }
        return Cycle(noon: noon, midnightAfter: end, sunrise: rise, sunset: set, daylightAtNoon: noonIsLight)
    }

    func isDaylight(at date: Date) -> Bool {
        let seconds = date.timeIntervalSince1970
        let sun = position(at: seconds)
        let utcAngle = seconds.truncatingRemainder(dividingBy: 86_400) / 240
        let hourAngle = (utcAngle + coordinate.longitude + sun.equationOfTime - 180) * radians
        let latitude = coordinate.latitude * radians
        let sineAltitude = sin(latitude) * sin(sun.declination) + cos(latitude) * cos(sun.declination) * cos(hourAngle)
        // Upper limb at the apparent horizon, including standard atmospheric refraction.
        return sineAltitude >= sin(-0.833 * radians)
    }

    private func position(at seconds: Double) -> (declination: Double, equationOfTime: Double) {
        let daysSinceJ2000 = seconds / 86_400 - 10_957.5
        let meanLongitude = (280.460 + 0.9856474 * daysSinceJ2000).truncatingRemainder(dividingBy: 360)
        let anomaly = (357.528 + 0.9856003 * daysSinceJ2000) * radians
        let ecliptic = (meanLongitude + 1.915 * sin(anomaly) + 0.020 * sin(2 * anomaly)) * radians
        let obliquity = (23.439 - 0.0000004 * daysSinceJ2000) * radians
        let ascension = atan2(cos(obliquity) * sin(ecliptic), cos(ecliptic)) / radians
        let declination = asin(sin(obliquity) * sin(ecliptic))
        let difference = (meanLongitude - ascension).remainder(dividingBy: 360)
        return (declination, difference)
    }
}
