import SwiftUI

struct TweaksView: View {
    private var hasMobileGestalt: Bool { raveSupported() || weOnADebugBuild }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ErosionFeatureCard("应用启动图", subtitle: "自定义已安装应用的 SplashBoard 启动画面", symbol: "app.badge") {
                        LaunchArtworkView()
                    }
                } header: {
                    Text("外观与桌面")
                } footer: {
                    Text("管理已安装应用的启动快照。")
                }

                Section {
                    ErosionFeatureCard("应用与游戏存档", subtitle: "备份、暂存与恢复应用数据", symbol: "externaldrive.badge.checkmark") {
                        AppDataBackupView()
                    }
                    ErosionFeatureCard("容器缓存扫描", subtitle: "扫描并清理应用缓存", symbol: "shippingbox.fill") {
                        CacheCleanerView()
                    }
                    ErosionFeatureCard(
                        LocalizationManager.isEnglish ? "Splash Ad Cache Blocker" : "开屏广告缓存锁定",
                        subtitle: "管理应用开屏广告缓存",
                        symbol: "lock.shield.fill"
                    ) {
                        AdCacheBlockerView()
                    }
                } header: {
                    Text("应用与存储")
                } footer: {
                    Text("管理应用容器、缓存和本地数据。")
                }

                Section {
                    if hasMobileGestalt {
                        ErosionFeatureCard("MobileGestalt 修改", subtitle: "设备特征、硬件能力与安全备份", symbol: "slider.horizontal.3") {
                            GestaltView()
                        }
                    }
                    ErosionFeatureCard("系统配置与监管", subtitle: "锁屏信息与配置描述文件", symbol: "gearshape.2.fill") {
                        ConfigView()
                    }
                    ErosionFeatureCard("任意文件替换", subtitle: "受控的文件替换与操作", symbol: "arrow.left.arrow.right") {
                        OperationsView()
                    }
                } header: {
                    Text("系统底层")
                } footer: {
                    Text("涉及系统配置的操作会显示确认步骤，并受当前系统版本与权限限制。")
                }

                Section {
                    ErosionFeatureCard("设备信息中心", subtitle: "硬件型号、系统版本、电源与运行状态", symbol: "iphone.gen3") {
                        ErosionDeviceInfoView()
                    }
                    ErosionFeatureCard("系统权限诊断", subtitle: "检查 App Group、文件容器与系统数据源", symbol: "stethoscope") {
                        ErosionSystemAccessDiagnosticsView()
                    }
                    ErosionFeatureCard("配置差异分析", subtitle: "比较原厂 MobileGestalt 与当前配置", symbol: "arrow.left.arrow.right") {
                        ErosionConfigurationDiffView()
                    }
                    ErosionFeatureCard("修改历史与回滚", subtitle: "查看成功写入记录并安全恢复历史快照", symbol: "clock.arrow.circlepath") {
                        ErosionMGChangeHistoryView()
                    }
                    ErosionFeatureCard("性能实验室", subtitle: "轻量 CPU 测试与设备热状态参考", symbol: "speedometer") {
                        ErosionPerformanceLabView()
                    }
                } header: {
                    Text("设备诊断与配置管理")
                } footer: {
                    Text("诊断与比较功能默认只读；历史回滚仍会执行设备、版本、CacheUUID 和写后验证。")
                }

                Section {
                    ErosionFeatureCard("实时电池温度", subtitle: "最高电池温度 · 折线图 / 圆盘 / 条形，并含历史电源遥测入口", symbol: "thermometer.high") {
                        BatteryTemperatureMonitorView()
                    }
                    ErosionFeatureCard("[测试] 崩溃与后台分析", subtitle: "检查 Crash 与 Jetsam 记录", symbol: "waveform.path.ecg") {
                        CrashDiagnosticsView()
                    }
                    ErosionFeatureCard("[测试] 共享组分流规则", subtitle: "管理共享组书签与规则", symbol: "square.3.layers.3d") {
                        AppGroupHubView()
                    }
                    ErosionFeatureCard("[测试] 语音备忘录工具", subtitle: "提取与检查本地语音模型", symbol: "waveform") {
                        VoiceMemosAIView()
                    }
                } header: {
                    Text("诊断与实验室")
                } footer: {
                    Text("标注为测试的模块仍受系统版本、设备硬件和容器权限限制。")
                }

                Section {
                    ErosionNoticeCard(
                        title: "实验特性提示",
                        message: "实验模块可能因系统版本、设备硬件或容器权限不同而表现不同。诊断页面会如实区分可用、受限和未找到。",
                        symbol: "flask.fill"
                    )
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .tint(ErosionTheme.accent)
            .navigationTitle("功能")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}