import CoreLocation
import Foundation
import Observation

/// GPS position and compass heading. When-in-use only: prayer times are
/// recomputed whenever the app opens, which is when a traveller looks.
@Observable
final class LocationService: NSObject, CLLocationManagerDelegate {
    private(set) var authorization: CLAuthorizationStatus = .notDetermined
    private(set) var location: CLLocation?
    /// The newest precise fix, only kept up to date between beginPrecise and endPrecise (Qibla near the Kaaba).
    private(set) var spot: CLLocation?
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
    @ObservationIgnored private var precise = false
    /// A good fix came while precise, so the normal one-fix request is answered too.
    @ObservationIgnored private var preciseGotFix = false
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
        guard on else { stopTravelWatching(); return }
        switch manager.authorizationStatus {
        case .notDetermined: manager.requestWhenInUseAuthorization()
        case .authorizedWhenInUse: manager.requestAlwaysAuthorization()
        case .authorizedAlways: startTravelWatching()
        default: break
        }
        #endif
    }

    // MARK: Travel watching

    /// Three cheap ways iOS can wake the app when you arrive somewhere new: a big move (cell towers),
    /// a visit (you stopped somewhere), and a ring around the busy land and ferry border crossings.
    /// The ring is the one that catches a border crossing at once. None of them keep the GPS on.
    private func startTravelWatching() {
        #if !targetEnvironment(macCatalyst)
        manager.startMonitoringSignificantLocationChanges()
        manager.startMonitoringVisits()
        for crossing in Self.borderCrossings {
            let region = CLCircularRegion(center: CLLocationCoordinate2D(latitude: crossing.lat, longitude: crossing.lng),
                                          radius: min(crossing.radius, manager.maximumRegionMonitoringDistance),
                                          identifier: "border.\(crossing.id)")
            region.notifyOnEntry = true
            region.notifyOnExit = true
            manager.startMonitoring(for: region)
        }
        #endif
    }

    private func stopTravelWatching() {
        #if !targetEnvironment(macCatalyst)
        manager.stopMonitoringSignificantLocationChanges()
        manager.stopMonitoringVisits()
        for region in manager.monitoredRegions where region.identifier.hasPrefix("border.") {
            manager.stopMonitoring(for: region)
        }
        #endif
    }

    /// Busy crossings where the country changes within minutes (rough centre points, radius in metres).
    /// A ring that sits a little off still works, it just fires a bit earlier or later.
    private static let borderCrossings: [(id: String, lat: Double, lng: Double, radius: Double)] = [
        ("woodlands-causeway", 1.4535, 103.7675, 1800),
        ("tuas-second-link", 1.3395, 103.6205, 3000),
        ("padang-besar", 6.6600, 100.3200, 1500),
        ("bukit-kayu-hitam", 6.5110, 100.4310, 1500),
        ("batam-centre", 1.1186, 104.0555, 1500),
        ("batam-harbour-bay", 1.1230, 104.0370, 1500),
        ("sekupang", 1.1180, 103.9380, 1500),
    ]

    func refresh() {
        guard isAuthorized else { return }
        manager.startUpdatingLocation()
    }

    /// A brand new fix on request ("Check my location again", pull down to refresh).
    func requestFresh() {
        // While precise fixes are streaming in, one extra request would only stop the stream.
        guard isAuthorized, !precise else { return }
        manager.requestLocation()
    }

    /// Near the Kaaba a few hundred metres matter, so while the Qibla screen is open there the GPS stays on
    /// and follows a person walking. Always paired with endPrecise.
    func beginPrecise() {
        guard !precise else { return }
        precise = true
        preciseGotFix = false
        dropOldSpot()
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = kCLDistanceFilterNone
        if isAuthorized { manager.startUpdatingLocation() }
    }

    func endPrecise() {
        guard precise else { return }
        precise = false
        manager.stopUpdatingLocation()
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        manager.distanceFilter = 500
        // Closed before any good fix came: the rest of the app still waits for its one fix.
        if !preciseGotFix { refresh() }
    }

    /// Called now and then while precise. After two minutes with no fix the person may have walked on,
    /// and an old spot is worse than none.
    func renewPrecise() {
        guard precise else { return }
        if let spot, spot.timestamp.timeIntervalSinceNow < -60, isAuthorized {
            manager.stopUpdatingLocation()
            manager.startUpdatingLocation()
        }
        dropOldSpot()
    }

    /// A new question starts from nothing, so an earlier, sharper fix cannot turn the new ones away.
    func forgetSpot() { spot = nil }

    private func dropOldSpot() {
        if let spot, spot.timestamp.timeIntervalSinceNow < -120 { self.spot = nil }
    }

    private func takeSpot(_ fix: CLLocation) {
        // The first answer is often a saved one from minutes ago.
        guard fix.timestamp.timeIntervalSinceNow > -30 else { return }
        if fix.horizontalAccuracy < 1000 { preciseGotFix = true }
        if let old = spot, !Geo.betterFix(oldAgeSeconds: fix.timestamp.timeIntervalSince(old.timestamp),
                                          oldAccuracy: old.horizontalAccuracy, newAccuracy: fix.horizontalAccuracy,
                                          movedMetres: fix.distance(from: old)) { return }
        spot = fix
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
        if !isAuthorized { spot = nil }
        if following { setFollowing(true) }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last, latest.horizontalAccuracy >= 0 else { return }
        // iOS often hands back its last cached fix first, which can be from
        // another town or country days ago. Alerts are written days ahead with
        // that place's times, so wait for a fresh fix instead.
        if latest.timestamp.timeIntervalSinceNow < -600 { return }
        if precise {
            takeSpot(latest)
            // The rest of the app only needs to hear about a real move, as with the normal distance filter.
            if let location, latest.distance(from: location) < 500 { return }
        }
        // A rough cell tower guess can land across a border (Pasir Ris read as
        // Johor). Wait for a better one, unless the user chose approximate location.
        if latest.horizontalAccuracy > 3000 && manager.accuracyAuthorization == .fullAccuracy {
            // When iOS woke the app for a big move (Follow me when I travel), this may be the only
            // signal it sends for a border crossing. Ask once for a better fix instead of losing it.
            if following && !retryingRoughFix && !precise {
                EventLog.record(.wakeRoughFix)
                retryingRoughFix = true
                manager.requestLocation()
            }
            return
        }
        retryingRoughFix = false
        if following { EventLog.record(.wakeBigMove) }
        // Tell the app first, so it notes which country it was in before the screen reacts to the new place.
        if let onFix {
            if Thread.isMainThread { MainActor.assumeIsolated { onFix(latest) } }
            else { Task { @MainActor in onFix(latest) } }
        }
        location = latest
        // One good fix is enough for prayer times; stop to save battery.
        if latest.horizontalAccuracy < 1000, !precise { manager.stopUpdatingLocation() }
    }

    /// You stopped somewhere new. Treated like a normal fix (the usual freshness and country checks apply).
    func locationManager(_ manager: CLLocationManager, didVisit visit: CLVisit) {
        guard following, visit.horizontalAccuracy >= 0 else { return }
        EventLog.record(.wakeVisit)
        let when = visit.arrivalDate == .distantPast ? Date() : visit.arrivalDate
        let fix = CLLocation(coordinate: visit.coordinate, altitude: 0, horizontalAccuracy: visit.horizontalAccuracy,
                             verticalAccuracy: -1, timestamp: max(when, Date().addingTimeInterval(-60)))
        guard visit.horizontalAccuracy <= 3000 else { manager.requestLocation(); return }
        if let onFix {
            if Thread.isMainThread { MainActor.assumeIsolated { onFix(fix) } }
            else { Task { @MainActor in onFix(fix) } }
        }
    }

    /// Crossed a ring around a border crossing: ask for one fresh fix, which the normal path turns into a place.
    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) { requestBorderFix(region) }
    func locationManager(_ manager: CLLocationManager, didExitRegion region: CLRegion) { requestBorderFix(region) }

    private func requestBorderFix(_ region: CLRegion) {
        guard following, region.identifier.hasPrefix("border.") else { return }
        EventLog.record(.wakeBorderRing)
        manager.requestLocation()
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
