import SwiftUI

struct ContentView: View {
    @AppStorage("ogMachineName") private var ogMachineName = ""
    @EnvironmentObject private var mgr: ErosionManager
    @ObservedObject private var stagingVault = APFSStagingVault.shared
    @State private var showSettings = false

    private var isEnglish: Bool { LocalizationManager.isEnglish }

    var body: some View {
        NavigationStack {
            List {
                let logLineCount = max(1, mgr.logOutput.split(separator: "\n").count)
                let logHeight = min(max(CGFloat(logLineCount) * 18 + 12, 72), 144)

                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Erosion")
                            .font(.largeTitle.weight(.bold))
                            .foregroundStyle(.primary)
                        Text(isEnglish
                             ? "Device configuration and system tools"
                             : "设备配置与系统工具")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 6)
                    .accessibilityElement(children: .combine)
                }

                if isWorseQueryPatchedOS() {
                    Section {
                        ErosionNoticeCard(
                            title: isEnglish ? "This iOS build has patched worse_query" : "当前系统版本已封堵 worse_query 漏洞",
                            message: isEnglish
                                ? "System and MobileGestalt writes are unavailable on this OS build. Check the supported iOS range before attempting changes."
                                : "当前系统无法写入 MobileGestalt 或跨容器修改文件。请先核对系统版本支持范围，不要尝试强制写入。",
                            symbol: "exclamationmark.octagon.fill",
                            tint: .red
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }

                if isRunningInLiveContainer() {
                    Section {
                        ErosionNoticeCard(
                            title: isEnglish ? "Running inside LiveContainer" : "检测到当前运行在 LiveContainer 内",
                            message: isEnglish
                                ? "If container authorization fails, check the host App Group configuration or install Erosion as a standalone sideloaded app."
                                : "若容器授权失败，请检查 LiveContainer 中的宿主 App Group 配置，或改为独立侧载安装。",
                            symbol: "shippingbox.fill",
                            tint: .orange
                        )
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    }
                }

                if stagingVault.activeStagedItemsCount > 0 {
                    Section {
                        VStack(alignment: .leading, spacing: 10) {
                            Label(
                                isEnglish ? "Do not uninstall Erosion" : "请勿卸载 Erosion",
                                systemImage: "externaldrive.badge.exclamationmark"
                            )
                            .font(.headline)
                            .foregroundStyle(.orange)

                            Text(isEnglish
                                 ? "\(stagingVault.activeStagedItemsCount) staged app snapshot(s) are waiting to be restored."
                                 : "暂存舱还有 \(stagingVault.activeStagedItemsCount) 份应用数据等待还原。")
                                .font(.footnote)
                                .foregroundStyle(.secondary)

                            NavigationLink {
                                AppDataBackupView()
                            } label: {
                                Label(isEnglish ? "Open save manager" : "打开应用与游戏存档管理", systemImage: "arrow.up.right")
                            }
                        }
                        .padding(.vertical, 4)
                    }
                }

                Section {
                    LabeledContent(isEnglish ? "Device" : "设备", value: machineName())
                    LabeledContent(isEnglish ? "System" : "系统", value: "\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)")
                    LabeledContent("Build", value: "\(buildNumber())")
                    LabeledContent(isEnglish ? "App version" : "应用版本", value: "v\(AppInfo.appVersion) (\(AppInfo.appBuild))")
                } header: {
                    Text(isEnglish ? "Device status" : "设备状态")
                }

                Section {
                    ErosionDeviceStatusCard()
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                    NavigationLink {
                        BatteryTemperatureMonitorView()
                    } label: {
                        Label("设备温度监控", systemImage: "thermometer.high")
                    }
                    NavigationLink {
                        ErosionPerformanceMonitorView()
                    } label: {
                        Label("性能监控", systemImage: "speedometer")
                    }
                    NavigationLink {
                        ErosionDeviceHealthView()
                    } label: {
                        Label("设备健康评估", systemImage: "heart.text.square")
                    }
                } header: {
                    Text("设备监控")
                } footer: {
                    Text("状态总览只显示当前可读取指标；温度和内存监控进入页面后采样，离开页面后停止。")
                }

                Section {
                    LogView()
                        .frame(height: logHeight)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .listRowInsets(EdgeInsets())
                        .listRowBackground(Color.clear)
                } header: {
                    Text(isEnglish ? "Runtime log" : "运行日志")
                } footer: {
                    Text(isEnglish ? "Messages from the current app session." : "当前会话的运行信息。")
                }

                Section {
                    NavigationLink {
                        ModelIdentityRestoreView()
                    } label: {
                        Label("恢复默认机型", systemImage: "iphone.gen3")
                    }
                    NavigationLink {
                        MGConfigurationProfilesView()
                    } label: {
                        Label("配置方案", systemImage: "square.stack.3d.up")
                    }
                } header: {
                    Text("设备快捷操作")
                } footer: {
                    Text("恢复默认机型只重置设备身份与屏幕 subtype；配置方案可以保存并调用完整 MobileGestalt 状态。")
                }

                Section {
                    Button {
                        mgr.shouldRespring = true
                    } label: {
                        Label(isEnglish ? "Respring" : "注销设备", systemImage: "arrow.clockwise")
                    }

                    Button(role: .destructive) {
                        promptGlobalFactoryRestore()
                    } label: {
                        Label(isEnglish ? "Restore original device settings" : "一键恢复原机出厂参数", systemImage: "arrow.counterclockwise.shield.fill")
                    }
                } header: {
                    Text(isEnglish ? "Quick actions" : "快捷操作")
                } footer: {
                    Text("「一键恢复原机出厂参数」将校验并原位还原 MobileGestalt 原厂备份（含跨重装系统金库冗余与 SHA-256 核验），同时自动清除锁屏底部文字、资产铭牌及伪监管残留。")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle(isEnglish ? "Home" : "主页")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel(isEnglish ? "Settings" : "设置")
                }
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .onAppear {
                if ogMachineName.isEmpty {
                    ogMachineName = machineName()
                }
            }
        }
        .animation(.snappy(duration: 0.24), value: stagingVault.activeStagedItemsCount)
    }

    private func promptGlobalFactoryRestore() {
        Alertinator.shared.alert(
            title: "确认一键恢复原机出厂参数？",
            body: MGMsg.globalFactoryRestoreConfirm,
            actionLabel: "确认恢复出厂参数",
            action: {
                switch mgExecuteFactoryRestore(alsoResetConfigAndKeypad: true) {
                case .restoredSuccessfully(let details):
                    Haptic.shared.play(.soft)
                    Alertinator.shared.alert(
                        title: "已恢复原机出厂参数！",
                        body: details,
                        actionLabel: "立即注销",
                        action: { mgr.shouldRespring = true }
                    )
                case .blockedNeedsCleanRebuild(let title, let reason):
                    Alertinator.shared.alert(
                        title: title,
                        body: reason,
                        actionLabel: "重建系统纯净原厂缓存",
                        action: {
                            switch mgExecuteCleanCacheRebuild(alsoResetConfigAndKeypad: true) {
                            case .success:
                                Alertinator.shared.alert(
                                    title: "已准备原厂缓存重建！",
                                    body: MGMsg.mgResetComp,
                                    showCancel: false,
                                    actionLabel: "退出并手动重启",
                                    action: { exitinator() }
                                )
                            case .failure(let err):
                                Alertinator.shared.alert(title: "重建缓存失败！", body: err.localizedDescription)
                            }
                        }
                    )
                case .failed(let reason):
                    Alertinator.shared.alert(title: "恢复原机出厂参数失败！", body: reason)
                }
            }
        )
    }
}
