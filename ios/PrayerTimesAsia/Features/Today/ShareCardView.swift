import SwiftUI
import UIKit

enum ShareCardSize: String, CaseIterable, Identifiable {
    case feed, story
    var id: String { rawValue }
    /// Pixels. Feed is 4 by 5, story is 9 by 16.
    /// Everything sits inside Instagram's safe zone: 100 pixels from the sides, and in 9 by 16 between 340 pixels
    /// from the top and 340 from the bottom. That band is also inside the middle 4 by 5, so Reel, Story and Post
    /// all show every word, even when Instagram crops the picture to fill.
    var height: CGFloat { self == .feed ? 1350 : 1920 }
    static let width: CGFloat = 1080
}

private extension ShareCardInfo.Glow {
    var color: Color {
        switch self {
        case .gold: return Color(red: 226 / 255, green: 182 / 255, blue: 90 / 255)
        case .teal: return Color(red: 90 / 255, green: 200 / 255, blue: 190 / 255)
        case .coral: return Color(red: 230 / 255, green: 110 / 255, blue: 90 / 255)
        case .amber: return Color(red: 230 / 255, green: 170 / 255, blue: 90 / 255)
        }
    }
}

private let cardGold = Color(red: 226 / 255, green: 182 / 255, blue: 90 / 255)
private let siteName = "prayertimes.asia"
private let cardNavy = Color(red: 15 / 255, green: 20 / 255, blue: 64 / 255)

/// Soft rays fanning out from the middle, every other wedge.
private struct Rays: Shape {
    var count = 18
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = max(rect.width, rect.height)
        var p = Path()
        for i in stride(from: 0, to: count, by: 2) {
            let a0 = Double(i) / Double(count) * 360
            let a1 = Double(i + 1) / Double(count) * 360
            p.move(to: c)
            p.addArc(center: c, radius: r, startAngle: .degrees(a0), endAngle: .degrees(a1), clockwise: false)
            p.closeSubpath()
        }
        return p
    }
}

/// A few fixed sparkles as fractions of the picture, so every card of one size looks the same.
private let sparkles: [(x: Double, y: Double, r: Double)] = [
    (0.07, 0.16, 7), (0.88, 0.18, 5), (0.05, 0.40, 5), (0.95, 0.38, 6), (0.10, 0.60, 6),
    (0.93, 0.62, 5), (0.06, 0.82, 7), (0.90, 0.80, 6), (0.30, 0.12, 4), (0.72, 0.09, 4),
]

/// The collectible rug card: navy, soft glow with faint rays, a gold framed portrait card holding the rug.
/// Drawn at 1080 points wide so the picture is 1080 pixels at scale 1. Fixed colours and sizes, so the
/// app look, light or dark, and the text size never change it. No stats, no streak, no date, no name.
struct RugShareCard: View {
    let rug: RugInfo
    let info: ShareCardInfo
    let size: ShareCardSize
    let head: String
    let ask: String
    let setLabel: String
    let numberText: String
    let button: String
    let legal: String

    private var picture: UIImage? {
        guard let path = Bundle.main.path(forResource: rug.resource, ofType: "webp") else { return nil }
        return UIImage(contentsOfFile: path)
    }

    var body: some View {
        let w = ShareCardSize.width
        let h = size.height
        let glow = info.glow.color
        let story = size == .story
        let side: CGFloat = 100
        let textW = w - side * 2
        let top: CGFloat = story ? 340 : 90
        let headH: CGFloat = story ? 150 : 170
        let cw: CGFloat = story ? 500 : 440
        let ch = cw * 1.42
        let k = cw / 445
        ZStack {
            LinearGradient(colors: [Color(red: 0.11, green: 0.12, blue: 0.31), Color(red: 0.05, green: 0.06, blue: 0.18)],
                           startPoint: .top, endPoint: .bottom)
            Rays().fill(RadialGradient(colors: [glow.opacity(0.14), glow.opacity(0.0)], center: .center,
                                       startRadius: 40, endRadius: h * 0.6))
            RadialGradient(colors: [glow.opacity(0.30), glow.opacity(0.0)], center: UnitPoint(x: 0.5, y: story ? 0.42 : 0.40),
                           startRadius: 20, endRadius: w * 0.62)
            ForEach(0..<sparkles.count, id: \.self) { i in
                Circle().fill(glow.opacity(0.7)).frame(width: sparkles[i].r * 2, height: sparkles[i].r * 2)
                    .position(x: w * sparkles[i].x, y: h * sparkles[i].y)
            }
            VStack(spacing: 0) {
                Text(head)
                    .font(.system(size: story ? 72 : 76, weight: .bold)).foregroundStyle(.white)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
                    .frame(width: textW, height: headH)
                    .padding(.top, top)
                card(width: cw, height: ch, k: k)
                    .padding(.top, story ? 30 : 24)
                Text(ask)
                    .font(.system(size: story ? 56 : 58, weight: .bold)).foregroundStyle(cardGold)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
                    .frame(width: textW, height: story ? 80 : 84)
                    .padding(.top, story ? 24 : 24)
                Text(button)
                    .font(.system(size: 36, weight: .bold)).foregroundStyle(cardNavy)
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .padding(.horizontal, 40).frame(height: 76)
                    .background(cardGold, in: Capsule())
                    .frame(maxWidth: textW)
                    .padding(.top, 20)
                Text(siteName)
                    .font(.system(size: 32)).foregroundStyle(Color(red: 0.66, green: 0.68, blue: 0.87))
                    .padding(.top, 20)
                Text(legal)
                    .font(.system(size: 24)).foregroundStyle(Color(red: 0.54, green: 0.56, blue: 0.75))
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.7)
                    .frame(width: textW)
                    .padding(.top, 10)
                Spacer(minLength: 0)
            }
            .frame(width: w, height: h, alignment: .top)
        }
        .frame(width: w, height: h)
        .clipped()
        .environment(\.colorScheme, .dark)
        .environment(\.dynamicTypeSize, .large)
    }

    private func card(width cw: CGFloat, height ch: CGFloat, k: CGFloat) -> some View {
        let gold = LinearGradient(colors: [Color(red: 0.95, green: 0.85, blue: 0.55), Color(red: 0.79, green: 0.63, blue: 0.29),
                                           Color(red: 0.95, green: 0.85, blue: 0.55), Color(red: 0.72, green: 0.54, blue: 0.20)],
                                  startPoint: .topLeading, endPoint: .bottomTrailing)
        return ZStack {
            RoundedRectangle(cornerRadius: 44 * k, style: .continuous).fill(cardNavy)
            RoundedRectangle(cornerRadius: 44 * k, style: .continuous).strokeBorder(gold, lineWidth: 8 * k)
            VStack(spacing: 0) {
                HStack {
                    Text(setLabel.uppercased()).font(.system(size: 26 * k, weight: .semibold)).tracking(5 * k).foregroundStyle(cardGold)
                        .lineLimit(1).minimumScaleFactor(0.6)
                    Spacer(minLength: 8)
                    Text(numberText).font(.system(size: 28 * k, weight: .medium)).foregroundStyle(.white).lineLimit(1)
                }
                .padding(.top, 38 * k)
                Spacer(minLength: 12 * k)
                if let picture {
                    Image(uiImage: picture).resizable().scaledToFit()
                        .shadow(color: .black.opacity(0.45), radius: 14 * k, y: 8 * k)
                } else {
                    Color.white.opacity(0.1).aspectRatio(660.0 / 1004.0, contentMode: .fit)
                }
                Spacer(minLength: 12 * k)
                Rectangle().fill(cardGold.opacity(0.45)).frame(height: 2 * k)
                Text(info.name)
                    .font(.system(size: 31 * k, weight: .semibold)).foregroundStyle(.white)
                    .multilineTextAlignment(.center).lineLimit(2).minimumScaleFactor(0.6)
                    .frame(maxWidth: .infinity, minHeight: 80 * k)
            }
            .padding(.horizontal, 36 * k)
            .padding(.bottom, 14 * k)
        }
        .frame(width: cw, height: ch)
        .shadow(color: .black.opacity(0.4), radius: 28, y: 14)
    }
}

/// Builds the card in the app words and draws it to a picture on the phone. Nothing is uploaded.
enum ShareCardMaker {
    /// A preview of a rug still being woven says "Weaving now", never that it is woven or unlocked, and shows
    /// no numbers, no streak. Its headline and question come from the lines that stay true for an unfinished rug.
    static func card(rug: RugInfo, size: ShareCardSize, pair: SharePair, preview: Bool = false) -> RugShareCard? {
        guard let info = ShareCardData.info(for: rug.id) else { return nil }
        let head = preview ? W("shareCard.prevHead\((pair.head - 1) % 3 + 1)") : W("shareCard.head\(pair.head)")
        let ask = W("shareCard.ask\(preview && pair.ask == 1 ? 2 : pair.ask)")
        return RugShareCard(rug: rug, info: info, size: size,
                            head: head, ask: ask,
                            setLabel: W(info.setKey),
                            numberText: preview ? W("shareCard.weavingNow") : W("shareCard.number", ["n": info.number, "t": info.total]),
                            button: W("shareCard.button"), legal: W("shareCard.legal"))
    }

    @MainActor
    static func picture(rug: RugInfo, size: ShareCardSize, pair: SharePair, preview: Bool = false) -> UIImage? {
        guard let card = card(rug: rug, size: size, pair: pair, preview: preview) else { return nil }
        let renderer = ImageRenderer(content: card)
        renderer.scale = 1
        return renderer.uiImage
    }

    /// The plain words a screen reader reads for the picture.
    static func altText(rug: RugInfo) -> String {
        guard let info = ShareCardData.info(for: rug.id) else { return rug.name }
        return W("shareCard.alt", ["name": info.name, "set": W(info.setKey)])
    }
}

/// The system share sheet. `done` says whether the person really sent it somewhere.
struct ActivityView: UIViewControllerRepresentable {
    let items: [Any]
    var done: (Bool) -> Void = { _ in }
    func makeUIViewController(context: Context) -> UIActivityViewController {
        let c = UIActivityViewController(activityItems: items, applicationActivities: nil)
        c.completionWithItemsHandler = { _, completed, _, _ in done(completed) }
        return c
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

/// The preview: the card, a small switch for 9 by 16 or 4 by 5 (9 by 16 first, it fits Reel, Story and Post), and the Share button.
struct ShareRugSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let rug: RugInfo
    /// The rug is still being woven, so the card is a preview.
    var preview = false
    /// Called when the picture was really shared.
    var onShared: () -> Void = {}
    @State private var size: ShareCardSize = .story
    @State private var pair: SharePair?
    @State private var image: UIImage?
    @State private var showSystemShare = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 14) {
                Picker(W(preview ? "shareCard.titlePreview" : "shareCard.title"), selection: $size) {
                    Text(W("shareCard.sizeFeed")).tag(ShareCardSize.feed)
                    Text(W("shareCard.sizeStory")).tag(ShareCardSize.story)
                }
                .pickerStyle(.segmented)
                if let image {
                    Image(uiImage: image).resizable().scaledToFit()
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                        .accessibilityLabel(ShareCardMaker.altText(rug: rug))
                        .frame(maxHeight: .infinity)
                } else {
                    Spacer()
                }
                Text(W("shareCard.note")).font(.caption).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Button { showSystemShare = true } label: {
                    Label(W("shareCard.share"), systemImage: "square.and.arrow.up").frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent).controlSize(.large)
                .disabled(image == nil)
            }
            .padding(16)
            .navigationTitle(W(preview ? "shareCard.titlePreview" : "shareCard.title"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button(W("common.done")) { dismiss() } } }
        }
        .task {
            if pair == nil { pair = model.nextSharePair() }
            redraw()
        }
        .onChange(of: size) { _, _ in redraw() }
        .sheet(isPresented: $showSystemShare) {
            if let image {
                ActivityView(items: [image, W(preview ? "shareCard.captionPreview" : "shareCard.caption")]) { completed in
                    if completed { onShared(); dismiss() }
                }
                .presentationDetents([.medium, .large])
            }
        }
    }

    @MainActor private func redraw() {
        guard let pair else { return }
        image = ShareCardMaker.picture(rug: rug, size: size, pair: pair, preview: preview)
    }
}

struct ShareSession: Identifiable {
    let rug: RugInfo
    let nudgeID: String
    var id: String { nudgeID }
}

/// The soft card on the Prayer screen at a happy moment. First ask right away, then a gentle reminder a day
/// later and another three days after that, then it stops. Never close to the next prayer. The switch in
/// Settings turns the card off and the Share my rug button in the collection stays.
struct ShareNudgeCard: View {
    @Environment(AppModel.self) private var model
    /// Time of the next prayer, to stay away from the minutes before it.
    var next: Date?
    var dayOffset: Int
    @State private var sharing: ShareSession?
    private var activeID: String? { model.prefs.shareActiveID }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 60)) { context in
            content(now: context.date)
        }
        .sheet(item: $sharing) { session in
            ShareRugSheet(rug: session.rug) { stop(session.nudgeID) }
        }
        .task { model.detectShareMoments() }
        .onChange(of: model.finishedRugCount) { _, _ in model.detectShareMoments() }
    }

    private func isQuiet(_ now: Date) -> Bool {
        dayOffset != 0 || (next.map { $0.timeIntervalSince(now) < ShareNudges.quietBeforePrayer } ?? false)
    }

    private func rug(_ n: ShareNudge) -> RugInfo? {
        guard let id = n.rugId, ShareCardData.info(for: id) != nil else { return nil }
        return RugCatalog.all.first { $0.id == id }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let p = model.prefs
        // Tracker off means no rug cards at all.
        let on = p.trackerEnabled && p.shareSuggestions
        if let id = activeID, let n = p.shareNudges[id], let r = rug(n), on, !isQuiet(now) {
            card(n, r)
        } else if activeID == nil, !isQuiet(now),
                  let due = ShareNudges.due(p.shareNudges, now: now.timeIntervalSince1970, lastPromptAt: p.shareLastPromptAt,
                                            enabled: on), rug(due) != nil {
            Color.clear.frame(height: 0).task(id: due.id) {
                model.prefs.shareNudges[due.id] = ShareNudges.afterShown(due, now: now.timeIntervalSince1970)
                model.prefs.shareLastPromptAt = now.timeIntervalSince1970
                model.prefs.shareActiveID = due.id
            }
        }
    }

    private func card(_ n: ShareNudge, _ r: RugInfo) -> some View {
        let reminder = ShareNudges.isReminder(n)
        return HStack(alignment: .top, spacing: 12) {
            RugImage(rug: r).frame(width: 54)
            VStack(alignment: .leading, spacing: 6) {
                Text(W("share.rugTitle")).font(.headline)
                Text(W(reminder ? "share.rugRemind" : "share.rugBody")).font(.caption).foregroundStyle(.secondary)
                HStack(spacing: 10) {
                    Button { sharing = ShareSession(rug: r, nudgeID: n.id) } label: { Text(W("share.button")).font(.subheadline.weight(.semibold)) }
                        .buttonStyle(.borderedProminent).tint(Theme.accent)
                    if n.shown < ShareNudges.maxShows {
                        Button { model.prefs.shareActiveID = nil } label: { Text(W("share.remindLater")).font(.subheadline) }
                            .buttonStyle(.bordered)
                    }
                }
            }
            Spacer(minLength: 0)
            Button { stop(n.id) } label: { Image(systemName: "xmark").font(.caption.weight(.bold)).padding(6) }
                .buttonStyle(.plain)
                .accessibilityLabel(W("common.dismiss"))
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    /// The small cross, or a finished share, ends this moment for good. Remind me later keeps the reminders coming.
    private func stop(_ id: String) {
        if let cur = model.prefs.shareNudges[id] { model.prefs.shareNudges[id] = ShareNudges.finished(cur) }
        model.prefs.shareActiveID = nil
    }
}
