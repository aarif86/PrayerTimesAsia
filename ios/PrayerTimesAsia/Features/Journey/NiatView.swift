import SwiftUI

/// The niat for both pairs, words only, no audio. Opened from the Joining prayers card.
struct NiatView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if model.prefs.joinChoice == .none {
                        Text(W("niat.none")).font(.subheadline).opacity(0.85)
                    } else {
                        pairCard(.zuhr)
                        pairCard(.maghrib)
                        Text(W("niat.heart")).font(.footnote).opacity(0.7)
                    }
                }
                .padding(20)
            }
            .navigationTitle(W("niat.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
    }

    private func pairCard(_ duo: Niat.Duo) -> some View {
        let choice = model.prefs.joinChoice
        let lines = Niat.prayers(duo, choice)
        let names = [lines[0].prayer.name(model.naming), lines[1].prayer.name(model.naming)]
        return GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                if choice == .later {
                    let d = Niat.delay(duo)
                    let args: [String: CustomStringConvertible] = ["first": names[0], "second": names[1]]
                    Text(W("niat.delayTitle").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                    Text(W("niat.delayHint", args)).font(.footnote).opacity(0.8)
                    arabic(d.arabic)
                    Text(d.rumi).font(.subheadline)
                    Text(W("niat.delayMeaning", args)).font(.footnote).opacity(0.75)
                }
                Text(W("niat.prayersTitle").uppercased()).font(.caption.weight(.heavy)).opacity(0.7)
                ForEach(Array(lines.enumerated()), id: \.offset) { i, line in
                    Text(W(i == 0 ? "niat.first" : "niat.second", ["name": names[i]])).font(.subheadline.weight(.semibold))
                    arabic(line.arabic)
                    Text(line.rumi).font(.subheadline)
                    Text(W("niat.meaning", ["prayer": names[i], "rakaat": line.rakaat, "when": W(choice == .early ? "niat.whenEarly" : "niat.whenLater")]))
                        .font(.footnote).opacity(0.75)
                }
            }
        }
    }

    private func arabic(_ text: String) -> some View {
        Text(text).font(.title3).multilineTextAlignment(.trailing).fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .environment(\.layoutDirection, .rightToLeft)
    }
}
