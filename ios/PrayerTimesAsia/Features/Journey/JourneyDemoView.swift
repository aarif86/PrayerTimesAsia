import SwiftUI

/// A pretend journey (Singapore, Johor Bahru, Kuala Lumpur), five steps, so a new person sees
/// how My journeys, alerts and the tracker behave. Nothing here is the person's real data and
/// nothing is saved. Times and distances are examples. Shafi'i school only.
struct JourneyDemoView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var step = 1
    private let steps = 5

    var body: some View {
        NavigationStack {
            ZStack {
                SkyNow()
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        banner
                        Text(W("journey.demoStep", ["n": step, "max": steps, "label": W("journey.demoLabel\(step)")]))
                            .font(.subheadline.weight(.bold)).foregroundStyle(Theme.calm)
                        content
                        HStack {
                            if step > 1 { Button(W("journey.demoBack")) { withAnimation { step -= 1 } }.buttonStyle(CalmSoftButtonStyle()) }
                            Spacer()
                            Button(step < steps ? W("journey.demoNext") : W("journey.demoFinish")) {
                                if step < steps { withAnimation { step += 1 } } else { dismiss() }
                            }
                            .buttonStyle(CalmButtonStyle())
                        }
                        .padding(.top, 6)
                    }
                    .padding(.horizontal, Theme.gutter).padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
            }
            .navigationTitle(W("journey.demoNavTitle"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
    }

    private var banner: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(W("journey.demoBannerTitle")).font(.headline)
                Text(W("journey.demoBannerSub")).font(.caption)
            }
            Spacer()
            HStack(spacing: 5) {
                ForEach(1...steps, id: \.self) { i in
                    Circle().fill(i == step ? Theme.calm : Color.white.opacity(0.35)).frame(width: 8, height: 8)
                }
            }
        }
        .foregroundStyle(.white)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color(red: 0.08, green: 0.1, blue: 0.27)))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var content: some View {
        switch step {
        case 1:
            card(title: W("journey.homeTitle"), body: W("journey.homeBody", ["km": 89]), icon: "house.circle.fill")
            tip(W("journey.demoTip1"))
        case 2:
            notice(title: W("travel.welcomeTitle", ["place": "Malaysia"]), body: W("travel.welcomeBody", ["place": "Johor Bahru"]))
            card(title: W("journey.nearbyTitle", ["km": 89]), body: W("journey.nearbyBody"), icon: "point.topleft.down.to.point.bottomright.curvepath")
            tip(W("journey.demoTip2"))
        case 3:
            card(title: W("phone.journey.youAreMusafir"), body: W("journey.travellerBody"), icon: "suitcase.rolling.fill")
            GlassCard {
                VStack(spacing: 0) {
                    ForEach(Array(Musafir.plan(rules: Musafir.Rules(school: .standard, thresholdKm: 89), naming: .international).enumerated()), id: \.offset) { i, row in
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 2) { Text(row.name).font(.headline); Text(row.join).font(.footnote).opacity(0.75) }
                            Spacer()
                            VStack(alignment: .trailing, spacing: 2) { Text(row.rakaat).font(.headline); Text(row.change).font(.footnote).opacity(0.75) }
                        }
                        .padding(.vertical, 8)
                        if i < 4 { Divider().opacity(0.5) }
                    }
                }
            }
            tip(W("journey.demoTip3"))
        case 4:
            notice(title: "Zohor", body: W("journey.demoAlertZohor"))
            notice(title: "Asar", body: W("journey.demoAlertAsar"))
            tip(W("journey.demoTip4"))
        default:
            card(title: W("journey.trackerTitle"), body: W("journey.trackerBody"), icon: "suitcase.rolling.fill")
            GlassCard {
                VStack(alignment: .leading, spacing: 8) {
                    Text(W("journey.demoTrackerLine")).font(.subheadline)
                }
            }
            tip(W("journey.demoTip5"))
        }
    }

    private func card(title: String, body: String, icon: String) -> some View {
        GlassCard(padding: 20) {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 10) { if icon == "house.circle.fill" { CalmHomeBadge(size: 30) } else { Image(systemName: icon).font(.system(size: 26)) }; Text(title).font(.title3.weight(.bold)) }
                Text(body).font(.body).opacity(0.9)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func notice(title: String, body: String) -> some View {
        GlassCard {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "bell.fill").foregroundStyle(Theme.calm)
                VStack(alignment: .leading, spacing: 2) { Text(title).font(.subheadline.weight(.bold)); Text(body).font(.footnote).opacity(0.85) }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func tip(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(W("journey.demoNotice")).font(.subheadline.weight(.bold))
            Text(text).font(.footnote)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(RoundedRectangle(cornerRadius: 12).fill(Theme.calmTint))
    }
}
