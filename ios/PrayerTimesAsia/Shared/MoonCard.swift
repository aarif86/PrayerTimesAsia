import SwiftUI

/// Our moon: one clean gold crescent with a few rounded, friendly stars. No background behind it.
struct MoonGlyph: View {
    var size: CGFloat = 56
    var stars: Int = 3
    var gold: Color = Color(red: 0.886, green: 0.714, blue: 0.353)

    var body: some View {
        ZStack {
            Circle()
                .fill(gold)
                .frame(width: size * 0.72, height: size * 0.72)
                .mask {
                    ZStack {
                        Rectangle()
                        Circle()
                            .frame(width: size * 0.62, height: size * 0.62)
                            .offset(x: size * 0.17, y: -size * 0.12)
                            .blendMode(.destinationOut)
                    }
                    .compositingGroup()
                }
                .offset(x: -size * 0.1, y: size * 0.04)
            if stars > 0 { RoundedStar().fill(gold).frame(width: size * 0.26, height: size * 0.26).offset(x: size * 0.28, y: -size * 0.24) }
            if stars > 1 { RoundedStar().fill(gold).frame(width: size * 0.15, height: size * 0.15).offset(x: size * 0.38, y: size * 0.06) }
            if stars > 2 { RoundedStar().fill(gold).frame(width: size * 0.12, height: size * 0.12).offset(x: size * 0.16, y: size * 0.28) }
            if stars > 3 { RoundedStar().fill(gold).frame(width: size * 0.1, height: size * 0.1).offset(x: size * 0.4, y: -size * 0.42) }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// A five point star with softly rounded tips.
struct RoundedStar: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = min(rect.width, rect.height) / 2
        var points: [CGPoint] = []
        for i in 0..<10 {
            let angle = Double.pi / 5 * Double(i) - Double.pi / 2
            let radius = i % 2 == 0 ? r : r * 0.5
            points.append(CGPoint(x: c.x + CGFloat(cos(angle)) * radius, y: c.y + CGFloat(sin(angle)) * radius))
        }
        var p = Path()
        p.addLines(points)
        p.closeSubpath()
        // a round line join softens every tip
        return p.strokedPath(StrokeStyle(lineWidth: r * 0.35, lineJoin: .round)).union(p)
    }
}

#if !targetEnvironment(macCatalyst)
/// The words of the moon sighting card, in the language the person follows it in.
enum MoonWords {
    static func lang(_ attributes: MoonActivityAttributes) -> AppLang { AppLang(rawValue: attributes.lang) ?? .en }

    static func label(_ a: MoonActivityAttributes, _ s: MoonActivityAttributes.ContentState) -> String {
        AppWords.text(s.phase == "announced" ? "moon.announcedBy" : "moon.waiting", lang(a), ["authority": a.authorityName])
    }

    static func headline(_ a: MoonActivityAttributes, _ s: MoonActivityAttributes.ContentState) -> String {
        guard s.phase == "announced" else { return AppWords.text("moon.title", lang(a)) }
        return AppWords.text(s.event == "ramadan" ? "moon.ramadanTitle" : "moon.rayaTitle", lang(a))
    }

    /// "Thursday 19 February", in the card's language.
    static func dateText(_ iso: String?, _ a: MoonActivityAttributes) -> String? {
        guard let iso else { return nil }
        let parse = DateFormatter()
        parse.locale = Locale(identifier: "en_US_POSIX")
        parse.dateFormat = "yyyy-MM-dd"
        guard let day = parse.date(from: iso) else { return nil }
        let out = DateFormatter()
        out.locale = lang(a).locale
        out.setLocalizedDateFormatFromTemplate("EEEEdMMMM")
        return out.string(from: day)
    }

    static func body(_ a: MoonActivityAttributes, _ s: MoonActivityAttributes.ContentState) -> String {
        guard s.phase == "announced" else { return AppWords.text("moon.waitingBody", lang(a)) }
        let ramadan = s.event == "ramadan"
        guard let date = dateText(s.date, a) else {
            return AppWords.text(ramadan ? "moon.ramadanAlert" : "moon.rayaAlert", lang(a))
        }
        return AppWords.text(ramadan ? "moon.ramadanBody" : "moon.rayaBody", lang(a), ["date": date])
    }
}

/// The Lock Screen card: navy and gold in the dark, cream and gold in the light, with the batik-like
/// border turning gold once the announcement is in.
struct MoonCard: View {
    let attributes: MoonActivityAttributes
    let state: MoonActivityAttributes.ContentState
    @Environment(\.colorScheme) private var scheme

    private var announced: Bool { state.phase == "announced" }
    private var gold: Color { scheme == .dark ? Color(red: 0.886, green: 0.714, blue: 0.353) : Color(red: 0.79, green: 0.588, blue: 0.18) }
    private var ink: Color { scheme == .dark ? Color(red: 0.933, green: 0.941, blue: 0.98) : Color(red: 0.082, green: 0.102, blue: 0.271) }

    var body: some View {
        HStack(spacing: 12) {
            MoonGlyph(size: 60, stars: announced ? 4 : 3, gold: gold)
            VStack(alignment: .leading, spacing: 3) {
                Text(MoonWords.label(attributes, state).uppercased())
                    .font(.caption2.weight(.bold)).tracking(0.6).foregroundStyle(gold)
                Text(MoonWords.headline(attributes, state))
                    .font(.system(.headline, design: .rounded, weight: .heavy)).foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
                Text(MoonWords.body(attributes, state))
                    .font(.caption).foregroundStyle(ink.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(scheme == .dark
                      ? LinearGradient(colors: [Color(red: 0.227, green: 0.204, blue: 0.502), Color(red: 0.082, green: 0.102, blue: 0.271)], startPoint: .topLeading, endPoint: .bottomTrailing)
                      : LinearGradient(colors: [.white, Color(red: 0.984, green: 0.937, blue: 0.839)], startPoint: .topLeading, endPoint: .bottomTrailing)))
        .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(announced ? gold : Color.clear, lineWidth: 2))
        .accessibilityElement(children: .combine)
    }
}
#endif
