import SwiftUI

struct TweaksView: View {
    private var hasMobileGestalt: Bool { raveSupported() || weOnADebugBuild }
    @State private var expandedCategory: String?

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(spacing: 10) {
                    categoryCard(id: "appearance", title: "外观与桌面", subtitle: "启动图与应用外观管理",
                                 symbol: "paintbrush.pointed", count: 1) {
                        VStack(spacing: 0) {
                            featureRow("应用启动图", subtitle: "自定义已安装应用的 SplashBoard 启动画面",
                                       symbol: "app.badge") { LaunchArtworkView() }
                        }
                    }

                    categoryCard(id: "storage", title: "应用与存储", subtitle: "应用数据、容器缓存与开屏广告缓存",
                                 symbol: "externaldrive", count: 3) {
                        VStack(spacing: 0) {
                            featureRow("应用与游戏存档", subtitle: "备份、暂存与恢复应用数据",
                                       symbol: "externaldrive.badge.checkmark") { AppDataBackupView() }
                            rowDivider()
                            featureRow("容器缓存扫描", subtitle: "扫描并清理应用缓存",
                                       symbol: "shippingbox.fill") { CacheCleanerView() }
                            rowDivider()
                            featureRow(LocalizationManager.isEnglish ? "Splash Ad Cache Blocker" : "开屏广告缓存锁定",
                                       subtitle: "管理应用开屏广告缓存", symbol: "lock.shield.fill") { AdCacheBlockerView() }
                        }
                    }

                    categoryCard(id: "system", title: "系统底层", subtitle: "MobileGestalt、系统配置与受控文件操作",
                                 symbol: "gearshape.2", count: hasMobileGestalt ? 3 : 2) {
                        VStack(spacing: 0) {
                            if hasMobileGestalt {
                                featureRow("MobileGestalt 修改", subtitle: "设备特征、硬件能力与安全备份",
                                           symbol: "slider.horizontal.3") { GestaltView() }
                                rowDivider()
                            }
                            featureRow("系统配置与监管", subtitle: "锁屏信息与配置描述文件",
                                       symbol: "gearshape.2.fill") { ConfigView() }
                            rowDivider()
                            featureRow("任意文件替换", subtitle: "受控的文件替换与操作",
                                       symbol: "arrow.left.arrow.right") { OperationsView() }
                        }
                    }

                    categoryCard(id: "monitoring", title: "设备监控", subtitle: "温度、内存、硬件信息与健康状态",
                                 symbol: "waveform.path.ecg", count: 5) {
                        VStack(spacing: 0) {
                            featureRow("设备温度监控", subtitle: "电池、机身与屏幕温度",
                                       symbol: "thermometer.high") { BatteryTemperatureMonitorView() }
                            rowDivider()
                            featureRow("内存监控", subtitle: "Erosion 进程占用与当前可分配内存预算",
                                       symbol: "memorychip") { ErosionMemoryMonitorView() }
                            rowDivider()
                            featureRow("设备信息中心", subtitle: "真实硬件型号、系统版本、电源与运行状态",
                                       symbol: "iphone.gen3") { ErosionDeviceInfoView() }
                            rowDivider()
                            featureRow("设备健康评估", subtitle: "根据可读取的温控与内存指标提示当前状态",
                                       symbol: "heart.text.square") { ErosionDeviceHealthView() }
                            rowDivider()
                            featureRow("系统权限诊断", subtitle: "检查 App Group、文件容器与系统数据源",
                                       symbol: "stethoscope") { ErosionSystemAccessDiagnosticsView() }
                        }
                    }

                    categoryCard(id: "security", title: "配置与安全", subtitle: "配置快照、差异比较与修改历史",
                                 symbol: "checkmark.shield", count: 3) {
                        VStack(spacing: 0) {
                            featureRow("配置方案", subtitle: "保存、管理并应用完整 MobileGestalt 快照",
                                       symbol: "square.stack.3d.up") { MGConfigurationProfilesView() }
                            rowDivider()
                            featureRow("配置差异分析", subtitle: "比较原厂 MobileGestalt 与当前配置",
                                       symbol: "arrow.left.arrow.right") { ErosionConfigurationDiffView() }
                            rowDivider()
                            featureRow("修改历史与回滚", subtitle: "查看成功写入记录并安全恢复历史快照",
                                       symbol: "clock.arrow.circlepath") { ErosionMGChangeHistoryView() }
                        }
                    }

                    categoryCard(id: "performance", title: "性能实验室", subtitle: "实时性能、内存状态与轻量基准测试",
                                 symbol: "speedometer", count: 2) {
                        VStack(spacing: 0) {
                            featureRow("性能监控", subtitle: "Erosion 进程 CPU、内存预算与系统热状态",
                                       symbol: "gauge.with.dots.needle.67percent") { ErosionPerformanceMonitorView() }
                            rowDivider()
                            featureRow("CPU 基准测试", subtitle: "短时、低内存的单线程计算测试",
                                       symbol: "timer") { ErosionPerformanceLabView() }
                        }
                    }

                    categoryCard(id: "experimental", title: "诊断与实验室", subtitle: "仍处于测试阶段的独立工具",
                                 symbol: "flask", count: 3) {
                        VStack(spacing: 0) {
                            featureRow("[测试] 崩溃与后台分析", subtitle: "检查 Crash 与 Jetsam 记录",
                                       symbol: "waveform.path.ecg") { CrashDiagnosticsView() }
                            rowDivider()
                            featureRow("[测试] 共享组分流规则", subtitle: "管理共享组书签与规则",
                                       symbol: "square.3.layers.3d") { AppGroupHubView() }
                            rowDivider()
                            featureRow("[测试] 语音备忘录工具", subtitle: "提取与检查本地语音模型",
                                       symbol: "waveform") { VoiceMemosAIView() }
                        }
                    }

                    ErosionNoticeCard(
                        title: "实验特性提示",
                        message: "温度监控只展示可识别的电池、机身与屏幕传感器；未匹配到的读数会保留在诊断报告中，不会用估算值替代。",
                        symbol: "info.circle"
                    )
                    .padding(.horizontal, 2)
                }
                .padding(.horizontal, 16)
                .padding(.top, 12)
                .padding(.bottom, 104)
            }
            .background(ErosionTheme.canvas)
            .tint(ErosionTheme.accent)
            .navigationTitle("功能")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func categoryCard<Content: View>(
        id: String, title: String, subtitle: String, symbol: String, count: Int,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isExpanded = expandedCategory == id
        return VStack(spacing: 0) {
            categoryHeader(id: id, title: title, subtitle: subtitle, symbol: symbol, count: count)
                .padding(.horizontal, 16)
                .padding(.vertical, 11)

            if isExpanded {
                Divider().padding(.leading, 58)
                content()
                    .padding(.horizontal, 16)
                    .padding(.vertical, 4)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ErosionTheme.surface, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .stroke(ErosionTheme.border, lineWidth: 1)
        }
    }

    private func categoryHeader(id: String, title: String, subtitle: String, symbol: String, count: Int) -> some View {
        let isExpanded = expandedCategory == id
        return Button {
            withAnimation(.snappy(duration: 0.22)) {
                expandedCategory = isExpanded ? nil : id
            }
            Haptic.shared.play(.soft)
        } label: {
            HStack(spacing: 11) {
                Image(systemName: symbol)
                    .font(.system(size: 18, weight: .medium))
                    .foregroundStyle(ErosionTheme.accent)
                    .frame(width: 34, height: 34)
                    .background(ErosionTheme.accent.opacity(0.09), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }

                Spacer(minLength: 6)
                Text("\(count)")
                    .font(.caption.weight(.medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                Image(systemName: isExpanded ? "chevron.up" : "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
                    .frame(width: 16)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityValue(isExpanded ? "已展开" : "已收起")
    }

    private func featureRow<Destination: View>(
        _ title: String, subtitle: String, symbol: String,
        @ViewBuilder destination: () -> Destination
    ) -> some View {
        NavigationLink(destination: destination()) {
            HStack(spacing: 11) {
                Image(systemName: symbol)
                    .font(.system(size: 17, weight: .medium))
                    .foregroundStyle(ErosionTheme.accent)
                    .frame(width: 25)

                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.vertical, 10)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func rowDivider() -> some View {
        Divider().padding(.leading, 36)
    }
}
