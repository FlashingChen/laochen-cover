import AppKit
import Foundation

enum StorageError: LocalizedError {
    case unsupportedImageFile(String)

    var errorDescription: String? {
        switch self {
        case .unsupportedImageFile(let filename):
            return "「\(filename)」不是有效的图片文件，请选择 PNG、JPG、HEIC 或 WebP 图片。"
        }
    }
}

final class StorageService: Sendable {
    static let shared = StorageService()

    let baseDirectory: URL
    let referenceImagesDirectory: URL
    let historyDirectory: URL

    private let settingsURL: URL
    private let imagePresetsURL: URL
    private let promptPresetsURL: URL
    private let historyIndexURL: URL

    private init() {
        let fm = FileManager.default
        let appSupport = fm.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let preferredDirectory = appSupport.appendingPathComponent("laochen-cover", isDirectory: true)
        let legacyDirectory = appSupport.appendingPathComponent("CoverStudio", isDirectory: true)
        if !fm.fileExists(atPath: preferredDirectory.path), fm.fileExists(atPath: legacyDirectory.path) {
            self.baseDirectory = legacyDirectory
        } else {
            self.baseDirectory = preferredDirectory
        }
        self.referenceImagesDirectory = baseDirectory.appendingPathComponent("ReferenceImages", isDirectory: true)
        self.historyDirectory = baseDirectory.appendingPathComponent("History", isDirectory: true)
        self.settingsURL = baseDirectory.appendingPathComponent("config.json")
        self.imagePresetsURL = baseDirectory.appendingPathComponent("image_presets.json")
        self.promptPresetsURL = baseDirectory.appendingPathComponent("prompt_presets.json")
        self.historyIndexURL = baseDirectory.appendingPathComponent("history.json")

        ensureDirectories()
    }

    private func ensureDirectories() {
        let fm = FileManager.default
        try? fm.createDirectory(at: baseDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: referenceImagesDirectory, withIntermediateDirectories: true)
        try? fm.createDirectory(at: historyDirectory, withIntermediateDirectories: true)
    }

    private func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    private func makeDecoder() -> JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }

    // MARK: - Settings

    func loadSettings() -> AppSettings {
        guard let data = try? Data(contentsOf: settingsURL),
              let settings = try? makeDecoder().decode(AppSettings.self, from: data) else {
            return AppSettings()
        }
        return settings
    }

    func saveSettings(_ settings: AppSettings) throws {
        ensureDirectories()
        let data = try makeEncoder().encode(settings)
        try data.write(to: settingsURL, options: .atomic)
    }

    // MARK: - Reference Image Presets

    func loadReferenceImagePresets() -> [ReferenceImagePreset] {
        guard let data = try? Data(contentsOf: imagePresetsURL),
              let presets = try? makeDecoder().decode([ReferenceImagePreset].self, from: data) else {
            return []
        }
        return presets
    }

    func saveReferenceImagePresets(_ presets: [ReferenceImagePreset]) throws {
        ensureDirectories()
        let data = try makeEncoder().encode(presets)
        try data.write(to: imagePresetsURL, options: .atomic)
    }

    func importReferenceImage(from sourceURL: URL, name: String, makeDefault: Bool, existing: [ReferenceImagePreset]) throws -> (ReferenceImagePreset, [ReferenceImagePreset]) {
        ensureDirectories()
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: sourceURL.path, isDirectory: &isDir), !isDir.boolValue else {
            throw StorageError.unsupportedImageFile(sourceURL.lastPathComponent)
        }
        let rawData = try Data(contentsOf: sourceURL)
        guard Self.isValidImageData(rawData),
              let normalizedData = normalizeImageForStorage(rawData) else {
            throw StorageError.unsupportedImageFile(sourceURL.lastPathComponent)
        }
        let ext = normalizedData.isPNG ? "png" : "jpg"
        let id = UUID()
        let filename = "\(id.uuidString).\(ext)"
        let destURL = referenceImagesDirectory.appendingPathComponent(filename)
        try normalizedData.write(to: destURL, options: .atomic)

        var updated = existing
        let shouldBeDefault = makeDefault || updated.isEmpty
        if shouldBeDefault {
            for idx in updated.indices {
                updated[idx].isDefault = false
            }
        }
        let preset = ReferenceImagePreset(
            id: id,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? sourceURL.deletingPathExtension().lastPathComponent : name,
            filename: filename,
            isDefault: shouldBeDefault,
            createdAt: Date()
        )
        updated.insert(preset, at: 0)
        try saveReferenceImagePresets(updated)
        return (preset, updated)
    }

    func referenceImageURL(for preset: ReferenceImagePreset) -> URL {
        referenceImagesDirectory.appendingPathComponent(preset.filename)
    }

    func deleteReferenceImageFile(_ preset: ReferenceImagePreset) {
        let url = referenceImageURL(for: preset)
        try? FileManager.default.removeItem(at: url)
    }

    // MARK: - Prompt Presets

    func loadPromptPresets() -> [PromptPreset] {
        guard let data = try? Data(contentsOf: promptPresetsURL),
              let presets = try? makeDecoder().decode([PromptPreset].self, from: data),
              !presets.isEmpty else {
            let defaults = [PromptPreset.makeBuiltInDefault()]
            try? savePromptPresets(defaults)
            return defaults
        }
        return presets
    }

    func savePromptPresets(_ presets: [PromptPreset]) throws {
        ensureDirectories()
        let data = try makeEncoder().encode(presets)
        try data.write(to: promptPresetsURL, options: .atomic)
    }

    // MARK: - History

    func loadHistory() -> [GenerationRecord] {
        guard let data = try? Data(contentsOf: historyIndexURL),
              let records = try? makeDecoder().decode([GenerationRecord].self, from: data) else {
            return []
        }
        return records.sorted { $0.createdAt > $1.createdAt }
    }

    func saveHistory(_ records: [GenerationRecord]) throws {
        ensureDirectories()
        let data = try makeEncoder().encode(records)
        try data.write(to: historyIndexURL, options: .atomic)
    }

    func recordDirectory(for id: UUID) -> URL {
        historyDirectory.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    func saveHistoryImage(_ data: Data, recordId: UUID, filename: String) throws -> URL {
        let dir = recordDirectory(for: recordId)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let fileURL = dir.appendingPathComponent(filename)
        try data.write(to: fileURL, options: .atomic)
        return fileURL
    }

    func historyImageURL(recordId: UUID, filename: String?) -> URL? {
        guard let filename, !filename.isEmpty else { return nil }
        let url = recordDirectory(for: recordId).appendingPathComponent(filename)
        return FileManager.default.fileExists(atPath: url.path) ? url : nil
    }

    func deleteHistoryFiles(recordId: UUID) {
        let dir = recordDirectory(for: recordId)
        try? FileManager.default.removeItem(at: dir)
    }

    // MARK: - Data URI & Image Utilities

    func makeDataURI(from fileURL: URL) throws -> String {
        let data = try Data(contentsOf: fileURL)
        return try makeDataURI(from: data)
    }

    func makeDataURI(from rawData: Data) throws -> String {
        let prepared = normalizeImageForAPI(rawData)
        let mime = prepared.isPNG ? "image/png" : "image/jpeg"
        return "data:\(mime);base64,\(prepared.base64EncodedString())"
    }

    static func isValidImageFile(at url: URL) -> Bool {
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir),
              !isDir.boolValue,
              let data = try? Data(contentsOf: url) else {
            return false
        }
        return isValidImageData(data)
    }

    static func isValidImageData(_ data: Data) -> Bool {
        guard !data.isEmpty,
              let image = NSImage(data: data),
              image.isValid else {
            return false
        }
        let hasBitmap = image.representations.contains { $0.pixelsWide > 0 && $0.pixelsHigh > 0 }
        return hasBitmap || (image.size.width > 0 && image.size.height > 0)
    }

    private func normalizeImageForStorage(_ data: Data) -> Data? {
        if data.isJPEG || data.isPNG {
            guard Self.isValidImageData(data) else { return nil }
            return data
        }
        guard let image = NSImage(data: data),
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else {
            return nil
        }
        return bitmap.representation(using: .jpeg, properties: [.compressionFactor: 0.92])
    }

    private func normalizeImageForAPI(_ data: Data) -> Data {
        guard let image = NSImage(data: data) else {
            return data
        }
        let maxDim: CGFloat = 2400
        var targetSize = image.size
        if let rep = image.representations.first, rep.pixelsWide > 0, rep.pixelsHigh > 0 {
            targetSize = NSSize(width: rep.pixelsWide, height: rep.pixelsHigh)
        }
        let longest = max(targetSize.width, targetSize.height)
        if longest <= maxDim && (data.isPNG || data.isJPEG) && data.count <= 8 * 1024 * 1024 {
            return data
        }

        let scale = longest > maxDim ? (maxDim / longest) : 1.0
        let newWidth = max(1, Int((targetSize.width * scale).rounded()))
        let newHeight = max(1, Int((targetSize.height * scale).rounded()))

        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: newWidth,
            pixelsHigh: newHeight,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else {
            return data
        }

        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        image.draw(
            in: NSRect(x: 0, y: 0, width: newWidth, height: newHeight),
            from: .zero,
            operation: .copy,
            fraction: 1.0
        )
        NSGraphicsContext.restoreGraphicsState()

        if data.isPNG, let png = rep.representation(using: .png, properties: [:]), png.count <= 8 * 1024 * 1024 {
            return png
        }
        return rep.representation(using: .jpeg, properties: [.compressionFactor: 0.92]) ?? data
    }

    static func sanitizeFilename(_ raw: String) -> String {
        let invalid = CharacterSet(charactersIn: "/\\:?%*|\"<>\n\r\t")
        let cleaned = raw.components(separatedBy: invalid).joined(separator: "_")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if cleaned.isEmpty {
            return "cover"
        }
        return String(cleaned.prefix(50))
    }
}

private extension Data {
    var isPNG: Bool {
        starts(with: [0x89, 0x50, 0x4E, 0x47])
    }

    var isJPEG: Bool {
        starts(with: [0xFF, 0xD8, 0xFF])
    }
}
