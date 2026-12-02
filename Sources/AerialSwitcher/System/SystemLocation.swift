import AerialCore
import CoreLocation
import Observation

/// Core Location delivers callbacks on the main run loop where this manager is created.
@MainActor @Observable
final class SystemLocation: NSObject, @preconcurrency CLLocationManagerDelegate {
    enum Status { case idle, locating, available, denied, unavailable }

    private(set) var status = Status.idle
    private let makeManager: () -> CLLocationManager
    private var manager: CLLocationManager?
    private var authorization: CLAuthorizationStatus?
    var didLocate: ((SolarCoordinate?) -> Void)?

    init(makeManager: @escaping () -> CLLocationManager = { CLLocationManager() }) {
        self.makeManager = makeManager
        super.init()
    }

    func request() {
        guard status != .locating else { return }
        let manager = self.manager ?? makeManager()
        if self.manager == nil {
            self.manager = manager
            manager.desiredAccuracy = kCLLocationAccuracyKilometer
            manager.delegate = self
        }
        updateAuthorization(manager)
    }

    func stop() {
        manager?.stopUpdatingLocation()
        manager?.delegate = nil
        manager = nil
        authorization = nil
        status = .idle
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager === self.manager, manager.authorizationStatus != authorization else { return }
        updateAuthorization(manager)
    }

    private func updateAuthorization(_ manager: CLLocationManager) {
        let permission = manager.authorizationStatus
        authorization = permission
        switch permission {
        case .notDetermined:
            status = .locating
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways:
            status = .locating
            manager.requestLocation()
        case .denied, .restricted:
            guard status != .denied else { return }
            manager.stopUpdatingLocation()
            status = .denied
            didLocate?(nil)
        @unknown default:
            manager.stopUpdatingLocation()
            status = .unavailable
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard manager === self.manager, status == .locating, authorization == .authorizedAlways else { return }
        for fix in locations.reversed() where fix.horizontalAccuracy >= 0 {
            if let coordinate = SolarCoordinate(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude) {
                status = .available
                didLocate?(coordinate)
                return
            }
        }
        status = .unavailable
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard manager === self.manager, status == .locating else { return }
        if (error as? CLError)?.code == .denied {
            authorization = .denied
            status = .denied
            didLocate?(nil)
        } else {
            status = .unavailable
        }
    }
}
