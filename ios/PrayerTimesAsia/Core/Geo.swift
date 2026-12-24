import Foundation

enum Geo {
    static let kaaba = Coordinates(latitude: 21.422487, longitude: 39.826206)
    static let earthRadiusKm = 6371.0088

    /// Initial great-circle bearing from `from` to the Kaaba, degrees clockwise from true north.
    static func qiblaBearing(from: Coordinates) -> Double {
        bearing(from: from, to: kaaba)
    }

    static func bearing(from a: Coordinates, to b: Coordinates) -> Double {
        let φ1 = a.latitude * .pi / 180, φ2 = b.latitude * .pi / 180
        let Δλ = (b.longitude - a.longitude) * .pi / 180
        let y = sin(Δλ) * cos(φ2)
        let x = cos(φ1) * sin(φ2) - sin(φ1) * cos(φ2) * cos(Δλ)
        return Astro.fix(atan2(y, x) * 180 / .pi, 360)
    }

    /// Haversine distance in kilometres.
    static func distanceKm(_ a: Coordinates, _ b: Coordinates) -> Double {
        let φ1 = a.latitude * .pi / 180, φ2 = b.latitude * .pi / 180
        let dφ = φ2 - φ1
        let dλ = (b.longitude - a.longitude) * .pi / 180
        let h = sin(dφ / 2) * sin(dφ / 2) + cos(φ1) * cos(φ2) * sin(dλ / 2) * sin(dλ / 2)
        return 2 * earthRadiusKm * asin(min(1, sqrt(h)))
    }

    /// Inside this many km of the Kaaba a phone cannot point at it: location and compass errors are as big as the distance.
    static let haramCloseKm = 0.4
    /// Out to here the arrow still shows, with a note that it is less exact.
    static let haramNearKm = 2.0

    /// How far off a place may be when it is not a live fix: picked by hand ("Makkah" in the list is the Kaaba itself) or saved earlier.
    static let notLiveMetres = 2000.0

    enum QiblaZone { case haram, unsure, near, far }

    /// How the Qibla screen treats a distance to the Kaaba: no arrow, "not sure where you are", arrow with a note,
    /// or the normal compass. When the location may be further off than the Kaaba is away, any direction is possible,
    /// so there is no arrow either. The same goes for a fix rougher than the Haram ring.
    static func qiblaZone(km: Double, accuracyMetres: Double = 0) -> QiblaZone {
        if km < haramCloseKm && accuracyMetres <= haramCloseKm * 1000 { return .haram }
        if accuracyMetres >= km * 1000 { return .unsure }
        // Further out the note also shows while the fix is rough enough to turn the arrow by about 15 degrees.
        return km < haramNearKm || accuracyMetres > km * 250 ? .near : .far
    }

    /// Should a new fix replace the last one? A phone mixes good GPS fixes with rough Wi-Fi or cell ones.
    /// A clearly rougher fix that still agrees with a recent good one tells us nothing new.
    static func betterFix(oldAgeSeconds: Double, oldAccuracy: Double, newAccuracy: Double, movedMetres: Double) -> Bool {
        if oldAgeSeconds > 120 || newAccuracy <= max(50, oldAccuracy * 2) { return true }
        return movedMetres > oldAccuracy + newAccuracy
    }

    /// Metres to show for a short distance, in steps of 10 (never 0).
    static func nearMetres(km: Double) -> Int { max(10, Int((km * 100).rounded()) * 10) }

    /// "NW", "WNW"... for the compass caption.
    static func compassPoint(_ degrees: Double) -> String {
        let points = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE",
                      "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        return points[Int((Astro.fix(degrees, 360) + 11.25) / 22.5) % 16]
    }

    /// Signed smallest difference a - b in (-180, 180].
    static func angleDelta(_ a: Double, _ b: Double) -> Double {
        var d = Astro.fix(a - b, 360)
        if d > 180 { d -= 360 }
        return d
    }
}
