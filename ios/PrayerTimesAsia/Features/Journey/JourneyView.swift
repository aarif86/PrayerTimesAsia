import SwiftUI

/// Travel mode: where home is, how far you are, whether the traveller's
/// concessions (jamak & qasar) apply, and the trail of countries you've prayed in.
struct JourneyView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    @State private var pickingHome = false
    @State private var showingDemo = false
    @State private var showingFlight = false
    @State private var showingNiat = false
    /// The big distance, 48 pt at the usual text size, larger when the phone asks for bigger text.
    @ScaledMetric(relativeTo: .largeTitle) private var distanceSize: CGFloat = 48

    var body: some View {
        NavigationStack {
            ZStack {
                SkyNow()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(W("settings.myJourneys")).font(Theme.screenTitle).accessibilityAddTraits(.isHeader).padding(.top, 8)
                        demoCard
                        sectionHeader("journey.sectionPlan", sub: nil)
                        if !model.prefs.musafirEnabled {
                            musafirOffCard
                        } else if model.prefs.home != nil, !model.prefs.homeConfirmed {
                            HomeQuestionCard()
                        } else {
                            statusCard
                        }
                        if model.prefs.musafirEnabled {
                            if model.musafirStatus?.isTraveller == true, model.asrSchool != .hanafi { combinedCard }
                            if model.musafirStatus?.isTraveller == true, model.isRamadanDay(.now) { fastingCard }
                        }
                        sectionHeader("journey.sectionSetup", sub: "journey.sectionSetupSub")
                        flightCard
                        homeCard
                        rulesCard
                        if model.prefs.musafirEnabled, newJourneyAvailable { newJourneyCard }
                        if model.prefs.musafirEnabled, model.musafirStatus?.isTraveller == true || model.prefs.stayLonger { stayCard }
                        if model.prefs.musafirEnabled, model.asrSchool != .hanafi, model.musafirStatus?.isTraveller == true { joinCard }
                        musafirSwitchCard
                        if !model.prefs.trip.isEmpty {
                            sectionHeader("journey.sectionTrips", sub: "journey.sectionTripsSub")
                            tripCard
                        }
                        Text(W("journey.notFatwa"))
                            .font(.caption).opacity(0.7)
                    }
                    .padding(.horizontal, Theme.gutter)
                    .padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
            }
            .foregroundStyle(.primary)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
            .sheet(isPresented: $pickingHome) { PlacesView(purpose: .home) }
            .sheet(isPresented: $showingDemo) { JourneyDemoView() }
            .sheet(isPresented: $showingFlight) { FlightPlanView() }
            .sheet(isPresented: $showingNiat) { NiatView() }
        }
    }

    @ViewBuilder
    private var statusCard: some View {
        GlassCard(padding: 20) {
            if let status = model.musafirStatus {
                let g = Musafir.guidance(for: status, rules: model.musafirRules, naming: model.naming, stayLonger: model.prefs.stayLonger)
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 10) {
                        Group {
                            if status.isTraveller {
                                Image("Tab-journey").resizable().scaledToFit().frame(width: 18, height: 18)
                                    .foregroundStyle(Theme.onCalm).frame(width: 30, height: 30)
                                    .background(Circle().fill(Theme.calm))
                            } else {
                                CalmHomeBadge(size: 30)
                            }
                        }
                        Text(g.title).font(.title2.weight(.bold))
                    }
                    if let km = distance(status) {
                        Text(W("common.km", ["n": Int(km.rounded()).formatted()]))
                            .font(Theme.display(distanceSize)).monospacedDigit()
                        + Text(W("phone.journey.fromHome")).font(.headline)
                    }
                    Text(g.body).font(.body).opacity(0.9).fixedSize(horizontal: false, vertical: true)
                    if status.isTraveller { planTable }
                    if model.prefs.arrivedAt != nil, status.isTraveller || isSettled(status) {
                        let place = model.profile.name.isEmpty ? W("journey.thisPlace") : model.profile.name
                        Text(Musafir.dayLine(daysHere: model.daysHere, rules: model.musafirRules, place: place))
                            .font(.subheadline.weight(.semibold)).opacity(0.8)
                        if status.isTraveller, let arrived = model.prefs.arrivedAt, let last = Musafir.lastDay(arrivedAt: arrived, rules: model.musafirRules) {
                            Text(W("journey.endsAfter", ["date": last.formatted(.dateTime.weekday(.abbreviated).day().month(.abbreviated))]))
                                .font(.footnote).opacity(0.8)
                        }
                    }
                }
            } else {
                VStack(alignment: .leading, spacing: 12) {
                    Text(W("journey.setHome")).font(.title2.weight(.bold))
                    Text(W("journey.setHomeHelp"))
                        .opacity(0.85)
                    Button { pickingHome = true } label: {
                        Label(W("journey.setHomeButton"), systemImage: "house.fill").font(.headline)
                    }
                    .buttonStyle(CalmButtonStyle())
                }
            }
        }
    }

    /// Each prayer on its own line: how many rakaat, and what it joins with.
    private var planTable: some View {
        VStack(spacing: 0) {
            ForEach(Musafir.plan(rules: model.musafirRules, naming: model.naming)) { row in
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(row.name).font(.headline)
                        Text(row.join).font(.footnote).opacity(0.75)
                    }
                    Spacer()
                    VStack(alignment: .trailing, spacing: 2) {
                        Text(row.rakaat).font(.headline).monospacedDigit()
                        Text(row.change).font(.footnote).opacity(0.75)
                    }
                }
                .padding(.vertical, 8)
                if row.prayer != .isha { Divider().opacity(0.5) }
            }
        }
        .accessibilityElement(children: .contain)
    }

    private var fastingCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Text(W("journey.fasting").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                Text(W("phone.fastingToday"))
                    .font(.footnote)
                Text(W("phone.markRamadan")).font(.footnote).opacity(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Today's combined (jamak) windows from the times on the Today screen.
    @ViewBuilder
    private var combinedCard: some View {
        if let today = model.day(containing: .now), let tomorrow = model.day(containing: model.noon(.now, plus: 1)) {
            GlassCard {
                VStack(alignment: .leading, spacing: 10) {
                    Text(W("journey.combined").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                    Text(W("journey.joinLead")).font(.footnote).opacity(0.85)
                    let night = tomorrow.time(.fajr).timeIntervalSince(today.time(.maghrib))
                    let midnight = Date(timeIntervalSince1970: ceil((today.time(.maghrib).timeIntervalSince1970 + night / 2) / 60) * 60)
                    pair(.dhuhr, .asr, 2, 2, W("journey.windowRange", ["from": model.formatted(today.time(.dhuhr)), "to": model.formatted(today.time(.maghrib))]))
                    pair(.maghrib, .isha, 3, 2, W("journey.windowBest", ["from": model.formatted(today.time(.maghrib)), "to": model.formatted(midnight)]))
                    Text(W("journey.joinFoot", ["name": Prayer.fajr.name(model.naming)]))
                        .font(.footnote).opacity(0.85)
                }
            }
        }
    }

    private func pair(_ a: Prayer, _ b: Prayer, _ na: Int, _ nb: Int, _ range: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(W("journey.pairAnd", ["a": a.name(model.naming), "b": b.name(model.naming)])).font(.headline)
            Text(range).font(.headline).monospacedDigit()
            Text(W("journey.pairRakaat", ["a": a.name(model.naming), "na": na, "b": b.name(model.naming), "nb": nb]))
                .font(.footnote).opacity(0.8)
        }
    }

    private var homeCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(W("journey.home").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                    Text(model.prefs.home.map { "\($0.profile.flag) \($0.name)" } ?? W("settings.notSet"))
                        .font(.headline)
                    if let home = model.prefs.home, !home.subtitle.isEmpty {
                        Text(home.subtitle).font(.subheadline).opacity(0.75)
                    }
                }
                Button { pickingHome = true } label: {
                    Label(model.prefs.home == nil ? W("journey.setHomeButton") : W("journey.changeHome"), systemImage: "house")
                        .font(.subheadline.weight(.semibold))
                }
                .buttonStyle(CalmSoftButtonStyle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var rulesCard: some View {
        @Bindable var model = model
        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(W("journey.distance").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                if model.asrSchool == .hanafi {
                    Text(W("journey.hanafi"))
                        .font(.subheadline)
                } else {
                    Picker(W("phone.journey.distanceShort"), selection: $model.prefs.musafirThresholdKm.animation(.spring(duration: 0.35))) {
                        Text(W("journey.km81")).tag(81.0)
                        Text(W("journey.km89")).tag(89.0)
                    }
                    .pickerStyle(.segmented)
                    .sensoryFeedback(.selection, trigger: model.prefs.musafirThresholdKm)
                    Text(W("journey.distanceHelp"))
                        .font(.subheadline).opacity(0.85)
                    Text(W("journey.shafii"))
                        .font(.subheadline).opacity(0.85)
                }
                Text(W("journey.straightLine")).font(.footnote).opacity(0.75)
                if let status = model.musafirStatus, let check = Musafir.distanceCheck(for: status, rules: model.musafirRules) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: check.counts ? "checkmark.circle.fill" : "xmark.circle.fill")
                            .foregroundStyle(check.counts ? Color.green : Theme.calm)
                        Text(check.text).font(.subheadline.weight(.semibold))
                            .fixedSize(horizontal: false, vertical: true)
                            .contentTransition(.numericText())
                    }
                    .padding(12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 14).fill(.primary.opacity(0.06)))
                    .id(model.prefs.musafirThresholdKm)
                    .transition(.opacity.combined(with: .scale(scale: 0.97)))
                }
            }
        }
    }

    private var demoCard: some View {
        Button { showingDemo = true } label: {
            GlassCard {
                HStack(spacing: 12) {
                    Image(systemName: "play.circle.fill").font(.system(size: 30)).foregroundStyle(Theme.calm)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("journey.demoTitle")).font(.headline)
                        Text(W("journey.demoSub")).font(.footnote).opacity(0.75)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).opacity(0.5)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(W("journey.demoSub"))
    }

    private var flightCard: some View {
        Button { showingFlight = true } label: {
            GlassCard {
                HStack(spacing: 12) {
                    Image(systemName: "airplane.departure").font(.system(size: 26)).foregroundStyle(Theme.calm)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(W("flight.open")).font(.headline)
                        Text(W("flight.openSub")).font(.footnote).opacity(0.75)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).opacity(0.5)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityHint(W("flight.openSub"))
    }

    private func sectionHeader(_ key: String, sub: String?) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(W(key)).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
            if let sub { Text(W(sub)).font(.footnote).opacity(0.75) }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, 8)
    }

    /// With the switch off the page says so plainly and offers to turn it on.
    private var musafirOffCard: some View {
        GlassCard(padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                Text(W("journey.musafirOffTitle")).font(.title3.weight(.bold))
                Text(W("journey.musafirOffBody")).font(.body).opacity(0.9)
                Button(W("journey.musafirOffButton")) { model.prefs.musafirEnabled = true }
                    .buttonStyle(CalmSoftButtonStyle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var musafirSwitchCard: some View {
        @Bindable var model = model
        return GlassCard {
            Toggle(isOn: $model.prefs.musafirEnabled) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(W("settings.musafirMode")).font(.headline)
                    Text(W("settings.musafirModeSub")).font(.footnote).opacity(0.75)
                }
            }
        }
    }

    private var newJourneyAvailable: Bool {
        if case .settled? = model.musafirStatus { return true }
        return model.musafirStatus?.isTraveller == true
    }

    /// A trip inside the same country (Makkah to Taif) starts a new stay count. Home does not change.
    private var newJourneyCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(W("journey.newJourney").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                Text(W("journey.newJourneyHelp", ["km": Int(model.musafirRules.thresholdKm)])).font(.subheadline).opacity(0.85)
                Button(W("journey.newJourneyButton")) { model.startNewJourney() }
                    .buttonStyle(CalmSoftButtonStyle())
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// How long they will stay, so the 3 day rule follows their plan and not just a guess.
    private var stayCard: some View {
        @Bindable var model = model
        let max = model.musafirRules.maxStayDays
        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(W("journey.stayTitle").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                Picker(W("journey.stayTitle"), selection: $model.prefs.stayLonger.animation(.spring(duration: 0.35))) {
                    Text(W("journey.stayShort", ["max": max])).tag(false)
                    Text(W("journey.stayLong", ["max": max])).tag(true)
                }
                .pickerStyle(.segmented)
                Text(W("journey.stayHelp")).font(.subheadline).opacity(0.85)
            }
        }
    }

    private var joinCard: some View {
        let chosen = model.prefs.joinChoice
        let help: String = {
            switch chosen {
            case .none: return W("join.noneHelp")
            case .early: return W("join.earlyHelp")
            case .later: return W("join.laterHelp")
            }
        }()
        return GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                Text(W("join.title").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                Text(W("join.sub")).font(.subheadline).opacity(0.85)
                // Two buttons. Neither is on until chosen, and tapping the chosen one again switches it off.
                HStack(spacing: 8) {
                    joinButton(.early, W("join.early"))
                    joinButton(.later, W("join.later"))
                }
                Text(help).font(.subheadline).opacity(0.85)
                if chosen != .none {
                    Text(W("join.done")).font(.footnote).opacity(0.85)
                    Button { showingNiat = true } label: {
                        Text(W("join.niatOpen")).font(.subheadline.weight(.semibold))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(Theme.calm.opacity(0.12), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func joinButton(_ choice: JoinChoice, _ label: String) -> some View {
        let on = model.prefs.joinChoice == choice
        return Button {
            withAnimation(.spring(duration: 0.35)) { model.prefs.joinChoice = on ? .none : choice }
        } label: {
            Text(label).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity, minHeight: 48)
                .background(Theme.calm.opacity(on ? 0.18 : 0.06), in: RoundedRectangle(cornerRadius: 14))
                .overlay(RoundedRectangle(cornerRadius: 14).stroke(on ? Theme.calm : Color.clear, lineWidth: 2))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    private var tripCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 10) {
                Text(W("journey.prayedAt").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                ForEach(model.prefs.trip.prefix(12)) { stop in
                    HStack {
                        Text(AsiaRegions.profile(for: stop.countryCode)?.flag ?? "🌏")
                        VStack(alignment: .leading) {
                            Text(stop.countryName).font(.subheadline.weight(.semibold))
                            Text(stop.placeName).font(.caption).opacity(0.7)
                        }
                        Spacer()
                        Text(stop.arrived, format: .dateTime.day().month(.abbreviated).year())
                            .font(.caption).opacity(0.75)
                    }
                }
            }
        }
    }

    private func distance(_ status: Musafir.Status) -> Double? {
        switch status {
        case .home: nil
        case .nearby(let km), .traveller(let km): km
        case .settled(let km, _): km
        }
    }

    private func isSettled(_ status: Musafir.Status) -> Bool {
        if case .settled = status { return true }
        return false
    }
}

/// "Is Kuala Lumpur your home?" for a home the app only guessed (from where the
/// phone was when the app was first opened). Until it is answered, Journey and
/// the musafir line say nothing about travelling.
struct HomeQuestionCard: View {
    @Environment(AppModel.self) private var model
    @State private var pickingHome = false

    var body: some View {
        if let home = model.prefs.home, !model.prefs.homeConfirmed {
            GlassCard(padding: 20) {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 10) {
                        CalmHomeBadge(size: 30)
                        Text(W("places.isHome", ["place": home.name])).font(.title3.weight(.bold))
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Text(W("phone.homeGuess"))
                        .font(.subheadline).opacity(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 10) {
                        Button { withAnimation { model.confirmHome() } } label: {
                            Text(W("places.yesHome")).font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(CalmButtonStyle())
                        Button { pickingHome = true } label: {
                            Text(W("journey.changeHome")).font(.subheadline.weight(.semibold))
                        }
                        .buttonStyle(CalmSoftButtonStyle())
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .sheet(isPresented: $pickingHome) { PlacesView(purpose: .home) }
        }
    }
}
