import SwiftUI

/// Big countdown on the left, today's six times on the right. Calm, dark, readable from the sofa.
struct TVRoot: View {
    private let place = TVPlace.singapore
    private let style = NamingStyle.international

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let now = context.date
            let days = place.days(at: now)
            let lead = TVLead(days, at: now)
            HStack(alignment: .center, spacing: 120) {
                VStack(alignment: .leading, spacing: 18) {
                    Text(place.name)
                        .font(.title3).foregroundStyle(.secondary)
                    Text(lead.prayer.name(style, isFriday: isFriday(now)))
                        .font(.system(size: 120, weight: .bold))
                        .foregroundStyle(gold)
                    Text(countdown(to: lead.time, from: now))
                        .font(.system(size: 150, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .minimumScaleFactor(0.5)
                    Text("until " + format(lead.time))
                        .font(.title2).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(spacing: 14) {
                    ForEach(Array(days.today.ordered.enumerated()), id: \.offset) { _, item in
                        let isLead = item.prayer == lead.prayer && lead.time == item.time
                        HStack {
                            Text(item.prayer.name(style, isFriday: isFriday(now)))
                                .font(.system(size: 44, weight: isLead ? .bold : .regular))
                            Spacer()
                            Text(format(item.time))
                                .font(.system(size: 44, weight: isLead ? .bold : .regular))
                                .monospacedDigit()
                        }
                        .foregroundStyle(isLead ? gold : .primary)
                        .padding(.horizontal, 28).padding(.vertical, 12)
                        .background(RoundedRectangle(cornerRadius: 18).fill(isLead ? gold.opacity(0.16) : .clear))
                    }
                    Text("Calculated on this TV with " + place.method.shortName + ". Follow your local religious authority.")
                        .font(.callout).foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .padding(.top, 8)
                }
                .frame(width: 720)
            }
            .padding(.horizontal, 100)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                LinearGradient(colors: [Color(red: 0.04, green: 0.09, blue: 0.2), Color(red: 0.02, green: 0.04, blue: 0.1)],
                               startPoint: .top, endPoint: .bottom).ignoresSafeArea())
            .environment(\.colorScheme, .dark)
            .accessibilityElement(children: .combine)
        }
    }

    private var gold: Color { Color(red: 0.86, green: 0.7, blue: 0.3) }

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
