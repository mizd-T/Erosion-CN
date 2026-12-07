import SwiftUI
import PhotosUI
import ImageIO
import CoreGraphics
import UniformTypeIdentifiers
import CryptoKit
import Darwin

struct LaunchArtworkApplication: Identifiable, Hashable {
    let bundleID: String
    let name: String
    let containerPath: String
    var id: String { bundleID }
    var snapshotDirectory: URL {
        URL(fileURLWithPath: containerPath, isDirectory: true)
            .appendingPathComponent("Library/SplashBoard/Snapshots/\(bundleID) - {DEFAULT GROUP}", isDirectory: true)
    }
}

private struct LaunchArtworkSavedFile: Codable {
    let original: Data
    let originalSHA256: String
    var expectedCurrentSHA256: String
    let mode: UInt16
}

private struct LaunchArtworkRecord: Codable {
    let version: Int
    let bundleID: String
    let containerToken: String
    var files: [String: LaunchArtworkSavedFile]
}

private enum LaunchArtworkImageProcessor {
    static let maximumPhotoSize = 32 * 1024 * 1024

    static func dimensions(_ data: Data) throws -> (width: Int, height: Int) {
        if data.count >= 48, data.prefix(8) == Data([0x41, 0x41, 0x50, 0x4c, 0x0d, 0x0a, 0x1a, 0x0a]),
           data[12..<16] == Data("HEAD".utf8) {
            func word(_ offset: Int) -> Int {
                data[offset..<(offset + 4)].enumerated().reduce(0) { $0 | Int($1.element) << ($1.offset * 8) }
            }
            let width = word(40), height = word(44)
            guard width > 0, height > 0, width <= 4096, height <= 4096 else { throw invalid }
            return (width, height)
        }
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width <= 4096, height <= 4096 else { throw invalid }
        return (width, height)
    }

    static func render(_ photo: Data, width: Int, height: Int) throws -> Data {
        guard !photo.isEmpty, photo.count <= maximumPhotoSize,
              width > 0, height > 0, width <= 4096, height <= 4096,
              let source = CGImageSourceCreateWithData(photo as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let sourceWidth = properties[kCGImagePropertyPixelWidth] as? Int,
              let sourceHeight = properties[kCGImagePropertyPixelHeight] as? Int,
              sourceWidth > 0, sourceHeight > 0,
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceThumbnailMaxPixelSize: max(width, height),
                kCGImageSourceShouldCacheImmediately: true
              ] as CFDictionary),
              let colorSpace = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8,
                                      bytesPerRow: width * 4, space: colorSpace,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw invalid }
        context.setFillColor(CGColor(gray: 0, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let scale = max(CGFloat(width) / CGFloat(image.width), CGFloat(height) / CGFloat(image.height))
        let drawWidth = CGFloat(image.width) * scale
        let drawHeight = CGFloat(image.height) * scale
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (CGFloat(width) - drawWidth) / 2,
                                       y: (CGFloat(height) - drawHeight) / 2,
                                       width: drawWidth, height: drawHeight))
        guard let result = context.makeImage() else { throw invalid }
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, UTType.png.identifier as CFString, 1, nil) else { throw invalid }
        CGImageDestinationAddImage(destination, result, nil)
        guard CGImageDestinationFinalize(destination) else { throw invalid }
        return output as Data
    }

    static func preview(_ data: Data) -> UIImage? {
        if let image = UIImage(data: data) { return image }
        guard let source = CGImageSourceCreateWithData(data as CFData, [kCGImageSourceShouldCache: false] as CFDictionary),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceThumbnailMaxPixelSize: 900
              ] as CFDictionary) else { return nil }
        return UIImage(cgImage: image)
    }

    private static var invalid: NSError {
        NSError(domain: "Erosion.LaunchArtwork", code: 1, userInfo: [NSLocalizedDescriptionKey: L("图片格式或尺寸无效，请选择其他图片。")])
    }
}

private enum LaunchArtworkService {
    private static let applicationRoot = "/var/mobile/Containers/Data/Application"
    private static let storageRoot = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("Erosion/LaunchArtwork", isDirectory: true)

    static func applications() -> [LaunchArtworkApplication] {
        let paths = CSStoreEngine.shared.containerPaths(forRoot: applicationRoot) ?? fsHandlers.getDirPaths(applicationRoot)
        var result: [LaunchArtworkApplication] = []
        for path in paths {
            let bundleID = CSStoreEngine.shared.bundleID(forContainerPath: path, allowDiscovery: true)
            guard let bundleID, bundleID.contains("."), bundleID.utf8.count <= 255 else { continue }
            let wasActive = wq.hasActiveAccess(path: path)
            let grant = wq.grantAccess(path: path, requireWrite: false)
            if grant.0 {
                let app = LaunchArtworkApplication(
                    bundleID: bundleID,
                    name: CSStoreEngine.shared.localizedName(forBundleID: bundleID) ?? bundleID,
                    containerPath: path
                )
                if validSnapshotDirectory(app), let names = try? FileManager.default.contentsOfDirectory(atPath: app.snapshotDirectory.path),
                   names.contains(where: validFilename) {
                    result.append(app)
                }
            }
            if grant.0 && !wasActive { wq.releaseAccess(path: path) }
        }
        return result.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func preview(for app: LaunchArtworkApplication) async throws -> Data? {
        try await FileSafetyGuard.withWriteAccess(for: app.snapshotDirectory) {
            guard validSnapshotDirectory(app) else { throw changed }
            for name in try names(in: app.snapshotDirectory) {
                if let data = try readFile(app.snapshotDirectory.appendingPathComponent(name)) { return data }
            }
            return nil
        }
    }

    static func apply(_ photo: Data, to app: LaunchArtworkApplication) async throws -> Int {
        guard photo.count <= LaunchArtworkImageProcessor.maximumPhotoSize else { throw changed }
        return try await FileSafetyGuard.withWriteAccess(for: app.snapshotDirectory) {
            guard validSnapshotDirectory(app) else { throw changed }
            let directory = app.snapshotDirectory
            let files = try names(in: directory)
            guard !files.isEmpty, files.count <= 16 else {
                throw NSError(domain: "Erosion.LaunchArtwork", code: 2, userInfo: [NSLocalizedDescriptionKey: L("没有找到该应用的启动快照。请先打开目标应用一次，再返回 Erosion 重新扫描。")])
            }

            var record = try loadRecord(app) ?? LaunchArtworkRecord(
                version: 1, bundleID: app.bundleID,
                containerToken: URL(fileURLWithPath: app.containerPath).lastPathComponent, files: [:]
            )
            guard record.containerToken == URL(fileURLWithPath: app.containerPath).lastPathComponent else { throw changed }

            var before: [String: Data] = [:]
            var modes: [String: UInt16] = [:]
            var replacements: [String: Data] = [:]
            var total = 0
            for name in files {
                let url = directory.appendingPathComponent(name)
                guard let original = try readFile(url), let mode = fileMode(url) else { throw changed }
                total += original.count
                guard total <= 64 * 1024 * 1024 else { throw changed }
                let size = try LaunchArtworkImageProcessor.dimensions(original)
                let replacement = try LaunchArtworkImageProcessor.render(photo, width: size.width, height: size.height)
                before[name] = original
                modes[name] = mode
                replacements[name] = replacement
                if record.files[name] == nil {
                    record.files[name] = LaunchArtworkSavedFile(
                        original: original, originalSHA256: digest(original),
                        expectedCurrentSHA256: digest(original), mode: mode
                    )
                }
                record.files[name]?.expectedCurrentSHA256 = digest(replacement)
            }
            try saveRecord(record, for: app)

            var written: [String] = []
            do {
                for name in files {
                    guard let replacement = replacements[name], let original = before[name] else { throw changed }
                    written.append(name)
                    try atomicReplace(directory.appendingPathComponent(name), data: replacement, mode: modes[name] ?? 0o600, expectedCurrent: original)
                }
                return written.count
            } catch {
                var rollbackSucceeded = true
                for name in written.reversed() {
                    do {
                        guard let current = try readFile(directory.appendingPathComponent(name)),
                              let backup = record.files[name] else { continue }
                        try atomicReplace(directory.appendingPathComponent(name), data: backup.original, mode: backup.mode, expectedCurrent: current)
                        record.files[name]?.expectedCurrentSHA256 = backup.originalSHA256
                    } catch {
                        rollbackSucceeded = false
                    }
                }
                try? saveRecord(record, for: app)
                if !rollbackSucceeded {
                    throw NSError(domain: "Erosion.LaunchArtwork", code: 3, userInfo: [NSLocalizedDescriptionKey: L("启动图写入失败，部分文件无法自动回滚。原图备份已保留，请勿卸载 Erosion。")])
                }
                throw error
            }
        }
    }

    static func restore(_ app: LaunchArtworkApplication) async throws -> (restored: Int, skipped: Int) {
        try await FileSafetyGuard.withWriteAccess(for: app.snapshotDirectory) {
            guard validSnapshotDirectory(app), var record = try loadRecord(app),
                  record.containerToken == URL(fileURLWithPath: app.containerPath).lastPathComponent else { throw changed }
            var restored = 0
            var skipped = 0
            for (name, backup) in record.files {
                let url = app.snapshotDirectory.appendingPathComponent(name)
                guard let current = try readFile(url), digest(current) == backup.expectedCurrentSHA256 else {
                    skipped += 1
                    continue
                }
                try atomicReplace(url, data: backup.original, mode: backup.mode, expectedCurrent: current)
                record.files[name]?.expectedCurrentSHA256 = backup.originalSHA256
                restored += 1
            }
            try saveRecord(record, for: app)
            return (restored, skipped)
        }
    }

    private static func validSnapshotDirectory(_ app: LaunchArtworkApplication) -> Bool {
        var path = app.containerPath
        for component in ["", "Library", "SplashBoard", "Snapshots", "\(app.bundleID) - {DEFAULT GROUP}"] where !component.isEmpty {
            path = URL(fileURLWithPath: path).appendingPathComponent(component).path
            var info = stat()
            guard lstat(path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR else { return false }
        }
        return true
    }

    private static func validFilename(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.contains("/") && !name.contains("\\") &&
        ["ktx", "png", "jpg", "jpeg"].contains((name as NSString).pathExtension.lowercased())
    }

    private static func names(in directory: URL) throws -> [String] {
        let all = try FileManager.default.contentsOfDirectory(atPath: directory.path)
        let result = all.filter(validFilename)
        guard result.count <= 16 else { throw changed }
        return result.sorted()
    }

    private static func readFile(_ url: URL) throws -> Data? {
        var before = stat()
        guard lstat(url.path, &before) == 0 else {
            if errno == ENOENT { return nil }
            throw fileError()
        }
        guard (before.st_mode & S_IFMT) == S_IFREG, before.st_size >= 0, before.st_size <= 20 * 1024 * 1024 else { throw changed }
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { throw fileError() }
        defer { close(fd) }
        var opened = stat()
        guard fstat(fd, &opened) == 0, opened.st_ino == before.st_ino, opened.st_dev == before.st_dev else { throw changed }
        var data = Data(count: Int(opened.st_size))
        try data.withUnsafeMutableBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let count = Darwin.read(fd, bytes.baseAddress!.advanced(by: offset), bytes.count - offset)
                if count < 0, errno == EINTR { continue }
                guard count > 0 else { throw fileError() }
                offset += count
            }
        }
        var after = stat()
        guard fstat(fd, &after) == 0, after.st_ino == opened.st_ino, after.st_size == opened.st_size,
              after.st_mtimespec.tv_sec == opened.st_mtimespec.tv_sec,
              after.st_mtimespec.tv_nsec == opened.st_mtimespec.tv_nsec else { throw changed }
        return data
    }

    private static func fileMode(_ url: URL) -> UInt16? {
        var info = stat()
        guard lstat(url.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFREG else { return nil }
        return UInt16(info.st_mode & 0o777)
    }

    private static func atomicReplace(_ url: URL, data: Data, mode: UInt16, expectedCurrent: Data) throws {
        guard let live = try readFile(url), live == expectedCurrent else { throw changed }
        let temporary = url.deletingLastPathComponent().appendingPathComponent(".erosion-launch-\(UUID().uuidString)")
        let fd = open(temporary.path, O_WRONLY | O_CREAT | O_EXCL | O_NOFOLLOW | O_CLOEXEC, 0o600)
        guard fd >= 0 else { throw fileError() }
        var renamed = false
        defer {
            close(fd)
            if !renamed { _ = unlink(temporary.path) }
        }
        try data.withUnsafeBytes { bytes in
            var offset = 0
            while offset < bytes.count {
                let count = Darwin.write(fd, bytes.baseAddress!.advanced(by: offset), bytes.count - offset)
                if count < 0, errno == EINTR { continue }
                guard count > 0 else { throw fileError() }
                offset += count
            }
        }
        guard fchmod(fd, mode_t(mode)) == 0, fsync(fd) == 0 else { throw fileError() }
        guard let stillCurrent = try readFile(url), stillCurrent == expectedCurrent,
              rename(temporary.path, url.path) == 0 else { throw changed }
        renamed = true
        guard try readFile(url) == data else { throw changed }
    }

    private static func loadRecord(_ app: LaunchArtworkApplication) throws -> LaunchArtworkRecord? {
        let url = recordURL(app)
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        let data = try Data(contentsOf: url)
        guard data.count <= 80 * 1024 * 1024,
              let record = try? PropertyListDecoder().decode(LaunchArtworkRecord.self, from: data),
              record.version == 1, record.bundleID == app.bundleID, record.files.count <= 16,
              record.files.allSatisfy({ validFilename($0.key) && $0.value.original.count <= 20 * 1024 * 1024 &&
                  digest($0.value.original) == $0.value.originalSHA256 }) else { throw changed }
        return record
    }

    private static func saveRecord(_ record: LaunchArtworkRecord, for app: LaunchArtworkApplication) throws {
        try FileManager.default.createDirectory(at: storageRoot, withIntermediateDirectories: true)
        var url = recordURL(app)
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        let data = try encoder.encode(record)
        try data.write(to: url, options: .atomic)
        guard try Data(contentsOf: url) == data else { throw changed }
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try? url.setResourceValues(values)
    }

    private static func recordURL(_ app: LaunchArtworkApplication) -> URL {
        storageRoot.appendingPathComponent(app.bundleID).appendingPathExtension("plist")
    }

    private static func digest(_ data: Data) -> String {
        SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }

    private static var changed: NSError {
        NSError(domain: "Erosion.LaunchArtwork", code: 20, userInfo: [NSLocalizedDescriptionKey: L("启动图文件或目录已变化，请重新读取后再操作。")])
    }

    private static func fileError() -> NSError {
        NSError(domain: NSPOSIXErrorDomain, code: Int(errno), userInfo: [NSLocalizedDescriptionKey: String(cString: strerror(errno))])
    }
}

struct LaunchArtworkView: View {
    @State private var applications: [LaunchArtworkApplication] = []
    @State private var isLoading = false
    @State private var status: String?

    var body: some View {
        List {
            Section {
                Label("为已安装应用更换 SplashBoard 启动图", systemImage: "photo.on.rectangle.angled")
                    .font(.headline)
                Text("选择应用后导入图片。Erosion 会先备份原始启动快照，再按每张快照的像素尺寸生成替换图；恢复时只还原与最近一次写入匹配的文件。")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            Section {
                if isLoading {
                    HStack { ProgressView(); Text("正在扫描应用启动快照…").foregroundStyle(.secondary) }
                } else if applications.isEmpty {
                    ContentUnavailableView("没有发现可编辑的启动图", systemImage: "app.dashed", description: Text("当前系统可能没有开放应用容器读取权限，或应用尚未生成 SplashBoard 快照。"))
                        .listRowBackground(Color.clear)
                } else {
                    ForEach(applications) { app in
                        NavigationLink {
                            LaunchArtworkEditorView(app: app)
                        } label: {
                            VStack(alignment: .leading, spacing: 3) {
                                Text(app.name).font(.body.weight(.medium)).foregroundStyle(.primary)
                                Text(app.bundleID).font(.caption).foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            } header: {
                Text("已安装应用")
            }

            if let status {
                Section { Text(status).font(.footnote).foregroundStyle(.secondary) }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("应用启动图")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { reload() } label: { Image(systemName: "arrow.clockwise") }
                    .disabled(isLoading)
                    .accessibilityLabel("重新扫描")
            }
        }
        .onAppear { reload() }
    }

    private func reload() {
        guard !isLoading else { return }
        isLoading = true
        DispatchQueue.main.async {
            // Container permission prompts and worse_query access are coordinated on the main thread.
            let found = LaunchArtworkService.applications()
            applications = found
            isLoading = false
            status = found.isEmpty ? L("若目标应用尚未启动过，请先打开它一次，再返回此处重新扫描。") : nil
        }
    }
}

struct LaunchArtworkEditorView: View {
    let app: LaunchArtworkApplication
    @State private var preview: UIImage?
    @State private var selectedPhoto: PhotosPickerItem?
    @State private var photoData: Data?
    @State private var isWorking = false
    @State private var message = ""
    @State private var showMessage = false

    var body: some View {
        List {
            Section {
                HStack(spacing: 14) {
                    Group {
                        if let preview {
                            Image(uiImage: preview).resizable().scaledToFill()
                        } else {
                            RoundedRectangle(cornerRadius: 14)
                                .fill(Color(uiColor: .tertiarySystemGroupedBackground))
                                .overlay(Image(systemName: "app").font(.largeTitle).foregroundStyle(.secondary))
                        }
                    }
                    .frame(width: 76, height: 76)
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
                    VStack(alignment: .leading, spacing: 4) {
                        Text(app.name).font(.headline)
                        Text(app.bundleID).font(.caption).foregroundStyle(.secondary)
                        Text("当前启动快照预览").font(.caption2).foregroundStyle(.tertiary)
                    }
                }
                .padding(.vertical, 4)
            }

            Section {
                PhotosPicker(selection: $selectedPhoto, matching: .images) {
                    Label("选择替换图片", systemImage: "photo")
                }
                if let photoData, let image = UIImage(data: photoData) {
                    Image(uiImage: image)
                        .resizable()
                        .scaledToFit()
                        .frame(maxHeight: 190)
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                Button {
                    applySelectedPhoto()
                } label: {
                    HStack {
                        Spacer()
                        if isWorking { ProgressView() }
                        Label("应用到启动图", systemImage: "checkmark.circle.fill")
                        Spacer()
                    }
                }
                .disabled(isWorking || photoData == nil)
            } header: {
                Text("自定义启动图")
            } footer: {
                Text("图片最大 32 MB。替换前会将原始文件保存到 Erosion 的本地备份目录。")
            }

            Section {
                Button(role: .destructive) {
                    restoreOriginals()
                } label: {
                    Label("恢复原始启动图", systemImage: "arrow.uturn.backward")
                }
                .disabled(isWorking)
            } footer: {
                Text("恢复时只覆盖与 Erosion 最近一次写入内容一致的文件；若系统已重新生成或其他工具修改了快照，会跳过该文件以避免覆盖外部变更。")
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("启动图设置")
        .navigationBarTitleDisplayMode(.inline)
        .task { loadPreview() }
        .onChange(of: selectedPhoto) { _, item in
            guard let item else { return }
            Task {
                do {
                    guard let data = try await item.loadTransferable(type: Data.self),
                          data.count <= LaunchArtworkImageProcessor.maximumPhotoSize else {
                        throw NSError(domain: "Erosion.LaunchArtwork", code: 21, userInfo: [NSLocalizedDescriptionKey: L("无法读取图片或图片超过 32 MB。")])
                    }
                    _ = try LaunchArtworkImageProcessor.dimensions(data)
                    photoData = data
                } catch {
                    message = error.localizedDescription
                    showMessage = true
                }
            }
        }
        .alert("应用启动图", isPresented: $showMessage) {
            Button("完成", role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    private func loadPreview() {
        isWorking = true
        Task {
            do {
                if let data = try await LaunchArtworkService.preview(for: app) {
                    preview = LaunchArtworkImageProcessor.preview(data)
                }
            } catch {
                message = error.localizedDescription
                showMessage = true
            }
            isWorking = false
        }
    }

    private func applySelectedPhoto() {
        guard let photoData, !isWorking else { return }
        isWorking = true
        Task {
            do {
                let count = try await LaunchArtworkService.apply(photoData, to: app)
                message = L("已替换 \(count) 个启动快照文件，并完成原图备份。请退出并重新打开目标应用查看效果。")
                preview = UIImage(data: photoData)
                self.photoData = nil
                Haptic.shared.notify(.success)
            } catch {
                message = error.localizedDescription
                Haptic.shared.notify(.error)
            }
            isWorking = false
            showMessage = true
        }
    }

    private func restoreOriginals() {
        guard !isWorking else { return }
        isWorking = true
        Task {
            do {
                let result = try await LaunchArtworkService.restore(app)
                message = L("已恢复 \(result.restored) 个启动快照文件；跳过 \(result.skipped) 个已变化或不存在的文件。")
                Haptic.shared.notify(.success)
            } catch {
                message = error.localizedDescription
                Haptic.shared.notify(.error)
            }
            isWorking = false
            showMessage = true
        }
    }
}
