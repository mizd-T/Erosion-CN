import SwiftUI

struct TweaksView: View {
    private var hasMobileGestalt: Bool { raveSupported() || weOnADebugBuild }
    @State private var expandedCategories: Set<String> = []

    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 7) {
                        Text("探索设备能力")
                            .font(.system(.title3, design: .rounded, weight: .bold))
                            .foregroundStyle(.primary)
                        Text("按类别管理系统工具、设备监控与配置功能")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 7)
                    .listRowBackground(Color.clear)
                    .listRowSeparator(.hidden)
                }

                Section("功能模块") {
                    DisclosureGroup(isExpanded: expansionBinding(for: "appearance")) {
                        featureLink(
                            "应用启动图",
                            subtitle: "自定义已安装应用的 SplashBoard 启动画面",
                            symbol: "app.badge"
                        ) {
                            LaunchArtworkView()
                        }
                    } label: {
                        categoryLabel("外观与桌面", subtitle: "启动图与应用外观管理", symbol: "paintbrush.pointed")
                    }

                    DisclosureGroup(isExpanded: expansionBinding(for: "storage")) {
                        featureLink(
                            "应用与游戏存档",
                            subtitle: "备份、暂存与恢复应用数据",
                            symbol: "externaldrive.badge.checkmark"
                        ) {
                            AppDataBackupView()
                        }
                        featureLink(
                            "容器缓存扫描",
                            subtitle: "扫描并清理应用缓存",
                            symbol: "shippingbox"
                        ) {
                            CacheCleanerView()
                        }
                        featureLink(
                            LocalizationManager.isEnglish ? "Splash Ad Cache Blocker" : "开屏广告缓存锁定",
                            subtitle: "管理应用开屏广告缓存",
                            symbol: "lock.shield"
                        ) {
                            AdCacheBlockerView()
                        }
                    } label: {
                        categoryLabel("应用与存储", subtitle: "应用数据、容器缓存与开屏广告缓存", symbol: "externaldrive")
                    }

                    DisclosureGroup(isExpanded: expansionBinding(for: "system")) {
                        if hasMobileGestalt {
                            featureLink(
                                "MobileGestalt 修改",
                                subtitle: "设备特征、硬件能力与安全备份",
                                symbol: "slider.horizontal.3"
                            ) {
                                GestaltView()
                            }
                        }
                        featureLink(
                            "系统配置与监管",
                            subtitle: "锁屏信息与配置描述文件",
                            symbol: "gearshape.2"
                        ) {
                            ConfigView()
                        }
                        featureLink(
                            "任意文件替换",
                            subtitle: "受控的文件替换与操作",
                            symbol: "arrow.left.arrow.right"
                        ) {
                            OperationsView()
                        }
                    } label: {
                        categoryLabel("系统底层", subtitle: "MobileGestalt、系统配置与受控文件操作", symbol: "gearshape.2")
                    }

                    DisclosureGroup(isExpanded: expansionBinding(for: "monitoring")) {
                        featureLink(
                            "设备温度监控",
                            subtitle: "电池、机身与屏幕温度",
                            symbol: "thermometer"
                        ) {
                            BatteryTemperatureMonitorView()
                        }
                        featureLink(
                            "内存监控",
                            subtitle: "Erosion 进程占用与当前可分配内存预算",
                            symbol: "memorychip"
                        ) {
                            ErosionMemoryMonitorView()
                        }
                        featureLink(
                            "设备信息中心",
                            subtitle: "真实硬件型号、系统版本、电源与运行状态",
                            symbol: "iphone"
                        ) {
                            ErosionDeviceInfoView()
                        }
                        featureLink(
                            "设备健康评估",
                            subtitle: "根据可读取的温控与内存指标提示当前状态",
                            symbol: "heart.text.square"
                        ) {
                            ErosionDeviceHealthView()
                        }
                        featureLink(
                            "系统权限诊断",
                            subtitle: "检查 App Group、文件容器与系统数据源",
                            symbol: "stethoscope"
                        ) {
                            ErosionSystemAccessDiagnosticsView()
                        }
                    } label: {
                        categoryLabel("设备监控", subtitle: "温度、内存、硬件信息与健康状态", symbol: "waveform.path.ecg")
                    }

                    DisclosureGroup(isExpanded: expansionBinding(for: "security")) {
                        featureLink(
                            "配置方案",
                            subtitle: "保存、管理并应用完整 MobileGestalt 快照",
                            symbol: "square.stack.3d.up"
                        ) {
                            MGConfigurationProfilesView()
                        }
                        featureLink(
                            "配置差异分析",
                            subtitle: "比较原厂 MobileGestalt 与当前配置",
                            symbol: "arrow.left.arrow.right"
                        ) {
                            ErosionConfigurationDiffView()
                        }
                        featureLink(
                            "修改历史与回滚",
                            subtitle: "查看成功写入记录并安全恢复历史快照",
                            symbol: "clock.arrow.circlepath"
                        ) {
                            ErosionMGChangeHistoryView()
                        }
                    } label: {
                        categoryLabel("配置与安全", subtitle: "配置快照、差异比较与修改历史", symbol: "checkmark.shield")
                    }

                    DisclosureGroup(isExpanded: expansionBinding(for: "performance")) {
                        featureLink(
                            "性能监控",
                            subtitle: "Erosion 进程 CPU、内存预算与系统热状态",
                            symbol: "speedometer"
                        ) {
                            ErosionPerformanceMonitorView()
                        }
                        featureLink(
                            "CPU 基准测试",
                            subtitle: "短时、低内存的单线程计算测试",
                            symbol: "timer"
                        ) {
                            ErosionPerformanceLabView()
                        }
                    } label: {
                        categoryLabel("性能实验室", subtitle: "实时性能、内存状态与轻量基准测试", symbol: "gauge.with.dots.needle.67percent")
                    }

                    DisclosureGroup(isExpanded: expansionBinding(for: "experimental")) {
                        featureLink(
                            "[测试] 崩溃与后台分析",
                            subtitle: "检查 Crash 与 Jetsam 记录",
                            symbol: "waveform.path.ecg"
                        ) {
                            CrashDiagnosticsView()
                        }
                        featureLink(
                            "[测试] 共享组分流规则",
                            subtitle: "管理共享组书签与规则",
                            symbol: "square.3.layers.3d"
                        ) {
                            AppGroupHubView()
                        }
                        featureLink(
                            "[测试] 语音备忘录工具",
                            subtitle: "提取与检查本地语音模型",
                            symbol: "waveform"
                        ) {
                            VoiceMemosAIView()
                        }
                    } label: {
                        categoryLabel("诊断与实验室", subtitle: "仍处于测试阶段的独立工具", symbol: "flask")
                    }
                }

                Section {
                    Label(
                        "温度监控只展示可识别的电池、机身与屏幕传感器；未匹配到的读数会保留在诊断报告中，不会用估算值替代。",
                        systemImage: "info.circle"
                    )
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                } header: {
                    Text("实验特性提示")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("功能")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func expansionBinding(for id: String) -> Binding<Bool> {
        Binding(
            get: { expandedCategories.contains(id) },
            set: { isExpanded in
                if isExpanded {
                    expandedCategories.insert(id)
                } else {
                    expandedCategories.remove(id)
                }
            }
        )
    }

    private func categoryLabel(_ title: String, subtitle: String, symbol: String) -> some View {
        HStack(spacing: 13) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .foregroundStyle(ErosionTheme.accent)
                .frame(width: 42, height: 42)
                .background(ErosionTheme.accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.system(.body, design: .rounded, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.vertical, 5)
        .contentShape(Rectangle())
    }

    private func featureLink<Destination: View>(
        _ title: String,
        subtitle: String,
        symbol: String,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink {
            destination()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: symbol)
                    .font(.system(size: 16, weight: .medium))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(ErosionTheme.accent)
                    .frame(width: 30, height: 34)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.system(.body, weight: .medium))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(.vertical, 3)
            .contentShape(Rectangle())
        }
    }
}
