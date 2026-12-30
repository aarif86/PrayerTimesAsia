import SwiftUI
import Combine
import UserNotifications

/// Settings, laid out the way Apple lays out its own: a short main page of rows
/// that each show the current choice, and every detail one tap deeper.
/// Same groups on Android and the web app.
struct SettingsView: View {
    @AppStorage("macSidebarRight") private var sidebarRight = false
    @Environment(AppModel.self) private var model
    @State private var showReview = false
    @State private var searchText = ""
    @State private var searching = false
    @Environment(\.dismiss) private var dismiss
    @Environment(\.look) private var look
    /// A main tab (no Done button) rather than a sheet.
    var isTab = false
    /// Every half hour of the day, in minutes past midnight.
    static let halfHours = Array(stride(from: 0, to: 1440, by: 30))

    @State private var showRamadanPage = false

    private var ramadanRow: some View {
        SettingsRow(W("alerts.dayRamadan"), icon: "moon.stars.fill", slot: 0, color: Brand.duskIndigo,
                    value: model.prefs.seasonPreview == .off ? W("settings.ramadanStarts") : W("settings.pretendOn"))
    }

    /// "2 notify, 1 alarm", or "Nothing is on".
    private var alertsCount: String {
        let modes = Prayer.allCases.map { model.prefs.alertMode($0) }
        let notify = modes.filter { $0 == .notify }.count
        let alarm = modes.filter { $0 == .alarm }.count
        if notify + alarm == 0 { return model.prefs.anyAlarm ? W("common.on") : W("settings.nothingOn") }
        var parts: [String] = []
        if notify > 0 { parts.append(W("settings.nNotify", ["n": notify])) }
        if alarm > 0 { parts.append(alarm == 1 ? W("phone.settings.oneAlarm") : W("settings.nAlarms", ["n": alarm])) }
        return parts.joined(separator: ", ")
    }

    /// On a Mac there is no Watch, so the row keeps its old name.
    private var devicesRowKey: String {
        #if targetEnvironment(macCatalyst)
        "phone.settings.homeLock"
        #else
        "phone.settings.devicesRow"
        #endif
    }

    private var devicesIcon: String {
        #if targetEnvironment(macCatalyst)
        "iphone"
        #else
        "applewatch"
        #endif
    }

    var body: some View {
        NavigationStack {
            ScrollViewReader { proxy in
            Form {
                // The looks and Light, Dark or Auto, right at the top: two taps to change a look.
                Section {
                    LookPictureStrip()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                // The app's own card: the icon on the navy compass-ring colour. Opens About and credits.
                Section {
                    LookAppCard()
                        .overlay { NavigationLink { AboutPage() } label: { EmptyView() }.opacity(0) }
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                }

                Section {
                    NavigationLink { LocationPage() } label: {
                        SettingsRow(W("settings.location"), icon: "location.fill", slot: 0, color: .blue, value: model.activePlace?.name ?? W("settings.notSet"))
                    }
                    NavigationLink { PrayerTimesPage() } label: {
                        SettingsRow(W("today.title"), icon: "clock.fill", slot: 1, color: .teal, value: model.method.shortName)
                    }
                    Button { model.openAlerts() } label: {
                        HStack {
                            SettingsRow(W("settings.alertsAlarms"), icon: "alarm.fill", slot: 2, color: .red, value: alertsCount)
                            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                        }
                    }
                    .foregroundStyle(.primary)
                } header: {
                    Text(W("settings.groupPrayer"))
                } footer: {
                    Text(W("settings.footPrayer") + " " + W("settings.funMoved"))
                }
                .lookRows(look)

                Section {
                    NavigationLink { LookPage() } label: {
                        SettingsRow(W("settings.textTime"), icon: "textformat.size", slot: 3, color: .purple, value: model.prefs.largeText ? W("settings.biggerText") : "")
                    }
                    #if targetEnvironment(macCatalyst)
                    Toggle(isOn: $sidebarRight) {
                        SettingsRow(W("phone.mac.sidebarRight"), icon: "sidebar.right", color: .gray)
                    }
                    #endif
                    NavigationLink { LanguagePage() } label: {
                        SettingsRow(W("settings.language"), icon: "globe", slot: 4, color: .blue, value: AppLanguageChoice.label(model.appWordsLang))
                    }
                    .accessibilityIdentifier("settings-language-row")
                } header: {
                    Text(W("settings.groupTextLang"))
                } footer: {
                    Text(W("settings.footTextLang"))
                }
                .lookRows(look)

                Section {
                    // One door, not two: the row opens the Ramadan page itself. The extra page only exists for
                    // tester builds, which have the pretend date switch.
                    if SettingsLinks.isTesterBuild || model.prefs.seasonPreview != .off {
                        NavigationLink { RamadanSettingsPage() } label: { ramadanRow }
                    } else {
                        Button { showRamadanPage = true } label: {
                            HStack {
                                ramadanRow
                                Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(.tertiary)
                            }
                        }
                        .foregroundStyle(.primary)
                    }
                    NavigationLink { TrackerPage() } label: {
                        SettingsRow(W("settings.trackerOn"), icon: "checkmark.circle.fill", slot: 1, color: .green, value: model.prefs.trackerEnabled ? W("common.on") : W("common.off"))
                    }
                    NavigationLink { HadithPage() } label: {
                        SettingsRow(W("hadith.title"), icon: "book.fill", slot: 2, color: .brown,
                                    value: model.prefs.showHadith || model.prefs.hadithInAlerts ? W("common.on") : W("common.off"))
                    }
                } header: {
                    Text(W("settings.groupWorship"))
                } footer: {
                    Text(W("settings.footWorship"))
                }
                .lookRows(look)

                // On your devices: widgets, Lock Screen and Apple Watch on one page, and moving to a new phone.
                Section {
                    NavigationLink { LockScreenPage() } label: {
                        SettingsRow(W(devicesRowKey), icon: devicesIcon, slot: 5, color: .indigo,
                                    value: model.prefs.liveActivityEnabled ? W("phone.settings.countdown") : W("phone.settings.countdownOff"))
                    }
                    NavigationLink { MovePhonePage() } label: {
                        SettingsRow(W("settings.movePhone"), icon: "arrow.left.arrow.right", slot: 3, color: .cyan)
                    }
                } header: {
                    Text(W("settings.groupDevices"))
                } footer: {
                    Text(W("settings.footDevices"))
                }
                .lookRows(look)

                Section {
                    NavigationLink { PrivacyPage() } label: {
                        SettingsRow(W("settings.privacyStored"), icon: "hand.raised.fill", slot: 4, color: .blue)
                    }
                } header: {
                    Text(W("settings.groupData"))
                } footer: {
                    Text(W("settings.footData"))
                }
                .lookRows(look)

                Section {
                    NavigationLink { HelpPage() } label: {
                        SettingsRow(W("settings.helpQuestions"), icon: "questionmark.circle.fill", slot: 5, color: Theme.calmTile)
                    }
                    NavigationLink { NoteOrProblemPage() } label: {
                        SettingsRow(W("settings.sendNoteProblem"), icon: "exclamationmark.bubble.fill", slot: 8, color: .red)
                    }
                } header: {
                    Text(W("settings.help"))
                } footer: {
                    Text(W("helpfix.footer"))
                }
                .lookRows(look)

                Section {
                    ShareLink(item: SettingsLinks.appPage,
                              message: Text(W("settings.shareText"))) {
                        SettingsRow(W("settings.share"), icon: "square.and.arrow.up", slot: 0, color: .green)
                    }
                    .foregroundStyle(.primary)
                    NavigationLink { FollowPage() } label: {
                        SettingsRow(W("settings.followUs"), icon: "person.badge.plus", slot: 1, color: .pink)
                    }
                    Button { showReview = true } label: {
                        SettingsRow(W("settings.rateApp"), icon: "star.fill", slot: 2, color: .yellow)
                    }
                    .foregroundStyle(.primary)
                    NavigationLink { PicksPage() } label: {
                        SettingsRow(picksName, icon: "gift.fill", slot: 3, color: .pink, value: model.prefs.showOffers ? W("common.on") : W("common.off"))
                    }
                    NavigationLink { AboutPage() } label: {
                        SettingsRow(W("settings.aboutCredits"), icon: "info.circle.fill", slot: 4, color: .gray)
                    }
                    .id("makers")
                } header: {
                    Text(W("settings.groupShareAbout"))
                } footer: {
                    Text(W("settings.versionN", ["v": Bundle.main.appVersion]))
                        .frame(maxWidth: .infinity, alignment: .center)
                        .padding(.top, 8)
                }
                .lookRows(look)
            }
            .onAppear {
                // `-settings-end` (CI screenshots): open at the bottom group.
                if ProcessInfo.processInfo.arguments.contains("-settings-end") {
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { proxy.scrollTo("makers", anchor: .top) }
                }
            }
            }
            .settingsPage(W("tab.settings"), inline: false)
            .searchable(text: $searchText, isPresented: $searching, placement: .navigationBarDrawer(displayMode: .always), prompt: W("search.settings"))
            .overlay {
                if searching { SettingsSearchResults(query: searchText) { searchText = $0 } }
            }
            .sheet(isPresented: $showReview) { ReviewView() }
            .sheet(isPresented: $showRamadanPage) { RamadanView() }
            .toolbar {
                if !isTab { ToolbarItem(placement: .confirmationAction) { Button(W("common.done")) { dismiss() } } }
            }
        }
    }
}

// MARK: - Building blocks

/// One main-page row: a tonal icon tile (the icon in the look's accent on a soft wash of it,
/// or a band colour in Colour Bands), the name, and the current choice on the right.
struct SettingsRow: View {
    @Environment(\.look) private var look
    let title: String
    let icon: String
    let slot: Int
    let color: Color
    var value: String = ""

    /// Colour Bands' six band colours, as on the web (icon tiles cycle through them).
    private static let bandTiles: [Color] = [
        Color(hex: 0x3A6F63), Color(hex: 0x8A9A52), Color(hex: 0xAB8D3A),
        Color(hex: 0xCD7D38), Color(hex: 0xD3705C), Color(hex: 0xC9565D)
    ]

    init(_ title: String, icon: String, slot: Int = 0, color: Color, value: String = "") {
        self.title = title; self.icon = icon; self.slot = slot; self.color = color; self.value = value
    }

    private var tileSize: CGFloat { look == .simple ? 36 : 32 }

    private var tile: some View {
        let p = look.palette
        let bands = look == .bands
        let fg: Color = bands ? .white : p.actx
        let bg: Color = bands ? Self.bandTiles[slot % 6] : p.tint
        return Image(systemName: icon)
            .font(.system(size: look == .simple ? 18 : 16, weight: .semibold))
            .foregroundStyle(fg)
            .frame(width: tileSize, height: tileSize)
            .background(bg, in: RoundedRectangle(cornerRadius: bands ? 0 : 8, style: .continuous))
            .accessibilityHidden(true)
    }

    var body: some View {
        let p = look.palette
        HStack(spacing: 14) {
            tile
            Text(title)
                .font(look == .simple ? .title3 : .body)
                .foregroundStyle(p.tx)
            Spacer(minLength: 8)
            if !value.isEmpty {
                Text(value)
                    .font(look == .simple ? .body : .subheadline)
                    .foregroundStyle(p.tx2).lineLimit(1)
            }
        }
        .frame(minHeight: look == .simple ? 48 : 0)
        .accessibilityElement(children: .combine)
    }
}

extension View {
    /// Settings rows in the look's colours: a card behind them (none in Colour Bands, which sits on
    /// its flat page) and the look's line between rows.
    func lookRows(_ look: TodayStyle) -> some View {
        let p = look.palette
        return self
            .listRowBackground(look == .bands ? Color.clear : p.card)
            .listRowSeparatorTint(p.sep)
    }
}

/// The card at the top of Settings. The logo never changes; the card follows the look: navy with
/// kawung and stitching (Centre Dial), the sun's curve (Sun Path), a band of green with the six
/// stripes (Colour Bands), a plain card with an accent edge (Big and Simple, Calm Gold).
private struct LookAppCard: View {
    @Environment(\.look) private var look
    @Environment(\.colorScheme) private var scheme

    private var p: LookPalette { look.palette }
    /// Light Sun Path is a pale sky, so its words go dark.
    private var darkWords: Bool { look == .sunPath && scheme == .light }
    private var card: Bool { look == .simple || look == .gold }

    private var nameColor: Color { card ? p.tx : (darkWords ? Color(hex: 0x151A45) : .white) }
    private var lineColor: Color {
        if card { return p.tx2 }
        if darkWords { return Color(hex: 0x4A5080) }
        return look == .bands ? Color.white.opacity(0.85) : Brand.moonText.opacity(0.85)
    }

    var body: some View {
        HStack(spacing: look == .simple ? 16 : 14) {
            Image("AppIconImage")
                .resizable()
                .frame(width: look == .simple ? 76 : 64, height: look == .simple ? 76 : 64)
                .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
                .shadow(color: .black.opacity(0.3), radius: 7, y: 4)
            VStack(alignment: .leading, spacing: 2) {
                Text(W("phone.onboard.title"))
                    .font(look == .simple ? Theme.display(26, .bold) : .title3.weight(.bold))
                    .foregroundStyle(nameColor)
                if look != .simple {
                    Text(W("settings.builtIn")).font(.subheadline).foregroundStyle(lineColor)
                }
                Text(W("settings.versionN", ["v": Bundle.main.appVersion]))
                    .font(look == .simple ? .subheadline : .footnote).foregroundStyle(lineColor)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right").font(.footnote.weight(.semibold)).foregroundStyle(lineColor)
        }
        .padding(look == .bands ? EdgeInsets(top: 22, leading: 20, bottom: 16, trailing: 20) : EdgeInsets(top: 18, leading: 18, bottom: 18, trailing: 18))
        .background { cardBackground }
        .overlay { cardEdge }
        .clipShape(RoundedRectangle(cornerRadius: look == .bands ? 0 : Theme.corner, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityHint(W("settings.sources"))
    }

    @ViewBuilder
    private var cardBackground: some View {
        switch look {
        case .bands:
            ZStack(alignment: .top) {
                Color(hex: 0x3A6F63)
                HStack(spacing: 0) {
                    Color(hex: 0x3A6F63); Color(hex: 0x8A9A52); Color(hex: 0xAB8D3A)
                    Color(hex: 0xCD7D38); Color(hex: 0xD3705C); Color(hex: 0xC9565D)
                }
                .frame(height: 8)
            }
        case .sunPath:
            ZStack {
                LinearGradient(colors: [.dyn(0xBFD9F2, 0x3A3480), .dyn(0xF6E9D5, 0x1D1F55)],
                               startPoint: .topLeading, endPoint: .bottomTrailing)
                Canvas { ctx, size in
                    var path = Path()
                    path.move(to: CGPoint(x: -10, y: size.height - 6))
                    path.addQuadCurve(to: CGPoint(x: size.width + 10, y: size.height - 6),
                                      control: CGPoint(x: size.width / 2, y: -size.height * 0.5))
                    ctx.stroke(path, with: .color(p.ac.opacity(0.55)), lineWidth: 3)
                    ctx.fill(Path(ellipseIn: CGRect(x: size.width * 0.73 - 6, y: 12, width: 12, height: 12)), with: .color(p.ac))
                }
            }
        case .simple, .gold:
            ZStack { Rectangle().fill(.ultraThinMaterial); p.card }
        default:
            ZStack {
                Brand.compassRing
                KawungPattern().opacity(0.16)
            }
        }
    }

    @ViewBuilder
    private var cardEdge: some View {
        switch look {
        case .simple:
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(p.ac, lineWidth: 2)
        case .gold:
            RoundedRectangle(cornerRadius: Theme.corner, style: .continuous).strokeBorder(p.ac, lineWidth: 1)
        case .centre, .list, .dial:
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .strokeBorder(Brand.stitchThread.opacity(0.45), style: StrokeStyle(lineWidth: 1.4, dash: [4, 3.2]))
                .padding(6)
        default:
            EmptyView()
        }
    }
}

enum SettingsLinks {
    /// One link that works for iPhone and Android (the site sends each phone to its store).
    static let appPage = URL(string: "https://prayertimes.asia")!
    static let faq = URL(string: "https://prayertimes.asia/#faq")!
    static let privacy = URL(string: "https://prayertimes.asia/privacy.html")!
    static let terms = URL(string: "https://prayertimes.asia/terms.html")!
    static let join = URL(string: "https://prayertimes.asia/join?from=iphone-app")!
    static let verify = URL(string: "https://prayertimes.asia/verify.html?from=iphone-app")!
    static let newLook = URL(string: "https://prayertimes.asia/new-look.html")!
    static let whatsNew = URL(string: "https://prayertimes.asia/whatsnew.html")!
    static let picksRules = URL(string: "https://prayertimes.asia/barakah-picks.html")!

    /// Our accounts, in the order the Follow us page shows them. Same list as web Settings.tsx
    /// and Android SettingsScreen.kt. An empty handle means the row says Message us.
    static let follow: [FollowLink] = [
        FollowLink(brand: "instagram", name: "Instagram", handle: "@prayertimesasia", color: 0xE1306C,
                   url: URL(string: "https://www.instagram.com/prayertimesasia")!),
        FollowLink(brand: "facebook", name: "Facebook", handle: "Prayer Times Asia", color: 0x1877F2,
                   url: URL(string: "https://www.facebook.com/profile.php?id=61597134915436")!),
        FollowLink(brand: "threads", name: "Threads", handle: "@prayertimesasia", color: 0x000000,
                   url: URL(string: "https://www.threads.com/@prayertimesasia")!),
        FollowLink(brand: "tiktok", name: "TikTok", handle: "@prayertimesasia", color: 0x000000,
                   url: URL(string: "https://www.tiktok.com/@prayertimesasia")!),
        FollowLink(brand: "youtube", name: "YouTube", handle: "@PrayerTimesAsia", color: 0xFF0000,
                   url: URL(string: "https://www.youtube.com/@PrayerTimesAsia")!),
        FollowLink(brand: "whatsapp", name: "WhatsApp", handle: "", color: 0x25D366,
                   url: URL(string: "https://wa.me/message/TZGPNQR3MDUVF1")!),
    ]

    /// TestFlight and debug builds only. The store app never shows tester switches.
    static var isTesterBuild: Bool {
        #if DEBUG
        return true
        #else
        return Bundle.main.appStoreReceiptURL?.lastPathComponent == "sandboxReceipt"
        #endif
    }
}

private struct SettingsPageStyle: ViewModifier {
    let title: String
    let inline: Bool
    func body(content: Content) -> some View {
        content
            .scrollContentBackground(.hidden)
            // On a wide Mac window the list keeps a comfortable reading width.
            .macReadingWidth()
            .background(SkyNow())
            .navigationTitle(title)
            // On a Mac the side bar already says Settings, so the title stays small over the centred list.
            .navigationBarTitleDisplayMode(inline || Device.isMac ? .inline : .large)
    }
}

extension View {
    /// The sky behind every Settings page, and its title.
    func settingsPage(_ title: String, inline: Bool = true) -> some View {
        modifier(SettingsPageStyle(title: title, inline: inline))
    }
}

// MARK: - Location

private struct LocationPage: View {
    @Environment(AppModel.self) private var model
    @State private var showPlaces = false

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Button { showPlaces = true } label: {
                    LabeledContent(W("settings.place"), value: model.activePlace?.name ?? W("settings.notSet"))
                }
                .foregroundStyle(.primary)
            } footer: {
                Text(W("settings.placeFoot"))
            }
            Section {
                Toggle(isOn: $model.prefs.musafirEnabled) {
                    Text(W("settings.musafirMode"))
                    Text(W("settings.musafirModeSub"))
                }
                if model.prefs.musafirEnabled {
                    Button { model.showJourney = true } label: {
                        Label(W("settings.myJourneys"), image: "Tab-journey")
                    }
                }
                FollowTravelRows()
            } header: {
                Text(W("settings.travel"))
            } footer: {
                Text(W("settings.travelAsk") + " " + W("travel.followRecommend"))
            }
        }
        .settingsPage(W("settings.location"))
        .sheet(isPresented: $showPlaces) { PlacesView() }
    }
}

// MARK: - Prayer times

private struct PrayerTimesPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var downloading = false
    @State private var showTimeNote = false

    var body: some View {
        @Bindable var model = model
        Form {
            HaramAlertsSection()
            Section {
                LabeledContent(W("settings.countryRules"), value: model.profile.code.isEmpty ? model.profile.name : "\(model.profile.flag) \(model.profile.name)")
                LabeledContent(W("settings.timesFrom"), value: model.method.shortName)
                LabeledContent(W("settings.timetable"), value: timetableStatus)
                if model.officialSource != nil {
                    Button(downloading ? W("phone.settings.downloading") : W("settings.downloadAgain")) {
                        downloading = true
                        model.refreshOfficialTimetable()
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { downloading = false }
                    }
                    .disabled(downloading)
                }
                NavigationLink(W("settings.howAccurate")) { AccuracyPage() }
            } header: {
                Text(W("settings.groupSource"))
            } footer: {
                Text(W("phone.settings.followAuthority", ["source": model.sourceShort]))
            }

            Section {
                Picker(W("settings.method"), selection: Binding<String?>(
                    get: { CalculationMethod.customAngles(id: model.prefs.methodOverrideID) != nil ? "custom" : model.prefs.methodOverrideID },
                    set: { picked in
                        if picked == "custom" {
                            // Start from the angles the person uses now (snapped to half degrees).
                            let m = model.method
                            model.prefs.methodOverrideID = CalculationMethod.customID(fajr: m.fajrAngle, isha: m.ishaAngle ?? 17)
                        } else {
                            model.prefs.methodOverrideID = picked
                        }
                    })) {
                    Text(W("common.automaticWith", ["name": model.profile.method.shortName])).tag(String?.none)
                    ForEach(CalculationMethod.all) { m in
                        Text(m.name).tag(String?.some(m.id))
                    }
                    Text(W("settings.methodCustom")).tag(String?.some("custom"))
                }
                if let angles = CalculationMethod.customAngles(id: model.prefs.methodOverrideID) {
                    Picker(W("settings.customFajr"), selection: Binding(
                        get: { angles.fajr },
                        set: { model.prefs.methodOverrideID = CalculationMethod.customID(fajr: $0, isha: angles.isha) })) {
                        ForEach(CalculationMethod.customAngleChoices, id: \.self) { d in
                            Text(W("settings.customDegrees", ["n": d.rounded() == d ? String(Int(d)) : String(d)])).tag(d)
                        }
                    }
                    Picker(W("settings.customIsha"), selection: Binding(
                        get: { angles.isha },
                        set: { model.prefs.methodOverrideID = CalculationMethod.customID(fajr: angles.fajr, isha: $0) })) {
                        ForEach(CalculationMethod.customAngleChoices, id: \.self) { d in
                            Text(W("settings.customDegrees", ["n": d.rounded() == d ? String(Int(d)) : String(d)])).tag(d)
                        }
                    }
                }
                Picker(W("settings.asr"), selection: $model.prefs.asrOverride) {
                    Text(W("common.automaticWith", ["name": model.profile.asr == .hanafi ? W("settings.hanafi") : W("settings.shafii")])).tag(AsrSchool?.none)
                    ForEach(AsrSchool.allCases) { Text($0.label).tag(AsrSchool?.some($0)) }
                }
                if model.method.id == "jakim", let place = model.activePlace {
                    let auto = OfficialTimetables.jakimZone(OfficialTimetables.nearestJakimZone(to: place.coordinates), in: model.civil(.now).year)
                    Picker(W("settings.jakimZone"), selection: Binding(
                        get: { model.prefs.jakimZoneOverride.map { OfficialTimetables.jakimPin(OfficialTimetables.jakimPinZone($0, near: place.coordinates)) } },
                        set: { model.prefs.jakimZoneOverride = $0 }
                    )) {
                        Text(W("common.automaticWith", ["name": auto])).tag(String?.none)
                        ForEach(JakimZones.zones) { zone in
                            Text("\(zone.id) · \(zone.areas)").tag(String?.some(OfficialTimetables.jakimPin(zone.id)))
                        }
                    }
                }
            } header: {
                Text(W("settings.groupWorkedOut"))
            } footer: {
                Text(CalculationMethod.customAngles(id: model.prefs.methodOverrideID) != nil ? W("settings.customFoot") : W("settings.calcFootShort"))
            }

            if model.nudgeAvailable {
                Section {
                    ForEach(Nudge.prayers) { prayer in
                        let value = model.prefs.prayerNudge[prayer.rawValue] ?? 0
                        CalmStepper(value: Binding(
                            get: { model.prefs.prayerNudge[prayer.rawValue] ?? 0 },
                            set: { model.prefs.prayerNudge = Nudge.clean(model.prefs.prayerNudge.merging([prayer.rawValue: $0]) { $1 }) }
                        ), range: -Nudge.maxMinutes...Nudge.maxMinutes) {
                            LabeledContent(prayer.name(model.naming),
                                           value: value == 0 ? W("nudge.zero") : W("nudge.min", ["n": Nudge.label(value)]))
                        }
                        .accessibilityLabel(prayer.name(model.naming))
                    }
                    if !model.prefs.prayerNudge.isEmpty {
                        Button(W("nudge.reset")) { model.prefs.prayerNudge = [:] }
                    }
                } header: {
                    Text(W("nudge.title"))
                } footer: {
                    Text(W("nudge.foot"))
                }
            }

            Section {
                HStack {
                    Text(W("settings.hijriDate"))
                    Spacer()
                    Text(model.prefs.hijriAdjustment == 0 ? W("settings.sameDay") : String(format: "%+d day", model.prefs.hijriAdjustment))
                        .foregroundStyle(.secondary)
                    // Plain light buttons so the control follows every look and both modes.
                    Button { model.prefs.hijriAdjustment = max(-2, model.prefs.hijriAdjustment - 1) } label: {
                        Image(systemName: "minus").frame(width: 28, height: 28)
                    }
                    .buttonStyle(.bordered)
                    .disabled(model.prefs.hijriAdjustment <= -2)
                    .accessibilityLabel(W("settings.hijriDate") + " -1")
                    Button { model.prefs.hijriAdjustment = min(2, model.prefs.hijriAdjustment + 1) } label: {
                        Image(systemName: "plus").frame(width: 28, height: 28)
                    }
                    .buttonStyle(.bordered)
                    .disabled(model.prefs.hijriAdjustment >= 2)
                    .accessibilityLabel(W("settings.hijriDate") + " +1")
                }
            } header: {
                Text(W("settings.dates"))
            } footer: {
                Text(W("settings.hijriFoot"))
            }

            Section {
                if let feed = model.officialSource?.calendarFeed {
                    Link(destination: feed) {
                        Label(W("settings.subscribe"), systemImage: "calendar.badge.plus")
                    }
                }
                if let all = CalendarFile.make(model: model, prayers: Prayer.obligatory) {
                    ShareLink(item: all) {
                        Label(W("phone.settings.add30"), systemImage: "calendar")
                    }
                }
                if let work = CalendarFile.make(model: model, prayers: [.dhuhr, .asr]) {
                    ShareLink(item: work) {
                        Label(W("phone.settings.workOnly", ["a": Prayer.dhuhr.name(model.naming), "b": Prayer.asr.name(model.naming)]),
                              systemImage: "briefcase")
                    }
                }
            } header: {
                Text(W("settings.addToCalendar"))
            }

            Section {
                Button { showTimeNote = true } label: {
                    Label(W("settings.timeWrong"), systemImage: "clock")
                }
                Button {
                    model.usageAction("tapVerify")
                    openURL(SettingsLinks.verify)
                } label: {
                    Label(W("phone.settings.helpCheck"), systemImage: "checkmark.seal")
                }
            } header: {
                Text(W("settings.somethingWrong"))
            }
        }
        .settingsPage(W("today.title"))
        .sheet(isPresented: $showTimeNote) { NoteView(kind: .time) }
    }

    private var timetableStatus: String {
        guard let source = model.officialSource else { return W("phone.settings.workedOut") }
        let year = Calendar(identifier: .gregorian).component(.year, from: .now)
        return model.official.hasTable(source, year: year) ? W("phone.settings.savedOffline") : W("phone.settings.downloadsOnline")
    }
}

private struct AccuracyPage: View {
    var body: some View {
        Form {
            Section {
                Text(W("phone.settings.officialDownload"))
                Text(W("phone.settings.elsewhere"))
                Text(W("phone.settings.checkedAgainst"))
            }
            Section {
                LabeledContent("A", value: W("source.gradeA"))
                LabeledContent("B", value: W("phone.settings.confirmedMasjid"))
                LabeledContent("C", value: W("phone.settings.checkedCommunity"))
                LabeledContent("D", value: W("phone.settings.workedOut"))
                LabeledContent("F", value: W("phone.settings.ownShadow"))
            } header: {
                Text(W("phone.settings.letterBeside"))
            } footer: {
                Text(W("phone.settings.falakOnlyChecks"))
            }
        }
        .font(.callout)
        .settingsPage(W("settings.howAccurate"))
    }
}

// MARK: - Look and feel

private struct LookPage: View {
    @Environment(AppModel.self) private var model
    /// The one preview open under its switch, so the page stays calm: See it opens one, Hide or another See it closes it.
    @State private var open: LookPreview?

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle(W("settings.biggerText"), isOn: $model.prefs.largeText)
            } header: {
                Text(W("settings.groupText"))
            }
            Section {
                Toggle(W("settings.hour24"), isOn: $model.prefs.use24Hour)
            } header: {
                Text(W("settings.groupTime"))
            }
            Section {
                row(.nowLine, isOn: $model.prefs.showNowPill, title: "settings.showNowPill", sub: "settings.showNowPillSub")
            } header: {
                Text(W("settings.groupOtherTabs"))
            }
            Section {
                row(.sunnah, isOn: $model.prefs.showSunnah, title: "settings.showSunnah", sub: "settings.showSunnahSub")
                row(.dial, isOn: $model.prefs.showOpening, title: "settings.openingDial", sub: "settings.openingDialSub")
                row(.surprises, isOn: $model.prefs.littleSurprises, title: "settings.surprises", sub: "settings.surprisesSub")
            } header: {
                Text(W("settings.groupOnScreen"))
            } footer: {
                Text(W("settings.lookTip"))
            }
        }
        .settingsPage(W("settings.textTime"))
    }

    /// A switch with its short line, a See it button, and (when open) what the switch shows.
    private func row(_ which: LookPreview, isOn: Binding<Bool>, title: String, sub: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Toggle(isOn: isOn) {
                Text(W(title))
                Text(W(sub))
            }
            Button {
                withAnimation(.easeInOut(duration: 0.25)) { open = open == which ? nil : which }
            } label: {
                Text(W(open == which ? "settings.hidePreview" : "settings.seeIt"))
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Theme.accentText)
            }
            .buttonStyle(.borderless)
            .accessibilityHint(W(title))
            if open == which {
                LookPreviewView(which: which)
                    .padding(.bottom, 4)
                    .transition(.opacity)
            }
        }
    }
}

private enum LookPreview { case nowLine, sunnah, dial, surprises }

/// What each Text and time switch shows, drawn with the app's own pieces so it matches the real thing.
private struct LookPreviewView: View {
    @Environment(AppModel.self) private var model
    let which: LookPreview

    var body: some View {
        Group {
            switch which {
            case .nowLine: nowLine
            case .sunnah: sunnah
            case .dial: OpeningPreview()
            case .surprises: SurprisesPreview()
            }
        }
        .frame(maxWidth: .infinity)
    }

    // The real line, ticking, on a strip of page under it.
    private var nowLine: some View {
        TimelineView(.periodic(from: .now, by: 30)) { context in
            VStack(spacing: 6) {
                NowLineChip(line: NowLine.text(model, at: context.date) ?? W("tab.prayer"))
                RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.06)).frame(height: 10).padding(.horizontal, 28)
                RoundedRectangle(cornerRadius: 6).fill(Color.primary.opacity(0.04)).frame(height: 10).padding(.horizontal, 56)
            }
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity)
            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        }
        .allowsHitTesting(false)
    }

    // A Zohor row as it looks with Show more open: the time, and the sunnah chips under it.
    private var sunnah: some View {
        let accent = model.prefs.todayStyle.palette.accent
        let time = model.day(containing: Date())?.times[.dhuhr]
        return VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(Prayer.dhuhr.name(model.naming)).font(.headline)
                Spacer()
                if let time { Text(model.formatted(time)).font(.headline.monospacedDigit()) }
            }
            HStack(spacing: 8) {
                ForEach(Sunnah.groups(for: .dhuhr), id: \.id) { g in
                    Text(W(g.chipKey, ["n": g.rakaat]))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 9).padding(.vertical, 2)
                        .overlay(Capsule().strokeBorder(accent, lineWidth: 1.5))
                }
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .allowsHitTesting(false)
    }
}

/// The opening dial, small, playing once, with Play again.
private struct OpeningPreview: View {
    @State private var playing = true
    @State private var round = 0

    var body: some View {
        ZStack {
            Brand.nightNavy
            if playing {
                OpeningView(isShowing: $playing)
                    .frame(width: 360, height: 400)
                    .scaleEffect(0.6)
                    .id(round)
            } else {
                Button {
                    round += 1
                    playing = true
                } label: {
                    Label(W("settings.playAgain"), systemImage: "play.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 16).padding(.vertical, 8)
                        .background(.white.opacity(0.15), in: Capsule())
                }
                .buttonStyle(.borderless)
            }
        }
        .frame(height: 240)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

/// One little surprise at a time, moving on by itself every few seconds, with dots to tap.
private struct SurprisesPreview: View {
    @Environment(AppModel.self) private var model
    @State private var index = 0
    private let timer = Timer.publish(every: 3.5, on: .main, in: .common).autoconnect()

    private var items: [(when: String, line: String)] {
        let n = model.naming
        return [
            (W("settings.surpriseQibla"), W("qibla.lockedLine")),
            (W("settings.surpriseFriday"), W("today.jumuahLine")),
            (W("settings.surpriseAlert", ["name": Prayer.fajr.name(n)]), W("alerts.fajrSet", ["name": Prayer.fajr.name(n)])),
            (W("settings.surpriseRamadan"), W("settings.surpriseIftar", ["name": Prayer.maghrib.name(n)])),
        ]
    }

    var body: some View {
        let item = items[index]
        VStack(spacing: 10) {
            VStack(spacing: 4) {
                Text(item.when).font(.caption.weight(.semibold)).foregroundStyle(.secondary)
                Text(item.line).font(.callout).multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 64)
            .id(index)
            .transition(.opacity)
            HStack(spacing: 8) {
                ForEach(items.indices, id: \.self) { i in
                    Button { withAnimation { index = i } } label: {
                        Circle().fill(i == index ? Theme.goldFill : Color.primary.opacity(0.2)).frame(width: 7, height: 7)
                            .frame(width: 22, height: 22)
                    }
                    .buttonStyle(.borderless)
                    .accessibilityLabel(items[i].when)
                }
            }
        }
        .padding(14)
        .background(Color.primary.opacity(0.05), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .onReceive(timer) { _ in withAnimation(.easeInOut(duration: 0.3)) { index = (index + 1) % items.count } }
    }
}

// MARK: - Language

private struct LanguagePage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Picker(W("phone.settings.appWords"), selection: $model.prefs.appLanguageOverride) {
                    Text(W("common.automaticWith", ["name": AppLanguageChoice.label(AppWords.deviceLang())])).tag(AppLanguageChoice?.none)
                    ForEach(AppLanguageChoice.allCases) { Text($0.label).tag(AppLanguageChoice?.some($0)) }
                }
                .accessibilityIdentifier("language-app-words-picker")
                if Bundle.main.localizations.filter({ $0 != "Base" }).count > 1 {
                    Button(W("phone.settings.changeInSettings")) { openSettings() }
                }
            } footer: {
                Text(W("settings.languageFoot"))
            }
            Section {
                Picker(W("settings.names"), selection: $model.prefs.namingOverride) {
                    Text(W("common.automaticWith", ["name": model.personalNaming.language])).tag(NamingStyle?.none)
                    ForEach(NamingStyle.allCases) { Text($0.label).tag(NamingStyle?.some($0)) }
                }
                Toggle(W("phone.settings.localNames"), isOn: $model.prefs.showLocalNames)
            } header: {
                Text(W("settings.names"))
            } footer: {
                Text(W("phone.settings.namesFoot"))
            }
        }
        .settingsPage(W("settings.language"))
    }

    private func openSettings() {
        if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
    }
}

// MARK: - Home and Lock Screen

/// "Follow me when I travel": the switch, the "choose Always" help and the plain notice shown before
/// iOS asks for Always location. It lives on the Location page, next to Musafir mode.
struct FollowTravelRows: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    /// Plain notice shown before iOS asks for "Always" location.
    @State private var showTravelNotice = false

    var body: some View {
        let followBinding = Binding<Bool>(
            get: { model.prefs.followTravel },
            set: { on in
                if on && !model.location.hasAlways { showTravelNotice = true } else { model.prefs.followTravel = on }
            })
        Group {
            Toggle(isOn: followBinding) {
                Text(W("travel.followTitle"))
                Text(W("travel.followSub"))
            }
            if model.prefs.followTravel && !model.location.hasAlways {
                Text(W("travel.followNeedsAlways")).font(.footnote)
                Button(W("travel.openSettings")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            }
        }
        .alert(W("travel.followTitle"), isPresented: $showTravelNotice) {
            Button(W("travel.iphoneDisclosureYes")) { model.prefs.followTravel = true }
            Button(W("travel.iphoneDisclosureNo"), role: .cancel) {}
        } message: {
            Text(W("travel.iphoneDisclosure"))
        }
    }
}

private struct LockScreenPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle(isOn: $model.prefs.liveActivityEnabled) {
                    Text(W("phone.settings.countdownTitle"))
                    Text(W("phone.settings.countdownSub"))
                }
                NavigationLink(W("settings.seeWidgets")) { WidgetPreviewView() }
            } header: {
                Text(W("phone.settings.homeLock"))
            } footer: {
                Text(W("phone.settings.addWidget"))
            }
            #if !targetEnvironment(macCatalyst)
            Section {
                Label(W("phone.settings.watchHow"), systemImage: "applewatch")
            } header: {
                Text(W("phone.settings.watchTitle"))
            } footer: {
                Text(W("phone.settings.watchSends"))
            }
            #endif
        }
        #if targetEnvironment(macCatalyst)
        .settingsPage(W("phone.settings.homeLock"))
        #else
        .settingsPage(W("phone.settings.devicesRow"))
        #endif
    }
}

// MARK: - Ramadan, tracker, hadith

private struct RamadanSettingsPage: View {
    @Environment(AppModel.self) private var model
    @State private var showRamadan = false

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Button { showRamadan = true } label: {
                    Label(W("phone.settings.openRamadan"), systemImage: "moon.stars")
                }
            } footer: {
                Text(W("settings.ramadanFootShort"))
            }
            // Tester builds only, or if it is somehow still on, so it can be turned off.
            if SettingsLinks.isTesterBuild || model.prefs.seasonPreview != .off {
                Section {
                    Picker(W("phone.settings.pretend"), selection: $model.prefs.seasonPreview) {
                        ForEach(SeasonPreview.allCases) { p in Text(p.label).tag(p) }
                    }
                } header: {
                    Text(W("settings.forTesters"))
                } footer: {
                    Text(model.prefs.seasonPreview == .off
                         ? W("settings.pretendFoot")
                         : W("settings.pretendOnFoot"))
                }
            }
        }
        .settingsPage(W("alerts.dayRamadan"))
        .sheet(isPresented: $showRamadan) { RamadanView() }
    }
}

struct TrackerPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle(W("settings.trackerOn"), isOn: $model.prefs.trackerEnabled)
            } footer: {
                Text(W("settings.trackerFootPhone")
                     + (model.prefs.trackerEnabled ? W("settings.trackerNudgeNote") : ""))
            }
            if model.prefs.trackerEnabled {
                Section {
                    Toggle(W("tracker.showRest"), isOn: Binding(get: { !model.prefs.restDaysHidden }, set: { model.prefs.restDaysHidden = !$0 }))
                        .disabled(model.trackerPaused)
                } footer: {
                    Text(model.trackerPaused ? W("tracker.hideRestEndFirst") : W("tracker.showRestSub"))
                }
                Section {
                    Toggle(W("share.settingSwitch"), isOn: $model.prefs.shareSuggestions)
                } footer: {
                    Text(W("shareCard.settingSub"))
                }
            }
        }
        .settingsPage(W("settings.trackerOn"))
    }
}

func funModeName(_ mode: FunMode) -> String {
    switch mode {
    case .surprise: return W("settings.funSurprise")
    case .plain: return W("settings.funPlain")
    case .rhyme: return W("settings.funRhyme")
    case .bulletin: return W("settings.funBulletin")
    case .sun: return W("settings.funSun")
    case .barakah: return W("settings.funBarakah")
    case .arabic: return W("settings.funArabic")
    }
}

/// The name of a voice or a style, as the page shows it.
func reminderPickName(_ key: String) -> String {
    switch key {
    case "classic": return W("reminder.voice.classic")
    case "gentle": return W("reminder.voice.gentle")
    case "encouraging": return W("reminder.voice.encouraging")
    case "mindful": return W("reminder.voice.mindful")
    case "loving": return W("reminder.voice.loving")
    case "caring": return W("reminder.voice.caring")
    default: return FunMode(rawValue: key).map(funModeName) ?? key
    }
}

/// What the Reminders row says: the one pick, or Mix it up every day.
func reminderSummaryName(_ p: Preferences) -> String {
    let picks = FunLines.cleanPicks(p.reminderPicks, mixOn: p.reminderMixOn)
    return p.reminderMixOn && picks.count > 1 ? W("reminder.mix") : reminderPickName(picks[0])
}

/// How should we remind you? A live preview, Mix it up every day, voices and styles, and pet names.
struct FunRemindersPage: View {
    @Environment(AppModel.self) private var model
    @State private var showStyles = false

    var body: some View {
        @Bindable var model = model
        let sample = FunSample(model)
        let picks = FunLines.cleanPicks(model.prefs.reminderPicks, mixOn: model.prefs.reminderMixOn)
        Form {
            Section {
                FunBanner(name: sample.name, line: sample.mixLine(model.prefs.reminderMix, model))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            } header: {
                Text(W("settings.funNext"))
            }
            Section {
                Toggle(isOn: Binding(get: { model.prefs.reminderMixOn },
                                     set: { on in
                                         model.prefs.reminderMixOn = on
                                         model.prefs.reminderPicks = FunLines.cleanPicks(model.prefs.reminderPicks, mixOn: on)
                                     })) {
                    Text(W("reminder.mix"))
                    Text(model.prefs.reminderMixOn ? W("reminder.mixOnSub") : W("reminder.mixOffSub"))
                }
            }
            Section {
                Picker("", selection: $showStyles) {
                    Text(W("reminder.tabVoices")).tag(false)
                    Text(W("reminder.tabStyles")).tag(true)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                ForEach(showStyles ? FunLines.styles : FunLines.voices, id: \.self) { key in
                    Button {
                        toggle(key, picks: picks)
                    } label: {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(reminderPickName(key)).foregroundStyle(.primary)
                                Text(sample.mixLine(ReminderMix(mixOn: false, picks: [key]), model, lang: .en))
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            Spacer(minLength: 8)
                            Image(systemName: "checkmark")
                                .foregroundStyle(Theme.calm)
                                .opacity(picks.contains(key) ? 1 : 0)
                        }
                    }
                    .accessibilityAddTraits(picks.contains(key) ? .isSelected : [])
                }
            } footer: {
                Text(W("settings.funFoot"))
            }
            Section {
                Toggle(isOn: $model.prefs.petNamesOn) {
                    Text(W("reminder.pets"))
                    Text(model.prefs.petNames.isEmpty ? W("reminder.petsSub") : model.prefs.petNames.joined(separator: ", "))
                }
                NavigationLink { PetNamesPage() } label: { Text(W("reminder.choosePets")) }
            }
        }
        .settingsPage(W("reminder.title"))
    }

    private func toggle(_ key: String, picks: [String]) {
        if !model.prefs.reminderMixOn { model.prefs.reminderPicks = [key]; return }
        if picks.contains(key) {
            if picks.count > 1 { model.prefs.reminderPicks = picks.filter { $0 != key } }
        } else {
            model.prefs.reminderPicks = picks + [key]
        }
    }
}

/// The names page: a live preview, a list to pick from, your own words in any language, up to 3.
private struct PetNamesPage: View {
    @Environment(AppModel.self) private var model
    @State private var text = ""
    private static let presets = ["Habibi", "Sayang", "Dear", "Mon cœur", "Canım", "Priyo", "Jaan"]

    private var pets: [String] { FunLines.cleanPets(model.prefs.petNames) }
    private var full: Bool { pets.count >= FunLines.maxPetNames }

    var body: some View {
        let sample = FunSample(model)
        let mix = ReminderMix(mixOn: model.prefs.reminderMixOn, picks: model.prefs.reminderPicks, petOn: !pets.isEmpty, pets: pets)
        let custom = pets.filter { n in !Self.presets.contains { $0.lowercased() == n.lowercased() } }
        Form {
            Section {
                FunBanner(name: sample.name, line: sample.mixLine(mix, model))
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0))
            } header: {
                Text(W("settings.funNext"))
            }
            Section {
                ForEach(Self.presets, id: \.self) { n in
                    let on = pets.contains { $0.lowercased() == n.lowercased() }
                    Button { toggle(n) } label: {
                        HStack {
                            Text(n).foregroundStyle(.primary)
                            Spacer()
                            Image(systemName: "checkmark").foregroundStyle(Theme.calm).opacity(on ? 1 : 0)
                        }
                    }
                    .disabled(!on && full)
                }
            } header: {
                Text(W("reminder.petsPresets"))
            }
            Section {
                ForEach(custom, id: \.self) { n in
                    HStack {
                        Text(n)
                        Spacer()
                        Button(W("reminder.petsRemove")) { toggle(n) }
                            .buttonStyle(.borderless)
                    }
                }
                HStack {
                    TextField(W("reminder.petsPlaceholder"), text: $text)
                        .submitLabel(.done)
                        .onSubmit(add)
                        .onChange(of: text) { _, new in
                            if new.count > FunLines.maxPetLength { text = String(new.prefix(FunLines.maxPetLength)) }
                        }
                    Button(W("reminder.petsAdd"), action: add)
                        .buttonStyle(.borderless)
                        .disabled(full || text.trimmingCharacters(in: .whitespaces).isEmpty)
                }
                .disabled(full)
            } header: {
                Text(W("reminder.petsOwn"))
            } footer: {
                Text("\(W("reminder.petsCount", ["n": String(pets.count)])) \(W("reminder.petsRotate")) \(W("reminder.petsFoot"))")
            }
        }
        .settingsPage(W("reminder.choosePets"))
    }

    private func set(_ next: [String]) {
        model.prefs.petNames = FunLines.cleanPets(next)
        if !model.prefs.petNames.isEmpty { model.prefs.petNamesOn = true }
    }

    private func toggle(_ n: String) {
        if pets.contains(where: { $0.lowercased() == n.lowercased() }) {
            set(pets.filter { $0.lowercased() != n.lowercased() })
        } else if !full {
            set(pets + [n])
        }
    }

    private func add() {
        let t = text.trimmingCharacters(in: .whitespaces)
        guard !t.isEmpty, !full else { return }
        set(pets + [t])
        text = ""
    }
}

/// The prayer the Fun reminders page shows lines for: the next of today's five still to come, or Asar
/// when all five have passed, with the same date facts the real alert uses (AppModel scheduleNotifications).
private struct FunSample {
    let prayer: Prayer
    let name: String
    let friday: Bool
    let ramadanDay: Bool
    let ramadan: Bool
    let hijriDay: Int
    let year: Int, month: Int, day: Int

    @MainActor init(_ model: AppModel, now: Date = .now) {
        let today = model.day(containing: now)
        let shown = today.flatMap { d in Prayer.obligatory.first { d.time($0) > now } } ?? .asr
        let time = today?.time(shown) ?? now
        let isFriday = model.isFriday(time)
        prayer = shown
        friday = isFriday
        name = shown.name(model.naming, isFriday: isFriday)
        ramadanDay = model.isRamadanDay(time)
        ramadan = model.isRamadanConfirmed(time)
        hijriDay = model.hijri(of: time).day
        if let today {
            year = today.year; month = today.month; day = today.day
        } else {
            var cal = Calendar(identifier: .gregorian)
            cal.timeZone = model.timeZone
            let c = cal.dateComponents([.year, .month, .day], from: now)
            year = c.year ?? 2026; month = c.month ?? 1; day = c.day ?? 1
        }
    }

    private func fun(_ mode: FunMode, _ lang: RamadanContent.Lang, ramadan: Bool, friday: Bool) -> String? {
        FunLines.line(mode, lang: lang, prayer: prayer, friday: friday, ramadan: ramadan, hijriDay: hijriDay,
                      year: year, month: month, day: day, name: name)
    }

    @MainActor private func plain(_ model: AppModel) -> String {
        AlertLines.line(model.appLang, prayer: prayer, friday: friday, year: year, month: month, day: day, name: name)
    }

    /// The body of the next alert for this style, built the way the real alert builds it.
    @MainActor func alertLine(_ mode: FunMode, _ model: AppModel) -> String {
        if prayer == .maghrib && ramadanDay {
            return (mode != .surprise || !ramadan ? nil : fun(mode, model.appLang, ramadan: true, friday: false)) ?? W("notify.breakFast")
        }
        return fun(mode, model.appLang, ramadan: ramadan, friday: friday) ?? plain(model)
    }

    /// The body of the next alert for this mix, built the way the real alert builds it.
    @MainActor func mixLine(_ mix: ReminderMix, _ model: AppModel, lang: RamadanContent.Lang? = nil) -> String {
        let language = lang ?? model.appLang
        if prayer == .maghrib && ramadanDay && lang == nil {
            return FunLines.reminderLine(mix, lang: language, prayer: prayer, friday: false, ramadan: ramadan, hijriDay: hijriDay,
                                         year: year, month: month, day: day, name: name, iftar: true, classic: { W("notify.breakFast") })
        }
        return FunLines.reminderLine(mix, lang: language, prayer: prayer, friday: friday, ramadan: ramadan, hijriDay: hijriDay,
                                     year: year, month: month, day: day, name: name, classic: { plain(model) })
    }

    /// One sample line under each style. The theme lines are English only for now, so they show in English
    /// whatever the app language (the footer says so).
    @MainActor func rowLine(_ mode: FunMode, _ model: AppModel) -> String {
        switch mode {
        case .surprise: return W("settings.funSurpriseSample")
        case .plain: return plain(model)
        default: return fun(mode, .en, ramadan: ramadan, friday: friday) ?? plain(model)
        }
    }
}

/// The next alert, drawn like a notification on the Lock Screen: the app's icon, the prayer, the line.
private struct FunBanner: View {
    let name: String
    let line: String

    var body: some View {
        HStack(alignment: .top, spacing: 10) {
            Image("AppIconImage")
                .resizable()
                .frame(width: 36, height: 36)
                .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name).font(.subheadline.weight(.semibold))
                Text(line).font(.subheadline).fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

private struct HadithPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                Toggle(isOn: Binding(get: { model.prefs.showHadith },
                                     set: { on in model.prefs.showHadith = on; if on { model.prefs.hiddenHadith = [] } })) {
                    Text(W("settings.showHadith"))
                    Text(W("settings.showHadithSub"))
                }
                Toggle(isOn: $model.prefs.hadithInAlerts) {
                    Text(W("settings.wakeHadith"))
                    Text(W("phone.settings.oneShort"))
                }
            } footer: {
                Text(W("phone.settings.hideHadith"))
            }
        }
        .settingsPage(W("hadith.title"))
    }
}

// MARK: - Move, privacy, help

private struct MovePhonePage: View {
    var body: some View {
        Form {
            Section {
                NavigationLink { MoveOutView() } label: {
                    Label(W("phone.settings.sendMine"), systemImage: "arrow.left.arrow.right")
                }
                NavigationLink { MoveInView() } label: {
                    Label(W("move.bringIn"), systemImage: "square.and.arrow.down")
                }
            } footer: {
                Text(W("phone.settings.moveBody"))
            }
        }
        .settingsPage(W("settings.movePhone"))
    }
}

private struct PrivacyPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var notifications: UNAuthorizationStatus = .notDetermined

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                NavigationLink { StoredDataPage() } label: {
                    Label(W("helpfix.stored.title"), systemImage: "internaldrive.fill")
                }
            }
            Section {
                Label(W("phone.settings.noAds"), systemImage: "hand.raised.fill")
                Label(W("settings.privacyPhone"), systemImage: "location.slash.fill")
                Label(W("settings.privacyMasjid"), systemImage: "map.fill")
            } header: {
                Text(W("settings.promise"))
            }
            Section {
                Toggle(W("phone.settings.shareCounts"), isOn: $model.prefs.shareUsage)
            } footer: {
                Text(W("phone.settings.countsFoot"))
            }
            Section {
                LabeledContent(W("settings.location"), value: locationStatus)
                LabeledContent(W("settings.notificationsWord"), value: notificationStatus)
                Button(W("phone.settings.openIphone")) {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
            } header: {
                Text(W("settings.phonePermissions"))
            } footer: {
                Text(W("settings.phonePermissionsFoot"))
            }
            Section {
                Link(W("settings.privacyPolicy"), destination: SettingsLinks.privacy)
            }
        }
        .settingsPage(W("settings.privacyStored"))
        .task {
            notifications = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
        }
    }

    private var locationStatus: String {
        if model.location.isAuthorized { return W("settings.allowed") }
        if model.location.isDenied { return W("common.off") }
        return model.prefs.useGPS ? W("settings.notAsked") : W("settings.pickedPlace")
    }

    private var notificationStatus: String {
        switch notifications {
        case .authorized, .provisional, .ephemeral: return W("settings.allowed")
        case .denied: return W("common.off")
        default: return W("settings.notAsked")
        }
    }
}

/// One door for everything that sends us a message: a note, a problem, or a problem report.
private struct NoteOrProblemPage: View {
    @State private var showNote = false
    @State private var showProblem = false
    @State private var showTime = false

    var body: some View {
        Form {
            Section {
                Button { showTime = true } label: {
                    SettingsRow(W("feedback.time"), icon: "clock.fill", slot: 6, color: Theme.calmTile)
                }
                .foregroundStyle(.primary)
                Button { showProblem = true } label: {
                    SettingsRow(W("feedback.broke"), icon: "exclamationmark.bubble.fill", slot: 8, color: .red)
                }
                .foregroundStyle(.primary)
                NavigationLink { ProblemReportPage() } label: {
                    SettingsRow(W("helpfix.report.title"), icon: "doc.text.magnifyingglass", slot: 6, color: .red)
                }
                Button { showNote = true } label: {
                    SettingsRow(W("settings.sendUsNote"), icon: "envelope.fill", slot: 2, color: .blue)
                }
                .foregroundStyle(.primary)
            } footer: {
                Text(W("helpfix.footer"))
            }
        }
        .settingsPage(W("settings.sendNoteProblem"))
        .sheet(isPresented: $showNote) { NoteView() }
        .sheet(isPresented: $showProblem) { NoteView(kind: .broke) }
        .sheet(isPresented: $showTime) { NoteView(kind: .time) }
    }
}

private struct HelpPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    @State private var showGuide = false

    var body: some View {
        Form {
            Section {
                Button { showGuide = true } label: {
                    Label(W("settings.showGuide"), systemImage: "lightbulb")
                }
                Link(destination: SettingsLinks.faq) {
                    Label(W("settings.faq"), systemImage: "questionmark.bubble")
                }
            } footer: {
                VStack(alignment: .leading, spacing: 8) {
                    Text(W("phone.settings.quickGuide"))
                    Text(W("settings.helpOffline"))
                }
            }
        }
        .settingsPage(W("settings.help"))
        .fullScreenCover(isPresented: $showGuide) { GuideView() }
    }
}

// MARK: - Barakah Picks and About

private struct PicksPage: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        @Bindable var model = model
        Form {
            Section {
                ForEach(CommunityCard.ours(for: model.offerCountry)) { card in
                    MakersCard(card: card, placement: "settings")
                        .listRowInsets(EdgeInsets(top: 6, leading: 12, bottom: 6, trailing: 12))
                }
            }
            Section {
                Toggle(W("phone.settings.show", ["name": picksName]), isOn: $model.prefs.showOffers)
                Link(W("phone.settings.ourRules", ["name": picksName]), destination: SettingsLinks.picksRules)
            } footer: {
                Text(W("phone.settings.picksBody"))
            }
        }
        .settingsPage(picksName)
    }
}

struct FollowLink: Identifiable {
    let brand: String
    let name: String
    let handle: String
    let color: UInt32
    let url: URL
    var id: String { brand }
}

/// Follow us: one row per account, each in its own brand colour so people know it at a glance.
struct FollowPage: View {
    @Environment(\.look) private var look

    var body: some View {
        Form {
            Section {
                ForEach(SettingsLinks.follow) { f in
                    Link(destination: f.url) {
                        HStack(spacing: 14) {
                            Image("Brand-\(f.brand)")
                                .renderingMode(.template)
                                .resizable()
                                .scaledToFit()
                                .frame(width: look == .simple ? 20 : 17, height: look == .simple ? 20 : 17)
                                .foregroundStyle(.white)
                                .frame(width: look == .simple ? 36 : 30, height: look == .simple ? 36 : 30)
                                .background(Color(hex: f.color),
                                            in: RoundedRectangle(cornerRadius: look == .bands ? 0 : 8, style: .continuous))
                                .overlay(RoundedRectangle(cornerRadius: look == .bands ? 0 : 8, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1))
                                .accessibilityHidden(true)
                            Text(f.name)
                                .font(look == .simple ? .title3 : .body)
                                .foregroundStyle(.primary)
                            Spacer(minLength: 8)
                            Text(f.handle.isEmpty ? W("settings.messageUs") : f.handle)
                                .font(look == .simple ? .body : .subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(minHeight: look == .simple ? 48 : 0)
                        .accessibilityElement(children: .combine)
                    }
                }
            } footer: {
                Text(W("settings.followFoot"))
            }
        }
        .settingsPage(W("settings.followUs"))
    }
}

struct AboutPage: View {
    @Environment(AppModel.self) private var model
    @Environment(\.openURL) private var openURL
    var body: some View {
        Form {
            Section {
                AppCard(showsChevron: false)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
            }
            Section {
                NavigationLink(W("settings.sources")) { CreditsView() }
                Link(W("settings.whatsNew"), destination: SettingsLinks.whatsNew)
            } footer: {
                Text(W("phone.settings.builtAsia"))
            }
            Section {
                Button(W("settings.joinTimekeepers")) {
                    model.usageAction("tapJoin")
                    openURL(SettingsLinks.join)
                }
                Link(W("settings.designLook"), destination: SettingsLinks.newLook)
            } header: {
                Text(W("settings.community"))
            } footer: {
                Text(W("settings.joinTimekeepersLine"))
            }
            Section {
                Link(W("settings.privacyPolicy"), destination: SettingsLinks.privacy)
                Link(W("settings.terms"), destination: SettingsLinks.terms)
                LabeledContent(W("settings.version"), value: Bundle.main.appVersion)
            } footer: {
                Text(W("settings.freeLine"))
            }
        }
        .settingsPage(W("settings.aboutCredits"))
    }
}

extension Bundle {
    var appVersion: String {
        let v = infoDictionary?["CFBundleShortVersionString"] as? String ?? "1.0"
        let b = infoDictionary?["CFBundleVersion"] as? String ?? "1"
        return "\(v) (\(b))"
    }
}


/// A swipe strip of the five looks (the top of each Prayer screen) with Auto, Light and Dark above it.
struct LookPictureStrip: View {
    @Environment(AppModel.self) private var model
    @Environment(\.colorScheme) private var scheme

    private let looks: [TodayStyle] = [.centre, .sunPath, .bands, .simple, .gold]

    private func picture(_ s: TodayStyle) -> String {
        "Look-\(s.rawValue)-\(scheme == .dark ? "dark" : "light")"
    }

    private var lookTitle: some View {
        Text(W("settings.groupThemes")).font(.headline).lineLimit(1)
    }

    private var appearancePicker: some View {
        @Bindable var model = model
        return Picker(W("settings.appearance"), selection: $model.prefs.appearance) {
            Text(W("common.automatic")).tag(Appearance.system)
            Text(W("appearance.light")).tag(Appearance.light)
            Text(W("appearance.dark")).tag(Appearance.dark)
        }
        .pickerStyle(.segmented)
        .labelsHidden()
    }

    var body: some View {
        @Bindable var model = model
        VStack(alignment: .leading, spacing: 10) {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 10) { lookTitle; appearancePicker }
                VStack(alignment: .leading, spacing: 8) { lookTitle; appearancePicker }
            }
            ScrollViewReader { proxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: 12) {
                        ForEach(looks) { style in
                            let on = model.prefs.todayStyle == style
                            Button { withAnimation(.snappy) { model.prefs.todayStyle = style } } label: {
                                VStack(spacing: 5) {
                                    Image(picture(style)).resizable().aspectRatio(390.0 / 560.0, contentMode: .fit)
                                        .frame(width: 120)
                                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                                        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(on ? style.palette.accent : Color.clear, lineWidth: 3))
                                        .overlay(alignment: .topTrailing) {
                                            if on {
                                                Image(systemName: "checkmark.circle.fill").font(.system(size: 22))
                                                    .foregroundStyle(.white, style.palette.accent).padding(6)
                                            }
                                        }
                                    Text(style.label).font(.footnote.weight(.bold)).foregroundStyle(.primary)
                                        .lineLimit(2).multilineTextAlignment(.center).frame(width: 120)
                                }
                            }
                            .buttonStyle(.plain)
                            .id(style)
                            .accessibilityLabel(style.label)
                            .accessibilityAddTraits(on ? [.isSelected, .isButton] : .isButton)
                        }
                    }
                    .padding(.vertical, 4)
                }
                .onAppear { proxy.scrollTo(model.prefs.todayStyle, anchor: .center) }
            }
        }
        .padding(.horizontal, 16).padding(.vertical, 8)
    }
}


// MARK: - Search

/// One searchable setting: what it is called, which page it lives on, and the words people
/// might type for it. `words` are plain English extras (Malay and Indonesian people type the
/// screen words they see, which are matched too).
private struct SettingsHit: Identifiable {
    enum Dest { case location, prayerTimes, look, language, lockScreen, ramadan, tracker, hadith, move, privacy, help, follow, about, ownAzan, alerts, places }
    let id: String
    let title: String
    let page: String
    let icon: String
    let color: Color
    let words: String
    let dest: Dest
}

private struct SettingsSearchResults: View {
    @Environment(AppModel.self) private var model
    @Environment(\.look) private var look
    let query: String
    let pick: (String) -> Void
    @State private var showPlaces = false

    private var index: [SettingsHit] {
        func hit(_ key: String, page pageKey: String, _ icon: String, _ color: Color, _ dest: SettingsHit.Dest, _ words: String = "") -> SettingsHit {
            SettingsHit(id: key + pageKey, title: W(key), page: W(pageKey), icon: icon, color: color, words: words, dest: dest)
        }
        let loc = "settings.location", times = "today.title", alerts = "settings.alertsAlarms", lookKey = "settings.textTime"
        let lock = "phone.settings.homeLock", track = "settings.trackerOn"
        return [
            hit("settings.alertsAlarms", page: alerts, "alarm.fill", .red, .alerts, "azan adhan athan sound voice notify alarm silent reminder before prayer friday jumaat wake up subuh fajr sahur"),
            hit("settings.azan", page: alerts, "alarm.fill", .red, .alerts, "azan adhan athan sound voice tone muezzin"),
            hit("phone.azan.own", page: alerts, "music.note", .teal, .ownAzan, "azan adhan own recording voice sound"),
            hit("settings.location", page: loc, "location.fill", .blue, .location, "place city gps auto"),
            hit("journey.home", page: "phone.settings.prayerScreenLocation", "house.fill", .blue, .places, "where is my home postcode set change travel distance"),
            hit("settings.musafirMode", page: "phone.settings.prayerScreenLocation", "suitcase.fill", .blue, .places, "travel traveller shorten jamak qasar journey 81 89 km marhalah"),
            hit("today.title", page: times, "clock.fill", .teal, .prayerTimes, "calculation method authority jakim muis kemenag asr shafii hanafi timetable download"),
            hit("settings.method", page: times, "clock.fill", .teal, .prayerTimes, "calculation authority angles rules country"),
            hit("settings.names", page: times, "clock.fill", .teal, .prayerTimes, "subuh fajr zohor dhuhr asar isyak"),
            hit("settings.hijriAdjust", page: times, "clock.fill", .teal, .prayerTimes, "islamic calendar date moon sighting day"),
            hit("settings.addToCalendar", page: times, "clock.fill", .teal, .prayerTimes, "calendar export"),
            hit("settings.textTime", page: lookKey, "textformat.size", .purple, .look, "look style picture theme"),
            hit("settings.appearance", page: lookKey, "textformat.size", .purple, .look, "dark mode light auto night theme"),
            hit("settings.biggerText", page: lookKey, "textformat.size", .purple, .look, "font size large readable accessibility"),
            hit("settings.hour24", page: lookKey, "textformat.size", .purple, .look, "time format 12 hour am pm military"),
            hit("settings.showNowPill", page: lookKey, "textformat.size", .purple, .look, "next prayer countdown left to pray top line banner hide other tabs"),
            hit("settings.showSunnah", page: lookKey, "textformat.size", .purple, .look, "sunnah rawatib before after rakaat chips"),
            hit("settings.openingDial", page: lookKey, "textformat.size", .purple, .look, "opening animation splash start moving dial"),
            hit("settings.surprises", page: lookKey, "textformat.size", .purple, .look, "little surprises touches jumuah friday qibla glow"),
            hit("settings.language", page: "settings.language", "globe", .blue, .language, "english malay bahasa indonesia french turkish arabic urdu bengali"),
            hit(lock, page: lock, "applewatch", .indigo, .lockScreen, "widget widgets home screen lock screen countdown live activity apple watch wear"),
            hit("settings.funReminders", page: alerts, "sparkles", Theme.calmTile, .alerts, "fun rhyme bulletin surprise playful lines notification text"),
            hit("travel.followTitle", page: loc, "location.fill", .blue, .location, "location update border johor singapore automatic city change travel"),
            hit("alerts.dayRamadan", page: "alerts.dayRamadan", "moon.stars.fill", Brand.duskIndigo, .ramadan, "fasting puasa sahur suhoor iftar berbuka imsak"),
            hit(track, page: track, "checkmark.circle.fill", .green, .tracker, "tick log prayed streak ring rest days rug haid nifas"),
            hit("hadith.title", page: "hadith.title", "book.fill", .brown, .hadith, "hadith"),
            hit("settings.movePhone", page: "settings.movePhone", "arrow.left.arrow.right", .cyan, .move, "transfer backup restore qr export import new phone"),
            hit("settings.privacy", page: "settings.privacy", "hand.raised.fill", .blue, .privacy, "data analytics permission"),
            hit("phone.settings.shareCounts", page: "settings.privacy", "hand.raised.fill", .blue, .privacy, "anonymous usage counts analytics telemetry switch off"),
            hit("settings.phonePermissions", page: "settings.privacy", "hand.raised.fill", .blue, .privacy, "location notifications allowed access"),
            hit("settings.help", page: "settings.help", "questionmark.circle.fill", Theme.calmTile, .help, "faq questions answers"),
            hit("settings.followUs", page: "settings.followUs", "person.badge.plus", .pink, .follow, "social instagram facebook threads tiktok youtube whatsapp news"),
            hit("settings.aboutCredits", page: "settings.aboutCredits", "info.circle.fill", .gray, .about, "version credits thanks terms privacy policy")
        ]
    }

    private static func fold(_ s: String) -> String {
        s.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: .current)
    }

    private var results: [SettingsHit] {
        let q = Self.fold(query).trimmingCharacters(in: .whitespaces)
        guard !q.isEmpty else { return [] }
        let tokens = q.split(separator: " ").map(String.init)
        var seen = Set<String>()
        return index.compactMap { h -> (Int, SettingsHit)? in
            let name = Self.fold(h.title), words = Self.fold(h.words + " " + h.page)
            var score = 0
            for t in tokens {
                if name.hasPrefix(t) { score += 6 }
                else if name.contains(" " + t) { score += 5 }
                else if name.contains(t) { score += 4 }
                else if words.split(separator: " ").contains(where: { $0.hasPrefix(t) }) { score += 2 }
                else if words.contains(t) { score += 1 }
                else { return nil }
            }
            guard seen.insert(name + h.page).inserted else { return nil }
            return (score, h)
        }
        .sorted { $0.0 > $1.0 }
        .map { $0.1 }
    }

    private let suggestions = ["settings.azan", "settings.appearance", "journey.home", "settings.language", "settings.hour24", "settings.widgets"]

    var body: some View {
        List {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                Section {
                    FlowChips(items: suggestions.map { W($0) }, pick: pick)
                } header: { Text(W("search.try")) }
                Section { Text(W("search.help")).font(.footnote).foregroundStyle(.secondary) }
            } else if results.isEmpty {
                Section {
                    VStack(spacing: 8) {
                        Image(systemName: "magnifyingglass").font(.largeTitle).foregroundStyle(.secondary)
                        Text(W("search.none", ["q": query])).font(.headline).multilineTextAlignment(.center)
                        Text(W("search.noneHelp")).font(.subheadline).foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity).padding(.vertical, 20)
                    .listRowBackground(Color.clear)
                }
                Section { FlowChips(items: suggestions.map { W($0) }, pick: pick) }
            } else {
                Section {
                    ForEach(results) { hit in row(hit) }
                } header: {
                    Text(W("search.found", ["n": results.count]))
                }
                .lookRows(look)
            }
        }
        .scrollContentBackground(.hidden)
        .background(SkyNow())
        .scrollDismissesKeyboard(.interactively)
        .sheet(isPresented: $showPlaces) { PlacesView() }
    }

    @ViewBuilder
    private func row(_ hit: SettingsHit) -> some View {
        let label = VStack(alignment: .leading, spacing: 2) {
            SettingsRow(hit.title, icon: hit.icon, color: hit.color)
            Text(hit.page).font(.caption).foregroundStyle(.secondary).padding(.leading, 46)
        }
        .frame(minHeight: 44)
        switch hit.dest {
        case .alerts: Button { model.openAlerts() } label: { label }.foregroundStyle(.primary)
        case .places: Button { showPlaces = true } label: { label }.foregroundStyle(.primary)
        case .location: NavigationLink { LocationPage() } label: { label }
        case .prayerTimes: NavigationLink { PrayerTimesPage() } label: { label }
        case .look: NavigationLink { LookPage() } label: { label }
        case .language: NavigationLink { LanguagePage() } label: { label }
        case .lockScreen: NavigationLink { LockScreenPage() } label: { label }
        case .ramadan: NavigationLink { RamadanSettingsPage() } label: { label }
        case .tracker: NavigationLink { TrackerPage() } label: { label }
        case .hadith: NavigationLink { HadithPage() } label: { label }
        case .move: NavigationLink { MovePhonePage() } label: { label }
        case .privacy: NavigationLink { PrivacyPage() } label: { label }
        case .help: NavigationLink { HelpPage() } label: { label }
        case .follow: NavigationLink { FollowPage() } label: { label }
        case .about: NavigationLink { AboutPage() } label: { label }
        case .ownAzan: NavigationLink { OwnAzanView() } label: { label }
        }
    }
}

/// Little rounded words that fill the search box when tapped.
private struct FlowChips: View {
    let items: [String]
    let pick: (String) -> Void
    var body: some View {
        FlexibleWrap(items: items) { item in
            Button { pick(item) } label: {
                Text(item).font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 14).frame(minHeight: 44)
                    .background(Capsule().fill(.primary.opacity(0.08)))
            }
            .buttonStyle(.plain)
        }
        .listRowBackground(Color.clear)
    }
}

private struct FlexibleWrap<Content: View>: View {
    let items: [String]
    let content: (String) -> Content
    var body: some View {
        // Words are short, so a wrapping HStack built from a Layout keeps them on as few lines as fit.
        WrapLayout(spacing: 8) { ForEach(items, id: \.self) { content($0) } }
    }
}

private struct WrapLayout: Layout {
    var spacing: CGFloat = 8
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.width ?? 320
        var x: CGFloat = 0, y: CGFloat = 0, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > width, x > 0 { x = 0; y += row + spacing; row = 0 }
            x += s.width + spacing; row = max(row, s.height)
        }
        return CGSize(width: width, height: y + row)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX, y = bounds.minY, row: CGFloat = 0
        for v in subviews {
            let s = v.sizeThatFits(.unspecified)
            if x + s.width > bounds.maxX, x > bounds.minX { x = bounds.minX; y += row + spacing; row = 0 }
            v.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(s))
            x += s.width + spacing; row = max(row, s.height)
        }
    }
}
