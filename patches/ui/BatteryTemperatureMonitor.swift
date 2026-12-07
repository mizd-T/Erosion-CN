import SwiftUI
import Charts
import Combine
import CoreFoundation
import Darwin

// Temperature sensor reader independently adapted for Erosion-CN.
// Sensor discovery follows the public MiniWatts project approach:
// https://github.com/ResistanceTo/MiniWatts (Apache-2.0).
private final class ErosionBatteryHIDReader {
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
        setMatching(client, ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary)
        let references = copyServices(client)?.takeRetainedValue() as? [CFTypeRef] ?? []
        services = references.map { reference in
            let name = copyProperty(reference, "Product" as CFString)?.takeRetainedValue() as? String ?? "Unknown"
            let location = (copyProperty(reference, "LocationID" as CFString)?.takeRetainedValue() as? NSNumber)?.uint32Value ?? 0
            return Service(reference: reference, name: name, key: Self.smcKey(location))
        }
    }

    func hottestBatteryTemperature() -> (value: Double, channelCount: Int)? {
        var valuesByKey: [String: [Double]] = [:]
        var unkeyedValues: [Double] = []

        for service in services {
            guard Self.isBatterySensor(service.name),
                  !service.name.lowercased().contains("tcal"),
                  let event = copyEvent(service.reference, 15, 0, 0)?.takeRetainedValue()
            else { continue }

            let value = getFloat(event, Int32(15 << 16))
            guard value.isFinite, (-40.0...150.0).contains(value), value != 0 else { continue }
            if service.key.isEmpty {
                unkeyedValues.append(value)
            } else {
                valuesByKey[service.key, default: []].append(value)
            }
        }

        // Duplicate HID service copies of one SMC key are merged first.
        // Independent battery channels are never averaged: select their maximum.
        let merged = valuesByKey.values.map { $0.reduce(0, +) / Double($0.count) } + unkeyedValues
        guard let maximum = merged.max() else { return nil }
        return (maximum, merged.count)
    }

    private static func isBatterySensor(_ name: String) -> Bool {
        let tokens = name.lowercased()
            .components(separatedBy: CharacterSet.alphanumerics.inverted)
            .filter { !$0.isEmpty }
        return tokens.contains { ["battery", "batt", "gauge", "gas", "cell", "pack"].contains($0) }
    }

    private static func smcKey(_ location: UInt32) -> String {
        let bytes = withUnsafeBytes(of: location.bigEndian) { Array($0) }
        guard location != 0, bytes.allSatisfy({ (0x20...0x7e).contains($0) }) else { return "" }
        return String(decoding: bytes, as: UTF8.self)
    }
}

private struct ErosionBatteryTemperatureValue {
    let date: Date
    let celsius: Double
    let channelCount: Int
}

private final class ErosionBatteryTemperatureProbe: @unchecked Sendable {
    static let shared = ErosionBatteryTemperatureProbe()
    private let queue = DispatchQueue(label: "com.erosion.battery-temperature-hid", qos: .utility)
    private var reader: ErosionBatteryHIDReader?
    private var attemptedInitialization = false

    private init() {}

    func sample(_ completion: @escaping (ErosionBatteryTemperatureValue?) -> Void) {
        queue.async {
            if !self.attemptedInitialization {
                self.reader = ErosionBatteryHIDReader()
                self.attemptedInitialization = true
            }
            let reading = self.reader?.hottestBatteryTemperature().map {
                ErosionBatteryTemperatureValue(date: Date(), celsius: $0.value, channelCount: $0.channelCount)
            }
            DispatchQueue.main.async { completion(reading) }
        }
    }
}

private struct ErosionBatteryTemperaturePoint: Identifiable {
    let id = UUID()
    let date: Date
    let celsius: Double
}

@MainActor
private final class ErosionBatteryTemperatureModel: ObservableObject {
    @Published private(set) var latest: ErosionBatteryTemperatureValue?
    @Published private(set) var history: [ErosionBatteryTemperaturePoint] = []
    @Published private(set) var didRead = false
    private var timer: Timer?

    func start() {
        guard timer == nil else { return }
        refresh()
        let scheduled = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        scheduled.tolerance = 0.2
        timer = scheduled
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    func refresh() {
        ErosionBatteryTemperatureProbe.shared.sample { [weak self] reading in
            guard let self else { return }
            self.didRead = true
            guard let reading else { return }
            self.latest = reading
            self.history.append(ErosionBatteryTemperaturePoint(date: reading.date, celsius: reading.celsius))
            if self.history.count > 180 {
                self.history.removeFirst(self.history.count - 180)
            }
        }
    }

    deinit { timer?.invalidate() }
}

private enum BatteryTemperaturePresentation: String, CaseIterable {
    case trend = "折线图"
    case dial = "圆盘"
    case bar = "条形"
}

struct BatteryTemperatureMonitorView: View {
    @StateObject private var model = ErosionBatteryTemperatureModel()
    @AppStorage("erosionBatteryTemperaturePresentation") private var presentationRaw = BatteryTemperaturePresentation.dial.rawValue
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var presentation: BatteryTemperaturePresentation {
        BatteryTemperaturePresentation(rawValue: presentationRaw) ?? .dial
    }

    private var tint: Color { ErosionTheme.accent }

    private var progress: Double {
        guard let value = model.latest?.celsius else { return 0 }
        return min(1, max(0, (value - 20) / 30))
    }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        VStack(alignment: .leading, spacing: 3) {
                            Text("最高电池温度")
                                .font(.headline)
                            Text(model.latest.map { "来自 \($0.channelCount) 个独立电池温度通道" } ?? "只读取电池温度组，不混入 SoC 或充电芯片温度")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        if model.latest != nil {
                            Text("实时")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.blue)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(Color.blue.opacity(0.10), in: Capsule())
                        }
                    }

                    Picker("显示方式", selection: $presentationRaw) {
                        ForEach(BatteryTemperaturePresentation.allCases, id: \.rawValue) { item in
                            Text(item.rawValue).tag(item.rawValue)
                        }
                    }
                    .pickerStyle(.segmented)

                    Group {
                        if let latest = model.latest {
                            switch presentation {
                            case .trend: trendChart
                            case .dial: dial(value: latest.celsius)
                            case .bar: bar(value: latest.celsius)
                            }
                        } else {
                            VStack(spacing: 8) {
                                Image(systemName: "thermometer.medium")
                                    .font(.system(size: 28))
                                    .foregroundStyle(.secondary)
                                Text(model.didRead ? "没有可用的电池温度读数" : "正在读取电池温度传感器")
                                    .font(.subheadline.weight(.medium))
                                Text("传感器数量和名称因机型、系统版本而异；如果本机没有公开可读的电池温度通道，页面会如实显示暂无数据。")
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
                        Label("MiniWatts HID 传感器方案", systemImage: "sensor")
                        Spacer()
                        Text(model.latest.map { String(format: "%.1f °C", $0.celsius) } ?? "—")
                            .font(.system(.caption, design: .rounded).weight(.semibold))
                            .monospacedDigit()
                            .foregroundStyle(tint)
                    }
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
                .padding(.vertical, 5)
            } header: {
                HeaderLabel("实时电池温度", symbol: "thermometer.high")
            } footer: {
                Text("同一 SMC Key 的重复 HID 服务会先合并；不同电池通道不求平均，界面只显示有效电池温度中的最高值。三种展示模式共用同一个实时数据源。")
            }

            Section {
                NavigationLink {
                    PowerTelemetryView()
                } label: {
                    Label("电池历史与温控遥测", systemImage: "chart.xyaxis.line")
                }
            } header: {
                HeaderLabel("历史电源数据", symbol: "battery.100")
            } footer: {
                Text("这里读取 Powerlog 历史快照中的容量、循环次数与温控事件；它与上方 HID 实时最高温度使用不同数据源。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("电池温度监测")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    private var trendChart: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(String(format: "%.1f°", model.latest?.celsius ?? 0))
                    .font(.system(size: 32, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
                Spacer()
                Text("最近 3 分钟")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Chart(model.history) { sample in
                AreaMark(
                    x: .value("时间", sample.date),
                    yStart: .value("下限", 20),
                    yEnd: .value("温度", sample.celsius)
                )
                .foregroundStyle(tint.opacity(0.10))
                LineMark(
                    x: .value("时间", sample.date),
                    y: .value("温度", sample.celsius)
                )
                .interpolationMethod(.catmullRom)
                .lineStyle(StrokeStyle(lineWidth: 2.4, lineCap: .round))
                .foregroundStyle(tint)
            }
            .chartYScale(domain: 20...55)
            .chartXAxis(.hidden)
            .chartYAxis {
                AxisMarks(position: .leading, values: [20, 30, 40, 50]) { value in
                    AxisGridLine()
                    AxisValueLabel {
                        if let number = value.as(Int.self) { Text("\(number)°") }
                    }
                }
            }
            .frame(height: 132)
        }
    }

    private func dial(value: Double) -> some View {
        VStack(spacing: 7) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.08), style: StrokeStyle(lineWidth: 13, lineCap: .round))
                Circle()
                    .trim(from: 0, to: progress)
                    .stroke(
                        AngularGradient(colors: [ErosionTheme.accent.opacity(0.45), ErosionTheme.accent.opacity(0.7), ErosionTheme.accent], center: .center),
                        style: StrokeStyle(lineWidth: 13, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                VStack(spacing: 1) {
                    Text(String(format: "%.1f", value))
                        .font(.system(size: 35, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(tint)
                    Text("摄氏度")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(width: 174, height: 174)
            Text("20–50 °C 显示区间")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 4)
    }

    private func bar(value: Double) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text("当前最高值")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text(String(format: "%.1f °C", value))
                    .font(.system(size: 27, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(tint)
            }
            ProgressView(value: progress, total: 1)
                .tint(tint)
                .scaleEffect(x: 1, y: 1.5, anchor: .center)
                .padding(.vertical, 5)
            HStack {
                Text("20 °C")
                Spacer()
                Text("35 °C")
                Spacer()
                Text("50 °C")
            }
            .font(.caption2)
            .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 18)
    }
}
