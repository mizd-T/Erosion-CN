import SwiftUI
import Foundation
import Combine
import Darwin
import os

private enum ErosionCheckState: String {
    case passed = "可用"
    case limited = "受限"
    case missing = "未找到"
}

private struct ErosionAccessCheck: Identifiable {
    let id: String
    let title: String
    let detail: String
    let symbol: String
    let state: ErosionCheckState
}

struct ErosionDeviceInfoView: View {
    @State private var batteryMonitoringWasEnabled = false
    @State private var batteryLevel = UIDevice.current.batteryLevel
    @State private var batteryState = UIDevice.current.batteryState
    @State private var refreshedAt = Date()

    private var batteryStateText: String {
        switch batteryState {
        case .charging: return L("充电中")
        case .full: return L("已充满")
        case .unplugged: return L("未连接电源")
        case .unknown: return L("未知")
        @unknown default: return L("未知")
        }
    }

    private var thermalText: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return L("正常")
        case .fair: return L("温热")
        case .serious: return L("严重温控")
        case .critical: return L("临界温控")
        @unknown default: return L("未知")
        }
    }

    var body: some View {
        List {
            Section {
                LabeledContent(L("真实硬件型号"), value: originalHardwareProductType())
                LabeledContent(L("当前设备标识"), value: machineName())
                LabeledContent(L("系统版本"), value: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
                LabeledContent("Build", value: buildNumber())
                LabeledContent(L("应用版本"), value: "v\(AppInfo.appVersion) (\(AppInfo.appBuild))")
            } header: {
                HeaderLabel(L("设备身份"), symbol: "iphone")
            }

            Section {
                LabeledContent(L("物理内存"), value: ByteCountFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory), countStyle: .memory))
                LabeledContent(L("可用处理器核心数"), value: "\(ProcessInfo.processInfo.activeProcessorCount)")
                LabeledContent(L("屏幕像素"), value: "\(Int(UIScreen.main.nativeBounds.width)) × \(Int(UIScreen.main.nativeBounds.height))")
                LabeledContent(L("屏幕缩放"), value: String(format: "%.2fx", UIScreen.main.nativeScale))
                LabeledContent(L("当前热状态"), value: thermalText)
                LabeledContent(L("低电量模式"), value: ProcessInfo.processInfo.isLowPowerModeEnabled ? L("已开启") : L("未开启"))
            } header: {
                HeaderLabel(L("硬件与运行状态"), symbol: "cpu")
            } footer: {
                Text(L("这里显示系统公开接口可读取的信息。iOS 不向普通应用开放全部 GPU、芯片内部温度或系统级实时内存指标，因此未提供的数据不会用估算值冒充真实读数。"))
            }

            Section {
                LabeledContent(L("电池电量"), value: batteryLevel >= 0 ? String(format: "%.0f%%", batteryLevel * 100) : L("系统未提供"))
                LabeledContent(L("电池状态"), value: batteryStateText)
                LabeledContent(L("上次刷新"), value: refreshedAt.formatted(date: .omitted, time: .standard))
                Button {
                    refreshBattery()
                } label: {
                    Label(L("刷新设备信息"), systemImage: "arrow.clockwise")
                }
            } header: {
                HeaderLabel(L("电源信息"), symbol: "battery.100")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L("设备信息中心"))
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            batteryMonitoringWasEnabled = UIDevice.current.isBatteryMonitoringEnabled
            UIDevice.current.isBatteryMonitoringEnabled = true
            refreshBattery()
        }
        .onDisappear {
            if !batteryMonitoringWasEnabled {
                UIDevice.current.isBatteryMonitoringEnabled = false
            }
        }
    }

    private func refreshBattery() {
        batteryLevel = UIDevice.current.batteryLevel
        batteryState = UIDevice.current.batteryState
        refreshedAt = Date()
    }
}

struct ErosionSystemAccessDiagnosticsView: View {
    @State private var isScanning = false
    @State private var checks: [ErosionAccessCheck] = []
    @State private var lastScan: Date?
    @State private var reportText = ""

    private static let scanQueue = DispatchQueue(label: "com.erosion.access-diagnostics", qos: .userInitiated)
    private static let powerlogDirectory = "/private/var/containers/Shared/SystemGroup/systemgroup.com.apple.powerlog/Library/BatteryLife"

    var body: some View {
        List {
            Section {
                Text(L("只读检查当前应用能够访问的容器、备份和系统数据源。不会修改系统配置。检测过程中仅在应用自身容器与 App Group 内创建并立即删除临时探测文件。"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack {
                    Button {
                        scan()
                    } label: {
                        Label(isScanning ? L("正在检测…") : L("重新检测"), systemImage: "arrow.clockwise")
                    }
                    .disabled(isScanning)
                    Spacer()
                    if isScanning { ProgressView() }
                }
                if let lastScan {
                    Text(L("最后检测：\(lastScan.formatted(date: .omitted, time: .standard))"))
                        .font(.caption2)
                        .foregroundStyle(.tertiary)
                }
            } header: {
                HeaderLabel(L("诊断控制"), symbol: "stethoscope")
            }

            Section {
                if checks.isEmpty && !isScanning {
                    ContentUnavailableView(L("尚未检测"), systemImage: "checkmark.shield", description: Text(L("点击重新检测，生成当前运行环境报告。")))
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(checks) { item in
                        VStack(alignment: .leading, spacing: 4) {
                            HStack(spacing: 8) {
                                Image(systemName: item.symbol)
                                    .foregroundStyle(ErosionTheme.accent)
                                    .frame(width: 22)
                                Text(item.title)
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text(item.state.rawValue)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ErosionTheme.accent)
                            }
                            Text(item.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(.vertical, 3)
                    }
                }
            } header: {
                HeaderLabel(L("检测结果"), symbol: "checkmark.shield")
            }

            Section {
                Button {
                    UIPasteboard.general.string = reportText
                    Haptic.shared.play(.soft)
                } label: {
                    Label(L("复制诊断报告"), systemImage: "doc.on.doc")
                }
                .disabled(reportText.isEmpty)
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L("系统权限诊断"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { scan() } label: { Image(systemName: "arrow.clockwise") }
                    .disabled(isScanning)
                    .accessibilityLabel(L("重新检测"))
            }
        }
        .onAppear {
            if checks.isEmpty { scan() }
        }
    }

    private func scan() {
        guard !isScanning else { return }
        isScanning = true
        let appGroupID = group
        Self.scanQueue.async {
            let fm = FileManager.default
            var rows: [ErosionAccessCheck] = []

            let support = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            var supportWritable = false
            if let support {
                let probe = support.appendingPathComponent(".erosion-diagnostic-\(UUID().uuidString)")
                let payload = Data("erosion-diagnostic".utf8)
                do {
                    try fm.createDirectory(at: support, withIntermediateDirectories: true)
                    try payload.write(to: probe, options: .atomic)
                    supportWritable = (try Data(contentsOf: probe)) == payload
                } catch {
                    supportWritable = false
                }
                try? fm.removeItem(at: probe)
            }
            rows.append(ErosionAccessCheck(
                id: "sandbox",
                title: L("应用本地沙盒"),
                detail: supportWritable ? L("Application Support 可读写，临时探测文件已删除。") : L("无法完成本地临时文件写入与读回校验。"),
                symbol: "folder",
                state: supportWritable ? .passed : .limited
            ))

            var groupWritable = false
            var groupDetail = L("尚未获得有效 App Group 标识。")
            if !appGroupID.isEmpty, let groupURL = fm.containerURL(forSecurityApplicationGroupIdentifier: appGroupID) {
                let probe = groupURL.appendingPathComponent(".erosion-diagnostic-\(UUID().uuidString)")
                let payload = Data("erosion-group-probe".utf8)
                do {
                    try payload.write(to: probe, options: .atomic)
                    groupWritable = (try Data(contentsOf: probe)) == payload
                    groupDetail = groupWritable ? L("共享容器可读写（\(appGroupID)），测试文件已删除。") : L("共享容器读回校验失败（\(appGroupID)）。")
                } catch {
                    groupDetail = L("共享容器存在，但写入或读回失败：\(error.localizedDescription)")
                }
                try? fm.removeItem(at: probe)
            } else if !appGroupID.isEmpty {
                groupDetail = L("无法解析当前 App Group 容器：\(appGroupID)")
            }
            rows.append(ErosionAccessCheck(
                id: "app-group",
                title: L("App Group 共享容器"),
                detail: groupDetail,
                symbol: "person.2",
                state: groupWritable ? .passed : .limited
            ))

            let factoryBackupExists = fm.fileExists(atPath: MGURL.savedGestaltURL.path)
            rows.append(ErosionAccessCheck(
                id: "factory-backup",
                title: L("MobileGestalt 原厂备份"),
                detail: factoryBackupExists ? L("已找到本地原厂备份文件。") : L("未找到本地原厂备份；恢复相关操作可能不可用。"),
                symbol: "externaldrive",
                state: factoryBackupExists ? .passed : .missing
            ))

            let currentMGExists = fm.fileExists(atPath: MGURL.fsGestaltURL.path)
            rows.append(ErosionAccessCheck(
                id: "mobilegestalt",
                title: L("MobileGestalt 当前缓存路径"),
                detail: currentMGExists ? L("系统缓存文件路径存在；此项只检查存在性，不尝试写入。") : L("目标路径不存在或当前环境不可见。"),
                symbol: "doc.text.magnifyingglass",
                state: currentMGExists ? .passed : .limited
            ))

            let wasActive = wq.hasActiveAccess(path: Self.powerlogDirectory)
            let grant = wq.grantAccess(path: Self.powerlogDirectory, requireWrite: false)
            let powerlogExists = fm.fileExists(atPath: Self.powerlogDirectory)
            let powerlogReadable = grant.0 && powerlogExists && fm.isReadableFile(atPath: Self.powerlogDirectory)
            if !wasActive {
                wq.releaseAccess(path: Self.powerlogDirectory)
            }
            rows.append(ErosionAccessCheck(
                id: "powerlog",
                title: L("BatteryLife / Powerlog 数据源"),
                detail: powerlogReadable ? L("目录可只读访问。") : L("当前环境无法读取该目录；授权结果：\(grant.2)。"),
                symbol: "battery.100",
                state: powerlogReadable ? .passed : (powerlogExists ? .limited : .missing)
            ))

            let compatible = isSupported() && !isWorseQueryPatchedOS()
            rows.append(ErosionAccessCheck(
                id: "compatibility",
                title: L("系统版本兼容性"),
                detail: compatible ? L("当前系统处于应用标记的支持范围内。") : L("当前系统版本可能已封堵所需能力；系统写入功能应保持禁用。"),
                symbol: "checkmark.seal",
                state: compatible ? .passed : .limited
            ))

            let environment = isRunningInLiveContainer() ? L("当前运行在 LiveContainer 中。") : L("当前未检测到 LiveContainer 环境。")
            rows.append(ErosionAccessCheck(
                id: "runtime",
                title: L("运行环境"),
                detail: environment,
                symbol: "shippingbox",
                state: .passed
            ))

            let report = rows.map { "\($0.title)：\($0.state.rawValue)\n\($0.detail)" }.joined(separator: "\n\n")
            DispatchQueue.main.async {
                self.checks = rows
                self.reportText = report
                self.lastScan = Date()
                self.isScanning = false
            }
        }
    }
}

struct ErosionConfigurationDiffView: View {
    @State private var changes: [MGDiffItem] = []
    @State private var status = L("准备比较原厂备份与当前配置。")
    @State private var isLoading = false

    var body: some View {
        List {
            Section {
                Text(status)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                HStack {
                    Label(L("差异项目"), systemImage: "arrow.left.arrow.right")
                    Spacer()
                    Text("\(changes.count)")
                        .font(.title3.weight(.semibold).monospacedDigit())
                        .foregroundStyle(ErosionTheme.accent)
                }
                Button {
                    reload()
                } label: {
                    Label(isLoading ? L("正在比较…") : L("重新比较"), systemImage: "arrow.clockwise")
                }
                .disabled(isLoading)
            } header: {
                HeaderLabel(L("配置差异概览"), symbol: "slider.horizontal.3")
            } footer: {
                Text(L("比较本机原厂 MobileGestalt 备份与当前磁盘配置。若已在 MobileGestalt 页面暂存修改，则优先比较暂存状态。此页面只读，不会应用或写入配置。"))
            }

            Section {
                if changes.isEmpty && !isLoading {
                    ContentUnavailableView(L("没有检测到差异"), systemImage: "checkmark.circle", description: Text(L("当前配置与原厂备份一致，或尚未读取到有效的配置文件。")))
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(changes) { item in
                        VStack(alignment: .leading, spacing: 7) {
                            Text(item.label)
                                .font(.subheadline.weight(.semibold))
                            Text(item.keyPath)
                                .font(.caption2.monospaced())
                                .foregroundStyle(ErosionTheme.accent)
                            VStack(alignment: .leading, spacing: 5) {
                                Text(L("原厂：\(item.beforeText)"))
                                    .foregroundStyle(.secondary)
                                Text(L("当前：\(item.afterText)"))
                                    .foregroundStyle(.primary)
                            }
                            .font(.caption)
                            .textSelection(.enabled)
                            .lineLimit(4)
                        }
                        .padding(.vertical, 4)
                    }
                }
            } header: {
                HeaderLabel(L("变更明细"), symbol: "list.bullet.rectangle")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L("配置差异分析"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { reload() } label: { Image(systemName: "arrow.clockwise") }
                    .disabled(isLoading)
            }
        }
        .onAppear { reload() }
    }

    private func reload() {
        guard !isLoading else { return }
        isLoading = true
        DispatchQueue.global(qos: .userInitiated).async {
            do {
                let originalData = try Data(contentsOf: MGURL.savedGestaltURL)
                let currentData = try Data(contentsOf: MGURL.fsGestaltURL)
                guard let original = try PropertyListSerialization.propertyList(from: originalData, options: [.mutableContainersAndLeaves], format: nil) as? NSDictionary,
                      let diskCurrent = try PropertyListSerialization.propertyList(from: currentData, options: [.mutableContainersAndLeaves], format: nil) as? NSDictionary else {
                    throw NSError(domain: "Erosion.ConfigurationDiff", code: 1, userInfo: [NSLocalizedDescriptionKey: L("无法解析原厂或当前 MobileGestalt plist。")])
                }
                let staged = GestaltStore.shared.mgCurrentDict
                let current = staged.count > 0 ? staged as NSDictionary : diskCurrent
                let diff = mgComputeDiff(from: original, to: current)
                DispatchQueue.main.async {
                    self.changes = diff
                    self.status = diff.isEmpty ? L("当前配置与原厂备份一致。") : L("已完成只读比较，发现 \(diff.count) 项差异。")
                    self.isLoading = false
                }
            } catch {
                DispatchQueue.main.async {
                    self.changes = []
                    self.status = L("读取配置失败：\(error.localizedDescription)")
                    self.isLoading = false
                }
            }
        }
    }
}

struct ErosionMGHistoryEntry: Codable, Identifiable {
    let id: String
    let createdAt: Date
    let productType: String
    let osBuild: String
    let cacheUUID: String
    let beforeSHA256: String
    let afterSHA256: String
    let changedKeys: [String]
    let snapshotFileName: String
}

enum ErosionMGHistoryArchive {
    private static let queue = DispatchQueue(label: "com.erosion.mobilegestalt-history")
    private static let maxEntries = 8

    private static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Erosion/MGHistory", isDirectory: true)
    }

    private static var snapshots: URL { root.appendingPathComponent("Snapshots", isDirectory: true) }
    private static var indexURL: URL { root.appendingPathComponent("History.plist") }

    static func record(before: Data, after: Data) {
        queue.sync {
            guard before.count > 256, after.count > 256,
                  before.count <= 12 * 1024 * 1024, after.count <= 12 * 1024 * 1024,
                  let beforeDict = try? PropertyListSerialization.propertyList(from: before, options: [.mutableContainersAndLeaves], format: nil) as? NSDictionary,
                  let afterDict = try? PropertyListSerialization.propertyList(from: after, options: [.mutableContainersAndLeaves], format: nil) as? NSDictionary else { return }

            let diff = mgComputeDiff(from: beforeDict, to: afterDict)
            guard !diff.isEmpty else { return }
            let cacheUUID = String(describing: beforeDict["CacheUUID"] ?? "")
            let afterUUID = String(describing: afterDict["CacheUUID"] ?? "")
            guard !cacheUUID.isEmpty, cacheUUID == afterUUID else { return }

            do {
                try FileManager.default.createDirectory(at: snapshots, withIntermediateDirectories: true)
                let id = UUID().uuidString
                let snapshotName = "\(id).plist"
                let snapshotURL = snapshots.appendingPathComponent(snapshotName)
                try before.write(to: snapshotURL, options: .atomic)
                mgExcludeFromCloudBackup(snapshotURL)

                let entry = ErosionMGHistoryEntry(
                    id: id,
                    createdAt: Date(),
                    productType: originalHardwareProductType(),
                    osBuild: buildNumber(),
                    cacheUUID: cacheUUID,
                    beforeSHA256: mgComputeSHA256Hex(before),
                    afterSHA256: mgComputeSHA256Hex(after),
                    changedKeys: Array(diff.prefix(80).map(\.keyPath)),
                    snapshotFileName: snapshotName
                )

                var entries = readEntriesLocked()
                entries.insert(entry, at: 0)
                if entries.count > maxEntries {
                    let removed = entries.suffix(from: maxEntries)
                    for old in removed {
                        try? FileManager.default.removeItem(at: snapshots.appendingPathComponent(old.snapshotFileName))
                    }
                    entries = Array(entries.prefix(maxEntries))
                }

                let encoder = PropertyListEncoder()
                encoder.outputFormat = .binary
                let encoded = try encoder.encode(entries)
                try encoded.write(to: indexURL, options: .atomic)
                mgExcludeFromCloudBackup(indexURL)
                print("(mg-history) archived \(diff.count) changed entries")
            } catch {
                print("(mg-history) failed to archive change: \(error.localizedDescription)")
            }
        }
    }

    static func loadEntries() -> [ErosionMGHistoryEntry] {
        queue.sync { readEntriesLocked() }
    }

    static func snapshot(for entry: ErosionMGHistoryEntry) -> Data? {
        queue.sync {
            guard entry.snapshotFileName == "\(entry.id).plist",
                  let data = try? Data(contentsOf: snapshots.appendingPathComponent(entry.snapshotFileName)),
                  data.count > 256, data.count <= 12 * 1024 * 1024,
                  mgComputeSHA256Hex(data) == entry.beforeSHA256 else { return nil }
            return data
        }
    }

    private static func readEntriesLocked() -> [ErosionMGHistoryEntry] {
        guard let data = try? Data(contentsOf: indexURL),
              data.count <= 2 * 1024 * 1024,
              let records = try? PropertyListDecoder().decode([ErosionMGHistoryEntry].self, from: data) else { return [] }
        return records
    }
}

struct ErosionMGChangeHistoryView: View {
    @State private var entries: [ErosionMGHistoryEntry] = []
    @State private var status = ""

    var body: some View {
        List {
            Section {
                Text(L("系统每次成功写入 MobileGestalt 时自动保存修改前快照，并记录变更键名。恢复前会再次核对原厂机型、系统 Build、CacheUUID 和 SHA-256。历史最多保留最近 8 次。"))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            } header: {
                HeaderLabel(L("历史记录说明"), symbol: "clock.arrow.circlepath")
            }

            Section {
                if entries.isEmpty {
                    ContentUnavailableView(L("暂无修改历史"), systemImage: "clock", description: Text(L("成功应用一次 MobileGestalt 修改后，记录会自动出现在这里。")))
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(entries) { entry in
                        VStack(alignment: .leading, spacing: 7) {
                            HStack {
                                Text(entry.createdAt.formatted(date: .abbreviated, time: .shortened))
                                    .font(.subheadline.weight(.semibold))
                                Spacer()
                                Text("\(entry.changedKeys.count) 项")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(ErosionTheme.accent)
                            }
                            Text(entry.changedKeys.prefix(5).joined(separator: " · "))
                                .font(.caption2.monospaced())
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                            Text("\(entry.productType) · Build \(entry.osBuild)")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                            Button {
                                requestRollback(entry)
                            } label: {
                                Label(L("恢复到这次修改之前"), systemImage: "arrow.uturn.backward")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                            .tint(ErosionTheme.accent)
                        }
                        .padding(.vertical, 5)
                    }
                }
            } header: {
                HeaderLabel(L("MobileGestalt 修改记录"), symbol: "list.bullet.rectangle")
            }

            if !status.isEmpty {
                Section { Text(status).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L("修改历史与回滚"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { reload() } label: { Image(systemName: "arrow.clockwise") }
            }
        }
        .onAppear { reload() }
    }

    private func reload() {
        entries = ErosionMGHistoryArchive.loadEntries()
    }

    private func requestRollback(_ entry: ErosionMGHistoryEntry) {
        guard let snapshot = ErosionMGHistoryArchive.snapshot(for: entry),
              let currentData = try? Data(contentsOf: MGURL.fsGestaltURL),
              let current = try? PropertyListSerialization.propertyList(from: currentData, options: [], format: nil) as? NSDictionary,
              let target = try? PropertyListSerialization.propertyList(from: snapshot, options: [], format: nil) as? NSDictionary else {
            status = L("历史快照不存在、损坏或 SHA-256 校验失败，已拒绝恢复。")
            return
        }

        let currentUUID = String(describing: current["CacheUUID"] ?? "")
        let targetUUID = String(describing: target["CacheUUID"] ?? "")
        guard entry.productType == originalHardwareProductType(),
              entry.osBuild == buildNumber(),
              entry.cacheUUID == currentUUID,
              entry.cacheUUID == targetUUID else {
            status = L("历史记录与当前设备、系统 Build 或 CacheUUID 不匹配，已拒绝跨设备/跨版本恢复。")
            return
        }

        Alertinator.shared.alert(
            title: L("恢复到此历史状态？"),
            body: L("将把 MobileGestalt 恢复到 \(entry.createdAt.formatted(date: .abbreviated, time: .shortened)) 这次修改之前的状态。写入仍会经过 CacheData 校验、原位写入和读回验证。"),
            actionLabel: L("确认回滚"),
            action: {
                let result = mgWriteDetailed(snapshot)
                status = result.0 ? L("已恢复历史状态并通过写后校验。") : result.1
                if result.0 { Haptic.shared.notify(.success) } else { Haptic.shared.notify(.error) }
                reload()
            }
        )
    }
}

struct ErosionPerformanceLabView: View {
    @State private var isRunning = false
    @State private var scoreText = L("尚未测试")
    @State private var testedAt: Date?

    var body: some View {
        List {
            Section {
                LabeledContent(L("处理器核心数"), value: "\(ProcessInfo.processInfo.activeProcessorCount)")
                LabeledContent(L("物理内存"), value: ByteCountFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory), countStyle: .memory))
                LabeledContent(L("当前热状态"), value: thermalLabel)
                LabeledContent(L("CPU 短时计算得分"), value: scoreText)
                if let testedAt {
                    LabeledContent(L("测试时间"), value: testedAt.formatted(date: .omitted, time: .standard))
                }
                Button {
                    runBenchmark()
                } label: {
                    HStack {
                        Spacer()
                        if isRunning { ProgressView().padding(.trailing, 8) }
                        Label(isRunning ? L("测试运行中…") : L("运行短时 CPU 测试"), systemImage: "speedometer")
                        Spacer()
                    }
                }
                .disabled(isRunning)
                .buttonStyle(.borderedProminent)
                .tint(ErosionTheme.accent)
            } header: {
                HeaderLabel(L("轻量 CPU 测试"), symbol: "speedometer")
            } footer: {
                Text(L("测试仅执行约 0.8 秒的单线程数值运算，不分配大块内存、不进行 GPU 压力测试。结果受设备温度、低电量模式和后台任务影响，仅适合在同一设备、相近状态下作粗略比较。"))
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(L("性能实验室"))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var thermalLabel: String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: return L("正常")
        case .fair: return L("温热")
        case .serious: return L("严重温控")
        case .critical: return L("临界温控")
        @unknown default: return L("未知")
        }
    }

    private func runBenchmark() {
        guard !isRunning else { return }
        isRunning = true
        DispatchQueue.global(qos: .userInitiated).async {
            let start = DispatchTime.now().uptimeNanoseconds
            let deadline = start + 800_000_000
            var operations = 0
            var accumulator = 1.0
            while DispatchTime.now().uptimeNanoseconds < deadline {
                for value in 1...256 {
                    accumulator = (accumulator + sqrt(Double(value) + Double(operations % 97)))
                        .truncatingRemainder(dividingBy: 100_000)
                }
                operations += 256
            }
            let end = DispatchTime.now().uptimeNanoseconds
            let elapsed = max(Double(end - start) / 1_000_000_000, 0.001)
            let rate = Double(operations) / elapsed
            _ = accumulator
            DispatchQueue.main.async {
                self.scoreText = String(format: "%.0f 次/秒", rate)
                self.testedAt = Date()
                self.isRunning = false
            }
        }
    }
}


// MARK: - Live device monitoring

private struct ErosionProcessMetrics {
    let cpuPercent: Double?
    let physicalFootprint: UInt64?
    let availableMemoryBudget: UInt64
    let sampledAt: Date

    var memoryBudgetUse: Double? {
        guard let physicalFootprint else { return nil }
        let total = physicalFootprint + availableMemoryBudget
        guard total > 0 else { return nil }
        return min(1, Double(physicalFootprint) / Double(total))
    }
}

@MainActor
private final class ErosionProcessMetricsModel: ObservableObject {
    @Published private(set) var metrics: ErosionProcessMetrics?
    @Published private(set) var thermalState = ProcessInfo.processInfo.thermalState
    @Published private(set) var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    private var timer: Timer?
    private var previousCPU: (uptime: TimeInterval, total: Double)?

    func start(interval: TimeInterval = 2) {
        stop()
        refresh()
        let timer = Timer.scheduledTimer(withTimeInterval: max(1, interval), repeats: true) { [weak self] _ in
            self?.refresh()
        }
        timer.tolerance = 0.25
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        previousCPU = nil
    }

    func refresh() {
        let now = ProcessInfo.processInfo.systemUptime
        let cpuTotal = Self.currentProcessCPUSeconds()
        var cpuPercent: Double?
        if let cpuTotal, let previousCPU {
            let elapsed = now - previousCPU.uptime
            let delta = cpuTotal - previousCPU.total
            if elapsed > 0, delta >= 0 {
                let cores = Double(max(1, ProcessInfo.processInfo.activeProcessorCount))
                cpuPercent = min(100, max(0, delta / elapsed / cores * 100))
            }
        }
        if let cpuTotal { previousCPU = (now, cpuTotal) }

        metrics = ErosionProcessMetrics(
            cpuPercent: cpuPercent,
            physicalFootprint: Self.currentPhysicalFootprint(),
            availableMemoryBudget: UInt64(os_proc_available_memory()),
            sampledAt: Date()
        )
        thermalState = ProcessInfo.processInfo.thermalState
        lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    }

    private static func currentProcessCPUSeconds() -> Double? {
        var usage = rusage()
        guard getrusage(RUSAGE_SELF, &usage) == 0 else { return nil }
        let user = Double(usage.ru_utime.tv_sec) + Double(usage.ru_utime.tv_usec) / 1_000_000
        let system = Double(usage.ru_stime.tv_sec) + Double(usage.ru_stime.tv_usec) / 1_000_000
        return user + system
    }

    private static func currentPhysicalFootprint() -> UInt64? {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        return UInt64(info.phys_footprint)
    }

    deinit { timer?.invalidate() }
}

struct ErosionDeviceStatusCard: View {
    @State private var batteryWasEnabled = false
    @State private var batteryLevel = UIDevice.current.batteryLevel
    @State private var thermalState = ProcessInfo.processInfo.thermalState
    @State private var timer: Timer?

    private var batteryText: String {
        batteryLevel >= 0 ? String(format: "%.0f%%", batteryLevel * 100) : "不可读取"
    }

    private var thermalText: String {
        switch thermalState {
        case .nominal: return "正常"
        case .fair: return "温热"
        case .serious: return "严重温控"
        case .critical: return "临界温控"
        @unknown default: return "未知"
        }
    }

    var body: some View {
        ErosionCard(padding: 0) {
            VStack(spacing: 0) {
                VStack(alignment: .leading, spacing: 9) {
                    Label("设备状态总览", systemImage: "iphone.gen3")
                        .font(.headline)
                    Text(machineName())
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)

                    HStack(spacing: 0) {
                        metric("电量", batteryText, symbol: "battery.100")
                        metricDivider
                        metric("温控", thermalText, symbol: "thermometer.medium")
                        metricDivider
                        metric("核心数", "\(ProcessInfo.processInfo.activeProcessorCount)", symbol: "cpu")
                    }
                    .padding(.top, 3)
                }
                .padding(16)

                Divider().padding(.horizontal, 16)
                homeRow("设备温度监控", symbol: "thermometer.high") { BatteryTemperatureMonitorView() }
                Divider().padding(.leading, 58).padding(.trailing, 16)
                homeRow("性能监控", symbol: "speedometer") { ErosionPerformanceMonitorView() }
                Divider().padding(.leading, 58).padding(.trailing, 16)
                homeRow("设备健康评估", symbol: "heart.text.square") { ErosionDeviceHealthView() }
            }
        }
        .onAppear {
            batteryWasEnabled = UIDevice.current.isBatteryMonitoringEnabled
            UIDevice.current.isBatteryMonitoringEnabled = true
            refresh()
            timer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { _ in refresh() }
        }
        .onDisappear {
            timer?.invalidate()
            timer = nil
            if !batteryWasEnabled { UIDevice.current.isBatteryMonitoringEnabled = false }
        }
    }

    private var metricDivider: some View {
        Rectangle()
            .fill(ErosionTheme.border)
            .frame(width: 1, height: 46)
            .padding(.horizontal, 3)
    }

    private func metric(_ title: String, _ value: String, symbol: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(ErosionTheme.accent)
                .frame(height: 18)
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 19, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .foregroundStyle(.primary)
        }
        .frame(maxWidth: .infinity, alignment: .center)
        .padding(.vertical, 2)
    }

    private func homeRow<Destination: View>(
        _ title: String, symbol: String, @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink(destination: destination()) {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 20, weight: .medium))
                    .foregroundStyle(ErosionTheme.accent)
                    .frame(width: 30)
                Text(title)
                    .font(.body.weight(.medium))
                    .foregroundStyle(.primary)
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.tertiary)
                    .padding(.trailing, 10)
            }
            .padding(.leading, 16)
            .padding(.trailing, 8)
            .padding(.vertical, 12)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .navigationLinkIndicatorVisibility(.hidden)
    }

    private func refresh() {
        batteryLevel = UIDevice.current.batteryLevel
        thermalState = ProcessInfo.processInfo.thermalState
    }
}

struct ErosionMemoryMonitorView: View {
    @StateObject private var model = ErosionProcessMetricsModel()
    private var memoryFraction: Double { model.metrics?.memoryBudgetUse ?? 0 }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(model.metrics?.physicalFootprint.map {
                            ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .memory)
                        } ?? "—")
                        .font(.system(size: 30, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        Spacer()
                        Text("Erosion 进程").font(.caption).foregroundStyle(.secondary)
                    }
                    ProgressView(value: memoryFraction, total: 1).tint(ErosionTheme.accent)
                    HStack {
                        Text("当前预算使用")
                        Spacer()
                        Text(model.metrics?.memoryBudgetUse.map { String(format: "%.0f%%", $0 * 100) } ?? "不可用")
                            .monospacedDigit()
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 4)
            } header: {
                HeaderLabel("应用内存占用", symbol: "memorychip")
            } footer: {
                Text("这里显示本应用进程的物理内存占用，以及 iOS 为本应用当前剩余的可分配内存预算；它不是整台设备的空闲 RAM。")
            }

            Section {
                LabeledContent("设备物理内存", value: ByteCountFormatter.string(fromByteCount: Int64(ProcessInfo.processInfo.physicalMemory), countStyle: .memory))
                LabeledContent("本应用物理占用", value: model.metrics?.physicalFootprint.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .memory) } ?? "不可读取")
                LabeledContent("本应用剩余内存预算", value: model.metrics.map { ByteCountFormatter.string(fromByteCount: Int64($0.availableMemoryBudget), countStyle: .memory) } ?? "不可读取")
                LabeledContent("最后刷新", value: model.metrics?.sampledAt.formatted(date: .omitted, time: .standard) ?? "—")
                Button { model.refresh() } label: {
                    Label("立即刷新", systemImage: "arrow.clockwise")
                }
            } header: {
                HeaderLabel("内存资源", symbol: "chart.bar.xaxis")
            } footer: {
                Text("可用预算由 os_proc_available_memory() 提供，代表当前进程距离自身内存限制的剩余空间，不等同于系统整体空闲内存。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("内存监控")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.start(interval: 2) }
        .onDisappear { model.stop() }
    }
}

struct ErosionPerformanceMonitorView: View {
    @StateObject private var model = ErosionProcessMetricsModel()

    var body: some View {
        List {
            Section {
                LabeledContent("Erosion 进程 CPU", value: model.metrics?.cpuPercent.map { String(format: "%.1f%%", $0) } ?? "采样中…")
                LabeledContent("Erosion 内存占用", value: model.metrics?.physicalFootprint.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .memory) } ?? "不可读取")
                LabeledContent("剩余内存预算", value: model.metrics.map { ByteCountFormatter.string(fromByteCount: Int64($0.availableMemoryBudget), countStyle: .memory) } ?? "不可读取")
                LabeledContent("CPU 核心数", value: "\(ProcessInfo.processInfo.activeProcessorCount)")
                LabeledContent("系统温控状态", value: thermalLabel)
                LabeledContent("低电量模式", value: model.lowPowerMode ? "已开启" : "未开启")
                LabeledContent("采样时间", value: model.metrics?.sampledAt.formatted(date: .omitted, time: .standard) ?? "—")
            } header: {
                HeaderLabel("实时性能状态", symbol: "speedometer")
            } footer: {
                Text("CPU 百分比是 Erosion 当前进程占总逻辑核心算力的估算值，不代表整台设备所有进程的 CPU 总负载。")
            }

            Section {
                LabeledContent("GPU 使用率", value: "当前沙盒无法可靠读取")
                NavigationLink {
                    BatteryTemperatureMonitorView()
                } label: {
                    Label("打开设备温度监控", systemImage: "thermometer.high")
                }
                NavigationLink {
                    ErosionMemoryMonitorView()
                } label: {
                    Label("打开内存监控", systemImage: "memorychip")
                }
                Button { model.refresh() } label: {
                    Label("立即刷新性能数据", systemImage: "arrow.clockwise")
                }
            } header: {
                HeaderLabel("硬件可读性", symbol: "cpu")
            } footer: {
                Text("GPU 利用率不是普通 iOS 应用可稳定读取的公开指标；设备温度页仅展示可识别的电池、机身与屏幕温度。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("性能监控")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.start(interval: 2) }
        .onDisappear { model.stop() }
    }

    private var thermalLabel: String {
        switch model.thermalState {
        case .nominal: return "正常"
        case .fair: return "温热"
        case .serious: return "严重温控"
        case .critical: return "临界温控"
        @unknown default: return "未知"
        }
    }
}

struct ErosionDeviceHealthView: View {
    @StateObject private var model = ErosionProcessMetricsModel()
    @State private var batteryWasEnabled = false
    @State private var batteryLevel = UIDevice.current.batteryLevel

    private var memoryFraction: Double? { model.metrics?.memoryBudgetUse }
    private var summary: (title: String, detail: String) {
        if model.thermalState == .critical || model.thermalState == .serious {
            return ("需要关注温度", "系统已进入较高热压力状态。建议暂停高负载任务并让设备自然降温。")
        }
        if let memoryFraction, memoryFraction >= 0.85 {
            return ("内存余量偏低", "Erosion 当前进程已使用较大比例的可用内存预算。建议关闭不需要的页面或高占用功能。")
        }
        if model.thermalState == .fair || (memoryFraction ?? 0) >= 0.65 {
            return ("轻度压力", "设备或应用存在一定温度 / 内存压力，当前状态仍需结合实际使用情况判断。")
        }
        if model.metrics == nil { return ("正在评估", "正在读取进程内存与系统热状态。") }
        return ("当前状态正常", "目前没有观察到明显的系统热压力或应用内存预算紧张。")
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Label(summary.title, systemImage: model.thermalState == .critical || model.thermalState == .serious ? "exclamationmark.triangle.fill" : "checkmark.circle.fill")
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(ErosionTheme.accent)
                    Text(summary.detail)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, 4)
            } header: {
                HeaderLabel("设备状态评估", symbol: "heart.text.square")
            } footer: {
                Text("这是基于当前可读取指标的本地状态提示，不是 Apple 官方评分，也不能替代电池健康诊断。")
            }

            Section {
                LabeledContent("系统温控", value: thermalLabel)
                LabeledContent("Erosion 内存占用", value: model.metrics?.physicalFootprint.map { ByteCountFormatter.string(fromByteCount: Int64($0), countStyle: .memory) } ?? "不可读取")
                LabeledContent("剩余内存预算", value: model.metrics.map { ByteCountFormatter.string(fromByteCount: Int64($0.availableMemoryBudget), countStyle: .memory) } ?? "不可读取")
                LabeledContent("电池电量", value: batteryLevel >= 0 ? String(format: "%.0f%%", batteryLevel * 100) : "系统未提供")
                LabeledContent("低电量模式", value: model.lowPowerMode ? "已开启" : "未开启")
            } header: {
                HeaderLabel("评估依据", symbol: "list.bullet.clipboard")
            }

            Section {
                LabeledContent("电池健康度", value: "当前权限范围内不可读取")
                LabeledContent("电池循环次数", value: "当前权限范围内不可读取")
            } header: {
                HeaderLabel("暂不可读取的指标", symbol: "info.circle")
            } footer: {
                Text("电池电量不等于电池健康度。不会根据电量百分比推断电池最大容量或循环次数。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("设备健康评估")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            batteryWasEnabled = UIDevice.current.isBatteryMonitoringEnabled
            UIDevice.current.isBatteryMonitoringEnabled = true
            batteryLevel = UIDevice.current.batteryLevel
            model.start(interval: 3)
        }
        .onDisappear {
            model.stop()
            if !batteryWasEnabled { UIDevice.current.isBatteryMonitoringEnabled = false }
        }
    }

    private var thermalLabel: String {
        switch model.thermalState {
        case .nominal: return "正常"
        case .fair: return "温热"
        case .serious: return "严重温控"
        case .critical: return "临界温控"
        @unknown default: return "未知"
        }
    }
}
