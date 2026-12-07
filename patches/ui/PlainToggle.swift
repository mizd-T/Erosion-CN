import SwiftUI

enum ToggleInfoType: Codable {
    case none, info, warning
}

struct PlainToggle: View {
    var text: String
    var subtitle: String
    var icon: String
    var infoType: ToggleInfoType
    var infoTitle: String
    var infoMessage: String
    var minVrs: Double
    var maxVrs: Double
    @Binding var isOn: Bool

    public init(
        _ text: String,
        subtitle: String = "",
        icon: String = "",
        infoType: ToggleInfoType = .none,
        infoTitle: String = "提示说明",
        infoMessage: String = "",
        minVrs: Double = 0.0,
        maxVrs: Double = 100.0,
        isOn: Binding<Bool>
    ) {
        self.text = text
        self.subtitle = subtitle
        self.icon = icon
        self.infoType = infoType
        self.infoTitle = infoTitle
        self.infoMessage = infoMessage
        self._isOn = isOn
        self.minVrs = minVrs
        self.maxVrs = maxVrs
    }

    public var body: some View {
        if doubleSysVrs() >= minVrs && doubleSysVrs() <= maxVrs {
            Toggle(isOn: $isOn) {
                HStack(alignment: .center, spacing: 10) {
                    if !icon.isEmpty {
                        Image(systemName: icon)
                            .font(.system(size: 17, weight: .medium))
                            .foregroundStyle(.secondary)
                            .frame(width: 24)
                            .accessibilityHidden(true)
                    }

                    VStack(alignment: .leading, spacing: 4) {
                        Text(text.loc)
                            .font(.body)
                            .foregroundStyle(.primary)
                            .fixedSize(horizontal: false, vertical: true)

                        if !subtitle.isEmpty {
                            Text(subtitle.loc)
                                .font(.footnote)
                                .foregroundStyle(infoType == .warning ? Color.orange : Color.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    if infoType == .info || infoType == .warning {
                        Button {
                            Alertinator.shared.alert(title: infoTitle, body: infoMessage)
                        } label: {
                            Image(systemName: infoType == .info ? "info.circle" : "exclamationmark.triangle")
                                .font(.system(size: 16, weight: .medium))
                                .foregroundStyle(infoType == .warning ? Color.orange : Color.accentColor)
                                .frame(width: 40, height: 44)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel(infoType == .info ? "查看说明" : "查看风险说明")
                    }
                }
                .frame(minHeight: 48)
            }
            .tint(.accentColor)
            .accessibilityHint(subtitle.loc)
        }
    }
}
