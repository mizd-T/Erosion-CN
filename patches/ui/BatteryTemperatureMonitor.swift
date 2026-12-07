import SwiftUI
import Combine
import CoreFoundation
import Darwin

// Adapted and modified for Erosion-CN from MiniWatts' sensor discovery.
// Upstream: https://github.com/ResistanceTo/MiniWatts (Apache-2.0).
// Its NOTICE carries the MIT attribution for the underlying ios-charging-monitor technique.

private struct ErosionRawTemperatureReading: Sendable {
    let name: String
    let key: String
    let celsius: Double
    let index: Int
}

private enum ErosionThermalZone: String, CaseIterable, Identifiable, Hashable {
    case battery, surface, display
    var id: String { rawValue }
    var title: String {
        switch self {
        case .battery: return "电池温度"
        case .surface: return "机身温度"
        case .display: return "屏幕温度"
        }
    }
    var symbol: String {
        switch self {
        case .battery: return "battery.100"
        case .surface: return "iphone"
        case .display: return "display"
        }
    }
    var unavailableDescription: String {
        switch self {
        case .battery: return "尚未识别到电池温度来源"
        case .surface: return "尚未识别到机身温度来源"
        case .display: return "尚未匹配到屏幕温度来源"
        }
    }

    /// Follows MiniWatts' word-based catalogue and precedence. Radio/cellular and
    /// camera names are excluded before broad "cell"/"front" keywords, so unrelated
    /// sensors cannot be mistaken for battery or chassis temperature.
    static func classify(_ name: String, key: String) -> Self? {
        let words = words(in: name + " " + key)
        func has(_ prefixes: String...) -> Bool {
            prefixes.contains { prefix in words.contains { $0.hasPrefix(prefix) } }
        }

        if has("modem", "baseband", "wifi", "antenna", "cellular", "nfc", "uwb", "bt", "radio") { return nil }
        if has("cam") { return nil }
        if has("wlc", "coil", "magsafe", "wireless", "qi") { return nil }
        if has("charger", "chg", "tcpm", "usb", "vbus") { return nil }
        if has("nand", "ssd", "flash", "nvme") { return nil }
        if has("tdie", "tcal", "soc", "cpu", "gpu", "ane", "pmu", "die",
               "pacc", "eacc", "isp", "mtr", "pmgr", "amc", "odts") { return nil }

        if has("battery", "batt", "gauge", "gas", "cell", "pack") { return .battery }
        if has("display", "lcd", "oled", "backlight", "panel", "screen", "disp") { return .display }
        if has("skin", "chassis", "enclosure", "front", "back", "rear", "case",
               "surface", "housing", "body") { return .surface }
        return nil
    }

    /// Split camel-case and acronym boundaries consistently with MiniWatts.
    private static func words(in value: String) -> [String] {
        var result: [String] = []
        for token in value.split(whereSeparator: { !$0.isLetter && !$0.isNumber }) {
            let characters = Array(token)
            var parts: [String] = []
            var current = ""
            for (index, character) in characters.enumerated() {
                if character.isUppercase, !current.isEmpty, index > 0 {
                    let previous = characters[index - 1]
                    let next = index + 1 < characters.count ? characters[index + 1] : nil
                    if previous.isLowercase || (previous.isUppercase && next?.isLowercase == true) {
                        parts.append(current)
                        current = ""
                    }
                }
                current.append(character)
            }
            if !current.isEmpty { parts.append(current) }
            result.append(token.lowercased())
            if parts.count > 1 { result.append(contentsOf: parts.map { $0.lowercased() }) }
        }
        return result
    }
}

private struct ErosionTemperatureReading: Identifiable, Sendable {
    let id: String
    let name: String
    let key: String
    let celsius: Double
    let index: Int
    let zone: ErosionThermalZone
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

@MainActor
private final class ErosionDeviceTemperatureModel: ObservableObject {
    @Published private(set) var readings: [ErosionTemperatureReading] = []
    @Published private(set) var rawReadings: [ErosionRawTemperatureReading] = []
    @Published private(set) var unclassifiedReadings: [ErosionRawTemperatureReading] = []
    @Published private(set) var didRead = false
    @Published private(set) var serviceCount = 0
    @Published private(set) var updatedAt: Date?
    @Published private(set) var thermalState = ProcessInfo.processInfo.thermalState
    @Published private(set) var lowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
    private var timer: Timer?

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
            let merged = Self.merge(raw)
            // Keep the complete raw stream available for model-specific investigation.
            // MiniWatts exposes unmatched sensor services instead of silently dropping them.
            self.rawReadings = raw.sorted { $0.index < $1.index }

            let usable = merged.filter { item in
                (-40.0...150.0).contains(item.celsius)
                    && item.celsius != 0
                    && !item.name.localizedCaseInsensitiveContains("tcal")
                    && !item.key.localizedCaseInsensitiveContains("tcal")
            }
            self.unclassifiedReadings = usable.filter {
                ErosionThermalZone.classify($0.name, key: $0.key) == nil
            }
            self.readings = usable.compactMap { item in
                guard let zone = ErosionThermalZone.classify(item.name, key: item.key) else { return nil }
                return ErosionTemperatureReading(
                    id: item.key.isEmpty ? "\(item.index)#\(item.name)" : item.key,
                    name: item.name, key: item.key, celsius: item.celsius,
                    index: item.index, zone: zone
                )
            }
            .sorted {
                if $0.zone != $1.zone {
                    return ErosionThermalZone.allCases.firstIndex(of: $0.zone)! <
                           ErosionThermalZone.allCases.firstIndex(of: $1.zone)!
                }
                return $0.celsius > $1.celsius
            }
        }
    }

    func representative(for zone: ErosionThermalZone) -> Double? {
        let values = readings.filter { $0.zone == zone }.map(\.celsius).sorted()
        guard !values.isEmpty else { return nil }
        if zone == .battery {
            let middle = values.count / 2
            return values.count.isMultiple(of: 2) ? (values[middle - 1] + values[middle]) / 2 : values[middle]
        }
        return values.max()
    }

    func sensorCount(for zone: ErosionThermalZone) -> Int {
        readings.filter { $0.zone == zone }.count
    }

    var diagnosticReport: String {
        let rows = rawReadings.map { item -> String in
            let classification: String
            if item.name.localizedCaseInsensitiveContains("tcal") || item.key.localizedCaseInsensitiveContains("tcal") {
                classification = "校准/排除项"
            } else if !(-40.0...150.0).contains(item.celsius) {
                classification = "超出温度合理范围"
            } else if item.celsius == 0 {
                classification = "零值/未供电候选项"
            } else {
                classification = ErosionThermalZone.classify(item.name, key: item.key)?.title ?? "未归类"
            }
            let key = item.key.isEmpty ? "无 SMC key" : item.key
            return "[\(item.index)] \(item.name) | \(key) | \(String(format: "%.2f °C", item.celsius)) | \(classification)"
        }
        return ([
            "MicroHub 温度传感器诊断",
            "设备：\(machineName())",
            "系统：\(UIDevice.current.systemName) \(UIDevice.current.systemVersion)",
            "发现温度服务：\(serviceCount)",
            "原始可读数：\(rawReadings.count)",
            "未归类有效读数：\(unclassifiedReadings.count)",
            "",
            "索引 | 传感器名称 | SMC Key | 原始值 | 分类"
        ] + rows).joined(separator: "\n")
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

struct BatteryTemperatureMonitorView: View {
    @StateObject private var model = ErosionDeviceTemperatureModel()
    @AppStorage("erosionTemperatureUnit") private var temperatureUnitRaw = "celsius"
    @AppStorage("erosionThermalRefreshInterval") private var refreshInterval = 2.0

    private var unitSymbol: String { temperatureUnitRaw == "fahrenheit" ? "°F" : "°C" }
    private func displayTemperature(_ celsius: Double) -> String {
        let value = temperatureUnitRaw == "fahrenheit" ? celsius * 9 / 5 + 32 : celsius
        return String(format: "%.1f %@", value, unitSymbol)
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 0) {
                    ForEach(ErosionThermalZone.allCases) { zone in
                        temperatureRow(for: zone)
                        if zone != .display { Divider().padding(.leading, 48) }
                    }
                }
                .padding(.vertical, 3)
            } header: {
                HeaderLabel("设备温度", symbol: "thermometer.medium")
            } footer: {
                Text(model.didRead
                     ? "仅显示系统实际公开且可识别的电池、机身和屏幕温度。未提供的项目显示“不可读取”，不会用系统热状态或估算值代替。"
                     : "正在读取设备传感器。不同机型和系统版本公开的温度通道不同。")
            }

            Section {
                LabeledContent("系统热状态", value: thermalLabel)
                LabeledContent("低电量模式", value: model.lowPowerMode ? "已开启" : "未开启")
                LabeledContent("已发现温度服务", value: "\(model.serviceCount)")
                LabeledContent("未归类有效读数", value: "\(model.unclassifiedReadings.count)")
                LabeledContent("上次采样", value: model.updatedAt?.formatted(date: .omitted, time: .standard) ?? "—")
                Button {
                    UIPasteboard.general.string = model.diagnosticReport
                    Haptic.shared.play(.soft)
                } label: {
                    Label("复制温度传感器诊断报告", systemImage: "doc.on.doc")
                }
            } header: {
                HeaderLabel("系统状态", symbol: "waveform.path.ecg")
            } footer: {
                Text("系统热状态反映系统热压力等级，并不是设备温度读数。")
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
            } header: {
                HeaderLabel("监控设置", symbol: "slider.horizontal.3")
            } footer: {
                Text("采样仅在本页面打开时进行；离开页面即停止轮询。刷新越频繁，功耗也会略有增加。")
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

    @ViewBuilder
    private func temperatureRow(for zone: ErosionThermalZone) -> some View {
        let temperature = model.representative(for: zone)
        let count = model.sensorCount(for: zone)
        let detail: String
        if count > 0 {
            detail = "\(count) 个有效传感器"
        } else if zone == .display {
            detail = "已扫描 \(model.serviceCount) 个温度服务，尚未匹配到屏幕来源"
        } else {
            detail = zone.unavailableDescription
        }

        HStack(alignment: .center, spacing: 12) {
            Image(systemName: zone.symbol)
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(ErosionTheme.accent)
                .frame(width: 34, height: 34)
                .background(ErosionTheme.accent.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))

            VStack(alignment: .leading, spacing: 3) {
                Text(zone.title)
                    .font(.body.weight(.semibold))
                    .foregroundStyle(.primary)
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(temperature.map(displayTemperature) ?? "不可读取")
                .font(.system(size: 20, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(temperature == nil ? Color.secondary : ErosionTheme.accent)
                .lineLimit(1)
                .frame(width: 112, alignment: .trailing)
        }
        .padding(.vertical, 10)
        .accessibilityElement(children: .combine)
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
