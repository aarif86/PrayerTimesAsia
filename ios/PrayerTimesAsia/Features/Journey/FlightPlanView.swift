import SwiftUI

/// "Plan my flight prayers". The person types where they fly from and to and the two times.
/// Nothing is saved, sent or read from a ticket. General guidance, not a fatwa.
struct FlightPlanView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var from: Place?
    @State private var to: Place?
    @State private var departs = Date()
    @State private var arrives = Date().addingTimeInterval(3 * 3600)
    @State private var pickingTo = false
    @State private var rows: [FlightPlan.Row]?
    @State private var showQibla = false

    private var fromPlace: Place? { from ?? model.activePlace }

    var body: some View {
        NavigationStack {
            ZStack {
                SkyNow()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(W("flight.title")).font(Theme.screenTitle).accessibilityAddTraits(.isHeader).padding(.top, 8)
                        formCard
                        if let rows { resultCard(rows) }
                        Text(W("journey.notFatwa")).font(.caption).opacity(0.7)
                    }
                    .padding(.horizontal, Theme.gutter).padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
            }
            .foregroundStyle(.primary)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
            .sheet(isPresented: $pickingTo) { PlacesView(purpose: .location, onPick: { to = $0; rows = nil }) }
            .sheet(isPresented: $showQibla) {
                if let a = fromPlace, let b = to {
                    PlaneQiblaView(from: a.coordinates, to: b.coordinates, departs: departs, arrives: arrives)
                }
            }
        }
    }

    private var formCard: some View {
        GlassCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text(W("flight.from")).font(.subheadline.weight(.semibold))
                    Spacer()
                    Text(fromPlace?.name ?? "").font(.body)
                }
                Button { pickingTo = true } label: {
                    HStack {
                        Text(W("flight.to")).font(.subheadline.weight(.semibold))
                        Spacer()
                        Text(to?.name ?? W("flight.chooseTo")).font(.body).opacity(to == nil ? 0.6 : 1)
                        Image(systemName: "chevron.right").font(.footnote).opacity(0.5)
                    }
                }
                .buttonStyle(.plain)
                if let a = fromPlace {
                    DatePicker(W("flight.leaves"), selection: $departs)
                        .environment(\.timeZone, a.timeZone)
                        .onChange(of: departs) { rows = nil }
                }
                if let b = to {
                    DatePicker(W("flight.arrives"), selection: $arrives)
                        .environment(\.timeZone, b.timeZone)
                        .onChange(of: arrives) { rows = nil }
                }
                if arrives <= departs, to != nil {
                    Text(W("flight.badTimes")).font(.footnote).foregroundStyle(.red)
                }
                Text(W("flight.privacy")).font(.footnote).opacity(0.7)
                Button(W("flight.show")) { compute() }
                    .buttonStyle(.borderedProminent).tint(.orange)
                    .disabled(fromPlace == nil || to == nil || arrives <= departs)
            }
        }
    }

    private func compute() {
        guard let a = fromPlace, let b = to else { return }
        rows = FlightPlan.rows(from: a, to: b, departs: departs, arrives: arrives)
    }

    private func resultCard(_ rows: [FlightPlan.Row]) -> some View {
        GlassCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                Text(W("flight.planTitle")).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
                if rows.isEmpty { Text(W("flight.empty")).font(.body) }
                ForEach(rows) { row in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(row.prayer.name(model.naming)).font(.headline)
                        Text(W("flight.windowAt", ["start": time(row.start, row.place), "end": time(row.end, row.place), "city": row.place.name]))
                            .font(.subheadline)
                        Text(W(key(row.advice))).font(.footnote).opacity(0.85)
                    }
                    .accessibilityElement(children: .combine)
                }
                Divider()
                Text(W("flight.onPlaneHelp")).font(.footnote)
                Button { showQibla = true } label: {
                    Label(W("flight.qiblaOpen"), systemImage: "location.north.line")
                }
                .buttonStyle(.bordered).tint(.primary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func key(_ a: FlightPlan.Advice) -> String {
        switch a {
        case .beforeOrAir: "flight.beforeOrAir"
        case .inTheAir: "flight.inTheAir"
        case .airOrLanding: "flight.airOrLanding"
        case .afterLanding: "flight.afterLanding"
        }
    }

    private func time(_ date: Date, _ place: Place) -> String {
        let f = DateFormatter()
        f.timeZone = place.timeZone
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = model.prefs.use24Hour ? "HH:mm" : "h:mm a"
        return f.string(from: date)
    }
}
