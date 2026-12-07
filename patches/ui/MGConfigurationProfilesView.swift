import SwiftUI
import Combine
import CryptoKit

private struct ErosionConfigurationProfile: Codable, Identifiable {
    let id: String
    var name: String
    let createdAt: Date
    let productType: String
    let osBuild: String
    let cacheUUID: String
    let snapshotSHA256: String
    let snapshot: Data
}

@MainActor
private final class ErosionConfigurationProfilesModel: ObservableObject {
    @Published var profiles: [ErosionConfigurationProfile] = []
    @Published var newName = ""
    @Published var status: String?
    @Published var isWorking = false

    private var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Erosion/ConfigurationProfiles", isDirectory: true)
    }

    func reload() {
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let urls = try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.fileSizeKey])
                .filter { $0.pathExtension == "plist" }
            profiles = urls.compactMap { url in
                guard let size = (try? url.resourceValues(forKeys: [.fileSizeKey]))?.fileSize,
                      size <= 12 * 1024 * 1024,
                      let data = try? Data(contentsOf: url),
                      let profile = try? PropertyListDecoder().decode(ErosionConfigurationProfile.self, from: data),
                      Self.digest(profile.snapshot) == profile.snapshotSHA256 else { return nil }
                return profile
            }
            .sorted { $0.createdAt > $1.createdAt }
        } catch {
            status = error.localizedDescription
        }
    }

    func saveCurrent() {
        guard !isWorking else { return }
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 40 else {
            status = L("请输入 1 到 40 个字符的配置名称。")
            return
        }
        isWorking = true
        defer { isWorking = false }
        do {
            let snapshot = try Data(contentsOf: MGURL.fsGestaltURL)
            guard snapshot.count > 256, snapshot.count <= 12 * 1024 * 1024,
                  let dict = try PropertyListSerialization.propertyList(from: snapshot, options: [], format: nil) as? NSDictionary,
                  let cacheUUID = dict["CacheUUID"] else {
                throw NSError(domain: "Erosion.Profile", code: 1, userInfo: [NSLocalizedDescriptionKey: L("当前 MobileGestalt 快照大小异常或缺少 CacheUUID，未保存。")])
            }
            let profile = ErosionConfigurationProfile(
                id: UUID().uuidString,
                name: name,
                createdAt: Date(),
                productType: originalHardwareProductType(),
                osBuild: buildNumber(),
                cacheUUID: String(describing: cacheUUID),
                snapshotSHA256: Self.digest(snapshot),
                snapshot: snapshot
            )
            let encoder = PropertyListEncoder()
            encoder.outputFormat = .binary
            let encoded = try encoder.encode(profile)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            let url = directory.appendingPathComponent(profile.id).appendingPathExtension("plist")
            try encoded.write(to: url, options: .atomic)
            guard try Data(contentsOf: url) == encoded else {
                try? FileManager.default.removeItem(at: url)
                throw NSError(domain: "Erosion.Profile", code: 2, userInfo: [NSLocalizedDescriptionKey: L("配置读回校验失败，已取消保存。")])
            }
            newName = ""
            reload()
            status = L("已保存完整 MobileGestalt 配置快照。")
            Haptic.shared.notify(.success)
        } catch {
            status = error.localizedDescription
        }
    }

    func requestApply(_ profile: ErosionConfigurationProfile) {
        guard !isWorking else { return }
        do {
            let currentBytes = try Data(contentsOf: MGURL.fsGestaltURL)
            guard let current = try PropertyListSerialization.propertyList(from: currentBytes, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary,
                  let saved = try PropertyListSerialization.propertyList(from: profile.snapshot, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary else {
                throw NSError(domain: "Erosion.Profile", code: 3, userInfo: [NSLocalizedDescriptionKey: L("配置快照无法解析。")])
            }
            guard Self.digest(profile.snapshot) == profile.snapshotSHA256,
                  profile.productType == originalHardwareProductType(),
                  profile.osBuild == buildNumber(),
                  profile.cacheUUID == String(describing: current["CacheUUID"] ?? "") else {
                throw NSError(domain: "Erosion.Profile", code: 4, userInfo: [NSLocalizedDescriptionKey: L("配置与当前设备不匹配（机型、系统构建或 CacheUUID 不同），为避免跨设备/跨版本写入，已拒绝应用。")])
            }
            let changes = mgComputeDiff(from: current, to: saved)
            guard !changes.isEmpty else {
                status = L("当前设备已经与此配置一致，无需应用。")
                return
            }
            Alertinator.shared.alert(
                title: L("应用配置「\(profile.name)」？"),
                body: L("检测到 \(changes.count) 项 MobileGestalt 变更。应用前会执行 CacheData 动态校验、原文件备份、写入读回验证和失败自动回滚。"),
                actionLabel: L("确认应用配置"),
                action: { self.commit(profile) }
            )
        } catch {
            status = error.localizedDescription
        }
    }

    private func commit(_ profile: ErosionConfigurationProfile) {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        let result = mgWriteDetailed(profile.snapshot)
        if result.0 {
            if let fresh = try? Data(contentsOf: MGURL.fsGestaltURL),
               let dict = try? PropertyListSerialization.propertyList(from: fresh, options: [.mutableContainersAndLeaves], format: nil) as? NSMutableDictionary {
                GestaltStore.shared.mgCurrentDict = dict
            }
            status = L("配置「\(profile.name)」已应用并通过写后校验。若本次涉及 CacheData 底层槽位，请按系统提示重新启动设备。")
            Haptic.shared.notify(.success)
        } else {
            status = result.1
            Haptic.shared.notify(.error)
        }
    }

    func delete(_ profile: ErosionConfigurationProfile) {
        let url = directory.appendingPathComponent(profile.id).appendingPathExtension("plist")
        do {
            try FileManager.default.removeItem(at: url)
            reload()
        } catch {
            status = error.localizedDescription
        }
    }

    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

struct MGConfigurationProfilesView: View {
    @StateObject private var model = ErosionConfigurationProfilesModel()

    var body: some View {
        List {
            Section {
                TextField("配置名称，例如：日常使用", text: $model.newName)
                    .textInputAutocapitalization(.sentences)
                Button {
                    model.saveCurrent()
                } label: {
                    Label("保存当前全部配置", systemImage: "square.and.arrow.down")
                }
                .disabled(model.isWorking || model.newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            } header: {
                Text("保存当前状态")
            } footer: {
                Text("保存完整 MobileGestalt 快照，包含当前功能开关和机型配置。配置绑定真实设备型号、系统构建与 CacheUUID，不允许跨设备或跨系统版本直接套用。")
            }

            Section {
                if model.profiles.isEmpty {
                    ContentUnavailableView("还没有保存的配置", systemImage: "square.stack.3d.up", description: Text("先保存当前设备状态，之后就可以在这里调取。"))
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(model.profiles) { profile in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text(profile.name).font(.headline)
                                Spacer()
                                Button("应用") { model.requestApply(profile) }
                                    .font(.subheadline.weight(.semibold))
                                    .disabled(model.isWorking)
                            }
                            Text(profile.createdAt.formatted(date: .abbreviated, time: .shortened))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            HStack(spacing: 8) {
                                Label(profile.productType, systemImage: "iphone")
                                Text("·")
                                Text("Build \(profile.osBuild)")
                            }
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                            HStack {
                                Text("完整快照 · SHA-256 已校验")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Spacer()
                                Button(role: .destructive) { model.delete(profile) } label: {
                                    Image(systemName: "trash")
                                }
                                .buttonStyle(.borderless)
                                .accessibilityLabel("删除配置 \(profile.name)")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }
            } header: {
                Text("我的配置方案")
            }

            if let status = model.status {
                Section { Text(status).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("配置方案")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.reload() } label: { Image(systemName: "arrow.clockwise") }
                    .accessibilityLabel("刷新配置方案")
            }
        }
        .onAppear { model.reload() }
    }
}
