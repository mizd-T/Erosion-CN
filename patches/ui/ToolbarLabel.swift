import SwiftUI

struct ToolbarLabel: View {
    var label: String
    var symbol: String

    init(_ label: String, symbol: String) {
        self.label = label
        self.symbol = symbol
    }

    var body: some View {
        Label(label.loc, systemImage: symbol)
            .labelStyle(.iconOnly)
            .accessibilityLabel(Text(label.loc))
    }
}
