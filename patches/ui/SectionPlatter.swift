import SwiftUI

enum cornerRad {
    static var component: CGFloat { 12 }
    static var platter: CGFloat { ErosionTheme.cardRadius }
}

struct SectionPlatter: ViewModifier {
    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(16)
            .background(
                ErosionTheme.surface,
                in: RoundedRectangle(cornerRadius: ErosionTheme.cardRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: ErosionTheme.cardRadius, style: .continuous)
                    .stroke(ErosionTheme.border, lineWidth: 1)
            }
    }
}
