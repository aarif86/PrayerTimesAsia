import SwiftUI

/// On the evening the moon is looked for: "Tell me when it is announced" puts the moon sighting card
/// on the Lock Screen. Shown only on that evening, only where we know the authority, and only once.
struct MoonInviteCard: View {
    @Environment(AppModel.self) private var model
    let now: Date
    @State private var dismissed = false

    var body: some View {
        #if !targetEnvironment(macCatalyst)
        if !dismissed, MoonFollow.isAvailable,
           let invite = MoonFollow.invite(model.hijriCalendar.dataset, country: model.profile.code, now: now),
           !MoonFollow.isHandled(invite) {
            GlassCard {
                VStack(spacing: 8) {
                    MoonGlyph(size: 64)
                    Text(W("moon.tonight").uppercased()).font(.caption.weight(.bold)).foregroundStyle(Theme.accent)
                    Text(W("moon.title")).font(.system(.title3, design: .rounded, weight: .heavy))
                    Text(W(invite.event == .ramadan ? "moon.askRamadan" : "moon.askRaya",
                           ["authority": MoonFollow.displayName(invite.authority)]))
                        .font(.subheadline).multilineTextAlignment(.center).opacity(0.85)
                        .fixedSize(horizontal: false, vertical: true)
                    Button {
                        Task {
                            if await MoonFollow.follow(invite, lang: model.appWordsLang) { dismissed = true }
                        }
                    } label: {
                        Text(W("moon.follow")).font(.headline).frame(maxWidth: .infinity, minHeight: 44)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.accent)
                    Button(W("moon.notNow")) {
                        MoonFollow.markHandled(invite)
                        dismissed = true
                    }
                    .font(.subheadline)
                    .frame(minHeight: 44)
                    Text(W("moon.privacy")).font(.caption).opacity(0.7)
                }
                .frame(maxWidth: .infinity)
            }
        }
        #else
        EmptyView()
        #endif
    }
}
