import AppKit
import Foundation
import Observation

enum SidebarSection: String, CaseIterable, Identifiable {
    case studio = "创作台"
    case presets = "底图与预设"
    case history = "历史记录"
    case settings = "API 配置"

    var id: String { rawValue }

    var systemImage: String {
        switch self {
        case .studio: return "sparkles.rectangle.stack"
        case .presets: return "photo.on.rectangle.angled"
        case .history: return "clock.arrow.circlepath"
        case .settings: return "slider.horizontal.3"
        }
    }
}

@MainActor
@Observable
final class StudioViewModel {
    private let storage = StorageService.shared
    private let textService = TextLLMService()
    private let imageService = ImageGenService()

    var selectedSection: SidebarSection = .studio

    var settings: AppSettings
    private(set) var lastSavedSettings: AppSettings
    var imagePresets: [ReferenceImagePreset]
    var promptPresets: [PromptPreset]
    var history: [GenerationRecord]

    // Studio state
    var topic: String = ""
    var selectedImagePresetId: UUID?
    var temporaryImageURL: URL?
    var selectedPromptPresetId: UUID?
    var autoChain3x4: Bool

    var phase: GenerationPhase = .idle
    var errorMessage: String?
    var toast: ToastPayload?

    var currentRecord: GenerationRecord?
    var editableMainTitle: String = ""
    var editableSubTitle: String = ""
    var preview4x3Image: NSImage?
    var preview3x4Image: NSImage?

    // Prompt editor draft (shared so tab switches can detect & guard unsaved edits)
    var draftPromptPreset: PromptPreset?

    // Settings test states
    var textTestResult: ConnectionTestResult?
    var isTestingTextAPI: Bool = false
    var imageTestResult: ConnectionTestResult?
    var isTestingImageAPI: Bool = false

    init() {
        let loadedSettings = storage.loadSettings()
        let loadedImages = storage.loadReferenceImagePresets()
        let loadedPrompts = storage.loadPromptPresets()
        let loadedHistory = storage.loadHistory()

        self.settings = loadedSettings
        self.lastSavedSettings = loadedSettings
        self.imagePresets = loadedImages
        self.promptPresets = loadedPrompts
        self.history = loadedHistory
        self.autoChain3x4 = loadedSettings.autoChain3x4Default

        self.selectedImagePresetId = loadedImages.first(where: { $0.isDefault })?.id ?? loadedImages.first?.id
        self.selectedPromptPresetId = loadedPrompts.first(where: { $0.isDefault })?.id ?? loadedPrompts.first?.id

        if let latest = loadedHistory.first {
            loadRecordIntoStudio(latest)
        }
    }

    var isBusy: Bool {
        phase == .splittingTitle || phase == .generating4x3 || phase == .generating3x4
    }

    var hasUnsavedSettings: Bool {
        settings != lastSavedSettings
    }

    var hasUnsavedPromptDraft: Bool {
        guard let draft = draftPromptPreset,
              let saved = promptPresets.first(where: { $0.id == draft.id }) else {
            return false
        }
        return draft != saved
    }

    var activeImagePreset: ReferenceImagePreset? {
        guard let id = selectedImagePresetId else { return nil }
        return imagePresets.first(where: { $0.id == id })
    }

    var activePromptPreset: PromptPreset {
        if let id = selectedPromptPresetId, let found = promptPresets.first(where: { $0.id == id }) {
            return found
        }
        return promptPresets.first(where: { $0.isDefault }) ?? promptPresets.first ?? PromptPreset.makeBuiltInDefault()
    }

    var activeReferenceImageURL: URL? {
        if let temporaryImageURL {
            return temporaryImageURL
        }
        if let preset = activeImagePreset {
            let url = storage.referenceImageURL(for: preset)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }
        return nil
    }

    var activeReferenceImageName: String {
        if let temporaryImageURL {
            return "临时：\(temporaryImageURL.lastPathComponent)"
        }
        return activeImagePreset?.name ?? "未使用底图"
    }

    // MARK: - Toast Helpers

    func showToast(_ message: String) {
        toast = ToastPayload(message: message)
    }

    func clearToast() {
        toast = nil
    }

    // MARK: - Prompt Draft Helpers

    func loadPromptDraft(for id: UUID) {
        if let found = promptPresets.first(where: { $0.id == id }) {
            draftPromptPreset = found
        }
    }

    func commitPromptDraft() {
        guard let draft = draftPromptPreset else { return }
        savePromptPreset(draft)
        showToast("已保存预设「\(draft.name)」")
    }

    func discardPromptDraft() {
        guard let draft = draftPromptPreset,
              let saved = promptPresets.first(where: { $0.id == draft.id }) else {
            draftPromptPreset = nil
            return
        }
        draftPromptPreset = saved
    }

    // MARK: - Reference Image Drop Validation

    func setTemporaryReferenceImage(url: URL) {
        guard StorageService.isValidImageFile(at: url) else {
            errorMessage = StorageError.unsupportedImageFile(url.lastPathComponent).localizedDescription
            return
        }
        errorMessage = nil
        temporaryImageURL = url
        showToast("已临时使用底图「\(url.lastPathComponent)」")
    }

    // MARK: - Pipeline Actions

    func runFullPipeline() {
        let trimmedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTopic.isEmpty else {
            errorMessage = "请输入视频主题后再生成。"
            return
        }
        guard !isBusy else { return }

        errorMessage = nil
        clearToast()

        let refURL = activeReferenceImageURL
        let refName = activeReferenceImageName
        let preset = activePromptPreset
        let shouldChain = autoChain3x4
        let shouldSplit = settings.enableTitleSplitting
        let currentSettings = settings

        Task {
            do {
                var mainTitle = trimmedTopic
                var subTitle = ""

                if shouldSplit {
                    phase = .splittingTitle
                    let split = try await textService.splitTopic(
                        topic: trimmedTopic,
                        systemPrompt: preset.titleSplitSystemPrompt,
                        config: currentSettings.textLLM
                    )
                    mainTitle = split.mainTitle
                    subTitle = split.subTitle
                }

                editableMainTitle = mainTitle
                editableSubTitle = subTitle

                let prompt4x3 = renderTemplate(
                    preset.prompt4x3Template,
                    topic: trimmedTopic,
                    mainTitle: mainTitle,
                    subTitle: subTitle
                )
                let prompt3x4 = renderTemplate(
                    preset.prompt3x4Template,
                    topic: trimmedTopic,
                    mainTitle: mainTitle,
                    subTitle: subTitle
                )

                var record = GenerationRecord(
                    topic: trimmedTopic,
                    mainTitle: mainTitle,
                    subTitle: subTitle,
                    usedPrompt4x3: prompt4x3,
                    usedPrompt3x4: nil,
                    referenceImageName: refName,
                    promptPresetName: preset.name,
                    createdAt: Date()
                )

                let refDataURI: String?
                if let refURL {
                    refDataURI = try storage.makeDataURI(from: refURL)
                } else {
                    refDataURI = nil
                }

                phase = .generating4x3
                let bytes4x3 = try await imageService.generateImage(
                    prompt: prompt4x3,
                    referenceImageDataURI: refDataURI,
                    size: currentSettings.imageGen.size4x3,
                    config: currentSettings.imageGen
                )
                let saved4x3URL = try storage.saveHistoryImage(bytes4x3, recordId: record.id, filename: "cover_4x3.png")
                record.image4x3Filename = "cover_4x3.png"
                preview4x3Image = NSImage(contentsOf: saved4x3URL)
                preview3x4Image = nil
                upsertHistory(record)
                currentRecord = record

                if shouldChain {
                    phase = .generating3x4
                    let dataURI4x3 = try storage.makeDataURI(from: bytes4x3)
                    let bytes3x4 = try await imageService.generateImage(
                        prompt: prompt3x4,
                        referenceImageDataURI: dataURI4x3,
                        size: currentSettings.imageGen.size3x4,
                        config: currentSettings.imageGen
                    )
                    let saved3x4URL = try storage.saveHistoryImage(bytes3x4, recordId: record.id, filename: "cover_3x4.png")
                    record.usedPrompt3x4 = prompt3x4
                    record.image3x4Filename = "cover_3x4.png"
                    preview3x4Image = NSImage(contentsOf: saved3x4URL)
                    upsertHistory(record)
                    currentRecord = record
                }

                phase = .completed
                showToast(shouldChain ? "4:3 与 3:4 封面已全部生成完毕" : "4:3 封面已生成，满意后可点击「基于此图生成 3:4」")
            } catch {
                phase = .failed
                errorMessage = error.localizedDescription
            }
        }
    }

    func reroll4x3WithCurrentTitles() {
        let trimmedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let mainTitle = editableMainTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let subTitle = editableSubTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !mainTitle.isEmpty || !trimmedTopic.isEmpty else {
            errorMessage = "主标题或视频主题不能为空。"
            return
        }
        guard !isBusy else { return }

        errorMessage = nil
        clearToast()

        let effectiveTopic = trimmedTopic.isEmpty ? mainTitle : trimmedTopic
        let effectiveMain = mainTitle.isEmpty ? effectiveTopic : mainTitle
        let refURL = activeReferenceImageURL
        let refName = activeReferenceImageName
        let preset = activePromptPreset
        let shouldChain = autoChain3x4
        let currentSettings = settings

        Task {
            do {
                let prompt4x3 = renderTemplate(
                    preset.prompt4x3Template,
                    topic: effectiveTopic,
                    mainTitle: effectiveMain,
                    subTitle: subTitle
                )
                let prompt3x4 = renderTemplate(
                    preset.prompt3x4Template,
                    topic: effectiveTopic,
                    mainTitle: effectiveMain,
                    subTitle: subTitle
                )

                var record = GenerationRecord(
                    topic: effectiveTopic,
                    mainTitle: effectiveMain,
                    subTitle: subTitle,
                    usedPrompt4x3: prompt4x3,
                    usedPrompt3x4: nil,
                    referenceImageName: refName,
                    promptPresetName: preset.name,
                    createdAt: Date()
                )

                let refDataURI = try refURL.map { try storage.makeDataURI(from: $0) }

                phase = .generating4x3
                let bytes4x3 = try await imageService.generateImage(
                    prompt: prompt4x3,
                    referenceImageDataURI: refDataURI,
                    size: currentSettings.imageGen.size4x3,
                    config: currentSettings.imageGen
                )
                let saved4x3URL = try storage.saveHistoryImage(bytes4x3, recordId: record.id, filename: "cover_4x3.png")
                record.image4x3Filename = "cover_4x3.png"
                preview4x3Image = NSImage(contentsOf: saved4x3URL)
                preview3x4Image = nil
                upsertHistory(record)
                currentRecord = record

                if shouldChain {
                    phase = .generating3x4
                    let dataURI4x3 = try storage.makeDataURI(from: bytes4x3)
                    let bytes3x4 = try await imageService.generateImage(
                        prompt: prompt3x4,
                        referenceImageDataURI: dataURI4x3,
                        size: currentSettings.imageGen.size3x4,
                        config: currentSettings.imageGen
                    )
                    let saved3x4URL = try storage.saveHistoryImage(bytes3x4, recordId: record.id, filename: "cover_3x4.png")
                    record.usedPrompt3x4 = prompt3x4
                    record.image3x4Filename = "cover_3x4.png"
                    preview3x4Image = NSImage(contentsOf: saved3x4URL)
                    upsertHistory(record)
                    currentRecord = record
                }

                phase = .completed
                showToast("已按当前标题重新生成")
            } catch {
                phase = .failed
                errorMessage = error.localizedDescription
            }
        }
    }

    func generate3x4FromCurrent() {
        guard var record = currentRecord,
              let url4x3 = storage.historyImageURL(recordId: record.id, filename: record.image4x3Filename) else {
            errorMessage = "当前没有可用的 4:3 封面图，请先生成 4:3。"
            return
        }
        guard !isBusy else { return }

        errorMessage = nil
        clearToast()

        let preset = activePromptPreset
        let currentSettings = settings

        Task {
            do {
                phase = .generating3x4
                let dataURI4x3 = try storage.makeDataURI(from: url4x3)
                let prompt3x4 = renderTemplate(
                    preset.prompt3x4Template,
                    topic: record.topic,
                    mainTitle: record.mainTitle,
                    subTitle: record.subTitle
                )
                let bytes3x4 = try await imageService.generateImage(
                    prompt: prompt3x4,
                    referenceImageDataURI: dataURI4x3,
                    size: currentSettings.imageGen.size3x4,
                    config: currentSettings.imageGen
                )
                let saved3x4URL = try storage.saveHistoryImage(bytes3x4, recordId: record.id, filename: "cover_3x4.png")
                record.usedPrompt3x4 = prompt3x4
                record.image3x4Filename = "cover_3x4.png"
                preview3x4Image = NSImage(contentsOf: saved3x4URL)
                upsertHistory(record)
                currentRecord = record
                phase = .completed
                showToast("3:4 竖版封面已生成完毕")
            } catch {
                phase = .failed
                errorMessage = error.localizedDescription
            }
        }
    }

    private func renderTemplate(_ template: String, topic: String, mainTitle: String, subTitle: String) -> String {
        template
            .replacingOccurrences(of: "{{topic}}", with: topic)
            .replacingOccurrences(of: "{{main_title}}", with: mainTitle)
            .replacingOccurrences(of: "{{sub_title}}", with: subTitle)
    }

    // MARK: - History & Export

    func loadRecordIntoStudio(_ record: GenerationRecord) {
        currentRecord = record
        topic = record.topic
        editableMainTitle = record.mainTitle
        editableSubTitle = record.subTitle
        preview4x3Image = storage.historyImageURL(recordId: record.id, filename: record.image4x3Filename).flatMap { NSImage(contentsOf: $0) }
        preview3x4Image = storage.historyImageURL(recordId: record.id, filename: record.image3x4Filename).flatMap { NSImage(contentsOf: $0) }
        errorMessage = nil
        phase = .idle
    }

    private func upsertHistory(_ record: GenerationRecord) {
        if let idx = history.firstIndex(where: { $0.id == record.id }) {
            history[idx] = record
        } else {
            history.insert(record, at: 0)
        }
        try? storage.saveHistory(history)
    }

    func deleteHistoryRecord(_ record: GenerationRecord) {
        storage.deleteHistoryFiles(recordId: record.id)
        history.removeAll { $0.id == record.id }
        try? storage.saveHistory(history)
        if currentRecord?.id == record.id {
            if let next = history.first {
                loadRecordIntoStudio(next)
            } else {
                currentRecord = nil
                editableMainTitle = ""
                editableSubTitle = ""
                preview4x3Image = nil
                preview3x4Image = nil
            }
        }
        showToast("已删除历史记录")
    }

    func saveSingleImage(record: GenerationRecord, is3x4: Bool) {
        let filename = is3x4 ? record.image3x4Filename : record.image4x3Filename
        guard let sourceURL = storage.historyImageURL(recordId: record.id, filename: filename) else {
            errorMessage = "找不到对应的图片文件"
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let baseName = StorageService.sanitizeFilename(record.topic)
        panel.nameFieldStringValue = "\(baseName)_\(is3x4 ? "3x4" : "4x3").png"
        if panel.runModal() == .OK, let dest = panel.url {
            do {
                if FileManager.default.fileExists(atPath: dest.path) {
                    try FileManager.default.removeItem(at: dest)
                }
                try FileManager.default.copyItem(at: sourceURL, to: dest)
                showToast("已保存至 \(dest.lastPathComponent)")
            } catch {
                errorMessage = "保存失败：\(error.localizedDescription)"
            }
        }
    }

    func exportPair(record: GenerationRecord) {
        let url4x3 = storage.historyImageURL(recordId: record.id, filename: record.image4x3Filename)
        let url3x4 = storage.historyImageURL(recordId: record.id, filename: record.image3x4Filename)
        guard url4x3 != nil || url3x4 != nil else {
            errorMessage = "没有可导出的图片"
            return
        }

        var targetDir: URL?
        let configured = settings.defaultExportPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !configured.isEmpty {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: configured, isDirectory: &isDir), isDir.boolValue {
                targetDir = URL(fileURLWithPath: configured, isDirectory: true)
            }
        }

        if targetDir == nil {
            let panel = NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.canCreateDirectories = true
            panel.prompt = "选择导出目录"
            if panel.runModal() == .OK {
                targetDir = panel.url
            }
        }

        guard let exportDir = targetDir else { return }
        let baseName = StorageService.sanitizeFilename(record.topic)
        var exportedURLs: [URL] = []

        do {
            if let src = url4x3 {
                let dest = uniqueFileURL(in: exportDir, base: "\(baseName)_4x3", ext: "png")
                try FileManager.default.copyItem(at: src, to: dest)
                exportedURLs.append(dest)
            }
            if let src = url3x4 {
                let dest = uniqueFileURL(in: exportDir, base: "\(baseName)_3x4", ext: "png")
                try FileManager.default.copyItem(at: src, to: dest)
                exportedURLs.append(dest)
            }
            if !exportedURLs.isEmpty {
                NSWorkspace.shared.activateFileViewerSelecting(exportedURLs)
                showToast("已导出 \(exportedURLs.count) 张图片到 \(exportDir.lastPathComponent)")
            }
        } catch {
            errorMessage = "导出失败：\(error.localizedDescription)"
        }
    }

    private func uniqueFileURL(in dir: URL, base: String, ext: String) -> URL {
        var candidate = dir.appendingPathComponent("\(base).\(ext)")
        var counter = 2
        while FileManager.default.fileExists(atPath: candidate.path) {
            candidate = dir.appendingPathComponent("\(base)_\(counter).\(ext)")
            counter += 1
        }
        return candidate
    }

    func revealInFinder(record: GenerationRecord) {
        let dir = storage.recordDirectory(for: record.id)
        NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: dir.path)
    }

    // MARK: - Reference Image Preset CRUD

    func importReferenceImage(url: URL, name: String? = nil, makeDefault: Bool = false) {
        do {
            let displayName = name ?? url.deletingPathExtension().lastPathComponent
            let (created, updated) = try storage.importReferenceImage(
                from: url,
                name: displayName,
                makeDefault: makeDefault,
                existing: imagePresets
            )
            imagePresets = updated
            selectedImagePresetId = created.id
            temporaryImageURL = nil
            errorMessage = nil
            showToast("已添加底图「\(created.name)」")
        } catch {
            errorMessage = "导入底图失败：\(error.localizedDescription)"
        }
    }

    func setDefaultImagePreset(_ preset: ReferenceImagePreset) {
        for idx in imagePresets.indices {
            imagePresets[idx].isDefault = (imagePresets[idx].id == preset.id)
        }
        selectedImagePresetId = preset.id
        temporaryImageURL = nil
        do {
            try storage.saveReferenceImagePresets(imagePresets)
        } catch {
            errorMessage = "保存底图预设失败：\(error.localizedDescription)"
        }
    }

    func renameImagePreset(_ preset: ReferenceImagePreset, newName: String) {
        let trimmed = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let idx = imagePresets.firstIndex(where: { $0.id == preset.id }) else { return }
        imagePresets[idx].name = trimmed
        do {
            try storage.saveReferenceImagePresets(imagePresets)
        } catch {
            errorMessage = "重命名底图失败：\(error.localizedDescription)"
        }
    }

    func deleteImagePreset(_ preset: ReferenceImagePreset) {
        storage.deleteReferenceImageFile(preset)
        imagePresets.removeAll { $0.id == preset.id }
        if !imagePresets.contains(where: { $0.isDefault }), !imagePresets.isEmpty {
            imagePresets[0].isDefault = true
        }
        if selectedImagePresetId == preset.id {
            selectedImagePresetId = imagePresets.first(where: { $0.isDefault })?.id ?? imagePresets.first?.id
        }
        do {
            try storage.saveReferenceImagePresets(imagePresets)
            showToast("已删除底图「\(preset.name)」")
        } catch {
            errorMessage = "删除底图后保存列表失败：\(error.localizedDescription)"
        }
    }

    func imageForPreset(_ preset: ReferenceImagePreset) -> NSImage? {
        NSImage(contentsOf: storage.referenceImageURL(for: preset))
    }

    // MARK: - Prompt Preset CRUD

    func savePromptPreset(_ preset: PromptPreset) {
        if let idx = promptPresets.firstIndex(where: { $0.id == preset.id }) {
            promptPresets[idx] = preset
        } else {
            promptPresets.append(preset)
        }
        if preset.isDefault {
            for idx in promptPresets.indices where promptPresets[idx].id != preset.id {
                promptPresets[idx].isDefault = false
            }
        }
        if draftPromptPreset?.id == preset.id {
            draftPromptPreset = preset
        }
        do {
            try storage.savePromptPresets(promptPresets)
        } catch {
            errorMessage = "保存提示词预设失败：\(error.localizedDescription)"
        }
    }

    func createPromptPreset(copyFrom source: PromptPreset? = nil) -> PromptPreset {
        let base = source ?? activePromptPreset
        let created = PromptPreset(
            id: UUID(),
            name: "\(base.name) 副本",
            isDefault: false,
            titleSplitSystemPrompt: base.titleSplitSystemPrompt,
            prompt4x3Template: base.prompt4x3Template,
            prompt3x4Template: base.prompt3x4Template,
            createdAt: Date()
        )
        promptPresets.append(created)
        do {
            try storage.savePromptPresets(promptPresets)
        } catch {
            errorMessage = "创建提示词预设失败：\(error.localizedDescription)"
        }
        return created
    }

    func setDefaultPromptPreset(_ preset: PromptPreset) {
        for idx in promptPresets.indices {
            promptPresets[idx].isDefault = (promptPresets[idx].id == preset.id)
        }
        selectedPromptPresetId = preset.id
        if var draft = draftPromptPreset, draft.id == preset.id {
            draft.isDefault = true
            draftPromptPreset = draft
        } else if var draft = draftPromptPreset {
            draft.isDefault = false
            draftPromptPreset = draft
        }
        do {
            try storage.savePromptPresets(promptPresets)
            showToast("已将「\(preset.name)」设为默认预设")
        } catch {
            errorMessage = "设置默认预设失败：\(error.localizedDescription)"
        }
    }

    func deletePromptPreset(_ preset: PromptPreset) {
        guard promptPresets.count > 1 else {
            errorMessage = "至少需要保留 1 套提示词预设。"
            return
        }
        promptPresets.removeAll { $0.id == preset.id }
        if !promptPresets.contains(where: { $0.isDefault }), !promptPresets.isEmpty {
            promptPresets[0].isDefault = true
        }
        if selectedPromptPresetId == preset.id {
            selectedPromptPresetId = promptPresets.first(where: { $0.isDefault })?.id ?? promptPresets.first?.id
        }
        if draftPromptPreset?.id == preset.id {
            draftPromptPreset = promptPresets.first
        }
        do {
            try storage.savePromptPresets(promptPresets)
            showToast("已删除提示词预设「\(preset.name)」")
        } catch {
            errorMessage = "删除提示词预设失败：\(error.localizedDescription)"
        }
    }

    // MARK: - Settings Persistence & Connection Tests

    func persistSettings() {
        do {
            try storage.saveSettings(settings)
            lastSavedSettings = settings
            errorMessage = nil
            showToast("配置已保存")
        } catch {
            errorMessage = "保存配置失败：\(error.localizedDescription)"
        }
    }

    func revertUnsavedSettings() {
        settings = lastSavedSettings
        textTestResult = nil
        imageTestResult = nil
        showToast("已还原为上次保存的配置")
    }

    func chooseDefaultExportDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = "设为默认导出目录"
        if panel.runModal() == .OK, let url = panel.url {
            settings.defaultExportPath = url.path
        }
    }

    func clearTextTestResult() {
        if !isTestingTextAPI {
            textTestResult = nil
        }
    }

    func clearImageTestResult() {
        if !isTestingImageAPI {
            imageTestResult = nil
        }
    }

    func testTextConnection() {
        guard !isTestingTextAPI else { return }
        isTestingTextAPI = true
        textTestResult = ConnectionTestResult(status: .testing, message: "正在测试连接...")
        let cfg = settings.textLLM
        Task {
            do {
                let msg = try await textService.testConnection(config: cfg)
                textTestResult = ConnectionTestResult(status: .success, message: msg)
            } catch {
                textTestResult = ConnectionTestResult(status: .failure, message: error.localizedDescription)
            }
            isTestingTextAPI = false
        }
    }

    func testImageConnection() {
        guard !isTestingImageAPI else { return }
        isTestingImageAPI = true
        imageTestResult = ConnectionTestResult(status: .testing, message: "正在测试连接...")
        let cfg = settings.imageGen
        Task {
            do {
                let msg = try await imageService.testConnection(config: cfg)
                imageTestResult = ConnectionTestResult(status: .success, message: msg)
            } catch {
                imageTestResult = ConnectionTestResult(status: .failure, message: error.localizedDescription)
            }
            isTestingImageAPI = false
        }
    }
}
