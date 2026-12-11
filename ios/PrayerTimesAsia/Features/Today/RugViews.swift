import SwiftUI
import UIKit

/// One prayer rug picture. `fraction` weaves it from the bottom up: the woven part in colour, the rest a quiet
/// grey. Pictures carry no words. A locked rug shows only the quiet grey.
struct RugImage: View {
    let rug: RugInfo
    var fraction: Double = 1
    var locked = false
    /// A thin gold glow where the weaving has reached, so you can see what you are earning.
    var edge = false

    private var picture: UIImage? {
        guard let path = Bundle.main.path(forResource: rug.resource, ofType: "webp") else { return nil }
        return UIImage(contentsOfFile: path)
    }

    var body: some View {
        let f = max(0, min(1, fraction))
        Group {
            if let picture {
                let base = Image(uiImage: picture).resizable().aspectRatio(660.0 / 1004.0, contentMode: .fit)
                ZStack {
                    // The unwoven part is a dim ghost you can still read. Locked rugs stay a quiet grey.
                    base.saturation(locked ? 0 : 0.2).brightness(locked ? 0 : -0.3).opacity(locked ? 0.35 : 0.9)
                    if !locked && f > 0 {
                        base.mask(alignment: .bottom) {
                            GeometryReader { geo in
                                Rectangle().frame(height: geo.size.height * f).frame(maxHeight: .infinity, alignment: .bottom)
                            }
                        }
                    }
                    if edge && !locked && f > 0 && f < 1 {
                        GeometryReader { geo in
                            Rectangle()
                                .fill(Color(red: 1.0, green: 0.91, blue: 0.66))
                                .frame(width: geo.size.width, height: 3)
                                .shadow(color: Color(red: 0.9, green: 0.72, blue: 0.35), radius: 6)
                                .position(x: geo.size.width / 2, y: geo.size.height * (1 - f))
                        }
                    }
                }
            } else {
                Color.secondary.opacity(0.2).aspectRatio(660.0 / 1004.0, contentMode: .fit)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 6, style: .continuous))
        .accessibilityHidden(true)
    }
}

/// A rug shown large, tap anywhere to close.
struct RugViewer: View {
    let rug: RugInfo
    var year: String?
    /// How much is woven. Under 1 means the rug is still in progress: the viewer shows the finished rug as a
    /// preview, with a switch to see what is woven so far.
    var fraction: Double = 1
    /// A line under the name, such as "Our own drawing..." or why a rug is locked.
    var note: String?
    /// Share my rug is only for a rug that is the person's own (weaving now or finished).
    var allowShare = true
    /// "Weave this next": picks this rug for after the one weaving now. Nil when it cannot be chosen.
    var onWeave: (() -> Void)?
    @Environment(\.dismiss) private var dismiss
    @State private var sharing = false
    @State private var showWoven = false

    private var inProgress: Bool { fraction < 1 }

    var body: some View {
        ZStack(alignment: .topTrailing) {
            // Only the dark background closes the viewer. A tap on the whole screen sat above the
            // Share a preview button and could win over it, closing everything by itself.
            Color.black.opacity(0.92).ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { dismiss() }
            VStack(spacing: 14) {
                RugImage(rug: rug, fraction: inProgress && showWoven ? fraction : 1, edge: inProgress && showWoven)
                    .frame(maxWidth: 360)
                    .overlay(alignment: .topLeading) {
                        if inProgress && !showWoven {
                            Text(W("rug.previewTag").uppercased())
                                .font(.caption2.weight(.heavy)).foregroundStyle(.black)
                                .padding(.horizontal, 9).padding(.vertical, 3)
                                .background(Theme.accent, in: Capsule())
                                .padding(10)
                        }
                    }
                Text(rug.name).font(.title3.bold()).foregroundStyle(.white)
                if inProgress {
                    Text(W(showWoven ? "rug.wovenNote" : "rug.previewNote")).font(.subheadline).foregroundStyle(.white.opacity(0.7))
                        .multilineTextAlignment(.center)
                    Picker(W("rug.viewSwitch"), selection: $showWoven) {
                        Text(W("rug.viewWoven")).tag(true)
                        Text(W("rug.viewFinished")).tag(false)
                    }
                    .pickerStyle(.segmented).frame(maxWidth: 320)
                    .environment(\.colorScheme, .dark)
                }
                if let year { Text(W("rug.ramadanYear", ["year": year])).font(.subheadline).foregroundStyle(.white.opacity(0.7)) }
                if let note { Text(note).font(.footnote).foregroundStyle(.white.opacity(0.7)).multilineTextAlignment(.center).frame(maxWidth: 320) }
                if let onWeave {
                    Button { onWeave(); dismiss() } label: { Label(W("rug.weaveNext"), systemImage: "arrow.right.circle") }
                        .buttonStyle(.borderedProminent).tint(Theme.accent)
                }
                // Share my rug is always there on a finished everyday rug. The Ramadan sanctuary rugs have no card yet.
                if year == nil, allowShare, ShareCardData.info(for: rug.id) != nil {
                    Button { sharing = true } label: { Label(W(inProgress ? "share.previewButton" : "share.button"), systemImage: "square.and.arrow.up") }
                        .buttonStyle(.borderedProminent).tint(Theme.accent)
                        .padding(.top, 4)
                }
            }
            .padding(24)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            Button { dismiss() } label: {
                Image(systemName: "xmark.circle.fill").font(.title).symbolRenderingMode(.hierarchical).foregroundStyle(.white)
            }
            .padding(16)
            .accessibilityLabel(W("rug.close"))
        }
        .sheet(isPresented: $sharing) { ShareRugSheet(rug: rug, preview: inProgress) }
    }
}

/// The rug in progress, the Ramadan edition, the collection of finished rugs and the rugs still to come.
struct EarnedRug: Identifiable {
    let year: String
    let rug: RugInfo
    var id: String { rug.id }
}

/// A rug opened large. The viewer is presented once, by the screen that holds the list, not by each row.
struct RugViewing: Identifiable {
    let rug: RugInfo
    let year: String?
    let fraction: Double
    var note: String?
    var allowShare = true
    var canWeave = false
    var id: String { rug.id + "|" + (year ?? "") }
}

struct RugSections: View {
    /// The tracker home shows one small card; the collection and Ramadan pick live on their own page.
    enum Mode { case card, collection }
    @Environment(AppModel.self) private var model
    @Binding var viewing: RugViewing?
    var mode: Mode = .card

    private var ownDrawing: String { W("rug.ownDrawing") }

    private func countryName(_ cc: String) -> String { AppWords.formatLocale.localizedString(forRegionCode: cc) ?? cc }

    var body: some View {
        let progress = Rugs.progress(totalThreads: model.rugThreads)
        let current = model.currentRug
        let done = model.finishedRugs
        let specials = Rugs.ramadanRugs(RugCatalog.all)
        let won: [EarnedRug] = model.prefs.ramadanEarned.sorted { $0.key < $1.key }.compactMap { entry in
            specials.first { $0.id == entry.value }.map { EarnedRug(year: entry.key, rug: $0) }
        }
        Group {
            if mode == .card {
                // One Rugs section: the rug being woven, what it means, and the finished collection.
                Section {
                    if let current {
                        HStack(spacing: 14) {
                            Button { viewing = RugViewing(rug: current, year: nil, fraction: progress.fraction) } label: {
                                RugImage(rug: current, fraction: progress.fraction, edge: true).frame(width: 56)
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(W("rug.tapToSee"))
                            VStack(alignment: .leading, spacing: 6) {
                                Text(W("rug.weavingNow")).font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
                                Text(current.name).font(.headline)
                                Text(W("tracker.rugThreads", ["done": Int((progress.fraction * Double(Rugs.threadsPerRug)).rounded()), "total": Rugs.threadsPerRug]))
                                    .font(.caption).foregroundStyle(.secondary)
                                ProgressView(value: progress.fraction).tint(Theme.accent)
                                    .accessibilityLabel(W("rug.progressLabel"))
                            }
                            .accessibilityElement(children: .combine)
                        }
                        Text(W("tracker.rugIntro", ["total": Rugs.threadsPerRug]))
                            .font(.footnote).foregroundStyle(.secondary)
                        Button { viewing = RugViewing(rug: current, year: nil, fraction: progress.fraction) } label: {
                            Text(W("tracker.seeShareRug")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered).tint(Theme.accent)
                    }
                    NavigationLink {
                        TrackerRugsPage(viewing: $viewing)
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(W("tracker.myRugs"))
                                Text(W("tracker.myRugsHint")).font(.caption).foregroundStyle(.secondary)
                            }
                            Spacer()
                            Text(W("tracker.rugsOf", ["n": model.finishedRugCount, "total": Rugs.order(RugCatalog.all, country: model.rugCountry).count]))
                                .foregroundStyle(.secondary)
                        }
                    }
                } header: {
                    Text(W("tracker.rugsTitle"))
                }
            } else {
                if let current { weavingNow(current, progress) }
                chooseNext(current: current, done: done)
                ramadanSection(specials)
                collection(done: done, won: won, progress: progress)
            }
        }
        // On the last day of Ramadan the rug is unlocked as the tracker opens, and again when a tick makes it count.
        .task(id: model.ramadanRug) { model.settleRamadanRug() }
    }

    // MARK: Weaving now

    private func weavingNow(_ current: RugInfo, _ progress: Rugs.Progress) -> some View {
        Section {
            VStack(spacing: 10) {
                Text(W("rug.weavingNow").uppercased()).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Button { viewing = RugViewing(rug: current, year: nil, fraction: progress.fraction) } label: {
                    RugImage(rug: current, fraction: progress.fraction, edge: true).frame(width: 220)
                        .overlay(alignment: .bottom) {
                            Text(W("rug.tapSeeFinished")).font(.caption2.weight(.semibold)).foregroundStyle(.white)
                                .padding(.horizontal, 8).padding(.vertical, 3)
                                .background(.black.opacity(0.55), in: Capsule()).padding(.bottom, 8)
                        }
                }
                .buttonStyle(.plain)
                .accessibilityLabel(W("rug.tapToSee"))
                VStack(spacing: 5) {
                    Text(current.name).font(.title3.bold())
                    Text(W("rug.threadsOf", ["n": progress.woven])).font(.caption).foregroundStyle(.secondary)
                    ProgressView(value: progress.fraction).tint(Theme.accent)
                        .accessibilityLabel(W("rug.progressLabel"))
                    Text(W("rug.help")).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                }
                .accessibilityElement(children: .combine)
                Button { viewing = RugViewing(rug: current, year: nil, fraction: progress.fraction) } label: {
                    Text(W("rug.previewShare")).font(.subheadline.weight(.semibold)).frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Theme.accent)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 4)
        }
    }

    // MARK: Choose what comes next

    private func chooseNext(current: RugInfo?, done: [RugInfo]) -> some View {
        let order = model.rugOrder
        var countries: [String] = []
        for r in order where !countries.contains(r.country) { countries.append(r.country) }
        let home = (model.rugCountry ?? "").uppercased()
        let doneIDs = Set(done.map(\.id))
        let canChoose = model.canChooseRug
        let chosenNext: String? = model.nextChosenRug?.id
        return Section {
            Text(canChoose ? W("rug.chooseHelp") : W("rug.chooseLater")).font(.caption).foregroundStyle(.secondary)
            if canChoose && !model.pickableRugs.isEmpty {
                Button { withAnimation(.snappy) { model.surpriseRug() } } label: {
                    Label(W("rug.surprise"), systemImage: "sparkles").frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered).tint(Theme.accent)
            }
            ForEach(countries, id: \.self) { cc in
                let rugs = order.filter { $0.country == cc && !doneIDs.contains($0.id) }
                if !rugs.isEmpty {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(countryName(cc)).font(.subheadline.weight(.semibold))
                            Spacer()
                            if cc == home { Text(W("rug.homeCountry")).font(.caption).foregroundStyle(.secondary) }
                            else if !model.isRugOpen(rugs[0]) { Text(W("rug.finishToOpen", ["country": countryName(home)])).font(.caption).foregroundStyle(.secondary) }
                        }
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 12, alignment: .top)], alignment: .leading, spacing: 14) {
                            ForEach(rugs) { r in gridRug(r, current: current, canChoose: canChoose, chosenNext: chosenNext) }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        } header: {
            Text(W("rug.chooseNext"))
        }
    }

    private func gridRug(_ r: RugInfo, current: RugInfo?, canChoose: Bool, chosenNext: String?) -> some View {
        let open = model.isRugOpen(r)
        let isCurrent = r.id == current?.id
        let status = isCurrent ? W("rug.weavingNow") : (!open ? W("rug.lockedLabel") : (r.id == chosenNext ? W("rug.nextChosen") : W("rug.readyToWeave")))
        return Button {
            viewing = RugViewing(rug: r, year: nil, fraction: 1,
                                 note: open ? nil : W("rug.lockedNote"),
                                 allowShare: false,
                                 canWeave: open && !isCurrent)
        } label: {
            VStack(spacing: 4) {
                ZStack {
                    RugImage(rug: r)
                        .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(isCurrent || r.id == chosenNext ? RugMark.colour : .clear, lineWidth: 3))
                        .overlay(alignment: .topTrailing) { if !open { RugLockBadge() } }
                }
                Text(r.name).font(.caption2.weight(.semibold)).lineLimit(2).multilineTextAlignment(.center).foregroundStyle(.primary)
                Text(status).font(.caption2).foregroundStyle(.secondary)
            }
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(r.name), \(status)")
        .accessibilityHint(W("rug.tapToSee"))
    }

    // MARK: Ramadan

    @ViewBuilder
    private func ramadanSection(_ specials: [RugInfo]) -> some View {
        if !specials.isEmpty {
            if Rugs.ramadanEarningEnabled, let ramadan = model.ramadanRug {
                Section { ramadanCard(ramadan, specials) }
            } else {
                Section {
                    Text(W("rug.ramadanPreviewNote")).font(.caption).foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 88), spacing: 12, alignment: .top)], alignment: .leading, spacing: 14) {
                        ForEach(specials) { r in
                            Button { viewing = RugViewing(rug: r, year: nil, fraction: 1, note: ownDrawing, allowShare: false) } label: {
                                VStack(spacing: 4) {
                                    RugImage(rug: r)
                                        .overlay(alignment: .topTrailing) { RugLockBadge() }
                                    Text(r.name).font(.caption2.weight(.semibold)).lineLimit(2).multilineTextAlignment(.center).foregroundStyle(.primary)
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(r.name)
                            .accessibilityHint(W("rug.tapToSee"))
                        }
                    }
                    Text(ownDrawing).font(.caption2).foregroundStyle(.secondary)
                } header: {
                    Text(W("rug.ramadanPreviewTitle"))
                }
            }
        }
    }

    // MARK: Collection

    private func collection(done: [RugInfo], won: [EarnedRug], progress: Rugs.Progress) -> some View {
        Section {
            if done.isEmpty && won.isEmpty {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(Color.secondary.opacity(0.5), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                    .frame(width: 88, height: 134)
                    .overlay(Text(W("rug.collectionEmpty")).font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center).padding(6))
            } else {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 12, alignment: .top)], alignment: .leading, spacing: 14) {
                    ForEach(done) { r in shelfItem(r, label: nil) }
                    ForEach(won) { w in shelfItem(w.rug, label: W("rug.ramadanYear", ["year": w.year]), year: w.year) }
                }
            }
        } header: {
            Text(W("rug.collection"))
        } footer: {
            VStack(alignment: .leading, spacing: 4) {
                if progress.finished > 0 { Text(W("rug.finishedCount", ["n": progress.finished])) }
                Text(W("rug.privateNote"))
            }
        }
    }

    private func shelfItem(_ r: RugInfo, label: String?, year: String? = nil) -> some View {
        Button { viewing = RugViewing(rug: r, year: year, fraction: 1) } label: {
            VStack(spacing: 4) {
                RugImage(rug: r)
                Text(r.name).font(.caption2).lineLimit(2).multilineTextAlignment(.center).foregroundStyle(.primary)
                if let label { Text(label).font(.caption2).foregroundStyle(.secondary) }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label.map { "\(r.name), \($0)" } ?? r.name)
    }

    @ViewBuilder
    private func ramadanCard(_ s: Rugs.RamadanState, _ rugs: [RugInfo]) -> some View {
        let earned = rugs.first { $0.id == s.earned }
        let picked = rugs.first { $0.id == s.pick }
        VStack(alignment: .leading, spacing: 10) {
            Text(W("rug.ramadanTitle")).font(.headline)
            if let earned {
                HStack(alignment: .top, spacing: 14) {
                    Button { viewing = RugViewing(rug: earned, year: s.year, fraction: 1) } label: { RugImage(rug: earned).frame(width: 104) }.buttonStyle(.plain)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(earned.name).font(.title3.bold())
                        Text(W("rug.ramadanEarned")).font(.caption).foregroundStyle(.secondary)
                    }
                }
            } else {
                Text(s.canPick ? W("rug.ramadanPick") : W("rug.ramadanLocked")).font(.caption).foregroundStyle(.secondary)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 80), spacing: 12, alignment: .top)], alignment: .leading, spacing: 14) {
                    ForEach(rugs) { r in
                        let on = r.id == s.pick
                        Button { model.pickRamadanRug(r.id) } label: {
                            VStack(spacing: 4) {
                                RugImage(rug: r)
                                    .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(on ? Theme.accent : .clear, lineWidth: 3))
                                Text(r.name).font(.caption2).lineLimit(2).multilineTextAlignment(.center).foregroundStyle(.primary)
                            }
                        }
                        .buttonStyle(.plain)
                        .disabled(!s.canPick && !on)
                        .opacity(!s.canPick && !on ? 0.4 : 1)
                        .accessibilityLabel(r.name)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                if picked != nil {
                    let shown = min(s.counted, s.required)
                    ProgressView(value: Double(shown), total: Double(s.required)).tint(Theme.accent)
                    Text(W("rug.ramadanProgress", ["done": shown, "n": s.required])).font(.caption).foregroundStyle(.secondary)
                }
                Text(W("rug.ramadanRule", ["n": s.required])).font(.caption).foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }
}

extension View {
    /// Press and hold a prayer row to tick it as made up (qada). A tap ticks it as on time.
    func madeUpMenu(_ prayer: Prayer, _ time: Date, enabled: Bool, model: AppModel) -> some View {
        contextMenu {
            if enabled {
                Button { withAnimation(.snappy) { model.toggleMadeUp(prayer, on: time) } } label: {
                    Label(model.isMadeUp(prayer, on: time) ? W("phone.tracker.madeUpUndo") : W("phone.tracker.madeUp"),
                          systemImage: "arrow.counterclockwise.circle")
                }
            }
        }
    }
}


/// One look for every locked rug: a small quiet lock in the corner, the rug itself always clear.
/// Muted colours only (no orange), readable in light and dark.
enum RugMark {
    /// Dusk Indigo on light, Kiswah Gold on dark: outline for the rug being woven or chosen next.
    static let colour = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.886, green: 0.714, blue: 0.353, alpha: 1)
        : UIColor(red: 0.227, green: 0.204, blue: 0.502, alpha: 1) })
}

struct RugLockBadge: View {
    var body: some View {
        Image(systemName: "lock.fill").font(.caption2).foregroundStyle(.secondary)
            .padding(5).background(.regularMaterial, in: Circle())
            .overlay(Circle().strokeBorder(Color.secondary.opacity(0.4), lineWidth: 1))
            .padding(4)
            .accessibilityHidden(true)
    }
}
