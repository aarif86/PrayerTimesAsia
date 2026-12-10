import SwiftUI

/// The Qibla as a clock position from the front of the plane. No compass is used, because a plane's
/// compass is unreliable. The spot is worked out from the typed flight route and times, or from a
/// slider when the flight is not in progress. It is an estimate.
struct PlaneQiblaView: View {
    @Environment(\.dismiss) private var dismiss
    let from: Coordinates
    let to: Coordinates
    let departs: Date
    let arrives: Date
    @State private var progress = 0.5

    var body: some View {
        NavigationStack {
            ZStack {
                SkyNow()
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        Text(W("flight.qiblaTitle")).font(Theme.screenTitle).accessibilityAddTraits(.isHeader).padding(.top, 8)
                        TimelineView(.periodic(from: .now, by: 60)) { context in
                            card(now: context.date)
                        }
                        Text(W("journey.notFatwa")).font(.caption).opacity(0.7)
                    }
                    .padding(.horizontal, Theme.gutter).padding(.bottom, 32)
                }
                .scrollIndicators(.hidden)
            }
            .foregroundStyle(.primary)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
    }

    private func card(now: Date) -> some View {
        let flying = now >= departs && now <= arrives
        let pos: (position: Coordinates, course: Double)? = flying
            ? FlightPlan.estimate(from: from, to: to, departs: departs, arrives: arrives, now: now)
            : FlightPlan.estimate(from: from, to: to, departs: departs, arrives: arrives,
                                  now: departs.addingTimeInterval(progress * arrives.timeIntervalSince(departs)))
        return GlassCard(padding: 20) {
            VStack(alignment: .leading, spacing: 14) {
                if let pos {
                    let hour = FlightPlan.clockHour(position: pos.position, course: pos.course)
                    let angle = FlightPlan.relativeAngle(position: pos.position, course: pos.course)
                    ZStack {
                        Circle().stroke(.primary.opacity(0.3), lineWidth: 2)
                        ForEach(1...12, id: \.self) { h in
                            Text("\(h)").font(.caption.weight(h == hour ? .bold : .regular))
                                .position(clockPoint(hour: Double(h), radius: 0.82, size: 220))
                        }
                        Image(systemName: "airplane").font(.system(size: 28)).rotationEffect(.degrees(-90)).opacity(0.5)
                        Capsule().fill(Theme.gold).frame(width: 5, height: 80)
                            .offset(y: -40).rotationEffect(.degrees(angle))
                    }
                    .frame(width: 220, height: 220)
                    .frame(maxWidth: .infinity)
                    .accessibilityHidden(true)
                    Text(W("flight.qiblaClock", ["hour": hour])).font(.title2.weight(.bold))
                    Text(W("flight.qiblaDegrees", ["deg": Int(angle.rounded())])).font(.subheadline)
                    if !flying {
                        Text(W("flight.qiblaNotFlying")).font(.footnote)
                        VStack(alignment: .leading) {
                            Text(W("flight.qiblaSlider")).font(.footnote.weight(.semibold))
                            Slider(value: $progress, in: 0.02...0.98)
                        }
                    }
                }
                Text(W("flight.qiblaFront")).font(.footnote)
                Text(W("flight.qiblaEstimate")).font(.footnote).opacity(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// Point on a clock face where 12 is straight up.
    private func clockPoint(hour: Double, radius: Double, size: Double) -> CGPoint {
        let a = hour / 12 * 2 * .pi
        let r = size / 2 * radius
        return CGPoint(x: size / 2 + r * sin(a), y: size / 2 - r * cos(a))
    }
}
