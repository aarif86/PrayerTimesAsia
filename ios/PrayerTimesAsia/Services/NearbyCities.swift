import Foundation

/// The nearest few built-in cities to a spot, closest first, so a wrong guess is one tap to fix.
/// Works offline. The time zone is taken from where the phone is, which is right for a city this close.
enum NearbyCities {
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
