import SwiftUI

/// "See the widgets": every widget the app has, as it will look in each of the five looks,
/// in Light and Dark. Drawn with the same faces the real widgets use, so it cannot drift.
struct WidgetPreviewView: View {
    @Environment(AppModel.self) private var model
    @State private var style: TodayStyle?
    @State private var scheme: Scheme = .auto
    /// Only for looking here; each real widget keeps its own choice in Edit Widget.
    @State private var show = WidgetShow()

    enum Scheme: String, CaseIterable, Identifiable {
        case auto, light, dark
        var id: String { rawValue }
        var label: String {
            switch self {
            case .auto: W("menu.auto")
            case .light: W("appearance.light")
            case .dark: W("appearance.dark")
            }
        }
    }

    var body: some View {
        let look = (self.style ?? demoStyle ?? model.prefs.todayStyle).look
        ScrollView {
            VStack(spacing: 18) {
                looks(selected: look)
                Picker("", selection: $scheme) {
                    ForEach(Scheme.allCases) { Text($0.label).tag($0) }
                }
                .pickerStyle(.segmented)
                .padding(.horizontal, 20)
                VStack(alignment: .leading, spacing: 8) {
                    Toggle(W("widget.showPlace"), isOn: $show.place)
                    Toggle(W("widget.showDates"), isOn: $show.dates)
                    Text(W("widget.editIphone")).font(.footnote).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 20)
                if let snapshot = adjusted(look: look) {
                    TimelineView(.everyMinute) { context in
                        gallery(snapshot, date: context.date, look: look)
                    }
                }
                Text(W("phone.widget.howTo"))
                    .font(.footnote)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
            .padding(.vertical, 12)
        }
        .background(SkyNow())
        .navigationTitle(W("widget.galleryTitle"))
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The look chips, by their full names, side by side, so none is cut short.
    private func looks(selected: TodayStyle) -> some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(TodayStyle.looks) { look in
                    Button { self.style = look } label: {
                        Text(look.label)
                            .font(.system(size: 15, weight: .semibold))
                            .padding(.horizontal, 14).padding(.vertical, 8)
                            .background(look == selected ? Color.primary.opacity(0.16) : Color.primary.opacity(0.06), in: Capsule())
                            .foregroundStyle(.primary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(look == selected ? .isSelected : [])
                }
            }
            .padding(.horizontal, 20)
        }
    }

    /// The app's own snapshot, wearing the look and Light or Dark picked on this page.
    private func adjusted(look: TodayStyle) -> WidgetSnapshot? {
        guard var s = WidgetBridge.snapshot(model) else { return nil }
        s.style = look
        switch scheme {
        case .auto: break
        case .light: s.appearance = "light"
        case .dark: s.appearance = "dark"
        }
        return s
    }

    // MARK: The widgets

    private func gallery(_ s: WidgetSnapshot, date: Date, look: TodayStyle) -> some View {
        VStack(alignment: .leading, spacing: 22) {
            section(W("widget.sectionHome")) {
                item(W("widget.nextName"), W("widget.nextHint")) {
                    VStack(alignment: .leading, spacing: 12) {
                        label(W("widget.sizeSmall")); main(s, date, look, .small, w: 158, h: 158)
                        label(W("widget.sizeMedium")); main(s, date, look, .medium, w: 338, h: 158)
                    }
                }
                item(W("widget.stripName"), W("widget.stripHint")) {
                    label(W("widget.sizeMedium"))
                    main(s, date, look, .strip, w: 338, h: 158)
                }
                item(W("widget.timetableName"), W("widget.timetableHint")) {
                    label(W("widget.sizeLarge"))
                    main(s, date, look, .large, w: 338, h: 354)
                }
                item(W("widget.nowNextName"), W("widget.nowNextHint")) {
                    label(W("widget.sizeSmall"))
                    framed(s, w: 158, h: 158, bg: WidgetMore.background(s, date: date, style: look, prayer: nil)) {
                        WidgetNowNextFace(snapshot: s, date: date, style: look)
                    }
                }
                item(W("widget.currentName"), W("widget.currentHint")) {
                    label(W("widget.sizeSmall"))
                    framed(s, w: 158, h: 158, bg: WidgetMore.background(s, date: date, style: look, prayer: WidgetCurrentFace.prayer(s, date))) {
                        WidgetCurrentFace(snapshot: s, date: date, style: look)
                    }
                }
                if let day = s.day(containing: date) {
                    item(W("widget.dayBarName"), W("widget.dayBarHint")) {
                        label(W("widget.sizeMedium"))
                        framed(s, w: 338, h: 158, bg: WidgetMore.background(s, date: date, style: look, prayer: nil)) {
                            WidgetDayBarFace(snapshot: s, day: day, date: date, style: look)
                        }
                    }
                }
                item(W("widget.hijriName"), W("widget.hijriHint")) {
                    label(W("widget.sizeLarge"))
                    framed(s, w: 338, h: 354, bg: WidgetMore.background(s, date: date, style: look, prayer: nil)) {
                        WidgetHijriFace(snapshot: s, date: date, style: look)
                    }
                }
            }
            section(W("widget.sectionLock")) {
                item(W("widget.lockName"), W("widget.lockHint")) {
                    lockScreen(s, date)
                }
            }
            #if !targetEnvironment(macCatalyst)
            section(W("phone.settings.countdownTitle")) {
                item(W("widget.liveCardName"), W("phone.settings.countdownSub")) {
                    liveCard(s)
                }
                item(W("widget.islandName"), W("phone.settings.countdownWhere")) {
                    island(s, date)
                }
            }
            #endif
        }
        .frame(maxWidth: .infinity)
    }

    private func section<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            Text(title).font(.title3.weight(.bold)).accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(.horizontal, 20)
    }

    private func item<C: View>(_ title: String, _ hint: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.headline)
            Text(hint).font(.footnote).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            content().padding(.top, 4)
        }
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
    }

    /// A widget frame: size, the look's backdrop, rounded corners.
    private func framed<F: View>(_ s: WidgetSnapshot, w: CGFloat, h: CGFloat, bg: AnyView, @ViewBuilder _ face: () -> F) -> some View {
        AnyView(face())
            .frame(width: w, height: h)
            .background(bg)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
            .widgetScheme(s)
    }

    /// Next prayer, Day strip or Today's timetable, with the switches at the top of this page.
    private func main(_ s: WidgetSnapshot, _ date: Date, _ look: TodayStyle, _ size: WidgetSize, w: CGFloat, h: CGFloat) -> some View {
        framed(s, w: w, h: h, bg: WidgetFace.background(s, date: date, style: look, size: size)) {
            WidgetFace(snapshot: s, date: date, style: look, size: size, show: show)
        }
    }

    // MARK: Lock Screen

    private func lockScreen(_ s: WidgetSnapshot, _ date: Date) -> some View {
        let backdrop = LinearGradient(colors: [Color(red: 0.12, green: 0.2, blue: 0.36), Color(red: 0.32, green: 0.22, blue: 0.4)],
                                      startPoint: .top, endPoint: .bottom)
        return VStack(alignment: .leading, spacing: 14) {
            if let p = s.next(after: date) {
                let fast = s.fastMoment(at: date)
                let time = fast?.time ?? p.time
                let symbol = fast?.symbol ?? p.prayer.symbol
                let name = fast?.label ?? s.name(p.prayer, at: p.time)
                let short = s.format(time).replacingOccurrences(of: " AM", with: "").replacingOccurrences(of: " PM", with: "")
                label(W("widget.lockBox"))
                VStack(alignment: .leading, spacing: 1) {
                    Label(name, systemImage: symbol).font(.headline)
                    Text(s.format(time)).font(.system(.body, design: .rounded).weight(.semibold))
                    WidgetText.countdown(date, time, window: WidgetText.tightWindow).font(.caption.monospacedDigit())
                }
                .frame(width: 160, alignment: .leading)
                .padding(12)
                .background(Color.white.opacity(0.18), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                label(W("widget.lockCircle"))
                ZStack {
                    Circle().fill(Color.white.opacity(0.18))
                    VStack(spacing: 0) {
                        Image(systemName: symbol).font(.caption2)
                        Text(short).font(.system(size: 13, weight: .semibold, design: .rounded)).minimumScaleFactor(0.6)
                        WidgetText.countdown(date, time, window: WidgetText.tightWindow)
                            .font(.system(size: 10, weight: .medium, design: .rounded)).monospacedDigit().minimumScaleFactor(0.6)
                    }
                    .lineLimit(1).padding(.horizontal, 6)
                }
                .frame(width: 72, height: 72)
                label(W("widget.lockLine"))
                Label {
                    Text("\(name) \(short) · ") + WidgetText.countdown(date, time, window: WidgetText.tightWindow)
                } icon: {
                    Image(systemName: symbol)
                }
                .font(.subheadline.weight(.semibold))
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .frame(width: 338, alignment: .leading)
        .background(backdrop, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .environment(\.colorScheme, .dark)
    }

    // MARK: Live countdown

    #if !targetEnvironment(macCatalyst)
    /// What the running countdown would carry: the next prayer, plus today and tomorrow with the look.
    private func liveState(_ s: WidgetSnapshot) -> PrayerActivityAttributes.ContentState? {
        guard let n = s.next(after: .now) else { return nil }
        var slim = s
        slim.days = Array(s.days.prefix(2))
        slim.fasts = nil
        return PrayerActivityAttributes.ContentState(
            prayerName: s.name(n.prayer, at: n.time), symbol: n.prayer.symbol, time: n.time,
            timeText: s.format(n.time), endsAt: nil, snapshot: try? JSONEncoder().encode(slim), updated: .now)
    }

    /// The Lock Screen card, built the way the running countdown builds it.
    @ViewBuilder
    private func liveCard(_ s: WidgetSnapshot) -> some View {
        if let state = liveState(s) {
            PrayerLockCard(state: state, isStale: false)
                .frame(width: 338)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .shadow(color: .black.opacity(0.2), radius: 12, y: 5)
                .allowsHitTesting(false)
        }
    }

    /// The top of the screen: the small pill, and the larger one when you touch and hold it.
    @ViewBuilder
    private func island(_ s: WidgetSnapshot, _ date: Date) -> some View {
        if let n = s.next(after: date) {
            let glow = Color(red: 1, green: 0.78, blue: 0.54)
            let countdown = Text(timerInterval: date...max(date, n.time), countsDown: true).monospacedDigit()
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: n.prayer.symbol).foregroundStyle(glow)
                    countdown.font(.caption.weight(.semibold)).frame(maxWidth: 56)
                }
                .padding(.horizontal, 14).frame(height: 37)
                .background(Color.black, in: Capsule())
                VStack(spacing: 8) {
                    HStack {
                        Label(s.name(n.prayer, at: n.time), systemImage: n.prayer.symbol).font(.headline).foregroundStyle(glow)
                        Spacer()
                        Text(s.format(n.time)).font(.headline)
                    }
                    HStack {
                        Text(s.placeName).font(.caption).opacity(0.75)
                        Spacer()
                        countdown.font(.title2.weight(.semibold))
                    }
                }
                .padding(16).frame(width: 338)
                .background(Color.black, in: RoundedRectangle(cornerRadius: 36, style: .continuous))
            }
            .foregroundStyle(.white)
            .environment(\.colorScheme, .dark)
        }
    }
    #endif

    /// `-widget-style <style>` (CI screenshots).
    private var demoStyle: TodayStyle? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-widget-style"), i + 1 < args.count else { return nil }
        return TodayStyle(rawValue: args[i + 1])
    }
}
