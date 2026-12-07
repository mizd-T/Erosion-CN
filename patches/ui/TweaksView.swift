import SwiftUI

struct TweaksView: View {
    private var hasMobileGestalt: Bool { raveSupported() || weOnADebugBuild }

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ErosionFeatureCard("应用启动图", subtitle: "自定义已安装应用的 SplashBoard 启动画面", symbol: "app.badge", tint: .blue) {
                        LaunchArtworkView()
                    }
                                        ErosionFeatureCard("自定义锁屏壁纸", subtitle: "导入与管理壁纸包", symbol: "photo.on.rectangle.angled", tint: .purple) {
                        PosterBoardView()
                    }
                    ErosionFeatureCard("拨号键盘美化", subtitle: "定制原生数字键盘", symbol: "circle.grid.3x3.fill", tint: .pink) {
                        KeypadView()
                    }
                } header: {
                    Text("外观与桌面")
                } footer: {
                    Text("个性化锁屏与系统交互外观。")
                }

                Section {
                    ErosionFeatureCard("应用与游戏存档", subtitle: "备份、暂存与恢复应用数据", symbol: "externaldrive.badge.checkmark", tint: .green) {
                        AppDataBackupView()
                    }
                    ErosionFeatureCard("容器缓存扫描", subtitle: "扫描并清理应用缓存", symbol: "shippingbox.fill", tint: .blue) {
                        CacheCleanerView()
                    }
                    ErosionFeatureCard(
                        LocalizationManager.isEnglish ? "Splash Ad Cache Blocker" : "开屏广告缓存锁定",
                        subtitle: "管理应用开屏广告缓存",
                        symbol: "lock.shield.fill",
                        tint: .orange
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
                        ErosionFeatureCard("MobileGestalt 修改", subtitle: "设备特征、硬件能力与安全备份", symbol: "slider.horizontal.3", tint: .blue) {
                            GestaltView()
                        }
                    }

                    ErosionFeatureCard("系统配置与监管", subtitle: "锁屏信息与配置描述文件", symbol: "gearshape.2.fill", tint: .orange) {
                        ConfigView()
                    }
                    ErosionFeatureCard("任意文件替换", subtitle: "受控的文件替换与操作", symbol: "arrow.left.arrow.right", tint: .green) {
                        OperationsView()
                    }
                } header: {
                    Text("系统底层")
                } footer: {
                    Text("涉及系统配置的操作会显示确认步骤，并受当前系统版本与权限限制。")
                }

                Section {
                    ErosionFeatureCard("实时电池温度", subtitle: "最高电池温度 · 折线图 / 圆盘 / 条形", symbol: "thermometer.high", tint: .blue) {
                        BatteryTemperatureMonitorView()
                    }
                                        ErosionFeatureCard("[测试] 电池与温控遥测", subtitle: "查看电源状态与温度数据", symbol: "thermometer.medium", tint: .pink) {
                        PowerTelemetryView()
                    }
                    ErosionFeatureCard("[测试] 崩溃与后台分析", subtitle: "检查 Crash 与 Jetsam 记录", symbol: "waveform.path.ecg", tint: .blue) {
                        CrashDiagnosticsView()
                    }
                    ErosionFeatureCard("[测试] 共享组分流规则", subtitle: "管理共享组书签与规则", symbol: "square.3.layers.3d", tint: .purple) {
                        AppGroupHubView()
                    }
                    ErosionFeatureCard("[测试] 语音备忘录工具", subtitle: "提取与检查本地语音模型", symbol: "waveform", tint: .green) {
                        VoiceMemosAIView()
                    }
                } header: {
                    Text("诊断与实验室")
                } footer: {
                    Text("测试模块仍受系统版本与设备权限限制。启用前请阅读模块说明。")
                }

                Section {
                    ErosionNoticeCard(
                        title: "实验特性提示",
                        message: "标注为「测试」的模块处于实验状态。它们可能因系统版本、设备硬件或容器权限不同而表现不同。",
                        symbol: "flask.fill",
                        tint: .orange
                    )
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("功能")
            .navigationBarTitleDisplayMode(.large)
        }
    }
}
