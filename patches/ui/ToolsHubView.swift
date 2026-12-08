import SwiftUI
import AVFoundation
import CoreMotion
import CoreLocation
import Combine

// MARK: - Native tools directory

struct ToolsHubView: View {
    var body: some View {
        NavigationStack {
            List {
                Section {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("随身工具")
                            .font(.title2.weight(.bold))
                        Text("使用 iPhone 内置传感器完成日常测量。")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 5)
                    .accessibilityElement(children: .combine)
                }

                Section("环境测量") {
                    toolLink(
                        "分贝仪",
                        subtitle: "测量环境声音强弱",
                        symbol: "waveform",
                        destination: DecibelMeterView()
                    )
                    toolLink(
                        "海拔计",
                        subtitle: "查看相对高度和气压变化",
                        symbol: "mountain.2",
                        destination: AltimeterToolView()
                    )
                }

                Section("运动与姿态") {
                    toolLink(
                        "G 值计",
                        subtitle: "实时查看三轴加速度和合加速度",
                        symbol: "gauge.with.dots.needle.67percent",
                        destination: GForceToolView()
                    )
                    toolLink(
                        "水平仪",
                        subtitle: "检测设备倾斜角度",
                        symbol: "level",
                        destination: LevelToolView()
                    )
                }

                Section("方向") {
                    toolLink(
                        "指南针",
                        subtitle: "查看当前磁方位",
                        symbol: "safari",
                        destination: CompassToolView()
                    )
                }

                Section("传感器中心") {
                    toolLink(
                        "实时传感器",
                        subtitle: "查看姿态角、重力、加速度、陀螺仪和磁场",
                        symbol: "sensor.tag.radiowaves.forward",
                        destination: SensorCenterToolView()
                    )
                }

                Section("设备监测") {
                    toolLink(
                        "设备信息中心",
                        subtitle: "查看硬件型号、屏幕参数、电池和系统状态",
                        symbol: "iphone",
                        destination: ErosionDeviceInfoView()
                    )
                    toolLink(
                        "性能监控",
                        subtitle: "观察本应用 CPU、内存预算和系统热状态",
                        symbol: "speedometer",
                        destination: ErosionPerformanceMonitorView()
                    )
                    toolLink(
                        "内存监控",
                        subtitle: "查看本应用内存占用与剩余预算",
                        symbol: "memorychip",
                        destination: ErosionMemoryMonitorView()
                    )
                }

                Section("屏幕工具") {
                    toolLink(
                        "屏幕与触控检测",
                        subtitle: "查看屏幕分辨率、最大刷新率并测试触控区域",
                        symbol: "hand.tap",
                        destination: ScreenDiagnosticsToolView()
                    )
                }

                Section("网络") {
                    toolLink(
                        "网络诊断",
                        subtitle: "检查连接状态、DNS、响应耗时和下载速度",
                        symbol: "network",
                        destination: NetworkDiagnosticsToolView()
                    )
                }

                Section {
                    Label {
                        Text("测量结果取决于设备传感器和使用环境。分贝仪显示麦克风相对电平，并非经过专业校准的 dBA 声级计。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    } icon: {
                        Image(systemName: "info.circle")
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("工具")
            .navigationBarTitleDisplayMode(.large)
        }
    }

    private func toolLink<Destination: View>(
        _ title: String,
        subtitle: String,
        symbol: String,
        destination: Destination
    ) -> some View {
        NavigationLink {
            destination
        } label: {
            Label {
                VStack(alignment: .leading, spacing: 3) {
                    Text(title)
                        .font(.body.weight(.medium))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(.vertical, 3)
            } icon: {
                Image(systemName: symbol)
                    .font(.system(size: 19, weight: .medium))
                    .foregroundStyle(.tint)
                    .frame(width: 28)
            }
        }
    }
}

// MARK: - Shared compact tool UI

private struct ToolMetricTile: View {
    let title: String
    let value: String
    var symbol: String = "waveform"

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(title, systemImage: symbol)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.2), value: title)

            Text(value)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .contentTransition(.numericText())
                .animation(.snappy(duration: 0.28), value: value)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(15)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 17, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 17, style: .continuous)
                .stroke(Color.primary.opacity(0.05), lineWidth: 1)
        }
    }
}

private struct ToolStatusLine: View {
    let title: String
    let detail: String
    var active = true

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "circle.fill")
                .font(.system(size: 7, weight: .bold))
                .foregroundStyle(active ? Color.green : Color.secondary)
                .symbolEffect(.pulse, options: .repeating, isActive: active)

            Text(title)
                .font(.subheadline.weight(.medium))
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.2), value: title)

            Spacer(minLength: 4)

            Text(detail)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.2), value: detail)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            Color(uiColor: .secondarySystemGroupedBackground),
            in: Capsule()
        )
        .overlay {
            Capsule().stroke(Color.primary.opacity(0.045), lineWidth: 1)
        }
    }
}

private struct ToolPrimaryButton: View {
    let title: String
    let symbol: String
    var active = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label {
                Text(title)
                    .contentTransition(.opacity)
                    .animation(.easeInOut(duration: 0.2), value: title)
            } icon: {
                Image(systemName: symbol)
                    .contentTransition(.symbolEffect(.replace))
                    .animation(.snappy(duration: 0.22), value: symbol)
            }
            .font(.body.weight(.semibold))
            .frame(maxWidth: .infinity)
            .padding(.vertical, 13)
        }
        .buttonStyle(.borderedProminent)
        .tint(active ? .orange : .blue)
        .controlSize(.large)
        .animation(.easeInOut(duration: 0.22), value: active)
    }
}

private struct ToolCanvas: ViewModifier {
    func body(content: Content) -> some View {
        content.frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
    }
}

// MARK: - Decibel meter

private enum DecibelDisplayMode: String, CaseIterable, Identifiable {
    case environment = "环境 dBA"
    case digital = "数字 dBFS"
    var id: String { rawValue }
}

// Three-section digital A-weighting filter, normalized to 0 dB at 1 kHz.
private final class AWeightingFilter {
    private let sections: [[Double]]
    private var z1: [[Double]]
    private var z2: [[Double]]

    init(sampleRate: Double, channelCount: Int) {
        if abs(sampleRate - 44_100) < abs(sampleRate - 48_000) {
            sections = [
                [0.25573982, 0.51147963, 0.25573982, -0.14053608, 0.00493760],
                [1.0, -2.0, 1.0, -1.88490122, 0.88642147],
                [1.0, -2.0, 1.0, -1.99413888, 0.99414747]
            ]
        } else {
            sections = [
                [0.23430059, 0.46860119, 0.23430059, -0.22455846, 0.01260663],
                [1.0, -2.0, 1.0, -1.89387049, 0.89515977],
                [1.0, -2.0, 1.0, -1.99461446, 0.99462171]
            ]
        }
        let channels = max(1, channelCount)
        z1 = Array(repeating: Array(repeating: 0, count: sections.count), count: channels)
        z2 = Array(repeating: Array(repeating: 0, count: sections.count), count: channels)
    }

    func process(_ input: Double, channel: Int) -> Double {
        let channelIndex = min(max(0, channel), z1.count - 1)
        var value = input
        for index in sections.indices {
            let c = sections[index]
            let output = c[0] * value + z1[channelIndex][index]
            z1[channelIndex][index] = c[1] * value - c[3] * output + z2[channelIndex][index]
            z2[channelIndex][index] = c[2] * value - c[4] * output
            value = output
        }
        return value
    }
}

@MainActor
private final class DecibelMeterModel: ObservableObject {
    @Published private(set) var levelDBFS: Double?
    @Published private(set) var peakDBFS: Double?
    @Published private(set) var aWeightedLevelDBFS: Double?
    @Published private(set) var levelDBA: Double?
    @Published private(set) var maximumAWeightedDBFS: Double?
    @Published private(set) var estimatedOffsetDB: Double = 120
    @Published private(set) var adjustmentDB: Double = 0
    @Published private(set) var isRunning = false
    @Published private(set) var hasStarted = false
    @Published private(set) var message: String?

    private let engine = AVAudioEngine()
    private let legacyCalibrationKey = "MicroHub.DecibelMeter.AWeightingCalibrationOffset"
    private let adjustmentKey = "MicroHub.DecibelMeter.EstimateAdjustment"
    private let defaultEstimatedOffsetDB = 120.0
    private var baseOffsetDB = 120.0
    private var tapInstalled = false

    var maximumLevelDBA: Double? {
        maximumAWeightedDBFS.map { $0 + estimatedOffsetDB }
    }

    init() {
        // Preserve a previously saved reference calibration, if the user had one.
        // New installations use a generic estimate rather than requiring a meter.
        baseOffsetDB = UserDefaults.standard.object(forKey: legacyCalibrationKey) as? Double
            ?? defaultEstimatedOffsetDB
        let savedAdjustment = UserDefaults.standard.object(forKey: adjustmentKey) as? Double ?? 0
        adjustmentDB = min(20, max(-20, savedAdjustment))
        estimatedOffsetDB = baseOffsetDB + adjustmentDB
    }

    func setAdjustment(_ value: Double) {
        adjustmentDB = min(20, max(-20, value))
        UserDefaults.standard.set(adjustmentDB, forKey: adjustmentKey)
        estimatedOffsetDB = baseOffsetDB + adjustmentDB
        if let weightedLevel = aWeightedLevelDBFS {
            levelDBA = weightedLevel + estimatedOffsetDB
        }
    }

    func resetMaximum() {
        maximumAWeightedDBFS = nil
        peakDBFS = nil
    }

    func start() {
        guard !isRunning else { return }
        message = nil
        levelDBFS = nil
        peakDBFS = nil
        aWeightedLevelDBFS = nil
        levelDBA = nil
        maximumAWeightedDBFS = nil

        AVAudioSession.sharedInstance().requestRecordPermission { [weak self] granted in
            DispatchQueue.main.async {
                guard let self else { return }
                guard granted else {
                    self.message = "未获得麦克风权限。请在系统设置中允许 MicroHub 使用麦克风。"
                    return
                }
                self.startEngine()
            }
        }
    }

    private func startEngine() {
        guard !isRunning else { return }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: [.duckOthers])
            try session.setActive(true)

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            let channelCount = Int(format.channelCount)
            guard channelCount > 0, format.sampleRate > 0 else {
                message = "当前没有可用的麦克风输入格式。"
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
                return
            }

            if tapInstalled {
                input.removeTap(onBus: 0)
                tapInstalled = false
            }

            let weightingFilter = AWeightingFilter(
                sampleRate: format.sampleRate,
                channelCount: channelCount
            )

            input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
                guard let channelData = buffer.floatChannelData else { return }
                let frameCount = Int(buffer.frameLength)
                let availableChannels = min(channelCount, Int(buffer.format.channelCount))
                guard frameCount > 0, availableChannels > 0 else { return }

                var rawSquareSum = 0.0
                var weightedSquareSum = 0.0
                var rawPeak = 0.0
                var sampleCount = 0

                for channel in 0..<availableChannels {
                    let samples = channelData[channel]
                    for frame in 0..<frameCount {
                        let sample = Double(samples[frame])
                        guard sample.isFinite else { continue }
                        let weightedSample = weightingFilter.process(sample, channel: channel)
                        guard weightedSample.isFinite else { continue }

                        rawSquareSum += sample * sample
                        weightedSquareSum += weightedSample * weightedSample
                        rawPeak = max(rawPeak, abs(sample))
                        sampleCount += 1
                    }
                }
                guard sampleCount > 0 else { return }

                let divisor = Double(sampleCount)
                let rawDBFS = Self.decibelsFS(amplitude: sqrt(rawSquareSum / divisor))
                let rawPeakDBFS = Self.decibelsFS(amplitude: rawPeak)
                let weightedDBFS = Self.decibelsFS(amplitude: sqrt(weightedSquareSum / divisor))

                DispatchQueue.main.async {
                    guard let self, self.isRunning else { return }
                    self.levelDBFS = rawDBFS
                    self.peakDBFS = max(self.peakDBFS ?? rawPeakDBFS, rawPeakDBFS)
                    self.aWeightedLevelDBFS = weightedDBFS
                    self.levelDBA = weightedDBFS + self.estimatedOffsetDB
                    self.maximumAWeightedDBFS = max(
                        self.maximumAWeightedDBFS ?? weightedDBFS,
                        weightedDBFS
                    )
                }
            }

            tapInstalled = true
            engine.prepare()
            try engine.start()
            isRunning = true
            hasStarted = true
        } catch {
            stop()
            hasStarted = false
            levelDBFS = nil
            peakDBFS = nil
            aWeightedLevelDBFS = nil
            levelDBA = nil
            maximumAWeightedDBFS = nil
            message = "无法启动麦克风：\(error.localizedDescription)"
        }
    }

    private static func decibelsFS(amplitude: Double) -> Double {
        guard amplitude.isFinite else { return -100 }
        return max(-100, min(0, 20 * log10(max(amplitude, 0.00000001))))
    }

    func stop() {
        if tapInstalled {
            engine.inputNode.removeTap(onBus: 0)
            tapInstalled = false
        }
        if engine.isRunning { engine.stop() }
        engine.reset()
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
        isRunning = false
    }

    deinit {
        if engine.isRunning { engine.stop() }
    }
}

private struct DecibelMeterView: View {
    @StateObject private var model = DecibelMeterModel()
    @State private var selectedMode: DecibelDisplayMode = .environment
    @State private var showAdjustmentSheet = false

    private var primaryValue: Double? {
        selectedMode == .environment ? model.levelDBA : model.levelDBFS
    }

    private var primaryText: String {
        primaryValue.map { String(format: "%.1f", $0) } ?? "--.-"
    }

    private var primaryUnit: String {
        selectedMode == .environment ? "dBA" : "dBFS"
    }

    private var progress: Double {
        guard let value = primaryValue else { return 0 }
        if selectedMode == .environment {
            return min(1, max(0, (value - 30) / 70))
        }
        return min(1, max(0, (value + 100) / 100))
    }

    private var statusTitle: String {
        if model.isRunning { return "正在测量" }
        return model.hasStarted ? "已停止" : "未开始"
    }

    private var detailText: String {
        selectedMode == .environment
            ? "A 计权 · 通用麦克风灵敏度估算"
            : "未经 A 计权的数字音频电平"
    }

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 11) {
                HStack {
                    Label(
                        selectedMode == .environment ? "环境声级估算" : "数字音频电平",
                        systemImage: "waveform"
                    )
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.secondary)
                    Spacer()
                    ErosionTag(
                        title: selectedMode == .environment
                            ? "估算值"
                            : (model.isRunning ? "正在监听" : statusTitle),
                        symbol: selectedMode == .environment ? "waveform.path" : "waveform"
                    )
                }

                Picker("声级显示模式", selection: $selectedMode) {
                    ForEach(DecibelDisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(primaryText)
                        .font(.system(size: 66, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.easeOut(duration: 0.16), value: primaryText)
                        .minimumScaleFactor(0.6)
                        .lineLimit(1)
                    Text(primaryUnit)
                        .font(.title3.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                Text(detailText)
                    .font(.footnote)
                    .foregroundStyle(.secondary)

                ProgressView(value: progress)
                    .tint(.blue)
                    .scaleEffect(x: 1, y: 2.2)

                HStack {
                    Text(selectedMode == .environment ? "30 dBA" : "−100 dBFS")
                    Spacer()
                    Text(selectedMode == .environment ? "100 dBA" : "0 dBFS")
                }
                .font(.caption2.monospacedDigit())
                .foregroundStyle(.tertiary)
            }
            .padding(16)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 22, style: .continuous)
            )

            HStack(spacing: 12) {
                if selectedMode == .environment {
                    ToolMetricTile(
                        title: "本次最大值",
                        value: model.maximumLevelDBA.map { String(format: "%.1f dBA", $0) } ?? "等待采样",
                        symbol: "arrow.up.to.line"
                    )
                    ToolMetricTile(
                        title: "A 计权输入",
                        value: model.aWeightedLevelDBFS.map { String(format: "%.1f dBFS", $0) } ?? "等待采样",
                        symbol: "waveform"
                    )
                } else {
                    ToolMetricTile(
                        title: "本次峰值",
                        value: model.peakDBFS.map { String(format: "%.1f dBFS", $0) } ?? "--.- dBFS",
                        symbol: "arrow.up.to.line"
                    )
                    ToolMetricTile(
                        title: "A 计权电平",
                        value: model.aWeightedLevelDBFS.map { String(format: "%.1f dBFS", $0) } ?? "--.- dBFS",
                        symbol: "waveform.path"
                    )
                }
            }

            ToolPrimaryButton(
                title: model.isRunning ? "停止测量" : "开始测量",
                symbol: model.isRunning ? "stop.fill" : "mic.fill",
                active: model.isRunning
            ) {
                model.isRunning ? model.stop() : model.start()
            }

            HStack(spacing: 10) {
                if selectedMode == .environment {
                    Button {
                        showAdjustmentSheet = true
                    } label: {
                        Label("微调估算值", systemImage: "slider.horizontal.3")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.bordered)
                }

                Button {
                    model.resetMaximum()
                } label: {
                    Label("重置最大值", systemImage: "arrow.counterclockwise")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .disabled(model.maximumAWeightedDBFS == nil && model.peakDBFS == nil)
            }

            ToolStatusLine(
                title: model.isRunning ? "麦克风已启用" : statusTitle,
                detail: selectedMode == .environment
                    ? "最大值在本次测量期间持续记录"
                    : "仅本机分析，不保存录音",
                active: model.isRunning
            )

            Text(
                selectedMode == .environment
                    ? "dBA 使用 A 计权和通用灵敏度基准估算。不同 iPhone 的麦克风和系统增益会造成偏差，可按熟悉的声音环境微调；这不是专业声级计的校准测量。"
                    : "dBFS 是数字音频电平，正常情况下为负数，接近 0 dBFS 表示信号接近数字满量程。"
            )
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)

            if let message = model.message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .erosionContentAnimation(for: message)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(2)
            }

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .modifier(ToolCanvas())
        .navigationTitle("分贝仪")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { model.stop() }
        .sheet(isPresented: $showAdjustmentSheet) {
            NavigationStack {
                Form {
                    Section("估算微调") {
                        VStack(alignment: .leading, spacing: 10) {
                            HStack {
                                Text("显示偏移")
                                Spacer()
                                Text(String(format: "%+.1f dB", model.adjustmentDB))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)
                            }
                            Slider(
                                value: Binding(
                                    get: { model.adjustmentDB },
                                    set: { model.setAdjustment($0) }
                                ),
                                in: -20...20,
                                step: 0.5
                            )
                            HStack {
                                Text("−20 dB")
                                Spacer()
                                Text("+20 dB")
                            }
                            .font(.caption)
                            .foregroundStyle(.tertiary)
                        }
                        Text("这是显示层面的微调，不会改变麦克风硬件灵敏度，也不能替代专业仪器校准。")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Section {
                        Button("恢复默认估算") {
                            model.setAdjustment(0)
                        }
                    }
                }
                .navigationTitle("分贝估算设置")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("完成") { showAdjustmentSheet = false }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

private enum AltimeterDisplayMode: String, CaseIterable, Identifiable {
    case gps = "GPS 海拔"
    case pressure = "气压海拔"

    var id: String { rawValue }
}

@MainActor
private final class AltimeterToolModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var relativeAltitude: Double = 0
    @Published private(set) var currentAltitude: Double?
    @Published private(set) var verticalAccuracy: Double?
    @Published private(set) var pressureHPA: Double?
    @Published private(set) var pressureAltitudeM: Double?
    @Published private(set) var isPressureGPSCalibrated = false
    @Published private(set) var isRunning = false
    @Published private(set) var message: String?

    private let altimeter = CMAltimeter()
    private let locationManager = CLLocationManager()
    private let standardSeaLevelPressureHPA = 1013.25
    private var referencePressureHPA: Double?
    private var referenceAltitudeM: Double?
    private var activeSessionID: UUID?

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyBest
        locationManager.distanceFilter = 2
    }

    func start() {
        guard !isRunning else { return }
        guard CMAltimeter.isRelativeAltitudeAvailable() else {
            message = "此设备暂不支持气压高度测量。"
            return
        }

        switch CMAltimeter.authorizationStatus() {
        case .denied:
            message = "运动与健身权限已关闭，请前往系统设置允许 MicroHub 访问。"
            return
        case .restricted:
            message = "此设备上的运动与健身访问受到限制。"
            return
        case .notDetermined, .authorized:
            break
        @unknown default:
            message = "无法确认运动传感器权限状态。"
            return
        }

        message = nil
        isRunning = true
        relativeAltitude = 0
        currentAltitude = nil
        verticalAccuracy = nil

        let sessionID = UUID()
        activeSessionID = sessionID
        altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, error in
            Task { @MainActor in
                guard let self, self.activeSessionID == sessionID, self.isRunning else { return }
                if let error {
                    self.stop()
                    self.message = "读取气压计失败：\(error.localizedDescription)"
                    return
                }
                guard let data else { return }

                let altitude = data.relativeAltitude.doubleValue
                // CMAltitudeData.pressure is reported in kPa; multiply by 10 for hPa.
                let pressure = data.pressure.doubleValue * 10
                guard altitude.isFinite, pressure.isFinite, pressure > 0 else { return }

                self.relativeAltitude = altitude
                self.pressureHPA = pressure
                self.establishAutomaticPressureReferenceIfPossible()
                self.updatePressureAltitude()
            }
        }

        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.startUpdatingLocation()
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            message = "GPS 海拔不可用；气压模式仍可显示标准大气估算值。"
        @unknown default:
            break
        }
    }

    private func establishAutomaticPressureReferenceIfPossible() {
        guard referencePressureHPA == nil,
              let pressure = pressureHPA,
              let altitude = currentAltitude,
              pressure.isFinite, pressure > 0, altitude.isFinite else { return }

        referencePressureHPA = pressure
        referenceAltitudeM = altitude
        isPressureGPSCalibrated = true
        updatePressureAltitude()
    }

    private func updatePressureAltitude() {
        guard let pressure = pressureHPA, pressure.isFinite, pressure > 0 else {
            pressureAltitudeM = nil
            return
        }

        let referencePressure = referencePressureHPA ?? standardSeaLevelPressureHPA
        let referenceAltitude = referenceAltitudeM ?? 0
        let heightDifference = 44330.0 * (1.0 - pow(pressure / referencePressure, 0.190294957))
        let altitude = referenceAltitude + heightDifference
        pressureAltitudeM = altitude.isFinite ? altitude : nil
    }

    func calibratePressureAltitude() {
        guard let pressure = pressureHPA,
              let altitude = currentAltitude,
              pressure.isFinite, pressure > 0, altitude.isFinite else {
            message = "需要同时取得有效气压和 GPS 海拔后才能校准。"
            return
        }

        referencePressureHPA = pressure
        referenceAltitudeM = altitude
        isPressureGPSCalibrated = true
        updatePressureAltitude()
        message = "已使用当前 GPS 海拔重新校准气压海拔。"
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        guard isRunning else { return }
        if manager.authorizationStatus == .authorizedAlways ||
            manager.authorizationStatus == .authorizedWhenInUse {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard isRunning,
              let location = locations.last,
              location.verticalAccuracy >= 0,
              location.timestamp.timeIntervalSinceNow > -30 else { return }

        currentAltitude = location.altitude
        verticalAccuracy = location.verticalAccuracy
        establishAutomaticPressureReferenceIfPossible()
        updatePressureAltitude()
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        message = "GPS 高度暂不可用：\(error.localizedDescription)"
    }

    func stop() {
        activeSessionID = nil
        altimeter.stopRelativeAltitudeUpdates()
        locationManager.stopUpdatingLocation()
        isRunning = false
    }

    deinit {
        altimeter.stopRelativeAltitudeUpdates()
        locationManager.stopUpdatingLocation()
    }
}

private struct AltimeterToolView: View {
    @StateObject private var model = AltimeterToolModel()
    @State private var selectedMode: AltimeterDisplayMode = .gps

    private var displayedAltitude: Double? {
        selectedMode == .gps ? model.currentAltitude : model.pressureAltitudeM
    }

    // Animate the exact value shown on screen in both GPS and pressure modes.
    private var displayedAltitudeText: String {
        displayedAltitude.map { String(format: "%.1f", $0) } ?? "—"
    }

    private var sourceTitle: String {
        if selectedMode == .gps {
            return model.currentAltitude == nil ? "等待 GPS" : "GPS 定位"
        }
        return model.isPressureGPSCalibrated ? "GPS 已校准" : "标准大气估算"
    }

    private var detailText: String {
        if selectedMode == .gps {
            return model.verticalAccuracy.map {
                "GPS 垂直精度约 ±\(String(format: "%.1f", $0)) m"
            } ?? "等待 GPS 高度数据"
        }
        return model.isPressureGPSCalibrated
            ? "依据 GPS 基准 · 气压实时换算"
            : "标准大气估算 · 获取 GPS 后可自动校准"
    }

    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 14) {
                HStack {
                    Label("实时海拔高度", systemImage: "mountain.2.fill")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 8)
                    ErosionTag(
                        title: sourceTitle,
                        symbol: selectedMode == .gps ? "location.fill" : "barometer"
                    )
                }

                Picker("海拔来源", selection: $selectedMode) {
                    ForEach(AltimeterDisplayMode.allCases) { mode in
                        Text(mode.rawValue).tag(mode)
                    }
                }
                .pickerStyle(.segmented)

                HStack(alignment: .firstTextBaseline, spacing: 7) {
                    Text(displayedAltitudeText)
                        .font(.system(size: 62, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .animation(.snappy(duration: 0.34), value: displayedAltitudeText)
                        .minimumScaleFactor(0.55)
                        .lineLimit(1)
                        .accessibilityLabel("海拔数值")
                    Text("m")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 2)

                Label(
                    detailText,
                    systemImage: selectedMode == .gps ? "location.circle" : "waveform.path"
                )
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: .infinity)
                .contentTransition(.opacity)
                .animation(.easeInOut(duration: 0.22), value: detailText)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 24, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .stroke(Color.primary.opacity(0.055), lineWidth: 1)
            }

            HStack(spacing: 10) {
                ToolMetricTile(
                    title: "当前气压",
                    value: model.pressureHPA.map { String(format: "%.1f hPa", $0) } ?? "读取中",
                    symbol: "barometer"
                )
                ToolMetricTile(
                    title: selectedMode == .gps ? "气压相对高度" : "GPS 海拔",
                    value: selectedMode == .gps
                        ? String(format: "%+.1f m", model.relativeAltitude)
                        : (model.currentAltitude.map { String(format: "%.1f m", $0) } ?? "等待定位"),
                    symbol: selectedMode == .gps ? "arrow.up.and.down" : "location"
                )
            }

            ToolPrimaryButton(
                title: model.isRunning ? "停止测量" : "开始测量",
                symbol: model.isRunning ? "pause.fill" : "play.fill",
                active: model.isRunning
            ) {
                model.isRunning ? model.stop() : model.start()
            }

            if selectedMode == .pressure {
                Button {
                    model.calibratePressureAltitude()
                } label: {
                    Label("使用当前 GPS 海拔校准", systemImage: "scope")
                        .font(.footnote.weight(.semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 9)
                }
                .buttonStyle(.bordered)
                .disabled(!model.isRunning || model.currentAltitude == nil || model.pressureHPA == nil)
                .transition(.opacity.combined(with: .move(edge: .top)))
            }

            ToolStatusLine(
                title: model.isRunning ? "传感器实时更新中" : "测量已暂停",
                detail: selectedMode == .gps ? "GPS 海拔模式" : "气压海拔模式",
                active: model.isRunning
            )

            Text("气压海拔会受天气和气压变化影响；校准后更适合观察高度变化。")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)

            if let message = model.message {
                Text(message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .lineLimit(2)
                    .contentTransition(.opacity)
                    .transition(.opacity)
            }

            Spacer(minLength: 0)
        }
        .animation(.easeInOut(duration: 0.22), value: selectedMode)
        .animation(.easeInOut(duration: 0.22), value: model.message)
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 8)
        .modifier(ToolCanvas())
        .navigationTitle("海拔计")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }
}

// MARK: - Motion sensor model

@MainActor
private final class MotionToolsModel: ObservableObject {
    @Published private(set) var totalG: Double = 0
    @Published private(set) var xG: Double = 0
    @Published private(set) var yG: Double = 0
    @Published private(set) var zG: Double = 0
    @Published private(set) var rollDegrees: Double = 0
    @Published private(set) var pitchDegrees: Double = 0
    @Published private(set) var isAvailable = false
    @Published private(set) var message: String?
    private let manager = CMMotionManager()
    private var smoothedX = 0.0
    private var smoothedY = 0.0
    private var smoothedZ = 0.0
    private let smoothingFactor = 0.25
    private let noiseFloor = 0.015

    func start() {
        guard !manager.isDeviceMotionActive else { return }
        guard manager.isDeviceMotionAvailable else {
            isAvailable = false
            message = "当前设备无法提供姿态传感器数据。"
            return
        }
        isAvailable = true
        message = nil
        manager.deviceMotionUpdateInterval = 1.0 / 30.0
        manager.startDeviceMotionUpdates(using: .xArbitraryCorrectedZVertical, to: .main) { [weak self] motion, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.message = "读取运动传感器失败：\(error.localizedDescription)"
                    self.stop()
                    return
                }
                guard let motion else { return }
                self.update(with: motion)
            }
        }
    }

    private func update(with motion: CMDeviceMotion) {
        let gravity = motion.gravity
        let acceleration = motion.userAcceleration

        // userAcceleration is already gravity-compensated by Core Motion.
        // Suppress tiny sensor noise, then smooth the three axes.
        let rawX = abs(acceleration.x) < noiseFloor ? 0 : acceleration.x
        let rawY = abs(acceleration.y) < noiseFloor ? 0 : acceleration.y
        let rawZ = abs(acceleration.z) < noiseFloor ? 0 : acceleration.z

        smoothedX += (rawX - smoothedX) * smoothingFactor
        smoothedY += (rawY - smoothedY) * smoothingFactor
        smoothedZ += (rawZ - smoothedZ) * smoothingFactor

        xG = smoothedX
        yG = smoothedY
        zG = smoothedZ
        totalG = sqrt(smoothedX * smoothedX + smoothedY * smoothedY + smoothedZ * smoothedZ)

        // Device X is left/right and device Y is top/bottom in portrait.
        // Keep the two axes separate so the level indicator cannot swap them.
        rollDegrees = atan2(
            gravity.x,
            sqrt(gravity.y * gravity.y + gravity.z * gravity.z)
        ) * 180 / .pi
        pitchDegrees = atan2(
            gravity.y,
            sqrt(gravity.x * gravity.x + gravity.z * gravity.z)
        ) * 180 / .pi

        if !rollDegrees.isFinite || abs(rollDegrees) < 0.3 { rollDegrees = 0 }
        if !pitchDegrees.isFinite || abs(pitchDegrees) < 0.3 { pitchDegrees = 0 }
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }

    deinit {
        manager.stopDeviceMotionUpdates()
    }
}


private struct GForceToolView: View {
    @StateObject private var model = MotionToolsModel()
    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 9) {
                HStack { Label("合加速度", systemImage: "gyroscope").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary); Spacer(); ErosionTag(title: model.isAvailable ? "传感器正常" : "不可用", symbol: "sensor") }
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(String(format: "%.3f", model.totalG)).font(.system(size: 62, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText()).animation(.easeOut(duration: 0.16), value: model.totalG).minimumScaleFactor(0.6).lineLimit(1)
                    Text("G").font(.title2.weight(.semibold)).foregroundStyle(.secondary)
                }.frame(maxWidth: .infinity)
                Gauge(value: min(4, max(0, model.totalG)), in: 0...4) {}.gaugeStyle(.linearCapacity).tint(.blue)
                HStack { Text("0 G · 静止"); Spacer(); Text("4 G+ · 强运动") }.font(.caption2).foregroundStyle(.tertiary)
            }.padding(18).background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            HStack(spacing: 9) {
                ToolMetricTile(title: "X 轴 · 左右", value: String(format: "%+.2f G", model.xG), symbol: "arrow.left.and.right")
                ToolMetricTile(title: "Y 轴 · 前后", value: String(format: "%+.2f G", model.yG), symbol: "arrow.up.and.down")
                ToolMetricTile(title: "Z 轴 · 垂直", value: String(format: "%+.2f G", model.zG), symbol: "arrow.up")
            }
            ToolStatusLine(title: model.isAvailable ? "实时运动数据" : "等待传感器", detail: "已扣除重力分量", active: model.isAvailable)
            Text("手机静止时读数应接近 0 G。移动或晃动设备时，数值会随三轴加速度变化。").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            if let message = model.message { Text(message).font(.footnote).foregroundStyle(.secondary).erosionContentAnimation(for: message) }
            Spacer(minLength: 0)
        }.padding(.horizontal, 18).padding(.top, 12).padding(.bottom, 8).modifier(ToolCanvas())
            .navigationTitle("G 值计").navigationBarTitleDisplayMode(.inline).onAppear { model.start() }.onDisappear { model.stop() }
}
}

// MARK: - Level

private struct LevelToolView: View {
    @StateObject private var model = MotionToolsModel()
    private var isLevel: Bool { abs(model.rollDegrees) < 1 && abs(model.pitchDegrees) < 1 }
    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 9) {
                HStack { Label("水平校准", systemImage: "level").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary); Spacer(); ErosionTag(title: isLevel ? "已调平" : "调整中", symbol: isLevel ? "checkmark.circle.fill" : "scope", tint: isLevel ? .green : .blue) }
                GeometryReader { proxy in
                    let side = min(proxy.size.width, proxy.size.height, 258)
                    ZStack {
                        Circle().stroke(Color.secondary.opacity(0.2), lineWidth: 1.5).frame(width: side, height: side)
                        Circle().stroke(Color.secondary.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [5, 6])).frame(width: side * 0.66, height: side * 0.66)
                        Rectangle().fill(Color.secondary.opacity(0.22)).frame(width: 1, height: side)
                        Rectangle().fill(Color.secondary.opacity(0.22)).frame(width: side, height: 1)
                        Circle().stroke(isLevel ? Color.green : Color.orange, lineWidth: 3).frame(width: side * 0.25, height: side * 0.25)
                        Circle().fill(isLevel ? Color.green : Color.blue).frame(width: 17, height: 17).offset(x: CGFloat(max(-1, min(1, model.rollDegrees / 45))) * side * 0.34, y: CGFloat(max(-1, min(1, model.pitchDegrees / 45))) * side * 0.34)
                        Circle().fill(Color.primary.opacity(0.15)).frame(width: 5, height: 5)
                        Rectangle().fill(Color.primary.opacity(0.2)).frame(width: 18, height: 1)
                        Rectangle().fill(Color.primary.opacity(0.2)).frame(width: 1, height: 18)
                    }.frame(maxWidth: .infinity, maxHeight: .infinity)
                }.frame(height: 258)
                HStack(spacing: 0) {
                    VStack(spacing: 4) { Text(String(format: "%+.1f°", model.rollDegrees)).font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit().contentTransition(.numericText()).animation(.easeOut(duration: 0.16), value: model.rollDegrees); Text("左右倾斜").font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity)
                    Rectangle().fill(Color.secondary.opacity(0.18)).frame(width: 1, height: 42)
                    VStack(spacing: 4) { Text(String(format: "%+.1f°", model.pitchDegrees)).font(.system(.title, design: .rounded, weight: .bold)).monospacedDigit().contentTransition(.numericText()).animation(.easeOut(duration: 0.16), value: model.pitchDegrees); Text("前后倾斜").font(.caption).foregroundStyle(.secondary) }.frame(maxWidth: .infinity)
                }
            }.padding(16).background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            ToolStatusLine(title: isLevel ? "设备处于水平状态" : "请微调设备位置", detail: "目标角度 0.0°", active: isLevel)
            Text("蓝色指示点进入中心圆圈且两个角度接近 0° 时，即表示水平。").font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity, alignment: .leading)
            Spacer(minLength: 0)
        }.padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 8).modifier(ToolCanvas())
            .navigationTitle("水平仪").navigationBarTitleDisplayMode(.inline).onAppear { model.start() }.onDisappear { model.stop() }
    }
}

// MARK: - Compass

@MainActor
private final class CompassToolModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var heading: Double = 0
    @Published private(set) var accuracy: Double?
    @Published private(set) var isAvailable = false
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        isAvailable = CLLocationManager.headingAvailable()
    }

    func start() {
        guard isAvailable else { return }
        manager.headingFilter = kCLHeadingFilterNone
        manager.startUpdatingHeading()
    }

    func stop() { manager.stopUpdatingHeading() }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        heading = value.truncatingRemainder(dividingBy: 360)
        accuracy = newHeading.headingAccuracy >= 0 ? newHeading.headingAccuracy : nil
    }

    deinit { manager.stopUpdatingHeading() }
}

private struct CompassToolView: View {
    @StateObject private var model = CompassToolModel()
    private var direction: String { ["北", "东北", "东", "东南", "南", "西南", "西", "西北"][Int((model.heading / 45).rounded()) % 8] }
    var body: some View {
        VStack(spacing: 14) {
            VStack(spacing: 8) {
                HStack { Label("当前朝向", systemImage: "location.north.circle").font(.subheadline.weight(.semibold)).foregroundStyle(.secondary); Spacer(); ErosionTag(title: model.isAvailable ? "指南针已连接" : "不可用", symbol: "location.north.fill") }
                ZStack {
                    Circle().stroke(Color.secondary.opacity(0.18), lineWidth: 1).frame(width: 226, height: 226)
                    Circle().stroke(Color.secondary.opacity(0.1), style: StrokeStyle(lineWidth: 1, dash: [3, 5])).frame(width: 180, height: 180)
                    ForEach(0..<8, id: \.self) { i in Capsule().fill(Color.secondary.opacity(i.isMultiple(of: 2) ? 0.55 : 0.25)).frame(width: 2, height: i.isMultiple(of: 2) ? 12 : 7).offset(y: -108).rotationEffect(.degrees(Double(i) * 45)) }
                    VStack { Text("N").font(.headline.bold()).foregroundStyle(.red); Spacer(); Text("S").font(.headline).foregroundStyle(.secondary) }.frame(height: 196)
                    HStack { Text("W").font(.caption.weight(.semibold)).foregroundStyle(.secondary); Spacer(); Text("E").font(.caption.weight(.semibold)).foregroundStyle(.secondary) }.frame(width: 196)
                    Image(systemName: "location.north.fill").font(.system(size: 34, weight: .medium)).foregroundStyle(.blue).rotationEffect(.degrees(model.heading))
                    Circle().fill(Color.primary.opacity(0.65)).frame(width: 7, height: 7)
                }.frame(maxWidth: .infinity).frame(height: 230)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(String(format: "%.0f°", model.heading)).font(.system(size: 54, weight: .bold, design: .rounded)).monospacedDigit().contentTransition(.numericText()).animation(.easeOut(duration: 0.16), value: model.heading)
                    Text(direction).erosionContentAnimation(for: direction).font(.title3.weight(.semibold)).foregroundStyle(.secondary)
                }
            }.padding(16).background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            HStack(spacing: 12) {
                ToolMetricTile(title: "方位角", value: String(format: "%.1f°", model.heading), symbol: "angle")
                ToolMetricTile(title: "方向精度", value: model.accuracy.map { "±\(Int($0.rounded()))°" } ?? "校准中", symbol: "scope")
            }
            ToolStatusLine(title: "磁力计实时更新", detail: "远离磁铁及金属干扰", active: model.isAvailable)
            Spacer(minLength: 0)
        }.padding(.horizontal, 18).padding(.top, 10).padding(.bottom, 8).modifier(ToolCanvas())
            .navigationTitle("指南针").navigationBarTitleDisplayMode(.inline).onAppear { model.start() }.onDisappear { model.stop() }
    }
}


// MARK: - Network diagnostics

@MainActor
private final class NetworkDiagnosticsModel: ObservableObject {
    @Published private(set) var connectionText = "正在检查"
    @Published private(set) var interfaceText = "等待系统网络状态"
    @Published private(set) var networkHint = "正在读取连接信息"
    @Published private(set) var isConnected = false
    @Published private(set) var isTesting = false
    @Published private(set) var dnsText = "尚未测试"
    @Published private(set) var responseText = "尚未测试"
    @Published private(set) var downloadText = "尚未测试"
    @Published private(set) var errorMessage: String?

    private let monitorQueue = DispatchQueue(label: "MicroHub.NetworkPathMonitor")
    private var pathMonitor: NWPathMonitor?
    private var testTask: Task<Void, Never>?

    private let testHost = "media.githubusercontent.com"

    func startMonitoring() {
        guard pathMonitor == nil else { return }

        let monitor = NWPathMonitor()
        pathMonitor = monitor
        monitor.pathUpdateHandler = { [weak self] path in
            Task { @MainActor in
                self?.apply(path: path)
            }
        }
        monitor.start(queue: monitorQueue)
    }

    private func apply(path: NWPath) {
        isConnected = path.status == .satisfied

        switch path.status {
        case .satisfied:
            connectionText = "已连接"
        case .requiresConnection:
            connectionText = "需要建立连接"
        case .unsatisfied:
            connectionText = "无网络连接"
        @unknown default:
            connectionText = "状态未知"
        }

        if path.usesInterfaceType(.wifi) {
            interfaceText = "Wi-Fi"
        } else if path.usesInterfaceType(.cellular) {
            interfaceText = "蜂窝网络"
        } else if path.usesInterfaceType(.wiredEthernet) {
            interfaceText = "有线网络"
        } else if path.usesInterfaceType(.loopback) {
            interfaceText = "本地回环"
        } else {
            interfaceText = isConnected ? "其他网络接口" : "未检测到活动接口"
        }

        if path.isConstrained {
            networkHint = "已开启低数据模式"
        } else if path.isExpensive {
            networkHint = "当前连接可能按流量计费"
        } else {
            networkHint = isConnected ? "连接可用" : "请检查 Wi-Fi 或蜂窝数据"
        }
    }

    func runTests() {
        guard !isTesting else { return }
        guard isConnected else {
            errorMessage = "当前没有可用网络，请连接 Wi-Fi 或蜂窝数据后重试。"
            return
        }

        testTask?.cancel()
        isTesting = true
        errorMessage = nil
        dnsText = "测试中…"
        responseText = "测试中…"
        downloadText = "测试中…"

        testTask = Task { @MainActor in
            do {
                let dnsMilliseconds = try await Self.measureDNS(host: testHost)
                try Task.checkCancellation()
                dnsText = String(format: "%.1f ms", dnsMilliseconds)
            } catch is CancellationError {
                isTesting = false
                return
            } catch {
                dnsText = "测试失败"
                errorMessage = "DNS 解析失败：\(error.localizedDescription)"
            }

            do {
                let responseMilliseconds = try await Self.measureHTTPSResponse()
                try Task.checkCancellation()
                responseText = String(format: "%.0f ms", responseMilliseconds)
            } catch is CancellationError {
                isTesting = false
                return
            } catch {
                responseText = "测试失败"
                errorMessage = "HTTPS 响应测试失败：\(error.localizedDescription)"
            }

            do {
                let speed = try await Self.measureDownloadSpeed()
                try Task.checkCancellation()
                downloadText = String(format: "%.2f Mbps", speed)
            } catch is CancellationError {
                isTesting = false
                return
            } catch {
                downloadText = "测试失败"
                errorMessage = "下载测速失败：\(error.localizedDescription)"
            }

            isTesting = false
            testTask = nil
        }
    }

    func stop() {
        testTask?.cancel()
        testTask = nil
        isTesting = false
        pathMonitor?.cancel()
        pathMonitor = nil
    }

    private static func measureDNS(host: String) async throws -> Double {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Double, Error>) in
            DispatchQueue.global(qos: .utility).async {
                var hints = addrinfo()
                hints.ai_family = AF_UNSPEC
                hints.ai_socktype = SOCK_STREAM

                var result: UnsafeMutablePointer<addrinfo>?
                let start = ProcessInfo.processInfo.systemUptime
                let status = getaddrinfo(host, nil, &hints, &result)
                let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000

                if let result {
                    freeaddrinfo(result)
                }

                guard status == 0 else {
                    let reason = String(cString: gai_strerror(status))
                    continuation.resume(
                        throwing: NSError(
                            domain: "MicroHub.NetworkDiagnostics.DNS",
                            code: Int(status),
                            userInfo: [NSLocalizedDescriptionKey: reason]
                        )
                    )
                    return
                }

                continuation.resume(returning: elapsed)
            }
        }
    }

    /// Measures the full response time for a small public HTTPS sample, not ICMP ping.
    private static func measureHTTPSResponse() async throws -> Double {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 15
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        let url = testResourceURL(fileName: "128KB.bin")
        let start = ProcessInfo.processInfo.systemUptime
        let (data, response) = try await session.data(from: url)
        let elapsed = (ProcessInfo.processInfo.systemUptime - start) * 1000

        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(
                domain: "MicroHub.NetworkDiagnostics.HTTP",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "服务器返回了无效的 HTTP 响应。"]
            )
        }
        guard !data.isEmpty else {
            throw NSError(
                domain: "MicroHub.NetworkDiagnostics.HTTP",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "服务器没有返回测试数据。"]
            )
        }
        return elapsed
    }

    /// Downloads a fixed 4 MB public sample. The rate is an app-level estimate,
    /// not the carrier's advertised line rate.
    private static func measureDownloadSpeed() async throws -> Double {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 25
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }

        let url = testResourceURL(fileName: "4MB.bin")
        let start = ProcessInfo.processInfo.systemUptime
        let (data, response) = try await session.data(from: url)
        let elapsed = ProcessInfo.processInfo.systemUptime - start

        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw NSError(
                domain: "MicroHub.NetworkDiagnostics.Download",
                code: 1,
                userInfo: [NSLocalizedDescriptionKey: "测速服务器返回了无效的 HTTP 响应。"]
            )
        }
        guard !data.isEmpty, elapsed > 0 else {
            throw NSError(
                domain: "MicroHub.NetworkDiagnostics.Download",
                code: 2,
                userInfo: [NSLocalizedDescriptionKey: "没有取得有效的下载样本。"]
            )
        }

        return Double(data.count) * 8 / elapsed / 1_000_000
    }

    private static func testResourceURL(fileName: String) -> URL {
        URL(string: "https://media.githubusercontent.com/media/inventer-dev/speed-test-files/main/\(fileName)")!
    }
}

private struct NetworkMetricCard: View {
    let title: String
    let value: String
    let symbol: String
    let footnote: String

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(title, systemImage: symbol)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)

            Text(value)
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
                .erosionContentAnimation(for: value, duration: 0.18)

            Text(footnote)
                .font(.caption2)
                .foregroundStyle(.tertiary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(
            ErosionTheme.surface,
            in: RoundedRectangle(cornerRadius: 16, style: .continuous)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(ErosionTheme.border, lineWidth: 1)
        }
    }
}

private struct NetworkDiagnosticsToolView: View {
    @StateObject private var model = NetworkDiagnosticsModel()

    private let columns = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                ErosionCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 12) {
                            Image(systemName: "network")
                                .font(.system(size: 22, weight: .semibold))
                                .foregroundStyle(ErosionTheme.accent)
                                .frame(width: 46, height: 46)
                                .background(
                                    ErosionTheme.accent.opacity(0.10),
                                    in: RoundedRectangle(cornerRadius: 14, style: .continuous)
                                )

                            VStack(alignment: .leading, spacing: 3) {
                                Text("当前网络")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                Text(model.connectionText)
                                    .font(.title3.weight(.semibold))
                                    .erosionContentAnimation(for: model.connectionText)
                            }

                            Spacer(minLength: 4)

                            ErosionTag(
                                title: model.isConnected ? "在线" : "离线",
                                symbol: model.isConnected ? "checkmark.circle.fill" : "wifi.slash",
                                tint: model.isConnected ? .green : .secondary
                            )
                        }

                        Divider()

                        HStack {
                            Label(model.interfaceText, systemImage: "antenna.radiowaves.left.and.right")
                                .font(.subheadline.weight(.medium))
                                .erosionContentAnimation(for: model.interfaceText)
                            Spacer(minLength: 8)
                            Text(model.networkHint)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .multilineTextAlignment(.trailing)
                                .erosionContentAnimation(for: model.networkHint)
                        }
                    }
                }

                LazyVGrid(columns: columns, spacing: 12) {
                    NetworkMetricCard(
                        title: "DNS 解析",
                        value: model.dnsText,
                        symbol: "point.3.connected.trianglepath.dotted",
                        footnote: "系统域名解析耗时"
                    )
                    NetworkMetricCard(
                        title: "HTTPS 响应",
                        value: model.responseText,
                        symbol: "timer",
                        footnote: "完成 128 KB HTTPS 样本请求"
                    )
                    NetworkMetricCard(
                        title: "下载速度",
                        value: model.downloadText,
                        symbol: "arrow.down.circle",
                        footnote: "GitHub CDN · 4 MB 样本"
                    )
                }

                Button {
                    model.runTests()
                } label: {
                    HStack(spacing: 9) {
                        if model.isTesting {
                            ProgressView().tint(.white)
                        } else {
                            Image(systemName: "speedometer")
                        }
                        Text(model.isTesting ? "正在测试…" : "开始网络测试")
                            .erosionContentAnimation(for: model.isTesting)
                    }
                    .font(.body.weight(.semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
                .disabled(model.isTesting || !model.isConnected)

                if let errorMessage = model.errorMessage {
                    Text(errorMessage)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .erosionContentAnimation(for: errorMessage)
                }

                ErosionNoticeCard(
                    title: "测试说明",
                    message: "DNS 结果可能受到系统缓存影响；HTTPS 响应是完成 128 KB 样本请求的总耗时，不是 ICMP Ping。下载测速会从 GitHub CDN 下载约 4 MB 样本；结果受 CDN 路由、代理和当前网络负载影响。测试仅在你主动点击后进行，不上传本机测量结果。",
                    symbol: "info.circle"
                )
            }
            .padding(.horizontal, 18)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(ErosionTheme.canvas.ignoresSafeArea())
        .navigationTitle("网络诊断")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.startMonitoring() }
        .onDisappear { model.stop() }
    }
}


// MARK: - Unified sensor center

private struct MicroHubSensorSnapshot {
    let yaw: Double
    let pitch: Double
    let roll: Double
    let gravity: (x: Double, y: Double, z: Double)
    let userAcceleration: (x: Double, y: Double, z: Double)
    let rotationRate: (x: Double, y: Double, z: Double)
    let magneticField: (x: Double, y: Double, z: Double)
    let magneticAccuracy: String
    let sampledAt: Date
}

@MainActor
private final class MicroHubSensorCenterModel: ObservableObject {
    @Published private(set) var snapshot: MicroHubSensorSnapshot?
    @Published private(set) var isAvailable = false
    @Published private(set) var message: String?

    private let manager = CMMotionManager()

    func start() {
        guard !manager.isDeviceMotionActive else { return }
        guard manager.isDeviceMotionAvailable else {
            isAvailable = false
            message = "当前设备无法提供完整的融合运动传感器数据。"
            return
        }

        manager.deviceMotionUpdateInterval = 1.0 / 20.0
        manager.startDeviceMotionUpdates(
            using: .xMagneticNorthZVertical,
            to: .main
        ) { [weak self] motion, error in
            guard let self else { return }
            if let error {
                Task { @MainActor in
                    self.message = "传感器读取失败：\(error.localizedDescription)"
                    self.isAvailable = false
                }
                return
            }
            guard let motion else { return }
            Task { @MainActor in
                self.apply(motion)
            }
        }
        isAvailable = true
        message = nil
    }

    private func apply(_ motion: CMDeviceMotion) {
        let field = motion.magneticField
        let accuracy: String
        switch field.accuracy {
        case .uncalibrated: accuracy = "未校准"
        case .low: accuracy = "低"
        case .medium: accuracy = "中"
        case .high: accuracy = "高"
        @unknown default: accuracy = "未知"
        }

        snapshot = MicroHubSensorSnapshot(
            yaw: motion.attitude.yaw * 180 / .pi,
            pitch: motion.attitude.pitch * 180 / .pi,
            roll: motion.attitude.roll * 180 / .pi,
            gravity: (motion.gravity.x, motion.gravity.y, motion.gravity.z),
            userAcceleration: (
                motion.userAcceleration.x,
                motion.userAcceleration.y,
                motion.userAcceleration.z
            ),
            rotationRate: (
                motion.rotationRate.x,
                motion.rotationRate.y,
                motion.rotationRate.z
            ),
            magneticField: (field.field.x, field.field.y, field.field.z),
            magneticAccuracy: accuracy,
            sampledAt: Date()
        )
    }

    func stop() {
        manager.stopDeviceMotionUpdates()
    }

    deinit {
        manager.stopDeviceMotionUpdates()
    }
}

private struct SensorCenterToolView: View {
    @StateObject private var model = MicroHubSensorCenterModel()
    private var snapshot: MicroHubSensorSnapshot? { model.snapshot }

    var body: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 13) {
                    HStack {
                        Label("融合姿态", systemImage: "gyroscope")
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.secondary)
                        Spacer()
                        ErosionTag(
                            title: model.isAvailable ? "实时采样" : "未连接",
                            symbol: model.isAvailable ? "checkmark.circle.fill" : "sensor"
                        )
                    }

                    HStack(spacing: 0) {
                        angleValue("偏航", value: snapshot?.yaw)
                        Divider().frame(height: 48)
                        angleValue("俯仰", value: snapshot?.pitch)
                        Divider().frame(height: 48)
                        angleValue("横滚", value: snapshot?.roll)
                    }

                    if let sampledAt = snapshot?.sampledAt {
                        Text("更新于 \(sampledAt.formatted(date: .omitted, time: .standard))")
                            .font(.caption2)
                            .foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 5)
            } header: {
                HeaderLabel("实时姿态角", symbol: "rotate.3d")
            }

            Section {
                if let value = snapshot {
                    SensorVectorRow(title: "重力", unit: "G", values: value.gravity)
                    SensorVectorRow(title: "用户加速度", unit: "G", values: value.userAcceleration)
                    SensorVectorRow(title: "陀螺仪角速度", unit: "rad/s", values: value.rotationRate)
                } else {
                    Text(model.message ?? "正在等待第一帧传感器数据…")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                HeaderLabel("运动传感器", symbol: "waveform.path.ecg")
            } footer: {
                Text("用户加速度已经由 Core Motion 扣除重力分量。数值会随设备方向和运动状态变化。")
            }

            Section {
                if let value = snapshot {
                    SensorVectorRow(title: "磁场强度", unit: "μT", values: value.magneticField)
                    LabeledContent("校准状态", value: value.magneticAccuracy)
                } else {
                    Text("磁力计数据将在传感器连接后显示。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            } header: {
                HeaderLabel("磁力计", symbol: "safari")
            } footer: {
                Text("磁场读数可能受到磁吸配件、扬声器和周围金属物体干扰。")
            }

            if let message = model.message {
                Section {
                    Label(message, systemImage: "exclamationmark.triangle")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("实时传感器")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    @ViewBuilder
    private func angleValue(_ title: String, value: Double?) -> some View {
        VStack(spacing: 5) {
            Text(value.map { String(format: "%+.1f°", $0) } ?? "—")
                .font(.system(.title3, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .contentTransition(.numericText())
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

private struct SensorVectorRow: View {
    let title: String
    let unit: String
    let values: (x: Double, y: Double, z: Double)

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.subheadline.weight(.medium))
            HStack(spacing: 8) {
                component("X", value: values.x)
                component("Y", value: values.y)
                component("Z", value: values.z)
            }
        }
        .padding(.vertical, 3)
    }

    private func component(_ axis: String, value: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(axis)
                .font(.caption2.weight(.medium))
                .foregroundStyle(.secondary)
            Text(String(format: "%+.3f", value))
                .font(.system(.footnote, design: .rounded, weight: .semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.72)
            Text(unit)
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(9)
        .background(
            Color(uiColor: .tertiarySystemGroupedBackground),
            in: RoundedRectangle(cornerRadius: 11, style: .continuous)
        )
    }
}

// MARK: - Screen and touch diagnostics

private struct ScreenDiagnosticsToolView: View {
    @State private var lastTouch: CGPoint?
    @State private var touchCount = 0
    @State private var isShowingColorTest = false

    private var screen: UIScreen { UIScreen.main }

    var body: some View {
        List {
            Section {
                LabeledContent(
                    "原生分辨率",
                    value: "\(Int(screen.nativeBounds.width)) × \(Int(screen.nativeBounds.height)) px"
                )
                LabeledContent(
                    "逻辑尺寸",
                    value: "\(Int(screen.bounds.width)) × \(Int(screen.bounds.height)) pt"
                )
                LabeledContent("屏幕缩放", value: String(format: "%.2f×", screen.nativeScale))
                LabeledContent("最大支持刷新率", value: "\(screen.maximumFramesPerSecond) Hz")
            } header: {
                HeaderLabel("显示参数", symbol: "display")
            } footer: {
                Text("刷新率显示屏幕向系统报告的最大支持值，不代表本页面正在测量实际每一帧的刷新频率。")
            }

            Section {
                VStack(alignment: .leading, spacing: 10) {
                    Text("在下方区域轻触或滑动，观察触点是否连续跟随手指。")
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    GeometryReader { proxy in
                        ZStack(alignment: .topLeading) {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(Color(uiColor: .tertiarySystemGroupedBackground))
                            Path { path in
                                path.move(to: CGPoint(x: proxy.size.width / 2, y: 0))
                                path.addLine(to: CGPoint(x: proxy.size.width / 2, y: proxy.size.height))
                                path.move(to: CGPoint(x: 0, y: proxy.size.height / 2))
                                path.addLine(to: CGPoint(x: proxy.size.width, y: proxy.size.height / 2))
                            }
                            .stroke(Color.secondary.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [5, 5]))

                            if let lastTouch {
                                Circle()
                                    .fill(Color.accentColor.opacity(0.18))
                                    .frame(width: 42, height: 42)
                                    .overlay {
                                        Circle().stroke(Color.accentColor, lineWidth: 2)
                                    }
                                    .position(lastTouch)
                            } else {
                                Text("触控测试区域")
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.secondary)
                                    .frame(width: proxy.size.width, height: proxy.size.height)
                            }
                        }
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { value in lastTouch = value.location }
                                .onEnded { _ in touchCount += 1 }
                        )
                    }
                    .frame(height: 210)

                    HStack {
                        Label("完成触控 \(touchCount) 次", systemImage: "hand.tap")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        Button("清除") {
                            lastTouch = nil
                            touchCount = 0
                        }
                        .font(.caption.weight(.semibold))
                    }
                }
                .padding(.vertical, 4)
            } header: {
                HeaderLabel("触控响应检查", symbol: "hand.tap")
            } footer: {
                Text("这是应用内触控区域检查，可用于观察明显的触控断点；它不是专业触控采样率或屏幕硬件诊断。")
            }

            Section {
                Button {
                    isShowingColorTest = true
                } label: {
                    Label("打开纯色显示测试", systemImage: "circle.lefthalf.filled")
                }
            } header: {
                HeaderLabel("显示颜色检查", symbol: "paintpalette")
            } footer: {
                Text("依次显示常见纯色画面，方便肉眼检查明显的坏点、色彩异常或残影。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("屏幕与触控检测")
        .navigationBarTitleDisplayMode(.inline)
        .fullScreenCover(isPresented: $isShowingColorTest) {
            ScreenColorTestView()
        }
    }
}

private struct ScreenColorTestView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var index = 0

    private let patterns: [(title: String, color: Color)] = [
        ("白色", .white),
        ("黑色", .black),
        ("红色", .red),
        ("绿色", .green),
        ("蓝色", .blue),
        ("黄色", .yellow),
        ("青色", .cyan),
        ("洋红", Color(red: 1, green: 0, blue: 1))
    ]

    var body: some View {
        ZStack {
            patterns[index].color.ignoresSafeArea()

            VStack(spacing: 12) {
                HStack {
                    Text("显示测试 · \(patterns[index].title)")
                        .font(.subheadline.weight(.semibold))
                    Spacer()
                    Button("退出") { dismiss() }
                        .font(.subheadline.weight(.semibold))
                }
                .padding(12)
                .background(.ultraThinMaterial, in: Capsule())

                Spacer()

                Text("轻点屏幕切换颜色")
                    .font(.footnote.weight(.medium))
                    .padding(.horizontal, 13)
                    .padding(.vertical, 8)
                    .background(.ultraThinMaterial, in: Capsule())

                HStack {
                    Button {
                        index = (index - 1 + patterns.count) % patterns.count
                    } label: {
                        Label("上一个", systemImage: "chevron.left")
                    }
                    Spacer()
                    Button {
                        index = (index + 1) % patterns.count
                    } label: {
                        Label("下一个", systemImage: "chevron.right")
                    }
                }
                .font(.subheadline.weight(.semibold))
                .padding(12)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 12)
        }
        .foregroundStyle(.primary)
        .contentShape(Rectangle())
        .onTapGesture {
            index = (index + 1) % patterns.count
        }
    }
}
