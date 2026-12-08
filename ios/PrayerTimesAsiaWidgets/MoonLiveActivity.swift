// The moon sighting card on the Lock Screen and in the Dynamic Island.
#if !targetEnvironment(macCatalyst)
import ActivityKit
import SwiftUI
import WidgetKit

struct MoonLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MoonActivityAttributes.self) { context in
            MoonCard(attributes: context.attributes, state: context.state)
                .activityBackgroundTint(.clear)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) { MoonGlyph(size: 40, stars: 2) }
                DynamicIslandExpandedRegion(.center) {
                    Text(MoonWords.headline(context.attributes, context.state)).font(.headline).multilineTextAlignment(.center)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text(MoonWords.body(context.attributes, context.state)).font(.caption)
                }
            } compactLeading: {
                MoonGlyph(size: 18, stars: 0)
            } compactTrailing: {
                EmptyView()
            } minimal: {
                MoonGlyph(size: 16, stars: 0)
            }
        }
    }
}
#endif
