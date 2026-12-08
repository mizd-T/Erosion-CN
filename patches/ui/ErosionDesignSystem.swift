import SwiftUI

/// A restrained, adaptive design language built on the platform's own materials,
/// typography and controls. Liquid Glass is reserved for interactive chrome.
enum ErosionTheme {
    static let accent = Color(uiColor: .systemBlue)
    static let canvas = Color(uiColor: .systemGroupedBackground)
    static let surface = Color(uiColor: .secondarySystemGroupedBackground)
    static let secondarySurface = Color(uiColor: .tertiarySystemGroupedBackground)
    static let border = Color.primary.opacity(0.075)
    static let cardShadow = Color.clear
    static let cardRadius: CGFloat = 18
    static let spacing: CGFloat = 16
}

struct ErosionCard<Content: View>: View {
    var padding: CGFloat = 16
    let content: Content

    init(padding: CGFloat = 16, @ViewBuilder content: () -> Content) {
        self.padding = padding
        self.content = content()
    }

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(padding)
            .background(ErosionTheme.surface, in: RoundedRectangle(cornerRadius: ErosionTheme.cardRadius, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: ErosionTheme.cardRadius, style: .continuous)
                    .stroke(ErosionTheme.border, lineWidth: 1)
            }
    }
}

struct ErosionSectionHeader: View {
    let title: String
    var subtitle: String? = nil

    init(_ title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    init(title: String, subtitle: String? = nil) {
        self.title = title
        self.subtitle = subtitle
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title)
                .font(.headline)
                .foregroundStyle(.primary)
                .erosionContentAnimation(for: title)
            if let subtitle, !subtitle.isEmpty {
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .erosionContentAnimation(for: subtitle)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct ErosionTag: View {
    let title: String
    var symbol: String? = nil
    var tint: Color = ErosionTheme.accent
    var darkText: Bool = false

    var body: some View {
        HStack(spacing: 5) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.caption2.weight(.semibold))
            }
            Text(title)
                .font(.caption.weight(.semibold))
                .lineLimit(1)
                .erosionContentAnimation(for: title)
        }
        .foregroundStyle(ErosionTheme.accent)
        .padding(.horizontal, 10)
        .padding(.vertical, 6)
        .background(ErosionTheme.accent.opacity(0.11), in: Capsule())
    }
}

struct ErosionNoticeCard: View {
    let title: String
    let message: String
    var symbol: String = "info.circle.fill"
    var tint: Color = ErosionTheme.accent

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(ErosionTheme.accent)
                .frame(width: 30, height: 30)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.primary)
                    .erosionContentAnimation(for: title)
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .erosionContentAnimation(for: message)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ErosionTheme.accent.opacity(0.075), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(ErosionTheme.accent.opacity(0.15), lineWidth: 1)
        }
    }
}

/// Native navigation row used by the feature directory. The system owns the
/// disclosure indicator, hit target and navigation transition.
struct ErosionFeatureCard<Destination: View>: View {
    let title: String
    let subtitle: String
    let symbol: String
    var tint: Color = ErosionTheme.accent
    var wideLayout: Bool = false
    let destination: Destination

    init(
        _ title: String,
        subtitle: String,
        symbol: String,
        tint: Color = ErosionTheme.accent,
        wideLayout: Bool = false,
        @ViewBuilder destination: () -> Destination
    ) {
        self.title = title
        self.subtitle = subtitle
        self.symbol = symbol
        self.tint = tint
        self.wideLayout = wideLayout
        self.destination = destination()
    }

    var body: some View {
        NavigationLink(destination: destination) {
            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                        .erosionContentAnimation(for: title)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .erosionContentAnimation(for: subtitle)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } icon: {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(ErosionTheme.accent)
                    .frame(width: 30, height: 30)
                    .accessibilityHidden(true)
            }
        }
    }
}

/// Kept for screens that need a compact icon action outside a List/Form.
struct ErosionRoundIconButton: View {
    let symbol: String
    var tint: Color = ErosionTheme.accent
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(ErosionTheme.accent)
                .frame(width: 42, height: 42)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .background {
            if #available(iOS 26.0, *) {
                Circle().fill(.clear)
            } else {
                Circle().fill(.ultraThinMaterial)
            }
        }
        .modifier(ErosionGlassAction())
        .accessibilityLabel(Text(symbol))
    }
}

private struct ErosionGlassAction: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 26.0, *) {
            content.glassEffect(.regular.interactive(), in: Circle())
        } else {
            content.overlay(Circle().stroke(ErosionTheme.border, lineWidth: 1))
        }
    }
}


/// Subtle text-only transition for values and labels that update in place.
/// Keep the duration short so live measurements remain responsive.
extension View {
    func erosionContentAnimation<Value: Equatable>(
        for value: Value,
        duration: Double = 0.22
    ) -> some View {
        self
            .contentTransition(.opacity)
            .animation(.easeInOut(duration: duration), value: value)
    }
}
