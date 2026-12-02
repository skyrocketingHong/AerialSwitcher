import CoreLocation
import Testing
@testable import AerialCore
@testable import AerialSwitcher

final class LocationManagerStub: CLLocationManager {
    var permission = CLAuthorizationStatus.authorizedAlways
    private(set) var authorizationRequests = 0
    private(set) var locationRequests = 0
    private(set) var cancellations = 0
    private weak var testDelegate: CLLocationManagerDelegate?

    override var delegate: CLLocationManagerDelegate? {
        get { testDelegate }
        set { testDelegate = newValue }
    }
    override var authorizationStatus: CLAuthorizationStatus { permission }
    override func requestWhenInUseAuthorization() { authorizationRequests += 1 }
    override func requestLocation() { locationRequests += 1 }
    override func stopUpdatingLocation() { cancellations += 1 }
}

@MainActor
@Suite struct SystemLocationTests {
    @Test func coalescesRequestsAcrossAuthorizationAndDoesNotRestartAfterAFix() {
        let manager = LocationManagerStub()
        manager.permission = .notDetermined
        let location = SystemLocation { manager }
        var updates: [SolarCoordinate?] = []
        location.didLocate = { updates.append($0) }

        location.request()
        location.request()
        location.locationManagerDidChangeAuthorization(manager)
        #expect(manager.authorizationRequests == 1)
        #expect(manager.locationRequests == 0)

        manager.permission = .authorizedAlways
        location.locationManagerDidChangeAuthorization(manager)
        location.request()
        #expect(manager.locationRequests == 1)
        let fix = CLLocation(latitude: 31, longitude: 121)
        location.locationManager(manager, didUpdateLocations: [fix])
        location.locationManagerDidChangeAuthorization(manager)
        location.locationManager(manager, didUpdateLocations: [fix])
        #expect(location.status == .available)
        #expect(updates == [SolarCoordinate(latitude: 31, longitude: 121)])
        #expect(manager.locationRequests == 1)

        manager.permission = .denied
        location.locationManagerDidChangeAuthorization(manager)
        #expect(location.status == .denied)
        #expect(updates.count == 2 && updates[1] == nil)
        manager.permission = .authorizedAlways
        location.locationManagerDidChangeAuthorization(manager)
        #expect(manager.locationRequests == 2)
    }

    @Test func failedAndInvalidFixesAllowRetryAndStoppedManagerCannotDeliver() {
        let first = LocationManagerStub()
        let next = LocationManagerStub()
        var managers = [first, next].makeIterator()
        let location = SystemLocation { managers.next()! }
        var updates: [SolarCoordinate?] = []
        location.didLocate = { updates.append($0) }

        location.request()
        location.locationManager(first, didFailWithError: CLError(.locationUnknown))
        #expect(location.status == .unavailable)
        location.request()
        let invalid = CLLocation(latitude: 91, longitude: 121)
        location.locationManager(first, didUpdateLocations: [invalid])
        #expect(location.status == .unavailable)
        location.request()
        #expect(first.locationRequests == 3)
        location.stop()
        #expect(first.cancellations == 1)
        #expect(first.delegate == nil)
        location.request()
        #expect(next.locationRequests == 1)
        location.locationManager(first, didUpdateLocations: [CLLocation(latitude: 31, longitude: 121)])
        location.locationManager(first, didFailWithError: CLError(.denied))
        #expect(location.status == .locating)
        #expect(updates.isEmpty)
    }
}
