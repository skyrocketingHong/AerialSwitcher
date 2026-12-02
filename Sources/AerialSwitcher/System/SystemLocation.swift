import AerialCore
import CoreLocation
import Observation

/// Core Location delivers callbacks on the main run loop where this manager is created.
@MainActor @Observable
final class SystemLocation: NSObject, @preconcurrency CLLocationManagerDelegate {
    enum Status { case idle, locating, available, denied, unavailable }

    private(set) var status = Status.idle
    private var manager: CLLocationManager?
    var didLocate: ((SolarCoordinate?) -> Void)?

    func start() {
        if let manager {
            updateAuthorization(manager)
            return
        }
        let manager = CLLocationManager()
        self.manager = manager
        manager.desiredAccuracy = kCLLocationAccuracyKilometer
        manager.distanceFilter = 5_000
        manager.delegate = self
        updateAuthorization(manager)
    }

    func stop() {
        manager?.stopUpdatingLocation()
        manager?.delegate = nil
        manager = nil
        status = .idle
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard manager === self.manager else { return }
        updateAuthorization(manager)
    }

    private func updateAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .notDetermined:
            guard status != .locating else { return }
            status = .locating
            manager.requestWhenInUseAuthorization()
        case .authorizedAlways:
            if status != .available { status = .locating }
            manager.startUpdatingLocation()
        case .denied, .restricted:
            manager.stopUpdatingLocation()
            status = .denied
            didLocate?(nil)
        @unknown default:
            status = .unavailable
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard manager === self.manager,
              let fix = locations.last(where: { $0.horizontalAccuracy >= 0 }),
              let coordinate = SolarCoordinate(latitude: fix.coordinate.latitude, longitude: fix.coordinate.longitude)
        else { return }
        status = .available
        didLocate?(coordinate)
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard manager === self.manager else { return }
        if (error as? CLError)?.code == .denied {
            status = .denied
            didLocate?(nil)
        } else {
            status = .unavailable
        }
    }
}
