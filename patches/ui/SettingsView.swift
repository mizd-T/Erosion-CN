import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @ObservedObject private var langMgr = LocalizationManager.shared
    @AppStorage("autoRespring") private var autoRespring = false
    @AppStorage(CSStoreEngine.fastScanDefaultsKey) private var useCSStoreFastScan = true
    @AppStorage("erosionThermalRefreshInterval") private var thermalRefreshInterval = 2.0
    @AppStorage("erosionTemperatureUnit") private var temperatureUnitRaw = "celsius"

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("界面语言", selection: $langMgr.languageModeRaw) {
                        Text("跟随系统").tag("system")
                        Text("简体中文").tag("zh-Hans")
                        Text("English").tag("en")
                    }

                    Toggle(isOn: $autoRespring) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("应用修改后自动注销")
                            Text("功能写入成功后自动触发 Respring")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    Toggle(isOn: $useCSStoreFastScan) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("[测试特性] CSStore2 极速容器映射")
                            Text("通过 LaunchServices 数据库加速应用容器映射")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                    }

                    if useCSStoreFastScan {
                        Button {
                            CSStoreEngine.shared.invalidate()
                            let summary = CSStoreEngine.shared.summaryText()
                            Alertinator.shared.alert(title: "CSStore2 图谱状态", body: summary)
                        } label: {
                            Label("刷新 CSStore2 容器图谱缓存", systemImage: "arrow.clockwise")
                        }
                    }
                } header: {
                    Text("应用偏好")
                } footer: {
                    Text("测试特性遇到系统兼容异常时，可在这里关闭并回退至传统容器扫描方式。")
                }

                Section {
                    Picker("温度显示单位", selection: $temperatureUnitRaw) {
                        Text("摄氏度（°C）").tag("celsius")
                        Text("华氏度（°F）").tag("fahrenheit")
                    }
                    Picker("温度监控刷新频率", selection: $thermalRefreshInterval) {
                        Text("1 秒").tag(1.0)
                        Text("2 秒").tag(2.0)
                        Text("5 秒").tag(5.0)
                    }
                } header: {
                    Text("设备监控")
                } footer: {
                    Text("温度仅在设备温度监控页面打开时刷新；较短的刷新间隔会增加少量功耗。")
                }

                Section {
                    AppInfoCell(build: build)
                    Text(LocalizationManager.isEnglish ? "Device tools and utilities" : "微枢 MicroHub · 设备实用工具中心")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    Text(LocalizationManager.isEnglish ? "About MicroHub" : "关于微枢")
                }

                Section {
                    LinkCreditCell(name: "MiniWatts", description: "设备温度传感器读取与分类方案参考（Apache-2.0）", url: "https://github.com/ResistanceTo/MiniWatts")
                    NavigationLink {
                        ErosionThirdPartyLicensesView()
                    } label: {
                        Label("第三方开源许可", systemImage: "doc.text")
                    }
                    LinkCreditCell(name: "AppleFlow", description: "零 MitM 的 Apple 智能、PCC 与中文 Siri 极简分流方案 & 在线配置体检台", url: "https://github.com/Kianuni/AppleFlow")
                    LinkCreditCell(name: "WQGuard", description: "只读开源的 iOS 沙盒越权检测、侧载 IPA 审查与固件 CVE 防护工具", url: "https://github.com/Kianuni/WQGuard")
                    LinkCreditCell(name: "Camlo · 开幕", description: "免电脑自定义锁屏壁纸与视觉效果", url: "https://github.com/Kianuni/Camlo")
                    LinkCreditCell(name: "Enkard", description: "纯离线、零云同步的加密卡包", url: "https://github.com/Kianuni/Enkard")
                } header: {
                    Text("开源项目")
                }

                Section {
                    LinkCreditCell(image: Image("lunginspector"), name: "lunginspector", description: "主要开发者与项目维护者", url: "https://github.com/lunginspector")
                    LinkCreditCell(image: Image("forcequit"), name: "forcequit", description: "worse_query 沙盒逃逸漏洞作者", url: "https://github.com/forcequitOS")
                    LinkCreditCell(image: Image("0xjohnny"), name: "0xjohnny", description: "worse_query 沙盒逃逸漏洞作者", url: "https://github.com/0xjohnnydev")
                    LinkCreditCell(image: Image("skadz108"), name: "Skadz", description: "漏洞集成、后端核心功能与项目维护", url: "https://github.com/skadz108")
                    LinkCreditCell(image: Image("rooootdev"), name: "rooootdev", description: "多项后端组件支持", url: "https://github.com/rooootdev")
                    LinkCreditCell(image: Image("neonmodder123"), name: "neonmodder123", description: "WebView 免越狱注销方案作者", url: "https://github.com/neonmodder123")
                    LinkCreditCell(name: "huamidev — GestaltX", description: "MobileGestalt 缓存偏移解析与安全校验设计参考", url: "https://github.com/huamidev/GestaltX")
                    LinkCreditCell(name: "kolbicz — WQFiles", description: "LaunchServices CSStore2 容器映射设计参考", url: "https://github.com/kolbicz/WQFiles")
                    LinkCreditCell(name: "PoomSmart — MGKeys", description: "MobileGestalt 键值映射表维护与整理", url: "https://github.com/PoomSmart/MGKeys")
                } header: {
                    Text("开发者与致谢")
                }

                Section {
                    Text("MicroHub · Device Utility Hub")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                        .frame(maxWidth: .infinity, alignment: .center)
                }
            }
            .navigationTitle("设置")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("完成") { dismiss() }
                }
            }
        }
        .id(langMgr.refreshID)
        .environment(\.locale, langMgr.effectiveLocale)
    }
}


struct ErosionThirdPartyLicensesView: View {
    @State private var noticeText = "正在读取许可说明…"
    @State private var licenseText = "正在读取许可文本…"

    var body: some View {
        List {
            Section {
                Text(noticeText)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                HeaderLabel("MiniWatts 第三方归属说明", symbol: "doc.text")
            }

            Section {
                Text(licenseText)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            } header: {
                HeaderLabel("Apache License 2.0", symbol: "checkmark.seal")
            } footer: {
                Text("许可文件随应用资源一同分发。传感器读取适配代码已针对 Erosion-CN 修改。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("第三方开源许可")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear(perform: loadLicenses)
    }

    private func loadLicenses() {
        noticeText = readResource("MiniWatts-NOTICE") ?? "未能读取 MiniWatts NOTICE 文件。"
        licenseText = readResource("MiniWatts-LICENSE") ?? "未能读取 Apache-2.0 LICENSE 文件。"
    }

    private func readResource(_ name: String) -> String? {
        guard let url = Bundle.main.url(
            forResource: name,
            withExtension: "txt",
            subdirectory: "ThirdPartyLicenses"
        ) else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }
}
