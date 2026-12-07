import SwiftUI

enum ErosionMotion {
    static let stateChange = Animation.snappy(duration: 0.24)
    static let press = Animation.spring(response: 0.28, dampingFraction: 0.78)
    static let sheet = Animation.spring(response: 0.34, dampingFraction: 0.88)
}

struct ConfirmButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let foreground = isEnabled ? Color.primary : Color.secondary
        return configuration.label
            .font(.body.weight(.semibold))
            .foregroundStyle(foreground)
            .frame(maxWidth: .infinity, minHeight: 48)
            .padding(.horizontal, 16)
            .contentShape(Capsule())
            .modifier(ConfirmGlassButton(isEnabled: isEnabled))
            .scaleEffect(configuration.isPressed ? 0.975 : 1)
            .animation(ErosionMotion.press, value: configuration.isPressed)
    }
}

struct ActionButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.body.weight(.medium))
            .foregroundStyle(isEnabled ? Color.primary : Color.secondary)
            .padding(.horizontal, 16)
            .frame(minHeight: 44)
            .contentShape(Capsule())
            .modifier(ActionGlassButton(isEnabled: isEnabled))
            .scaleEffect(configuration.isPressed ? 0.985 : 1)
            .animation(ErosionMotion.press, value: configuration.isPressed)
    }
}

private struct ConfirmGlassButton: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.tint(isEnabled ? Color.accentColor.opacity(0.18) : Color.clear).interactive(), in: Capsule())
        } else {
            content
                .background(isEnabled ? Color.accentColor.opacity(0.12) : Color.secondary.opacity(0.08), in: Capsule())
                .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))
        }
    }
}

private struct ActionGlassButton: ViewModifier {
    let isEnabled: Bool

    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content
                .glassEffect(.regular.interactive(), in: Capsule())
        } else {
            content
                .background(.ultraThinMaterial, in: Capsule())
                .overlay(Capsule().stroke(Color.primary.opacity(0.08), lineWidth: 1))
        }
    }
}
