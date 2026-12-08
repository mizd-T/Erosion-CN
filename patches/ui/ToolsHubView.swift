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

// MARK: - Decibel meter

@MainActor
private final class DecibelMeterModel: ObservableObject {
    @Published private(set) var levelDBFS: Double = -60
    @Published private(set) var peakDBFS: Double = -60
    @Published private(set) var isRunning = false
    @Published private(set) var message: String?
    private let engine = AVAudioEngine()
    private var tapInstalled = false

    func start() {
        guard !isRunning else { return }
        message = nil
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
            guard format.channelCount > 0, format.sampleRate > 0 else {
                message = "当前没有可用的麦克风输入格式。"
                try? session.setActive(false, options: .notifyOthersOnDeactivation)
                return
            }

            if tapInstalled {
                input.removeTap(onBus: 0)
                tapInstalled = false
            }
            input.installTap(onBus: 0, bufferSize: 2048, format: format) { [weak self] buffer, _ in
                guard let channel = buffer.floatChannelData?[0] else { return }
                let count = Int(buffer.frameLength)
                guard count > 0 else { return }

                var sum: Double = 0
                var peak: Double = 0
                for index in 0..<count {
                    let sample = Double(channel[index])
                    guard sample.isFinite else { continue }
                    sum += sample * sample
                    peak = max(peak, abs(sample))
                }
                let rms = sqrt(sum / Double(count))
                let db = max(-60, min(0, 20 * log10(max(rms, 0.000001))))
                let peakDB = max(-60, min(0, 20 * log10(max(peak, 0.000001))))

                DispatchQueue.main.async {
                    guard let self, self.isRunning else { return }
                    self.levelDBFS = db.isFinite ? db : -60
                    self.peakDBFS = max(self.peakDBFS - 0.5, peakDB.isFinite ? peakDB : -60)
                }
            }
            tapInstalled = true
            engine.prepare()
            try engine.start()
            isRunning = true
        } catch {
            stop()
            message = "无法启动麦克风：\(error.localizedDescription)"
        }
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
        levelDBFS = -60
        peakDBFS = -60
    }

    deinit {
        if engine.isRunning { engine.stop() }
    }
}


private struct DecibelMeterView: View {
    @StateObject private var model = DecibelMeterModel()

    private var levelPercent: Double {
        min(100, max(0, (model.levelDBFS + 60) / 60 * 100))
    }

    private var peakPercent: Double {
        min(100, max(0, (model.peakDBFS + 60) / 60 * 100))
    }

    private var meterProgress: Double {
        levelPercent / 100
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 18) {
                    VStack(spacing: 5) {
                        Text(String(format: "%.0f%%", levelPercent))
                            .font(.system(size: 54, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text("相对音量")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 16)

                    ProgressView(value: meterProgress)
                        .tint(.blue)
                        .scaleEffect(x: 1, y: 1.8, anchor: .center)

                    HStack {
                        Text("安静")
                        Spacer()
                        Text("峰值 \(Int(peakPercent.rounded()))%")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                        Spacer()
                        Text("响亮")
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)

                    Button {
                        model.isRunning ? model.stop() : model.start()
                    } label: {
                        Label(model.isRunning ? "停止测量" : "开始测量",
                              systemImage: model.isRunning ? "stop.fill" : "mic.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .padding(.top, 4)

                    if let message = model.message {
                        Text(message)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(.vertical, 8)
            } header: {
                Text("实时音量")
            } footer: {
                Text("仅在开始测量后启用麦克风。界面显示 0–100 的相对音量刻度，受麦克风增益和设备型号影响，不等同于经过校准的环境声压 dBA。音频只在本机实时分析，不保存录音。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("分贝仪")
        .navigationBarTitleDisplayMode(.inline)
        .onDisappear { model.stop() }
    }
}

// MARK: - Altimeter

@MainActor
private final class AltimeterToolModel: ObservableObject {
    @Published private(set) var relativeAltitude: Double = 0
    @Published private(set) var pressureHPA: Double?
    @Published private(set) var isRunning = false
    @Published private(set) var message: String?
    private let altimeter = CMAltimeter()
    private var activeSessionID: UUID?

    func start() {
        guard !isRunning else { return }
        guard CMAltimeter.isRelativeAltitudeAvailable() else {
            message = "此设备暂不支持气压高度测量。"
            return
        }

        switch CMAltimeter.authorizationStatus() {
        case .denied:
            message = "运动与健身权限已关闭。请前往系统设置，允许 MicroHub 访问运动与健身数据。"
            return
        case .restricted:
            message = "此设备上的运动与健身访问受到限制，无法读取气压计。"
            return
        case .notDetermined, .authorized:
            break
        @unknown default:
            message = "无法确认运动传感器权限状态。"
            return
        }

        message = nil
        isRunning = true
        let sessionID = UUID()
        activeSessionID = sessionID

        altimeter.startRelativeAltitudeUpdates(to: .main) { [weak self] data, error in
            Task { @MainActor in
                guard let self,
                      self.activeSessionID == sessionID,
                      self.isRunning else { return }

                if let error {
                    self.stop()
                    self.message = "读取气压计失败：\(error.localizedDescription)"
                    return
                }

                guard let data else {
                    self.message = "传感器暂未返回数据，请稍后重试。"
                    return
                }

                let altitude = data.relativeAltitude.doubleValue
                let pressure = data.pressure.doubleValue * 10.0
                guard altitude.isFinite, pressure.isFinite, pressure > 0 else {
                    self.message = "传感器返回了无效数据，正在等待下一次读数。"
                    return
                }

                self.relativeAltitude = altitude
                self.pressureHPA = pressure
                self.message = nil
            }
        }
    }

    func stop() {
        activeSessionID = nil
        altimeter.stopRelativeAltitudeUpdates()
        isRunning = false
    }

    deinit { altimeter.stopRelativeAltitudeUpdates() }
}


private struct AltimeterToolView: View {
    @StateObject private var model = AltimeterToolModel()

    var body: some View {
        List {
            Section {
                VStack(spacing: 8) {
                    Image(systemName: "mountain.2.fill")
                        .font(.system(size: 34, weight: .regular))
                        .foregroundStyle(.tint)
                        .padding(.bottom, 6)
                    Text(String(format: "%+.1f m", model.relativeAltitude))
                        .font(.system(size: 42, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("相对高度")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 20)
            } header: {
                Text("气压高度")
            } footer: {
                Text("相对高度以打开测量时的位置为零点，显示之后的高度变化，不是 GPS 海拔绝对值。")
            }

            Section("气压") {
                LabeledContent("当前气压", value: model.pressureHPA.map { String(format: "%.1f hPa", $0) } ?? "等待数据")
                LabeledContent("传感器状态", value: model.isRunning ? "正在测量" : "已停止")
            }

            Section {
                Button {
                    model.isRunning ? model.stop() : model.start()
                } label: {
                    Label(model.isRunning ? "停止测量" : "开始测量",
                          systemImage: model.isRunning ? "pause.fill" : "play.fill")
                }
                if let message = model.message {
                    Text(message)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.insetGrouped)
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
        List {
            Section {
                VStack(spacing: 16) {
                    Text(String(format: "%.2f G", model.totalG))
                        .font(.system(size: 52, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .frame(maxWidth: .infinity)
                        .padding(.top, 16)

                    Gauge(value: min(4, max(0, model.totalG)), in: 0...4) {
                        Text("运动加速度")
                    } currentValueLabel: {
                        Text(String(format: "%.2f", model.totalG))
                            .monospacedDigit()
                    }
                    .gaugeStyle(.linearCapacity)

                    Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 10) {
                        GridRow {
                            Text("X 轴").foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%+.2f G", model.xG)).monospacedDigit()
                        }
                        GridRow {
                            Text("Y 轴").foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%+.2f G", model.yG)).monospacedDigit()
                        }
                        GridRow {
                            Text("Z 轴").foregroundStyle(.secondary)
                            Spacer()
                            Text(String(format: "%+.2f G", model.zG)).monospacedDigit()
                        }
                    }
                    .font(.body)
                    .padding(.vertical, 6)
                }
            } header: {
                Text("实时加速度")
            } footer: {
                Text("已扣除重力，仅显示设备自身的运动加速度。手机静止平放时应接近 0 G；轻微传感器噪声会经过滤波处理。")
            }

            if !model.isAvailable {
                Section {
                    ContentUnavailableView("传感器不可用", systemImage: "gyroscope",
                                           description: Text("当前设备或系统未提供设备运动数据。"))
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("G 值计")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }
}

// MARK: - Level

private struct LevelToolView: View {
    @StateObject private var model = MotionToolsModel()

    private var rollText: String { String(format: "%+.1f°", model.rollDegrees) }
    private var pitchText: String { String(format: "%+.1f°", model.pitchDegrees) }

    var body: some View {
        List {
            Section {
                VStack(spacing: 20) {
                    ZStack {
                        Circle()
                            .stroke(Color.secondary.opacity(0.25), lineWidth: 1)
                            .frame(width: 230, height: 230)
                        Circle()
                            .stroke(Color.secondary.opacity(0.18), style: StrokeStyle(lineWidth: 1, dash: [4, 5]))
                            .frame(width: 150, height: 150)
                        Rectangle()
                            .fill(Color.secondary.opacity(0.25))
                            .frame(width: 1, height: 230)
                        Rectangle()
                            .fill(Color.secondary.opacity(0.25))
                            .frame(width: 230, height: 1)
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 16, height: 16)
                            .offset(
                                x: CGFloat(max(-1, min(1, model.rollDegrees / 45))) * 88,
                                y: CGFloat(max(-1, min(1, model.pitchDegrees / 45))) * 88
                            )
                        Image(systemName: "iphone")
                            .font(.system(size: 24, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)

                    HStack(spacing: 0) {
                        angleValue(title: "左右倾斜", value: rollText)
                        Divider().frame(height: 42)
                        angleValue(title: "前后倾斜", value: pitchText)
                    }
                }
                .padding(.bottom, 12)
            } header: {
                Text("水平状态")
            } footer: {
                Text("将 iPhone 放在平整表面上，两个角度都接近 0° 时表示水平。")
            }

            if !model.isAvailable {
                Section {
                    ContentUnavailableView("传感器不可用", systemImage: "level",
                                           description: Text("当前设备或系统未提供设备运动数据。"))
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("水平仪")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }

    private func angleValue(title: String, value: String) -> some View {
        VStack(spacing: 4) {
            Text(value)
                .font(.system(.title2, design: .rounded, weight: .semibold))
                .monospacedDigit()
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Compass

@MainActor
private final class CompassToolModel: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published private(set) var heading: Double = 0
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

    func stop() {
        manager.stopUpdatingHeading()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateHeading newHeading: CLHeading) {
        let value = newHeading.trueHeading >= 0 ? newHeading.trueHeading : newHeading.magneticHeading
        heading = value.truncatingRemainder(dividingBy: 360)
    }

    deinit { manager.stopUpdatingHeading() }
}

private struct CompassToolView: View {
    @StateObject private var model = CompassToolModel()

    private var direction: String {
        let labels = ["北", "东北", "东", "东南", "南", "西南", "西", "西北"]
        let index = Int((model.heading / 45).rounded()) % 8
        return labels[index]
    }

    var body: some View {
        List {
            Section {
                VStack(spacing: 18) {
                    ZStack {
                        Circle()
                            .stroke(Color.secondary.opacity(0.22), lineWidth: 1)
                        ForEach(0..<4, id: \.self) { index in
                            Rectangle()
                                .fill(Color.secondary.opacity(0.35))
                                .frame(width: 1, height: 12)
                                .offset(y: -112)
                                .rotationEffect(.degrees(Double(index) * 90))
                        }
                        VStack(spacing: 3) {
                            Text("N")
                                .font(.headline.weight(.bold))
                                .foregroundStyle(.red)
                            Spacer()
                            Text("S")
                                .font(.headline)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.vertical, 12)
                        .frame(height: 220)
                        Image(systemName: "location.north.fill")
                            .font(.system(size: 25, weight: .medium))
                            .foregroundStyle(.blue)
                            .rotationEffect(.degrees(model.heading))
                        Circle()
                            .fill(Color.blue)
                            .frame(width: 8, height: 8)
                    }
                    .frame(width: 230, height: 230)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 12)

                    VStack(spacing: 4) {
                        Text(String(format: "%.0f°", model.heading))
                            .font(.system(size: 44, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .contentTransition(.numericText())
                        Text(direction)
                            .font(.headline)
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.bottom, 16)
            } header: {
                Text("当前方位")
            } footer: {
                Text("指南针使用设备磁力计。远离磁性物体，并缓慢转动 iPhone，以获得更稳定的读数。")
            }

            if !model.isAvailable {
                Section {
                    ContentUnavailableView("指南针不可用", systemImage: "safari",
                                           description: Text("当前设备未提供磁方位传感器。"))
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("指南针")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { model.start() }
        .onDisappear { model.stop() }
    }
}
