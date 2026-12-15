import MapKit
import SwiftUI

/// City search for planning a trip or when GPS is off. Uses Apple's on-device
/// MapKit search, so no third-party service ever sees what you look up.
@MainActor
@Observable
final class PlaceSearch: NSObject, MKLocalSearchCompleterDelegate {
    var query = ""
    private(set) var results: [MKLocalSearchCompletion] = []
    @ObservationIgnored private let completer = MKLocalSearchCompleter()

    override init() {
        super.init()
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func update() {
        if query.isEmpty { results = [] } else { completer.queryFragment = query }
    }

    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        let found = completer.results
        Task { @MainActor in self.results = found }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in self.results = [] }
    }

    func resolve(_ completion: MKLocalSearchCompletion) async -> Place? {
        let search = MKLocalSearch(request: MKLocalSearch.Request(completion: completion))
        guard let item = try? await search.start().mapItems.first else { return nil }
        let mark = item.placemark
        let code = mark.isoCountryCode
        let tz = item.timeZone
            ?? AsiaRegions.timeZoneID(forCountry: code).flatMap(TimeZone.init(identifier:))
            ?? .current
        return Place(
            name: completion.title.components(separatedBy: ",").first ?? completion.title,
            region: mark.administrativeArea,
            countryCode: code,
            countryName: AsiaRegions.profile(for: code)?.name ?? mark.country,
            timeZoneID: tz.identifier,
            coordinates: Coordinates(latitude: mark.coordinate.latitude, longitude: mark.coordinate.longitude),
            district: mark.subAdministrativeArea)
    }
}

struct PlacesView: View {
    /// What the picked place is for: where to show times, or where home is.
    enum Purpose { case location, home }
    var purpose: Purpose = .location
    /// When set, the picked place goes here and nothing else changes (the flight planner's destination).
    var onPick: ((Place) -> Void)? = nil

    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var search = PlaceSearch()
    @State private var resolving = false
    @State private var pickingHome = false
    @State private var showPlan = false

    var body: some View {
        @Bindable var search = search
        NavigationStack {
            List {
                if search.query.isEmpty, onPick != nil {
                    Section { Text(W("flight.searchHint")).font(.footnote).foregroundStyle(.secondary) }
                } else if search.query.isEmpty, purpose == .home {
                    homeSuggestions
                } else if search.query.isEmpty {
                    Section {
                        Button {
                            model.useGPS()
                            dismiss()
                        } label: {
                            Label {
                                VStack(alignment: .leading) {
                                    Text(W("places.current"))
                                    if let gps = model.gpsPlace { Text(gps.name).font(.caption).foregroundStyle(.secondary) }
                                }
                            } icon: { Image(systemName: "location.fill") }
                        }
                        .badge(model.prefs.useGPS ? Text(W("common.on")) : nil)
                        // Checking the location again belongs with the current location, not with the nearest cities.
                        if !model.location.isDenied {
                            Button { model.recheckLocation() } label: {
                                Label(W("places.checkAgain"), systemImage: "arrow.clockwise")
                                    .frame(minHeight: 44, alignment: .leading)
                            }
                        }
                    }
                    homeAndTravel
                    if !model.location.isDenied, let here = model.gpsPlace {
                        Section {
                            ForEach(Array(NearbyCities.nearest(to: here).enumerated()), id: \.offset) { _, item in
                                Button { pick(item.place) } label: {
                                    HStack {
                                        placeRow(item.place)
                                        Text(W("places.kmAway", ["km": max(1, Int(item.km.rounded()))]))
                                            .font(.caption).foregroundStyle(.secondary)
                                    }
                                    .frame(minHeight: 44)
                                }
                            }
                        } header: {
                            Text(W("places.nearby"))
                        }
                    }
                    if !model.prefs.useGPS {
                        Section {
                            Text(W("places.autoOff")).font(.footnote).foregroundStyle(.secondary)
                            Button(W("places.autoOffSwitch")) { model.useGPS(); dismiss() }
                                .frame(minHeight: 44, alignment: .leading)
                        }
                    }
                    if !model.prefs.savedPlaces.isEmpty {
                        Section(W("places.saved")) {
                            ForEach(model.prefs.savedPlaces) { place in
                                Button { pick(place) } label: { placeRow(place) }
                            }
                            .onDelete { model.prefs.savedPlaces.remove(atOffsets: $0) }
                        }
                    }
                    Section {
                        Text(W("phone.searchCity"))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                } else {
                    ForEach(search.results, id: \.self) { completion in
                        Button {
                            Task {
                                resolving = true
                                if let place = await search.resolve(completion) { pick(place) }
                                resolving = false
                            }
                        } label: {
                            VStack(alignment: .leading) {
                                Text(completion.title)
                                if !completion.subtitle.isEmpty {
                                    Text(completion.subtitle).font(.caption).foregroundStyle(.secondary)
                                }
                            }
                        }
                    }
                }
            }
            .tint(Theme.calm)
            .overlay { if resolving { ProgressView() } }
            .sheet(isPresented: $pickingHome) { PlacesView(purpose: .home) }
            .sheet(isPresented: $showPlan) { JourneyView() }
            .searchable(text: $search.query, placement: .navigationBarDrawer(displayMode: .always), prompt: W("phone.cityOrPlace"))
            .onChange(of: search.query) { search.update() }
            .navigationTitle(onPick != nil ? W("flight.to") : (purpose == .home ? W("places.whereHome") : W("settings.location")))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } }
            }
        }
    }

    /// Home and Musafir mode, right here in the Location sheet so they are not buried in Settings.
    @ViewBuilder
    private var homeAndTravel: some View {
        let home = model.prefs.home
        Section {
            HStack(spacing: 12) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("journey.home"))
                        Text(home.map { "\($0.profile.flag) \($0.name)" } ?? W("settings.notSet"))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                } icon: { Image(systemName: "house.fill") }
                Spacer(minLength: 8)
                Button { pickingHome = true } label: {
                    Text(home == nil ? W("journey.setHomeButton") : W("journey.changeHome")).font(.subheadline.weight(.semibold))
                }
                .buttonStyle(.bordered)
                .frame(minHeight: 44)
            }
            if home != nil, !model.prefs.homeConfirmed {
                HomeQuestionCard()
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Toggle(isOn: Binding(get: { model.prefs.musafirEnabled }, set: { model.prefs.musafirEnabled = $0 })) {
                Label {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("settings.musafirMode"))
                        Text(W("settings.musafirModeSub")).font(.caption).foregroundStyle(.secondary)
                    }
                } icon: { Image("Tab-journey").resizable().scaledToFit().frame(width: 20, height: 20) }
            }
            .disabled(home == nil)
            .frame(minHeight: 44)
            if home == nil {
                Text(W("home.needHome")).font(.footnote).foregroundStyle(.secondary)
            } else if let status = model.musafirStatus, let check = Musafir.distanceCheck(for: status, rules: model.musafirRules) {
                Text(check.text).font(.footnote).foregroundStyle(.secondary)
            }
            if home != nil {
                Button { showPlan = true } label: {
                    HStack {
                        Label(W("settings.myJourneys"), systemImage: "clock")
                        Spacer()
                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                    }
                    .frame(minHeight: 44)
                }
            }
            FollowTravelRows()
        } header: {
            Text(W("home.homeAndTravel"))
        }
    }

    private func placeRow(_ place: Place) -> some View {
        HStack {
            Text(place.isInAsia ? place.profile.flag : "🌏")
            VStack(alignment: .leading) {
                Text(place.name)
                if !place.subtitle.isEmpty { Text(place.subtitle).font(.caption).foregroundStyle(.secondary) }
            }
            Spacer()
            let picked = purpose == .home
                ? model.prefs.home?.isNear(place) == true
                : (!model.prefs.useGPS && model.prefs.manualPlace?.isNear(place) == true)
            if picked {
                Image(systemName: "checkmark").foregroundStyle(.tint)
            }
        }
    }

    /// For home: where you are now, your saved places, and a note on why it matters.
    @ViewBuilder
    private var homeSuggestions: some View {
        if let here = model.gpsPlace ?? model.activePlace {
            Section {
                Button { pick(here) } label: {
                    Label {
                        VStack(alignment: .leading) {
                            Text(W("places.whereNow"))
                            Text(here.name + (here.countryName.map { ", \($0)" } ?? "")).font(.caption).foregroundStyle(.secondary)
                        }
                    } icon: { Image(systemName: "location.fill") }
                }
            }
        }
        let saved = model.prefs.savedPlaces.filter { $0.name != "Current location" }
        if !saved.isEmpty {
            Section(W("places.saved")) {
                ForEach(saved) { place in
                    Button { pick(place) } label: { placeRow(place) }
                }
            }
        }
        Section {
            Text(W("places.homeHelp"))
                .font(.footnote).foregroundStyle(.secondary)
        }
    }

    private func pick(_ place: Place) {
        if let onPick { onPick(place); dismiss(); return }
        switch purpose {
        case .location: model.choose(manual: place)
        case .home: model.setHome(place)
        }
        dismiss()
    }
}
