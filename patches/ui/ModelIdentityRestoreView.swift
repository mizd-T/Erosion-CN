import SwiftUI

enum ErosionModelIdentityReset {
    static func restoreOriginalIdentity() -> (Bool, String) {
        guard let currentBytes = try? Data(contentsOf: MGURL.fsGestaltURL),
              let originalBytes = try? Data(contentsOf: MGURL.savedGestaltURL),
              let current = try? PropertyListSerialization.propertyList(from: currentBytes, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary,
              let original = try? PropertyListSerialization.propertyList(from: originalBytes, options: [.mutableContainersAndLeaves], format: nil) as? NSDictionary,
              let currentExtra = current["CacheExtra"] as? NSMutableDictionary,
              let originalExtra = original["CacheExtra"] as? NSDictionary,
              let originalArtwork = originalExtra[MGKey.artwork] as? NSDictionary else {
            return (false, L("无法读取当前 MobileGestalt 或原厂备份。为保护系统，本次没有修改任何内容。"))
        }

        for key in [MGKey.prodType, MGKey.modelNameOuter1, MGKey.modelNameOuter2] {
            if let factoryValue = originalExtra[key] {
                currentExtra[key] = factoryValue
            } else {
                currentExtra.removeObject(forKey: key)
            }
        }

        let currentArtwork = NSMutableDictionary(dictionary: currentExtra[MGKey.artwork] as? NSDictionary ?? [:])
        for key in ["ArtworkDeviceSubType", "ArtworkDeviceProductDescription"] {
            if let factoryValue = originalArtwork[key] {
                currentArtwork[key] = factoryValue
            } else {
                currentArtwork.removeObject(forKey: key)
            }
        }
        currentExtra[MGKey.artwork] = currentArtwork

        do {
            let candidate = try PropertyListSerialization.data(fromPropertyList: current, format: .binary, options: 0)
            let result = mgWriteDetailed(candidate)
            guard result.0 else { return (false, result.1) }
            if let fresh = try? Data(contentsOf: MGURL.fsGestaltURL),
               let updated = try? PropertyListSerialization.propertyList(from: fresh, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary {
                GestaltStore.shared.mgCurrentDict = updated
            }
            return (true, L("已将 ProductType、设备产品名称、市场名称和屏幕 subtype 恢复为本机原厂备份。地区设置、AI 开关及其他功能配置均未更改。建议重新启动设备以刷新系统显示。"))
        } catch {
            return (false, error.localizedDescription)
        }
    }
}

struct ModelIdentityRestoreView: View {
    @State private var isWorking = false
    @State private var resultMessage = ""
    @State private var showResult = false

    private var factoryModel: String { originalHardwareProductType() }

    var body: some View {
        List {
            Section {
                Label("恢复真实设备机型", systemImage: "iphone.gen3")
                    .font(.headline)
                LabeledContent("原厂 ProductType", value: factoryModel.isEmpty ? "未读取" : factoryModel)
            } footer: {
                Text("只恢复机型伪装字段：ProductType、设备名称和 Artwork subtype。不会更改地区、Apple 智能或其他独立功能开关。")
            }

            Section {
                Button(role: .destructive) {
                    Alertinator.shared.alert(
                        title: L("确认恢复本机真实机型？"),
                        body: L("系统将从 Erosion 的原厂 MobileGestalt 备份恢复机型字段，并执行写前校验、写后读回验证和失败自动回滚。"),
                        actionLabel: L("恢复真实机型"),
                        action: runRestore
                    )
                } label: {
                    HStack {
                        Spacer()
                        if isWorking { ProgressView() }
                        Label("恢复默认机型", systemImage: "arrow.counterclockwise")
                        Spacer()
                    }
                }
                .disabled(isWorking || factoryModel.isEmpty)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("恢复默认机型")
        .navigationBarTitleDisplayMode(.inline)
        .alert("机型恢复结果", isPresented: $showResult) {
            Button("完成", role: .cancel) {}
        } message: {
            Text(resultMessage)
        }
    }

    private func runRestore() {
        guard !isWorking else { return }
        isWorking = true
        let result = ErosionModelIdentityReset.restoreOriginalIdentity()
        isWorking = false
        resultMessage = result.1
        showResult = true
        Haptic.shared.notify(result.0 ? .success : .error)
    }
}
