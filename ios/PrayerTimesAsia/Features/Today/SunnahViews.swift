import SwiftUI

/// The quiet sunnah line under a prayer ("Before 2", "After 2"), shown only while Show more is open and
/// Settings, Prayer tracker, "Show sunnah prayers" is on. Tap for the card. Same as web/src/ui/Sunnah.tsx.
/// A missed sunnah is never shown: a chip only ever gains a tick.
struct SunnahLine: View {
    enum Style { case list(Color), band }

    @Environment(AppModel.self) private var model
    let prayer: Prayer
    let time: Date
    let showMore: Bool
    var style: Style = .list(.secondary)
    @State private var open = false

    static func shown(_ model: AppModel, showMore: Bool, prayer: Prayer) -> Bool {
        showMore && model.prefs.showSunnah && !Sunnah.groups(for: prayer).isEmpty
    }

    /// Outline and word colour while not yet prayed, the fill when prayed, and the word on that fill.
    /// Colour Bands rows sit on a coloured band, so there the pill is white.
    private var outline: Color {
        switch style {
        case .list: model.prefs.todayStyle.palette.actx
        case .band: .white.opacity(0.9)
        }
    }
    private var fill: Color {
        switch style {
        case .list: model.prefs.todayStyle.palette.btn
        case .band: .white
        }
    }
    private var onFill: Color {
        switch style {
        case .list: model.prefs.todayStyle.palette.onBtn
        case .band: .black.opacity(0.82)
        }
    }

    /// Soft outline pill until it is prayed, then a full colour pill with a tick. A missed one looks like one not yet due.
    @ViewBuilder
    private func chips(_ groups: [Sunnah.Group], ticks: Bool) -> some View {
        ForEach(groups) { g in
            let done = ticks && model.isSunnahDone(g.id, on: time)
            HStack(spacing: 3) {
                if done { Image(systemName: "checkmark").font(.system(size: 10, weight: .heavy)) }
                Text(W(g.chipKey, ["n": g.rakaat]))
            }
            .font(.system(size: 13, weight: .semibold))
            .lineLimit(1)
            .fixedSize(horizontal: true, vertical: false)
            .foregroundStyle(done ? onFill : outline)
            .padding(.horizontal, 9).padding(.vertical, 2)
            .background(Capsule().fill(done ? fill : .clear))
            .overlay(Capsule().strokeBorder(done ? fill : outline, lineWidth: 1.5))
        }
    }

    var body: some View {
        if Self.shown(model, showMore: showMore, prayer: prayer) {
            let groups = Sunnah.groups(for: prayer)
            let ticks = model.prefs.trackerEnabled
            Button { open = true } label: {
                // Side by side when they fit; stacked on a very narrow screen so a chip is never pushed off or cut.
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 10) { chips(groups, ticks: ticks) }
                    VStack(alignment: .leading, spacing: 2) { chips(groups, ticks: ticks) }
                }
                // 44 pt to tap, laid out at about 28 so the rows stay about as tall as they were.
                .frame(minHeight: 44, alignment: .leading)
                .padding(.vertical, -8)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(W("sunnah.aria", ["name": prayer.name(model.naming, isFriday: model.isFriday(time))]))
            .sheet(isPresented: $open) { SunnahCard(prayer: prayer, time: time) }
        }
    }
}

/// The card: what it is, the count, the hadith, and (tracker on) "I prayed it".
struct SunnahCard: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let prayer: Prayer
    let time: Date

    private var lang: String {
        switch model.appLang {
        case .en: "en"
        case .ms: "ms"
        case .id: "id"
        }
    }

    var body: some View {
        let groups = Sunnah.groups(for: prayer)
        let tickable = model.prefs.trackerEnabled && time <= Date()
        let h = Sunnah.hadith(for: prayer)
        let pal = model.prefs.todayStyle.palette
        NavigationStack {
            List {
                Section {
                    Text(W("sunnah.optional")).foregroundStyle(.secondary)
                }
                ForEach(groups) { g in
                    Section {
                        HStack(alignment: .firstTextBaseline) {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(W(g.chipKey, ["n": g.rakaat])).font(.headline)
                                Text(W(g.descriptionKey)).font(.subheadline).foregroundStyle(.secondary)
                            }
                            Spacer(minLength: 8)
                            Text(W("sunnah.rakaat", ["n": g.rakaat])).font(.headline)
                        }
                        if tickable {
                            if model.isSunnahDone(g.id, on: time) {
                                Button { withAnimation(.snappy) { model.setSunnah(g.id, on: time, done: false) } } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: "checkmark.circle.fill").foregroundStyle(.green)
                                        Text(W("sunnah.prayed")).fontWeight(.semibold)
                                        Text(W("sunnah.takeAway")).foregroundStyle(.secondary)
                                    }
                                }
                            } else {
                                Button { withAnimation(.snappy) { model.setSunnah(g.id, on: time, done: true) } } label: {
                                    // The sheet inherits the page's dark-navy text colour, so say the label colour outright:
                                    // the look's own "on button" colour (white on the deep fill, deep brown on the light one).
                                    Text(W("sunnah.prayedIt")).fontWeight(.semibold).frame(maxWidth: .infinity)
                                        .foregroundStyle(pal.onBtn)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(pal.btn)
                            }
                        }
                    }
                }
                if model.prefs.trackerEnabled {
                    Section {
                        Text(W("sunnah.weaves") + (model.isRamadanDay(time) ? " " + W("sunnah.weavesRamadan") : ""))
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
                if model.prefs.showHadith {
                    Section {
                        VStack(alignment: .leading, spacing: 8) {
                            Text(W("sunnah.fromProphet")).font(.caption.weight(.bold)).foregroundStyle(.secondary)
                            Text(h.arabic)
                                .font(.system(size: 22)).lineSpacing(6)
                                .multilineTextAlignment(.trailing)
                                .fixedSize(horizontal: false, vertical: true)
                                .frame(maxWidth: .infinity, alignment: .trailing)
                            Text("“\(h.quote[lang] ?? h.quote["en"] ?? "")”").font(.body.italic())
                                .fixedSize(horizontal: false, vertical: true)
                            if let plain = h.plain[lang] ?? h.plain["en"], !plain.isEmpty {
                                Text(plain).font(.subheadline).fixedSize(horizontal: false, vertical: true)
                            }
                            Text(h.source[lang] ?? h.source["en"] ?? "").font(.caption).foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 4)
                    }
                }
                Section {
                    Text(W("sunnah.note")).font(.footnote).foregroundStyle(.secondary)
                }
            }
            .navigationTitle(W("sunnah.title", ["name": prayer.name(model.naming, isFriday: model.isFriday(time))]))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
        }
        .presentationDetents([.medium, .large])
    }
}
