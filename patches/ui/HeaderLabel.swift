import SwiftUI

struct HeaderLabel: View {
    var label: String
    var symbol: String

    init(_ label: String, symbol: String) {
        self.label = label
        self.symbol = symbol
    }

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: symbol)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
            Text(label.loc)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.secondary)
                .textCase(nil)
            Spacer(minLength: 0)
        }
        .padding(.vertical, 2)
    }
}
