import SwiftUI
import UserNotifications
#if !targetEnvironment(macCatalyst)
import BackgroundTasks
#endif

@main
struct PrayerTimesAsiaApp: App {
    @State private var model: AppModel
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("macSidebarRight") private var sidebarRight = false

    init() {
        let model = AppModel()
        _model = State(initialValue: model)
        CrashNote.shared.start()
        Self.styleTabBar()
        // Set while the app starts, so a tap on "Remind me in 10 min" that opens the app is not lost.
        UNUserNotificationCenter.current().delegate = ForegroundAlerts.shared
        #if !targetEnvironment(macCatalyst)
        AlertTopUp.register(model)
        #endif
        #if !targetEnvironment(macCatalyst)
        // The card's refresh button runs in the app.
        LiveCardHooks.refresh = { [model] in LiveCountdown.refresh(model, force: true) }
        #endif
    }

    /// Selected tab: the calm colour (Kiswah Gold in Dark, Dusk Indigo in Light), never black.
    /// Not used on a Mac, where the side bar keeps its own look.
    private static func styleTabBar() {
        #if !targetEnvironment(macCatalyst)
        let calm = UIColor { $0.userInterfaceStyle == .dark
            ? UIColor(red: 0.886, green: 0.714, blue: 0.353, alpha: 1)
            : UIColor(red: 0.227, green: 0.204, blue: 0.502, alpha: 1) }
        let item = UITabBarItemAppearance()
        item.selected.iconColor = calm
        item.selected.titleTextAttributes = [.foregroundColor: calm]
        let bar = UITabBarAppearance()
        bar.configureWithDefaultBackground()
        bar.stackedLayoutAppearance = item
        bar.inlineLayoutAppearance = item
        bar.compactInlineLayoutAppearance = item
        UITabBar.appearance().standardAppearance = bar
        // Before iOS 26 the bar is see-through until something scrolls under it, so the sky shows.
        let edge = UITabBarAppearance(barAppearance: bar)
        if #unavailable(iOS 26.0) { edge.configureWithTransparentBackground() }
        edge.stackedLayoutAppearance = item
        edge.inlineLayoutAppearance = item
        edge.compactInlineLayoutAppearance = item
        UITabBar.appearance().scrollEdgeAppearance = edge
        #endif
    }

    private func scheduleTopUp() {
        #if !targetEnvironment(macCatalyst)
        AlertTopUp.schedule()
        #endif
    }

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(model)
                .preferredColorScheme(model.colorScheme)
                .environment(\.look, model.prefs.todayStyle)
                // Arabic and Urdu app words mirror every screen, right to left.
                .environment(\.layoutDirection, model.appWordsLang.isRightToLeft ? .rightToLeft : .leftToRight)
                // Grey notes a step stronger than the system's, so footnotes, place
                // names and distances stay easy to read on the sky in every look.
                .foregroundStyle(Color.primary, Color.primary.opacity(0.82), Color.primary.opacity(0.62))
                // "Bigger text": at least the phone's extra large size, more if the phone asks for more.
                .modifier(LargeTextModifier(on: model.prefs.largeText))
                .environment(\.softNight, model.prefs.appearance == .system)
                .task {
                    while !Task.isCancelled {
                        model.tickSky()
                        try? await Task.sleep(for: .seconds(30))
                    }
                }
                .onChange(of: scenePhase) { _, phase in
                    if phase == .active { EventLog.record(.appOpened); model.appBecameActive(); model.tickSky() }
                    if phase == .active { model.usageVisible(true) } else if phase == .background { model.usageVisible(false); WidgetBridge.publish(model); scheduleTopUp() }
                }
                .onChange(of: model.selectedTab) { _, tab in
                    model.usageScreen(tab)
                    switch tab {
                    case .today: EventLog.record(.prayerScreen)
                    case .qibla: EventLog.record(.qiblaScreen)
                    case .falak: EventLog.record(.falakScreen)
                    case .nearby: EventLog.record(.masjidScreen)
                    case .settings: EventLog.record(.settingsScreen)
                    default: break
                    }
                }
                .onChange(of: model.location.location) { _, location in
                    if let location { model.handle(location: location) }
                    model.tickSky()
                }
                .onChange(of: model.prefs) { old, _ in
                    model.preferencesChanged(from: old)
                    model.tickSky()
                }
                .onOpenURL { model.open(url: $0) }
        }
        #if targetEnvironment(macCatalyst)
        // The Go menu at the top of the screen, with the usual Mac shortcuts.
        .commands {
            CommandMenu(W("phone.mac.goMenu")) {
                Button(W("tab.prayer")) { model.selectedTab = .today }.keyboardShortcut("1")
                Button(W("tab.falak")) { model.selectedTab = .falak }.keyboardShortcut("2")
                Button(W("tab.masjid")) { model.selectedTab = .nearby }.keyboardShortcut("3")
                Divider()
                Button(W("settings.alertsAlarms")) { model.selectedTab = .today; model.showWakeUp = true }
                    .keyboardShortcut("a", modifiers: [.command, .shift])
            }
            CommandGroup(after: .sidebar) {
                Toggle(W("phone.mac.sidebarRight"), isOn: $sidebarRight)
            }
            CommandGroup(replacing: .appSettings) {
                Button(W("phone.mac.settingsMenu")) { model.selectedTab = .settings }.keyboardShortcut(",")
            }
        }
        #endif
    }
}

struct RootView: View {
    @Environment(AppModel.self) private var model
    // The moving opening screen (OpeningView.swift) plays over the plain navy launch screen,
    // then fades. Always on a fresh install, then as Settings, Look and feel says.
    // Skipped for the CI screenshots.
    @State private var opening: Bool?
    @State private var showGuide = false

    var body: some View {
        ZStack {
            content
                // Changing direction while screens are open left the old ones half mirrored
                // (letters flipped like a mirror image after Arabic back to English). A new
                // identity per direction rebuilds every screen cleanly, no restart needed.
                // Only the screens are rebuilt, not the opening screen. The tab is kept in the model.
                .id(model.appWordsLang.isRightToLeft)
            if opening ?? Self.showOpening(model.prefs) {
                OpeningView(isShowing: Binding(get: { opening ?? true }, set: { opening = $0 }))
                    .transition(.opacity).zIndex(1)
            }
        }
        // Decide once per launch, so turning it on in Settings doesn't bring it up mid-use.
        .onAppear { if opening == nil { opening = Self.showOpening(model.prefs) } }
    }

    private static func showOpening(_ prefs: Preferences) -> Bool {
        !ProcessInfo.processInfo.arguments.contains("-demo") && OpeningView.shouldShow(prefs)
    }

    @ViewBuilder private var content: some View {
        @Bindable var model = model
        if model.prefs.hasOnboarded {
            TabView(selection: $model.selectedTab) {
                TodayView()
                    .modifier(MacKeepReading())
                    .tabItem { Label { Text(W("tab.prayer")) } icon: { Image("Tab-prayer") } }
                    .tag(AppModel.Tab.today)
                // A Mac has no compass, so the Qibla tab is left out there.
                #if !targetEnvironment(macCatalyst)
                QiblaView()
                    .modifier(NowLineRow())
                    .modifier(MacKeepReading())
                    .tabItem { Label { Text(W("tab.qibla")) } icon: { Image("Tab-qibla") } }
                    .tag(AppModel.Tab.qibla)
                #endif
                // Falak and Masjid put the line inside their own NavigationStack (see NowLineRow).
                FalakView(isTab: true)
                    .modifier(MacKeepReading())
                    .tabItem { Label { Text(W("tab.falak")) } icon: { Image("Tab-falak") } }
                    .tag(AppModel.Tab.falak)
                NearbyView()
                    .modifier(MacKeepReading())
                    .tabItem { Label { Text(W("tab.masjid")) } icon: { Image("Tab-masjid") } }
                    .tag(AppModel.Tab.nearby)
                SettingsView(isTab: true)
                    .modifier(NowLineRow())
                    .modifier(MacKeepReading())
                    // Plain one-colour symbol. The app-wide grey foreground levels above made this
                    // symbol draw in layers, which showed as black lines inside the dark selected pill.
                    .tabItem { Label { Text(W("tab.settings")) } icon: { Image(systemName: "slider.horizontal.3").symbolRenderingMode(.monochrome) } }
                    .tag(AppModel.Tab.settings)
            }
            .modifier(MacSidebar())
            .modifier(CalmSwitches())
            // The look's accent for links and controls. The open tab's own colour is set in styleTabBar().
            // On a Mac the tint also fills the chosen row in the side bar, where white on white cannot be read.
            .tint(Device.isMac ? Theme.accentText : model.prefs.todayStyle.palette.accent)
            .onAppear { model.applyDemoTab() }
            #if targetEnvironment(macCatalyst)
            .onAppear { if model.selectedTab == .qibla { model.selectedTab = .today }; MacWindow.fit(); MacMenuBar.refresh(model) }
            .onChange(of: model.activePlace?.name) { MacMenuBar.refresh(model) }
            #endif
            .sheet(isPresented: $model.showJourney) { JourneyView() }
            .sheet(isPresented: $model.showWakeUp) { WakeUpView() }
            .sheet(item: $model.pendingMasjid) { MasjidLinkSheet(link: $0) }
            .sheet(item: $model.kaabaSheet) { KaabaSheetView(sheet: $0) }
            // The quick guide no longer opens by itself: a small tip on the Prayer screen offers it
            // (it sets showTourRequest), and Settings, Help opens it too.
            .fullScreenCover(isPresented: $showGuide, onDismiss: { model.prefs.guideShown = true }) { GuideView() }
            .onChange(of: model.showTourRequest) { _, on in if on { showGuide = true; model.showTourRequest = false } }
            .task { model.askAboutTravelIfNeeded() }
            .alert(W("travel.followTitle"), isPresented: $model.showTravelAsk) {
                Button(W("travel.iphoneDisclosureYes")) { model.prefs.followTravel = true }
                    .keyboardShortcut(.defaultAction)
                Button(W("travel.iphoneDisclosureNo"), role: .cancel) {}
            } message: {
                Text(W("travel.iphoneDisclosure"))
            }
            .alert(W("phone.today.welcomeBack"), isPresented: $model.showWelcomeBack) {
                Button(W("common.ok")) {}
            } message: {
                Text(W("phone.settingsBack"))
            }
            .fullScreenCover(isPresented: .constant(ProcessInfo.processInfo.arguments.contains("-widget-preview"))) {
                NavigationStack { WidgetPreviewView() }
            }
        } else {
            OnboardingView()
                .environment(\.colorScheme, .dark)
        }
    }
}

/// "Bigger text" in Settings, for older eyes, without going into the phone's settings.
private struct LargeTextModifier: ViewModifier {
    let on: Bool
    @Environment(\.dynamicTypeSize) private var phone

    // One branch only. An if/else here gave the whole app a new identity when the switch moved,
    // which closed Settings, Text and time and dropped the user back on the main Settings page.
    func body(content: Content) -> some View {
        content.dynamicTypeSize(on ? max(phone, .xxxLarge) : phone)
    }
}

/// On a Mac the tabs sit in a side bar, the way Mail and Notes do, instead of
/// the pill at the top. It starts on the left; "Side bar on the right" (View
/// menu or Settings) moves it. The side bar follows the reading direction, so
/// the right-hand choice flips the direction for the tab bar and every tab
/// flips it back, which keeps all screens reading as normal.
/// Phones and iPads are unchanged.
private struct MacSidebar: ViewModifier {
    @AppStorage("macSidebarRight") private var right = false
    func body(content: Content) -> some View {
        if Device.isMac, #available(iOS 18.0, *) {
            content
                .tabViewStyle(.sidebarAdaptable)
                .environment(\.layoutDirection, right ? .rightToLeft : .leftToRight)
        } else {
            content
        }
    }
}

/// Put on each tab's screen so only the side bar, not the screen, is mirrored.
private struct MacKeepReading: ViewModifier {
    @Environment(AppModel.self) private var model
    func body(content: Content) -> some View {
        if Device.isMac {
            content.environment(\.layoutDirection, model.appWordsLang.isRightToLeft ? .rightToLeft : .leftToRight)
        } else {
            content
        }
    }
}

/// The next prayer on every tab but Prayer, in its own row above the tab. It sits on each tab rather
/// than on the TabView: an inset on the TabView never reached the tabs' own navigation bars, so the
/// line floated over the large titles, the Settings search field and the map buttons.
/// Qibla (no NavigationStack) and Settings (large title) take it from outside. Falak (bar hidden)
/// and Masjid (inline bar over a map) put it on the content inside their own NavigationStack,
/// because an inset from outside the stack never moved their bar or scroll view down (1038 showed
/// the line on the Falak title and on the Masjid bar).
/// Off in Settings, Text and time, Next prayer line, or by touching and holding the line.
struct NowLineRow: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.safeAreaInset(edge: .top, spacing: 0) {
            if model.prefs.showNowPill { NowPill() }
        }
    }
}

/// The calm switch look everywhere, except on a Mac where the system switch stays.
private struct CalmSwitches: ViewModifier {
    func body(content: Content) -> some View {
        if Device.isMac { content } else { content.toggleStyle(CalmToggleStyle()) }
    }
}
