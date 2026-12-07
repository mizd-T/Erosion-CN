import SwiftUI

struct TextFieldBackground<S: Shape>: ViewModifier {
    var shape: S
    var useFullWidth: Bool
    @Environment(\.isEnabled) private var isEnabled

    init(shape: S = RoundedRectangle(cornerRadius: cornerRad.component, style: .continuous), useFullWidth: Bool = true) {
        self.shape = shape
        self.useFullWidth = useFullWidth
    }

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: useFullWidth ? .infinity : nil)
            .padding(.horizontal, 13)
            .padding(.vertical, 11)
            .background(
                isEnabled ? Color(uiColor: .tertiarySystemGroupedBackground) : Color(uiColor: .quaternarySystemFill),
                in: shape
            )
            .overlay {
                shape.stroke(ErosionTheme.border, lineWidth: 1)
            }
    }
}
