import SwiftUI

/// Chooses between the pairing screen and the times. The place comes from the phone (see TVPairing).
struct TVRoot: View {
    /// `-tv-demo` (screenshot job only) shows Singapore straight away, with no pairing.
    @State private var place: TVPlace? = ProcessInfo.processInfo.arguments.contains("-tv-demo") ? .singapore : TVStore.load()
    @State private var pairing = false

    var body: some View {
        if pairing || place == nil {
            TVPairView(canSkip: place == nil, onPlace: { p in
                TVStore.save(p); place = p; pairing = false
            }, onSkip: {
                place = .singapore; pairing = false
            }, onCancel: place == nil ? nil : { pairing = false })
        } else if let place {
            TVTimes(place: place, onChange: { pairing = true })
        }
    }
}

/// Big countdown on the left, today's six times on the right. Calm, dark, readable from the sofa.
struct TVTimes: View {
    let place: TVPlace
    let onChange: () -> Void
    @State private var look = TVLook.load()
    private let style = NamingStyle.international

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let days = place.days(at: now)
            let lead = TVLead(days, at: now)
            // In Ramadan the Maghrib countdown is the family's Iftar countdown.
            let iftar = lead.prayer == .maghrib && Hijri.isRamadan(now, timeZone: place.timeZone, adjustment: place.hijriAdjust)
            HStack(alignment: .center, spacing: 120) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(place.name)
                        .font(.system(size: 38)).foregroundStyle(.secondary)
                    Text(iftar ? TVWords.t("iftar") : lead.prayer.name(style, isFriday: isFriday(now)))
                        .font(.system(size: 120, weight: .bold))
                        .foregroundStyle(gold)
                    Text(countdown(to: lead.time, from: now))
                        .font(.system(size: 150, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                    Text(TVWords.t("until") + " " + format(lead.time))
                        .font(.system(size: 42)).foregroundStyle(.secondary)
                    HStack(spacing: 40) {
                        Button(TVWords.t("change"), action: onChange)
                        Button(look.title) { look = look.next; look.save() }
                    }
                    .padding(.top, 24)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 14) {
                    ForEach(Array(days.today.ordered.enumerated()), id: \.offset) { _, item in
                        let isLead = item.prayer == lead.prayer && lead.time == item.time
                        HStack {
                            Text(item.prayer.name(style, isFriday: isFriday(now)))
                                .font(.system(size: 44, weight: isLead ? .bold : look.rowWeight))
                            Spacer()
                            Text(format(item.time))
                                .font(.system(size: 44, weight: isLead ? .bold : look.rowWeight))
                                .monospacedDigit()
                        }
                        .foregroundStyle(isLead ? gold : .primary)
                        .padding(.horizontal, 28).padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: look.corner).fill(isLead ? gold.opacity(0.16) : .clear))
                    }
                    Text(TVWords.footer(method: place.method.shortName))
                        .font(.system(size: 30)).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                }
                .frame(width: 720)
            }
            .padding(.horizontal, 100)
            .padding(.vertical, 60)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                LinearGradient(colors: look.background, startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            .environment(\.colorScheme, .dark)
        }
    }

    private var gold: Color { look.accent }

    private func isFriday(_ date: Date) -> Bool {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = place.timeZone
        return cal.component(.weekday, from: date) == 6
    }

    private func format(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_GB")
        f.timeZone = place.timeZone
        f.dateFormat = "h:mm a"
        return f.string(from: date)
    }

    private func countdown(to time: Date, from now: Date) -> String {
        let s = max(0, Int(time.timeIntervalSince(now)))
        return String(format: "%d:%02d:%02d", s / 3600, (s % 3600) / 60, s % 60)
    }
}
