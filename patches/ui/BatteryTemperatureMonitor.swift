import SwiftUI
import Charts
import Combine
import CoreFoundation
import Darwin

// Temperature discovery follows the MiniWatts HIDSensors approach.
// MiniWatts is Apache-2.0; its NOTICE carries the MIT attribution for the
// underlying ios-charging-monitor PMU/HID technique.
// https://github.com/ResistanceTo/MiniWatts

private struct ErosionRawTemperatureReading: Sendable {
    let name: String
    let key: String
    let celsius: Double
    let index: Int
}

private enum ErosionThermalZone: String, CaseIterable, Identifiable {
    case battery, charger, wirelessCoil, soc, storage, radio, display, camera, surface, other
    var id: String { rawValue }
    var title: String {
        switch self {
        case .battery: return "电池"
        case .charger: return "充电芯片"
        case .wirelessCoil: return "无线充电线圈"
        case .soc: return "SoC · CPU / GPU / 神经网络引擎"
        case .storage: return "存储芯片"
        case .radio: return "通信与无线模块"
        case .display: return "显示屏"
        case .camera: return "摄像头"
        case .surface: return "机身与表面"
        case .other: return "其他传感器"
        }
    }
    var symbol: String {
        switch self {
        case .battery: return "battery.100"
        case .charger: return "bolt.square"
        case .wirelessCoil: return "wave.3.right.circle"
        case .soc: return "cpu"
        case .storage: return "internaldrive"
        case .radio: return "antenna.radiowaves.left.and.right"
        case .display: return "display"
        case .camera: return "camera"
        case .surface: return "iphone"
        case .other: return "sensor"
        }
    }
    var order: Int { Self.allCases.firstIndex(of: self) ?? 99 }

    static func classify(_ name: String) -> Self {
        let expanded = name.replacingOccurrences(of: "([a-z0-9])([A-Z])", with: "$1 $2", options: .regularExpression)
        let words = expanded.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        func has(_ prefixes: String...) -> Bool {
            prefixes.contains { prefix in words.contains { $0.hasPrefix(prefix) } }
        }
        if has("modem", "baseband", "wifi", "antenna", "cellular", "nfc", "uwb", "bluetooth", "radio", "wlan") { return .radio }
        if has("camera", "cam") { return .camera }
        if has("wlc", "coil", "magsafe", "wireless", "qi") { return .wirelessCoil }
        if has("charger", "chg", "tcpm", "usb", "vbus") { return .charger }
        if has("battery", "batt", "gauge", "gas", "cell", "pack") { return .battery }
        if has("nand", "ssd", "flash", "nvme", "storage") { return .storage }
        if has("display", "lcd", "oled", "backlight", "panel") { return .display }
        if has("tdie", "tcal", "soc", "cpu", "gpu", "ane", "pmu", "die", "pacc", "eacc", "isp", "mtr", "pmgr", "amc", "odts") { return .soc }
        if has("skin", "chassis", "enclosure", "front", "back", "rear", "case", "surface") { return .surface }
        return .other
    }
}

private struct ErosionTemperatureReading: Identifiable, Sendable {
    let id: String
    let name: String
    let key: String
    let celsius: Double
    let index: Int
    let zone: ErosionThermalZone
    let exclusionReason: String?
    var participatesInSummary: Bool { exclusionReason == nil }
}

private final class ErosionThermalHIDReader {
    private typealias CreateFn = @convention(c) (CFAllocator?) -> Unmanaged<CFTypeRef>?
    private typealias SetMatchingFn = @convention(c) (CFTypeRef, CFDictionary?) -> Void
    private typealias CopyServicesFn = @convention(c) (CFTypeRef) -> Unmanaged<CFArray>?
    private typealias CopyPropertyFn = @convention(c) (CFTypeRef, CFString) -> Unmanaged<CFTypeRef>?
    private typealias CopyEventFn = @convention(c) (CFTypeRef, Int64, Int32, Int64) -> Unmanaged<CFTypeRef>?
    private typealias GetFloatFn = @convention(c) (CFTypeRef, Int32) -> Double

    private struct Service {
        let reference: CFTypeRef
        let name: String
        let key: String
    }

    private let client: CFTypeRef
    private let setMatching: SetMatchingFn
    private let copyServices: CopyServicesFn
    private let copyProperty: CopyPropertyFn
    private let copyEvent: CopyEventFn
    private let getFloat: GetFloatFn
    private var services: [Service] = []
    var serviceCount: Int { services.count }

    init?() {
        guard let handle = dlopen("/System/Library/Frameworks/IOKit.framework/IOKit", RTLD_NOW) else { return nil }
        func symbol<T>(_ name: String, as type: T.Type) -> T? {
            guard let raw = dlsym(handle, name) else { return nil }
            return unsafeBitCast(raw, to: type)
        }
        guard let create = symbol("IOHIDEventSystemClientCreate", as: CreateFn.self),
              let setMatching = symbol("IOHIDEventSystemClientSetMatching", as: SetMatchingFn.self),
              let copyServices = symbol("IOHIDEventSystemClientCopyServices", as: CopyServicesFn.self),
              let copyProperty = symbol("IOHIDServiceClientCopyProperty", as: CopyPropertyFn.self),
              let copyEvent = symbol("IOHIDServiceClientCopyEvent", as: CopyEventFn.self),
              let getFloat = symbol("IOHIDEventGetFloatValue", as: GetFloatFn.self),
              let client = create(kCFAllocatorDefault)?.takeRetainedValue()
        else { return nil }
        self.client = client
        self.setMatching = setMatching
        self.copyServices = copyServices
        self.copyProperty = copyProperty
        self.copyEvent = copyEvent
        self.getFloat = getFloat
        rescan()
    }

    func rescan() {
        // Apple vendor usage page 0xff00, temperature usage 5.
        setMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let refs = copyServices(client)?.takeRetainedValue() as? [CFTypeRef] ?? []
        services = refs.map { reference in
            let name = copyProperty(reference, "Product" as CFString)?.takeRetainedValue() as? String ?? "Unknown sensor"
            let location = (copyProperty(reference, "LocationID" as CFString)?.takeRetainedValue() as? NSNumber)?.uint32Value ?? 0
            return Service(reference: reference, name: name, key: Self.smcKey(location))
        }
    }

    func read() -> [ErosionRawTemperatureReading] {
        services.enumerated().compactMap { index, service in
            guard let event = copyEvent(service.reference, 15, 0, 0)?.takeRetainedValue() else { return nil }
            let value = getFloat(event, Int32(15 << 16))
            guard value.isFinite else { return nil }
            return ErosionRawTemperatureReading(name: service.name, key: service.key, celsius: value, index: index)
        }
    }

    private static func smcKey(_ location: UInt32) -> String {
        let bytes = withUnsafeBytes(of: location.bigEndian) { Array($0) }
        guard location != 0, bytes.allSatisfy({ (0x20...0x7e).contains($0) }) else { return "" }
        return String(decoding: bytes, as: UTF8.self)
    }
}

private final class ErosionThermalProbe: @unchecked Sendable {
    static let shared = ErosionThermalProbe()
    private let queue = DispatchQueue(label: "com.erosion.device-temperature-hid", qos: .utility)
    private var reader: ErosionThermalHIDReader?
    private var attemptedInitialization = false
    private var lastRescan = Date.distantPast
    private init() {}

    func sample(forceRescan: Bool = false, completion: @escaping ([ErosionRawTemperatureReading], Int) -> Void) {
        queue.async {
            if !self.attemptedInitialization {
                self.reader = ErosionThermalHIDReader()
                self.attemptedInitialization = true
            }
            if forceRescan || Date().timeIntervalSince(self.lastRescan) >= 30 {
                self.reader?.rescan()
                self.lastRescan = Date()
            }
            let values = self.reader?.read() ?? []
            let count = self.reader?.serviceCount ?? 0
            DispatchQueue.main.async { completion(values, count) }
        }
    }
}

private struct ErosionTemperatureHistoryPoint: Identifiable {
    let id = UUID()
    let date: Date
    let celsius: Double
}

@MainActor
private final class ErosionDeviceTemperatureModel: ObservableObject {
    @Published private(set) var readings: [ErosionTemperatureReading] = []
    @Published private(set) var history: [ErosionTemperatureHistoryPoint] = []
    @Published private(set) var didRead = false
    @Published private(set) var serviceCount = 0
    @Published private(set) var updatedAt: Date?
    @Published private(set) var sessionPeak: Double?
    @Published private(set) var thermalState = ProcessInfo.processInfo.thermalState
    @Published private(set) var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    private var timer: Timer?

    var validReadings: [ErosionTemperatureReading] { readings.filter(\.participatesInSummary) }
    var hottest: ErosionTemperatureReading? { validReadings.max { $0.celsius < $1.celsius } }
    var excludedCount: Int { readings.filter { $0.exclusionReason != nil }.count }

    func start(interval: TimeInterval) {
        stop()
        refresh(forceRescan: true)
        let timer = Timer.scheduledTimer(withTimeInterval: max(1, interval), repeats: true) { [weak self] _ in
            self?.refresh()
        }
        timer.tolerance = min(0.5, max(0.1, interval * 0.15))
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh(forceRescan: Bool = false) {
        ErosionThermalProbe.shared.sample(forceRescan: forceRescan) { [weak self] raw, count in
            guard let self else { return }
            self.didRead = true
            self.serviceCount = count
            self.updatedAt = Date()
            self.thermalState = ProcessInfo.processInfo.thermalState
            self.lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
            self.readings = Self.merge(raw).map { item in
                let calibration = item.name.localizedCaseInsensitiveContains("tcal")
                    || item.key.localizedCaseInsensitiveContains("tcal")
                let reason: String?
                if !(-40.0...150.0).contains(item.celsius) {
                    reason = "超出可信温度范围；保留原始读数，但不参与统计"
                } else if item.celsius == 0 {
                    reason = "0.0 °C 读数视为无效值，不参与统计"
                } else if calibration {
                    reason = "校准传感器，不参与最高温统计"
                } else {
                    reason = nil
                }
                return ErosionTemperatureReading(
                    id: item.key.isEmpty ? "\(item.index)#\(item.name)" : item.key,
                    name: item.name,
                    key: item.key,
                    celsius: item.celsius,
                    index: item.index,
                    zone: ErosionThermalZone.classify(item.name),
                    exclusionReason: reason
                )
            }
            .sorted {
                if $0.zone.order != $1.zone.order { return $0.zone.order < $1.zone.order }
                return $0.celsius > $1.celsius
            }
            if let highest = self.hottest?.celsius {
                self.sessionPeak = max(self.sessionPeak ?? highest, highest)
                self.history.append(ErosionTemperatureHistoryPoint(date: Date(), celsius: highest))
                if self.history.count > 180 { self.history.removeFirst(self.history.count - 180) }
            }
        }
    }

    func clearHistory() {
        history.removeAll()
        sessionPeak = hottest?.celsius
    }

    func representative(for zone: ErosionThermalZone) -> Double? {
        let values = readings.filter { $0.zone == zone && $0.participatesInSummary }.map(\.celsius).sorted()
        guard !values.isEmpty else { return nil }
        if zone == .battery {
            let middle = values.count / 2
            return values.count.isMultiple(of: 2) ? (values[middle - 1] + values[middle]) / 2 : values[middle]
        }
        return values.max()
    }

    private static func merge(_ values: [ErosionRawTemperatureReading]) -> [ErosionRawTemperatureReading] {
        var byKey: [String: [ErosionRawTemperatureReading]] = [:]
        var unkeyed: [ErosionRawTemperatureReading] = []
        for item in values {
            if item.key.isEmpty { unkeyed.append(item) }
            else { byKey[item.key, default: []].append(item) }
        }
        let merged = byKey.values.compactMap { copies -> ErosionRawTemperatureReading? in
            guard let first = copies.first else { return nil }
            let average = copies.reduce(0.0) { $0 + $1.celsius } / Double(copies.count)
            return ErosionRawTemperatureReading(name: first.name, key: first.key, celsius: average, index: first.index)
        }
        return (merged + unkeyed).sorted { $0.index < $1.index }
    }

    deinit { timer?.invalidate() }
}

private enum ErosionTemperaturePresentation: String, CaseIterable {
    case trend = "折线图"
    case dial = "圆盘"
    case bar = "条形"
}

struct BatteryTemperatureMonitorView: View {
    @StateObject private var model = ErosionDeviceTemperatureModel()
    @AppStorage("erosionBatteryTemperaturePresentation") private var presentationRaw = ErosionTemperaturePresentation.dial.rawValue
    @AppStorage("erosionTemperatureUnit") private var temperatureUnitRaw = "celsius"
    @AppStorage("erosionThermalRefreshInterval") private var refreshInterval = 2.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var presentation: ErosionTemperaturePresentation {
        ErosionTemperaturePresentation(rawValue: presentationRaw) ?? .dial
    }
    private var tint: Color { ErosionTheme.accent }
    private var unitSymbol: String { temperatureUnitRaw == "fahrenheit" ? "°F" : "°C" }

    private func displayTemperature(_ celsius: Double) -> String {
        let value = temperatureUnitRaw == "fahrenheit" ? celsius * 9 / 5 + 32 : celsius
        return String(format: "%.1f %@", value, unitSymbol)
    }

    private var progress: Double {
        guard let value = model.hottest?.celsius else { return 0 }
        return min(1, max(0, (value - 20) / 45))
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("当前最高温度").font(.headline)
                            Text(model.hottest.map { "\($0.name) · \($0.key.isEmpty ? "无 SMC Key" : $0.key)" } ?? "正在等待可用的温度传感器")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                        Spacer()
                        if model.hottest != nil {
                            Text("实时")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(tint)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(tint.opacity(0.10), in: Capsule())
                        }
                    }

                    Picker("显示方式", selection: $presentationRaw) {
                        ForEach(ErosionTemperaturePresentation.allCases, id: \.rawValue) { item in
                            Text(item.rawValue).tag(item.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)

                    Group {
                        if let hottest = model.hottest {
                            switch presentation {
                            case .trend: trendChart
                            case .dial: dial(value: hottest.celsius)
                            case .bar: bar(value: hottest.celsius)
                            }
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "thermometer.medium")
                                    .font(.system(size: 28))
                                    .foregroundStyle(.secondary)
                                Text(model.didRead ? "当前没有可用于统计的温度读数" : "正在读取设备温度传感器")
                                    .font(.subheadline.weight(.medium))
                                Text("传感器名称和数量因机型及系统版本而异。读取不到的传感器会如实显示不可用，不会用估算值代替。")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 24)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .animation(reduceMotion ? nil : .easeInOut(duration: 0.22), value: presentationRaw)

                    HStack {
                        Label("MiniWatts HID 温度传感器", systemImage: "sensor")
                        Spacer()
                        Text(model.hottest.map { displayTemperature($0.celsius) } ?? "—")
                            .font(.system(.caption, design: .rounded).weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(tint)
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 5)
            } header: {
                HeaderLabel("设备实时温度", symbol: "thermometer.high")
            } footer: {
                Text("重复 SMC Key 会先合并；电池分区使用有效读数的中位数，其他分区显示最高有效值。校准常数与异常读数仍列在明细中，但不参与最高温统计。")
            }

            Section {
                LabeledContent("已发现的温度服务", value: "\(model.serviceCount)")
                LabeledContent("去重后传感器", value: "\(model.readings.count)")
                LabeledContent("本次最高温度", value: model.sessionPeak.map(displayTemperature) ?? "—")
                LabeledContent("系统温控状态", value: thermalLabel)
                LabeledContent("低电量模式", value: model.lowPowerMode ? "已开启" : "未开启")
                LabeledContent("上次采样", value: model.updatedAt?.formatted(date: .omitted, time: .standard) ?? "—")
            } header: {
                HeaderLabel("设备与系统热状态", symbol: "cpu")
            } footer: {
                Text("ProcessInfo.thermalState 是系统级热压力判断，并非 CPU/GPU 的独立温度。CPU、GPU 或神经网络引擎传感器如被本机 HID 页面公开，会归入 SoC 分区显示。")
            }

            ForEach(ErosionThermalZone.allCases) { zone in
                let items = model.readings.filter { $0.zone == zone }
                if !items.isEmpty {
                    Section {
                        ForEach(items) { reading in
                            HStack(alignment: .center, spacing: 10) {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(reading.name)
                                        .font(.subheadline.weight(.medium))
                                        .lineLimit(2)
                                    Text(reading.key.isEmpty ? "服务 #\(reading.index)" : "\(reading.key) · 服务 #\(reading.index)")
                                        .font(.caption2.monospaced())
                                        .foregroundStyle(.tertiary)
                                    if let reason = reading.exclusionReason {
                                        Text(reason)
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                                Spacer(minLength: 8)
                                Text(displayTemperature(reading.celsius))
                                    .font(.system(.body, design: .rounded).weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(reading.participatesInSummary ? tint : .secondary)
                            }
                            .padding(.vertical, 3)
                        }
                    } header: {
                        HeaderLabel(zone.title, symbol: zone.symbol)
                    } footer: {
                        if let value = model.representative(for: zone) {
                            Text("分区代表值：\(displayTemperature(value))")
                        }
                    }
                }
            }

            if model.excludedCount > 0 {
                Section {
                    Text("\(model.excludedCount) 个读数因超范围、零值或校准属性未参与统计，但仍保留在明细中，便于核对不同机型的传感器映射。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } header: {
                    HeaderLabel("过滤说明", symbol: "line.3.horizontal.decrease.circle")
                }
            }

            Section {
                Picker("温度刷新频率", selection: $refreshInterval) {
                    Text("1 秒").tag(1.0)
                    Text("2 秒").tag(2.0)
                    Text("5 秒").tag(5.0)
                }
                Button {
                    model.refresh(forceRescan: true)
                } label: {
                    Label("重新扫描温度传感器", systemImage: "arrow.clockwise")
                }
                Button {
                    model.clearHistory()
                } label: {
                    Label("清除本次趋势记录", systemImage: "trash")
                }
                .disabled(model.history.isEmpty)
                NavigationLink {
                    PowerTelemetryView()
                } label: {
                    Label("电池历史与温控遥测", systemImage: "chart.xyaxis.line")
                }
            } header: {
                HeaderLabel("监控设置与历史", symbol: "slider.horizontal.3")
            } footer: {
                Text("采样仅在监控页面打开时进行；离开页面即停止轮询，避免后台持续耗电。电池历史与温控遥测使用独立的 Powerlog 历史数据源。")
            }
        }
        .listStyle(.insetGrouped)
        .tint(ErosionTheme.accent)
        .navigationTitle("设备温度监控")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { model.refresh(forceRescan: true) } label: { Image(systemName: "arrow.clockwise") }
                    .accessibilityLabel("重新扫描温度传感器")
            }
        }
        .onAppear { model.start(interval: refreshInterval) }
        .onDisappear { model.stop() }
        .onChange(of: refreshInterval) { newValue in model.start(interval: newValue) }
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

    private var trendChart: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(model.hottest.map { displayTemperature($0.celsius) } ?? "—")
                    .font(.system(size: 30, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                Spacer()
                Text("最近采样趋势").font(.caption).foregroundStyle(.secondary)
            }
            Chart(model.history) { sample in
                AreaMark(
                    x: .value("时间", sample.date),
                    yStart: .value("下限", temperatureUnitRaw == "fahrenheit" ? 68 : 20),
                    yEnd: .value("温度", temperatureUnitRaw == "fahrenheit" ? sample.celsius * 9 / 5 + 32 : sample.celsius)
                )
                .foregroundStyle(tint.opacity(0.10))
                LineMark(
                    x: .value("时间", sample.date),
                    y: .value("温度", temperatureUnitRaw == "fahrenheit" ? sample.celsius * 9 / 5 + 32 : sample.celsius)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round))
                .foregroundStyle(tint)
            }
            .frame(height: 132)
        }
    }

    private func dial(value: Double) -> some View {
        let shown = temperatureUnitRaw == "fahrenheit" ? value * 9 / 5 + 32 : value
        return VStack(spacing: 7) {
            ZStack {
                Circle().stroke(Color.primary.opacity(0.08), style: StrokeStyle(lineWidth: 13, lineCap: .round))
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(AngularGradient(colors: [tint.opacity(0.45), tint.opacity(0.7), tint], center: .center),
                            style: StrokeStyle(lineWidth: 13, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 1) {
                    Text(String(format: "%.1f", shown))
                        .font(.system(size: 35, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Text(unitSymbol).font(.caption).foregroundStyle(.secondary)
                }
            }
            .frame(width: 174, height: 174)
            Text("仪表按 20–65 °C 范围映射").font(.caption2).foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func bar(value: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("当前最高值").font(.subheadline).foregroundStyle(.secondary)
                Spacer()
                Text(displayTemperature(value))
                    .font(.system(size: 27, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
            }
            ProgressView(value: progress, total: 1).tint(tint).scaleEffect(x: 1, y: 1.5).padding(.vertical, 5)
            HStack {
                Text("20 °C")
                Spacer()
                Text("42.5 °C")
                Spacer()
                Text("65 °C")
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 18)
    }
}