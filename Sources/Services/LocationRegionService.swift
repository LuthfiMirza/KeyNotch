import CoreLocation

/// One-shot "which regency or city am I in". No tracking: every call asks for a single fix and stops.
/// A Mac has no GPS, so the fix comes from nearby Wi-Fi.
final class LocationRegionService: NSObject, CLLocationManagerDelegate {
    enum Result {
        /// Names to try against the region list, most specific first
        case found([String])
        case denied
        case unavailable
    }

    private lazy var manager: CLLocationManager = {
        let m = CLLocationManager()
        m.delegate = self
        m.desiredAccuracy = kCLLocationAccuracyKilometer
        return m
    }()
    private var pending: ((Result) -> Void)?

    /// Main queue only. A request made while one is running is ignored.
    func detect(_ done: @escaping (Result) -> Void) {
        guard pending == nil else { return }
        pending = done
        switch manager.authorizationStatus {
        case .denied, .restricted: finish(.denied)
        case .notDetermined: manager.requestWhenInUseAuthorization()
        default: manager.requestLocation()
        }
    }

    private func finish(_ result: Result) {
        let done = pending
        pending = nil
        done?(result)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard pending != nil else { return }
        switch manager.authorizationStatus {
        case .notDetermined: break
        case .denied, .restricted: finish(.denied)
        default: manager.requestLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard pending != nil, let location = locations.last else { return }
        CLGeocoder().reverseGeocodeLocation(location, preferredLocale: Locale(identifier: "id_ID")) { [weak self] marks, _ in
            DispatchQueue.main.async {
                guard let mark = marks?.first, mark.isoCountryCode == "ID" else {
                    self?.finish(.unavailable)
                    return
                }
                self?.finish(.found([mark.subAdministrativeArea, mark.locality].compactMap { $0 }))
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        finish((error as? CLError)?.code == .denied ? .denied : .unavailable)
    }
}
