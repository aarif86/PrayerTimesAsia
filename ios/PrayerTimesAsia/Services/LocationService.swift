import CoreLocation
import Foundation
import Observation

/// GPS position and compass heading. When-in-use only: prayer times are
/// recomputed whenever the app opens, which is when a traveller looks.
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    private(set) var location: CLLocation?
    /// Degrees clockwise from true north (magnetic if true north is unavailable).
    private(set) var heading: Double?
    /// Negative means invalid; large values mean the compass needs calibrating.
    private(set) var headingAccuracy: Double = -1

    var headingAvailable: Bool { CLLocationManager.headingAvailable() }
    var isAuthorized: Bool { authorization == .authorizedWhenInUse || authorization == .authorizedAlways }
    var isDenied: Bool { authorization == .denied || authorization == .restricted }

    /// Called with each good fix, also when iOS woke the app in the background (Follow me when I travel).
    @ObservationIgnored var onFix: (@MainActor (CLLocation) -> Void)?
    /// Follow me when I travel is on: watch for big moves, which needs "Always" location.
    private(set) var following = false
    var hasAlways: Bool { authorization == .authorizedAlways }
    @ObservationIgnored private let manager = CLLocationManager()
    @ObservationIgnored private var headingClients = 0
    /// One extra fresh-fix request after a rough background fix, so it cannot loop.
    @ObservationIgnored private var retryingRoughFix = false

    override init() {
        super.init()
        authorization = manager.authorizationStatus
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 500
        manager.headingFilter = 1
    }

    func requestPermission() {
        manager.requestWhenInUseAuthorization()
    }

    /// Switches "Follow me when I travel" on or off. iOS only watches for big moves (about 500 m
    /// or a new cell tower area) and wakes the app for a moment, so battery use is tiny.
    func setFollowing(_ on: Bool) {
        following = on
        #if !targetEnvironment(macCatalyst)
        guard on else { manager.stopMonitoringSignificantLocationChanges(); return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse: manager.requestAlwaysAuthorization()
        case .authorizedAlways: manager.startMonitoringSignificantLocationChanges()
        default: break
        }
        #endif
    }

    func refresh() {
        guard isAuthorized else { return }
        manager.startUpdatingLocation()
    }

    /// A brand new fix on request ("Check my location again", pull down to refresh).
    func requestFresh() {
        guard isAuthorized else { return }
        manager.requestLocation()
    }

    func beginHeading() {
        headingClients += 1
        if headingClients == 1, headingAvailable { manager.startUpdatingHeading() }
    }

    func endHeading() {
        headingClients = max(0, headingClients - 1)
        if headingClients == 0 { manager.stopUpdatingHeading() }
    }

    // MARK: CLLocationManagerDelegate

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if isAuthorized { manager.startUpdatingLocation() }
        if following { setFollowing(true) }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last, latest.horizontalAccuracy >= 0 else { return }
        // iOS often hands back its last cached fix first, which can be from
        // another town or country days ago. Alerts are written days ahead with
        // that place's times, so wait for a fresh fix instead.
        if latest.timestamp.timeIntervalSinceNow < -600 { return }
        // A rough cell tower guess can land across a border (Pasir Ris read as
        // Johor). Wait for a better one, unless the user chose approximate location.
        if latest.horizontalAccuracy > 3000 && manager.accuracyAuthorization == .fullAccuracy {
            // When iOS woke the app for a big move (Follow me when I travel), this may be the only
            // signal it sends for a border crossing. Ask once for a better fix instead of losing it.
            if following && !retryingRoughFix {
                retryingRoughFix = true
                manager.requestLocation()
            }
            return
        }
        retryingRoughFix = false
        location = latest
        if let onFix { Task { @MainActor in onFix(latest) } }
        // One good fix is enough for prayer times; stop to save battery.
        if latest.horizontalAccuracy < 1000 { manager.stopUpdatingLocation() }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        heading = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        headingAccuracy = newHeading.headingAccuracy
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        // Transient (no fix yet) - keep the last known location. Allow a later rough fix to retry.
        retryingRoughFix = false
    }

    func locationManagerShouldDisplayHeadingCalibration(_ manager: CLLocationManager) -> Bool { true }
}
