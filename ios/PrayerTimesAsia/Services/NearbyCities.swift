import Foundation

/// The nearest few built-in cities to a spot, closest first, so a wrong guess is one tap to fix.
/// Works offline. The time zone is taken from where the phone is, which is right for a city this close.
enum NearbyCities {
    /// The town to show while the name of this exact spot is not known yet (no signal after a border, or iPhone
    /// stopped the app first): the nearest built-in one in the same country. Nil when none is close.
    static func townName(for here: Place) -> String? {
        guard let code = here.countryCode else { return nil }
        return NearbyCitiesData.rows.filter { $0.2 == code }
            .map { (name: $0.0, km: Geo.distanceKm(here.coordinates, Coordinates(latitude: $0.3, longitude: $0.4))) }
            .filter { $0.km <= 25 }
            .min { $0.km < $1.km }?.name
    }

    static func nearest(to here: Place, count: Int = 3) -> [(place: Place, km: Double)] {
        let rows = NearbyCitiesData.rows
            .map { row -> (row: (String, String, String, Double, Double), km: Double) in
                (row, Geo.distanceKm(here.coordinates, Coordinates(latitude: row.3, longitude: row.4)))
            }
            .sorted { $0.km < $1.km }
            .prefix(count)
        return rows.map { item in
            let r = item.row
            let place = Place(name: r.0, region: r.1, countryCode: r.2,
                              countryName: AsiaRegions.profile(for: r.2)?.name,
                              timeZoneID: here.timeZoneID,
                              coordinates: Coordinates(latitude: r.3, longitude: r.4))
            return (place, item.km)
        }
    }
}
