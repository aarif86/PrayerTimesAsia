// The Lock Screen card for the Masjidil Haram, Masjid Nabawi and Masjid Quba jamaah timeline. iPhone and iPad only.
#if !targetEnvironment(macCatalyst)
import SwiftUI

struct HaramLockCard: View {
    let card: PrayerActivityAttributes.HaramCard

    private var gold: Color { Color(red: 0.886, green: 0.714, blue: 0.353) }
    private var goldHi: Color { Color(red: 0.95, green: 0.86, blue: 0.63) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Text(card.title).font(.footnote.weight(.semibold)).foregroundStyle(.white.opacity(0.78))
                Spacer(minLength: 4)
                Text(card.tag.uppercased()).font(.caption2.weight(.semibold)).tracking(1.1).foregroundStyle(gold)
                    .padding(.horizontal, 8).padding(.vertical, 2)
                    .background(gold.opacity(0.18), in: Capsule())
            }
            VStack(alignment: .leading, spacing: 0) {
                if let kicker = card.kicker {
                    Text(kicker).font(.caption.weight(.semibold)).foregroundStyle(gold)
                }
                if let to = card.countTo, to > Date.now {
                    Text(card.label).font(.subheadline).foregroundStyle(.white.opacity(0.78))
                    Text(timerInterval: Date.now...to, countsDown: true)
                        .font(.system(size: 34, weight: .bold)).monospacedDigit().foregroundStyle(.white)
                } else {
                    Text(card.label).font(.title3.weight(.bold)).foregroundStyle(.white)
                }
            }
            ProgressView(timerInterval: card.start...max(card.start.addingTimeInterval(1), card.end), countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
            .progressViewStyle(.linear)
            .tint(goldHi)
            HStack(alignment: .top, spacing: 4) {
                ForEach(0..<min(card.names.count, card.subs.count), id: \.self) { i in
                    VStack(alignment: .leading, spacing: 1) {
                        Text(card.names[i]).font(.caption2.weight(i == card.seg ? .bold : .medium))
                            .foregroundStyle(i == card.seg ? gold : .white.opacity(0.8))
                        Text(card.subs[i]).font(.system(size: 10)).monospacedDigit().foregroundStyle(.white.opacity(0.65))
                            .lineLimit(2).fixedSize(horizontal: false, vertical: true)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
        }
        .padding(16)
    }
}
#endif
