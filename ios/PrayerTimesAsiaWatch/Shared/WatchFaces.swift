import SwiftUI
import WidgetKit

/// The watch face widgets in the five looks. The prayer's name and its countdown always stand together.
/// A face can take the colours away, so nothing depends on colour alone.
struct WatchFaceView: View {
    let snapshot: WidgetSnapshot
    let day: PrayerDay
    let lead: WatchLead
    let date: Date
    let family: WidgetFamily
    /// False on a face with one colour.
    var fullColour = true
    /// True where the widget has a card of its own behind it (Smart Stack), which then carries the band colour.
    var hasCard = false

    private var look: TodayStyle { (snapshot.style ?? .centre).look }
    private var lit: Prayer? { fullColour ? nil : openPeriod }
    /// The part of the day we are in, which in Ramadan is not the name that is shown.
    private var openPeriod: Prayer { snapshot.current(at: date)?.prayer ?? .isha }

    static let gold = Color(hex6: 0xD4B25A)
    static let sun = Color(hex6: 0xF7CFA8)
    static let purple = Color(hex6: 0xCDC6FF)

    var body: some View {
        switch family {
        case .accessoryCircular: AnyView(round)
        case .accessoryRectangular: AnyView(wide)
        case .accessoryCorner:
            AnyView(lead.countdown(from: date).font(.system(size: 20, weight: .semibold)).monospacedDigit()
                .minimumScaleFactor(0.6).lineLimit(1)
                .widgetLabel { Text(lead.name).foregroundStyle(lead.prayer.calm) })
        default: AnyView(Text(lead.name + " ") + lead.countdown(from: date))
        }
    }

    // MARK: Round

    private var round: some View {
        GeometryReader { geo in
            let z = min(geo.size.width, geo.size.height)
            ZStack { roundContent(z) }
                .frame(width: geo.size.width, height: geo.size.height)
        }
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private func roundContent(_ z: CGFloat) -> some View {
        switch look {
        case .sunPath:
            VStack(spacing: 0) {
                roundText(z, width: 0.78)
                WatchSunPath(day: day, now: date, timeZone: snapshot.timeZone, ink: .white, line: WatchFaceView.sun, dots: false)
                    .frame(width: z * 0.8, height: z * 0.44)
                    .widgetAccentable()
            }
            .padding(.top, z * 0.04)
        case .bands:
            Circle().fill(lead.prayer.calmBand.opacity(fullColour ? 1 : 0.35))
            roundText(z, width: 0.84)
        case .simple:
            roundText(z, width: 0.96, grow: 1.15)
        case .gold:
            WatchRing(day: day, now: date, timeZone: snapshot.timeZone, gold: WatchFaceView.gold).widgetAccentable()
            roundText(z, width: 0.74)
        default:
            WatchRing(day: day, now: date, timeZone: snapshot.timeZone, lit: lit, thickness: 0.1).widgetAccentable()
            roundText(z, width: 0.66)
        }
    }

    private func roundText(_ z: CGFloat, width: CGFloat, grow: CGFloat = 1) -> some View {
        VStack(spacing: -1) {
            Text(lead.name)
                .font(.system(size: z * 0.2 * grow, weight: .semibold))
                .foregroundStyle(look == .gold ? WatchFaceView.gold : .white)
            lead.countdown(from: date)
                .font(.system(size: z * 0.26 * grow, weight: .bold)).monospacedDigit()
                .foregroundStyle(look == .simple ? WatchFaceView.purple : .white)
        }
        .multilineTextAlignment(.center)
        .lineLimit(1).minimumScaleFactor(0.5)
        .frame(width: z * width)
    }

    // MARK: Wide

    private var wide: some View {
        let band = look == .bands
        return VStack(alignment: .leading, spacing: 1) {
            HStack(alignment: .bottom, spacing: 4) {
                VStack(alignment: .leading, spacing: -1) {
                    Text(lead.name).font(.system(size: 17, weight: .semibold))
                        .foregroundStyle(look == .gold ? WatchFaceView.gold : .white)
                        .widgetAccentable()
                    count
                }
                .layoutPriority(1)
                Spacer(minLength: 0)
                if look == .sunPath {
                    WatchSunPath(day: day, now: date, timeZone: snapshot.timeZone, ink: .white, line: WatchFaceView.sun, dots: false)
                        .frame(minWidth: 30, maxWidth: 64, maxHeight: 44)
                        .widgetAccentable()
                }
            }
            if look == .centre {
                WatchDayLine(day: day, now: date, timeZone: snapshot.timeZone, lit: lit).padding(.top, 2).widgetAccentable()
            } else if look == .gold {
                WatchDayLine(day: day, now: date, timeZone: snapshot.timeZone, gold: WatchFaceView.gold).padding(.top, 2).widgetAccentable()
            }
        }
        .lineLimit(1).minimumScaleFactor(0.6)
        .padding(.horizontal, band && !hasCard ? 10 : 0)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background {
            if band && !hasCard {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(lead.prayer.calmBand.opacity(fullColour ? 1 : 0.35))
            }
        }
        .accessibilityElement(children: .combine)
    }

    /// "1h 34m left", the number bigger than its word.
    private var count: some View {
        let quiet: Color = look == .bands ? .white : .white.opacity(0.75)
        let small = Font.system(size: 13, weight: .medium)
        let text = Text(lead.words.before).font(small).foregroundColor(quiet)
            + lead.countdown(from: date).font(.system(size: 25, weight: .bold)).foregroundColor(look == .simple ? WatchFaceView.purple : .white)
            + Text(lead.words.after).font(small).foregroundColor(quiet)
        return text.monospacedDigit().lineLimit(1).minimumScaleFactor(0.6)
    }

    /// Behind the wide widget in the Smart Stack.
    static func card(_ snapshot: WidgetSnapshot?, at date: Date) -> Color {
        if let s = snapshot, s.style?.look == .bands, let lead = WatchLead(s, at: date) { return lead.prayer.calmBand }
        return Color(hex6: 0x111112)
    }
}
