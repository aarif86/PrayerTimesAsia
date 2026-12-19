// The Live Activity is iPhone and iPad only; a Mac has no Lock Screen countdown.
#if !targetEnvironment(macCatalyst)
import ActivityKit
import SwiftUI
import WidgetKit

struct PrayerLiveActivity: Widget {
    private static let glow = Color(red: 1, green: 0.78, blue: 0.54)

    var body: some WidgetConfiguration {
        ActivityConfiguration(for: PrayerActivityAttributes.self) { context in
            if let haram = context.state.haram {
                HaramLockCard(card: haram)
                    .activityBackgroundTint(Color(red: 0.10, green: 0.09, blue: 0.30).opacity(0.78))
            } else {
                PrayerLockCard(state: context.state, isStale: context.isStale)
                    .activityBackgroundTint(.clear)
            }
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.state.prayerName, systemImage: context.state.symbol)
                        .font(.headline)
                        .foregroundStyle(Self.glow)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.timeText).font(.headline)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    HStack {
                        Text(context.attributes.placeName).font(.caption).opacity(0.75)
                        Spacer()
                        countdown(context.state.target).font(.title2.weight(.semibold))
                    }
                }
            } compactLeading: {
                Image(systemName: context.state.symbol).foregroundStyle(Self.glow)
                    .accessibilityLabel(context.state.prayerName)
            } compactTrailing: {
                countdown(context.state.target)
                    .frame(maxWidth: 52)
                    .font(.caption.weight(.semibold))
            } minimal: {
                Image(systemName: context.state.symbol).foregroundStyle(Self.glow)
                    .accessibilityLabel(context.state.prayerName)
            }
            .keylineTint(Self.glow)
        }
    }

    private func countdown(_ time: Date) -> some View {
        Text(timerInterval: Date.now...max(Date.now, time), countsDown: true)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
    }
}
#endif
