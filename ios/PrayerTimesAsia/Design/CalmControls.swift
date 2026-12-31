import SwiftUI

// Calm colours and controls. Owner rule 10 Dec 2026: no bright orange, and never dark, black or
// heavy grey filled buttons or steppers. Dusk Indigo in Light, Kiswah Gold in Dark.
extension Theme {
    /// Dusk Indigo (Light) or Kiswah Gold (Dark): icons, labels, dots, button fills.
    static let calm = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.886, green: 0.714, blue: 0.353, alpha: 1)
        : UIColor(red: 0.227, green: 0.204, blue: 0.502, alpha: 1) })
    /// Words on a calm fill: white on indigo, Night Navy on gold.
    static let onCalm = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.082, green: 0.102, blue: 0.271, alpha: 1)
        : UIColor.white })
    /// A soft wash behind calm content (notice boxes, soft buttons).
    static let calmTint = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.886, green: 0.714, blue: 0.353, alpha: 0.16)
        : UIColor(red: 0.227, green: 0.204, blue: 0.502, alpha: 0.10) })
    /// Icon tiles with a white glyph: Dusk Indigo (Light), a lighter indigo (Dark).
    static let calmTile = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0.42, green: 0.37, blue: 0.76, alpha: 1)
        : UIColor(red: 0.227, green: 0.204, blue: 0.502, alpha: 1) })
}

/// The main button: calm fill, readable words, never dark grey.
struct CalmButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Theme.onCalm)
            .padding(.horizontal, 18).padding(.vertical, 10)
            .background(Capsule().fill(Theme.calm))
            .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}

/// Prominent button in soft Kiswah Gold with Night Navy words, the same in Light and Dark and in every look.
/// Use this instead of `.borderedProminent` so a button never takes the deep mustard accent of Calm Gold in Light.
struct SoftGoldButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .foregroundStyle(Color(red: 0.082, green: 0.063, blue: 0))
            .padding(.horizontal, 18).padding(.vertical, 12)
            .background(Capsule().fill(Theme.goldFill))
            .opacity(enabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
    }
}
extension ButtonStyle where Self == SoftGoldButtonStyle {
    static var softGold: SoftGoldButtonStyle { SoftGoldButtonStyle() }
}

/// The quieter button: a soft calm wash with calm words.
struct CalmSoftButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Theme.calm)
            .padding(.horizontal, 16).padding(.vertical, 9)
            .background(Capsule().fill(Theme.calmTint))
            .opacity(enabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
    }
}

/// A stepper without the heavy grey pill: soft calm wash, calm minus and plus.
struct CalmStepper<Label: View>: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    var step: Int = 1
    @ViewBuilder var label: () -> Label

    var body: some View {
        HStack {
            label()
            Spacer(minLength: 8)
            HStack(spacing: 0) {
                button("minus", enabled: value - step >= range.lowerBound) { value = max(range.lowerBound, value - step) }
                Rectangle().fill(Theme.calm.opacity(0.25)).frame(width: 1, height: 18)
                button("plus", enabled: value + step <= range.upperBound) { value = min(range.upperBound, value + step) }
            }
            .background(Capsule().fill(Theme.calmTint))
        }
        .accessibilityElement(children: .combine)
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: value = min(range.upperBound, value + step)
            case .decrement: value = max(range.lowerBound, value - step)
            @unknown default: break
            }
        }
    }

    private func button(_ symbol: String, enabled: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.body.weight(.bold)).foregroundStyle(Theme.calm)
                .frame(width: 44, height: 34).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .opacity(enabled ? 1 : 0.35)
        .accessibilityHidden(true)
    }
}

/// The home mark: a calm filled circle with a clear house, never a dark blob.
struct CalmHomeBadge: View {
    var size: CGFloat = 28
    var body: some View {
        Image(systemName: "house.fill").font(.system(size: size * 0.5, weight: .semibold))
            .foregroundStyle(Theme.onCalm)
            .frame(width: size, height: size).background(Circle().fill(Theme.calm))
            .accessibilityHidden(true)
    }
}

/// Every switch in the app: Dusk Indigo when on in Light, Kiswah Gold in Dark, a soft grey when off.
/// Never black and never orange (owner rule 10 Dec 2026). VoiceOver still reads it as a normal switch.
struct CalmToggleStyle: ToggleStyle {
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 12) {
            configuration.label
            Spacer(minLength: 8)
            ZStack(alignment: configuration.isOn ? .trailing : .leading) {
                Capsule().fill(configuration.isOn ? Theme.calm : Color.secondary.opacity(0.35))
                Circle().fill(configuration.isOn ? Theme.onCalm : Color.white)
                    .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
                    .padding(2.5)
            }
            .frame(width: 51, height: 31)
            .animation(.easeInOut(duration: 0.18), value: configuration.isOn)
            .opacity(enabled ? 1 : 0.4)
            .onTapGesture { configuration.isOn.toggle() }
        }
        .contentShape(Rectangle())
        .onTapGesture { configuration.isOn.toggle() }
        .accessibilityRepresentation { Toggle(configuration) }
    }
}
