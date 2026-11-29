import SwiftUI

/// Small pieces the guided alerts setup is built from (alerts-guided-v6-mockup.html): the big question, the
/// "Why we ask" box, radio rows, time chips and the big buttons. They follow the five looks through `look.palette`.

/// Type size of the guide. Big and Simple is a little larger, as in the mockup.
func guideScale(_ look: TodayStyle) -> CGFloat { look == .simple ? 1.12 : 1.08 }

/// The question itself, big and bold.
struct GuideQuestion: View {
    @Environment(\.look) private var look
    @ScaledMetric(relativeTo: .title) private var unit: CGFloat = 1
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 24 * guideScale(look) * unit, weight: .bold))
            .foregroundStyle(look.palette.tx)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4).padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

/// "Why we ask", with the link to the three words.
struct GuideWhy: View {
    @Environment(\.look) private var look
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    let text: String
    var onWords: (() -> Void)?
    var body: some View {
        let p = look.palette
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "info.circle").foregroundStyle(p.ac).font(.system(size: 20 * unit))
            VStack(alignment: .leading, spacing: 4) {
                Text(W("guide.why")).font(.system(size: 14 * guideScale(look) * unit, weight: .bold)).foregroundStyle(p.tx)
                Text(text).font(.system(size: 14 * guideScale(look) * unit)).foregroundStyle(p.tx)
                    .fixedSize(horizontal: false, vertical: true)
                if let onWords {
                    Button(action: onWords) {
                        Text(W("guide.threeWordsLink")).font(.system(size: 13.5 * guideScale(look) * unit, weight: .bold)).foregroundStyle(p.actx)
                            .frame(minHeight: 32, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(13)
        .background(p.tint, in: RoundedRectangle(cornerRadius: p.radius))
        .accessibilityElement(children: .contain)
    }
}

/// A grey sub heading above a group ("When should it ring?").
struct GuideSub: View {
    @Environment(\.look) private var look
    let text: String
    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 12.5, weight: .regular)).tracking(0.5)
            .foregroundStyle(look.palette.tx3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 12).padding(.horizontal, 6)
            .accessibilityAddTraits(.isHeader)
    }
}

/// One radio row.
struct GuideRadioItem: Identifiable {
    let id: String
    let title: String
    var detail: String?
    var tag: String?
}

/// A card of radio rows. The picked row has a filled circle with a tick.
struct GuideRadioGroup: View {
    @Environment(\.look) private var look
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    let items: [GuideRadioItem]
    let selected: String
    let pick: (String) -> Void

    var body: some View {
        let p = look.palette
        VStack(spacing: 0) {
            ForEach(Array(items.enumerated()), id: \.element.id) { i, item in
                let on = item.id == selected
                Button { pick(item.id) } label: {
                    HStack(spacing: 14) {
                        ZStack {
                            Circle().strokeBorder(on ? p.ac : p.tx3, lineWidth: 2.5)
                            if on {
                                Circle().fill(p.ac)
                                Image(systemName: "checkmark").font(.system(size: 14, weight: .heavy)).foregroundStyle(p.onBtn)
                            }
                        }
                        .frame(width: 30, height: 30)
                        VStack(alignment: .leading, spacing: 1) {
                            HStack(spacing: 8) {
                                Text(item.title).font(.system(size: 17 * guideScale(look) * unit, weight: .semibold)).foregroundStyle(p.tx)
                                    .fixedSize(horizontal: false, vertical: true)
                                if let tag = item.tag {
                                    Text(tag.uppercased()).font(.system(size: 10.5, weight: .bold)).tracking(0.3)
                                        .foregroundStyle(p.onBtn)
                                        .padding(.horizontal, 8).padding(.vertical, 2)
                                        .background(p.ac, in: Capsule())
                                }
                            }
                            if let d = item.detail {
                                Text(d).font(.system(size: 13 * guideScale(look) * unit)).foregroundStyle(p.tx2)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.horizontal, 16).padding(.vertical, 8)
                    .frame(minHeight: 54 * guideScale(look) / 1.08)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
                if i < items.count - 1 { Rectangle().fill(p.sep).frame(height: 1) }
            }
        }
        .background(p.card)
        .clipShape(RoundedRectangle(cornerRadius: p.radius))
        .overlay(RoundedRectangle(cornerRadius: p.radius).strokeBorder(p.stroke, lineWidth: 1))
    }
}

/// Time chips in a grid: one is picked.
struct GuideChips: View {
    @Environment(\.look) private var look
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    struct Chip: Identifiable { let id: String; let title: String; var detail: String? }
    let chips: [Chip]
    var columns = 3
    let selected: Set<String>
    let pick: (String) -> Void

    var body: some View {
        let p = look.palette
        let grid = Array(repeating: GridItem(.flexible(), spacing: 8), count: columns)
        LazyVGrid(columns: grid, spacing: 8) {
            ForEach(chips) { chip in
                let on = selected.contains(chip.id)
                Button { pick(chip.id) } label: {
                    VStack(spacing: 1) {
                        Text(chip.title).font(.system(size: 15 * guideScale(look) * unit, weight: .semibold))
                            .multilineTextAlignment(.center)
                        if let d = chip.detail {
                            Text(d).font(.system(size: 12 * guideScale(look) * unit)).foregroundStyle(p.tx2)
                        }
                    }
                    .foregroundStyle(on ? p.actx : p.tx)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .padding(.horizontal, 2).padding(.vertical, 4)
                    .background(on ? p.tint : p.card, in: RoundedRectangle(cornerRadius: p.radius))
                    .overlay(RoundedRectangle(cornerRadius: p.radius).strokeBorder(on ? p.ac : p.stroke, lineWidth: 1.5))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// The big button (primary) or its quiet twin.
struct GuideButton: View {
    @Environment(\.look) private var look
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    let title: String
    var quiet = false
    let action: () -> Void
    var body: some View {
        let p = look.palette
        Button(action: action) {
            Text(title).font(.system(size: 17 * guideScale(look) * unit, weight: .bold))
                .foregroundStyle(quiet ? p.tx : p.onBtn)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(quiet ? p.card : p.btn, in: RoundedRectangle(cornerRadius: max(p.radius, 14)))
                .overlay(RoundedRectangle(cornerRadius: max(p.radius, 14)).strokeBorder(quiet ? p.stroke : Color.clear, lineWidth: 1.5))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// A row with an icon, a title, a small line and a chevron (Try it now, Fine tune each prayer).
struct GuideBigRow: View {
    @Environment(\.look) private var look
    @ScaledMetric(relativeTo: .body) private var unit: CGFloat = 1
    let symbol: String
    let title: String
    var detail: String?
    var showsChevron = true
    let action: () -> Void
    var body: some View {
        let p = look.palette
        Button(action: action) {
            HStack(spacing: 12) {
                Image(systemName: symbol).font(.system(size: 20, weight: .medium)).foregroundStyle(p.ac)
                    .frame(width: 40, height: 40)
                    .background(p.tint, in: RoundedRectangle(cornerRadius: 12))
                VStack(alignment: .leading, spacing: 1) {
                    Text(title).font(.system(size: 17 * guideScale(look) * unit, weight: .semibold)).foregroundStyle(p.tx)
                        .fixedSize(horizontal: false, vertical: true)
                    if let detail {
                        Text(detail).font(.system(size: 14 * guideScale(look) * unit)).foregroundStyle(p.tx2)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
                if showsChevron { Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(p.tx3) }
            }
            .padding(.horizontal, 16).padding(.vertical, 12)
            .frame(minHeight: 64)
            .background(p.card, in: RoundedRectangle(cornerRadius: p.radius + 4))
            .overlay(RoundedRectangle(cornerRadius: p.radius + 4).strokeBorder(p.stroke, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

/// The guide's progress: one short bar per question, filled up to the current one.
struct GuideProgress: View {
    @Environment(\.look) private var look
    let total: Int
    let current: Int
    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<total, id: \.self) { i in
                Capsule().fill(i < current ? look.palette.ac : look.palette.sep).frame(height: 5)
            }
        }
        .padding(.horizontal, 18).padding(.vertical, 6)
        .accessibilityHidden(true)
    }
}
