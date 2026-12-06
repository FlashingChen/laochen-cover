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

struct HeroLightboxPayload: Identifiable, Equatable {
    let id: String
    let title: String
    let subtitle: String
    let image: NSImage

    static func == (lhs: HeroLightboxPayload, rhs: HeroLightboxPayload) -> Bool {
        lhs.id == rhs.id && lhs.title == rhs.title && lhs.subtitle == rhs.subtitle
    }
}

struct SweepWaveEvent: Equatable, Identifiable, Sendable {
    let id: UUID
    let targetSlotIds: [UUID]
    let isSingleTarget: Bool
    let startedAt: Date

    init(targetSlotIds: [UUID], isSingleTarget: Bool) {
        self.id = UUID()
        self.targetSlotIds = targetSlotIds
        self.isSingleTarget = isSingleTarget
        self.startedAt = Date()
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

    var phase: GenerationPhase = .idle
    var errorMessage: String?
    var toast: ToastPayload?

    var currentRecord: GenerationRecord?
    var editableMainTitle: String = ""
    var editableSubTitle: String = ""

    // Dynamic multi-ratio canvas slots
    var canvasSlots: [CanvasSlot] = []
    var slotImages: [UUID: NSImage] = [:]
    var generatingSlotIds: Set<UUID> = []
    var sweepingSlotIds: Set<UUID> = []
    var activeSweepWave: SweepWaveEvent?
    var lightboxPayload: HeroLightboxPayload?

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

        self.selectedImagePresetId = loadedImages.first(where: { $0.isDefault })?.id ?? loadedImages.first?.id
        self.selectedPromptPresetId = loadedPrompts.first(where: { $0.isDefault })?.id ?? loadedPrompts.first?.id

        if let latest = loadedHistory.first {
            loadRecordIntoStudio(latest)
        } else {
            self.canvasSlots = loadedSettings.canvasRatios.map { CanvasSlot(aspectRatio: $0) }
        }
    }

    var isMasterGenerating: Bool {
        phase == .splittingTitle || phase == .generatingMaster
    }

    var isBusy: Bool {
        isMasterGenerating || !generatingSlotIds.isEmpty
    }

    var masterSlot: CanvasSlot? {
        canvasSlots.first
    }

    var hasMasterImage: Bool {
        guard let master = masterSlot else { return false }
        return slotImages[master.id] != nil
    }

    var pendingExtensionSlotIds: [UUID] {
        canvasSlots.dropFirst().filter { slotImages[$0.id] == nil && !generatingSlotIds.contains($0.id) }.map(\.id)
    }

    var allExtensionSlotIds: [UUID] {
        canvasSlots.dropFirst().filter { !generatingSlotIds.contains($0.id) }.map(\.id)
    }

    var hasAnyGeneratedImage: Bool {
        canvasSlots.contains { slotImages[$0.id] != nil }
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

    func pixelSize(for aspect: CoverAspectRatio) -> String {
        ImageResolutionCatalog.pixelSize(for: aspect, tier: settings.imageGen.resolutionTier)
    }

    // MARK: - Toast Helpers

    func showToast(_ message: String) {
        toast = ToastPayload(message: message)
    }

    func clearToast() {
        toast = nil
    }

    // MARK: - Canvas Slot Management

    func nextSuggestedAspectRatio() -> CoverAspectRatio {
        let existing = Set(canvasSlots.map(\.aspectRatio))
        let preferredOrder: [CoverAspectRatio] = [.r4x3, .r3x4, .r16x9, .r9x16, .r1x1, .r3x2, .r2x3]
        return preferredOrder.first(where: { !existing.contains($0) }) ?? .r16x9
    }

    @discardableResult
    func addCanvasSlot(aspectRatio: CoverAspectRatio? = nil) -> CanvasSlot {
        let chosen = aspectRatio ?? nextSuggestedAspectRatio()
        let newSlot = CanvasSlot(aspectRatio: chosen)
        canvasSlots.append(newSlot)
        persistCanvasRatios()
        syncCurrentRecordSlots()
        return newSlot
    }

    func removeCanvasSlot(id: UUID) {
        guard canvasSlots.count > 1 else { return }
        guard !generatingSlotIds.contains(id) else { return }
        canvasSlots.removeAll { $0.id == id }
        slotImages.removeValue(forKey: id)
        sweepingSlotIds.remove(id)
        persistCanvasRatios()
        syncCurrentRecordSlots()
    }

    func updateSlotAspectRatio(id: UUID, to newRatio: CoverAspectRatio) {
        guard let idx = canvasSlots.firstIndex(where: { $0.id == id }) else { return }
        guard !generatingSlotIds.contains(id) else { return }
        guard canvasSlots[idx].aspectRatio != newRatio else { return }

        canvasSlots[idx].aspectRatio = newRatio
        canvasSlots[idx].imageFilename = nil
        canvasSlots[idx].usedPrompt = nil
        canvasSlots[idx].pixelSize = nil
        slotImages.removeValue(forKey: id)

        persistCanvasRatios()
        syncCurrentRecordSlots()
    }

    func resetCanvasToSavedLayout() {
        guard !isBusy else { return }
        currentRecord = nil
        editableMainTitle = ""
        editableSubTitle = ""
        slotImages.removeAll()
        canvasSlots = settings.canvasRatios.map { CanvasSlot(aspectRatio: $0) }
        phase = .idle
        errorMessage = nil
    }

    private func persistCanvasRatios() {
        let ratios = canvasSlots.map(\.aspectRatio)
        guard !ratios.isEmpty else { return }
        settings.canvasRatios = ratios
        lastSavedSettings.canvasRatios = ratios
        try? storage.saveSettings(lastSavedSettings)
    }

    private func syncCurrentRecordSlots() {
        guard var record = currentRecord else { return }
        record.slots = canvasSlots
        currentRecord = record
        upsertHistory(record)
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

    func runMasterPipeline() {
        let trimmedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTopic.isEmpty else {
            errorMessage = "请输入视频主题后再生成。"
            return
        }
        guard !isMasterGenerating else { return }

        if canvasSlots.isEmpty {
            canvasSlots = settings.canvasRatios.map { CanvasSlot(aspectRatio: $0) }
        }
        guard let master = canvasSlots.first else { return }

        errorMessage = nil
        clearToast()

        let refURL = activeReferenceImageURL
        let refName = activeReferenceImageName
        let preset = activePromptPreset
        let shouldSplit = settings.enableTitleSplitting
        let currentSettings = settings
        let masterAspect = master.aspectRatio
        let masterSize = ImageResolutionCatalog.pixelSize(for: masterAspect, tier: currentSettings.imageGen.resolutionTier)

        let freshSlots = canvasSlots.map { CanvasSlot(aspectRatio: $0.aspectRatio) }
        canvasSlots = freshSlots
        slotImages.removeAll()
        let activeMasterId = freshSlots[0].id

        Task {
            do {
                var mainTitle = trimmedTopic
                var subTitle = ""

                if shouldSplit {
                    phase = .splittingTitle
                    generatingSlotIds.insert(activeMasterId)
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

                let masterPrompt = renderTemplate(
                    preset.masterPromptTemplate,
                    topic: trimmedTopic,
                    mainTitle: mainTitle,
                    subTitle: subTitle,
                    aspectRatio: masterAspect.label,
                    sourceRatio: masterAspect.label
                )

                var record = GenerationRecord(
                    topic: trimmedTopic,
                    mainTitle: mainTitle,
                    subTitle: subTitle,
                    referenceImageName: refName,
                    promptPresetName: preset.name,
                    slots: freshSlots,
                    createdAt: Date()
                )

                let refDataURI = try refURL.map { try storage.makeDataURI(from: $0) }

                phase = .generatingMaster
                generatingSlotIds.insert(activeMasterId)

                let bytes = try await imageService.generateImage(
                    prompt: masterPrompt,
                    referenceImageDataURI: refDataURI,
                    size: masterSize,
                    config: currentSettings.imageGen
                )

                let filename = makeSlotFilename(slotId: activeMasterId, aspect: masterAspect)
                let savedURL = try storage.saveHistoryImage(bytes, recordId: record.id, filename: filename)

                if let idx = canvasSlots.firstIndex(where: { $0.id == activeMasterId }) {
                    canvasSlots[idx].imageFilename = filename
                    canvasSlots[idx].usedPrompt = masterPrompt
                    canvasSlots[idx].pixelSize = masterSize
                }
                if let img = NSImage(contentsOf: savedURL) {
                    slotImages[activeMasterId] = img
                }

                record.slots = canvasSlots
                upsertHistory(record)
                currentRecord = record
                generatingSlotIds.remove(activeMasterId)
                phase = .completed
            } catch {
                generatingSlotIds.remove(activeMasterId)
                phase = .failed
                errorMessage = error.localizedDescription
            }
        }
    }

    func rerollMasterWithCurrentTitles() {
        let trimmedTopic = topic.trimmingCharacters(in: .whitespacesAndNewlines)
        let mainTitle = editableMainTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let subTitle = editableSubTitle.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !mainTitle.isEmpty || !trimmedTopic.isEmpty else {
            errorMessage = "主标题或视频主题不能为空。"
            return
        }
        guard !isMasterGenerating else { return }

        if canvasSlots.isEmpty {
            canvasSlots = settings.canvasRatios.map { CanvasSlot(aspectRatio: $0) }
        }
        guard let master = canvasSlots.first else { return }

        errorMessage = nil
        clearToast()

        let effectiveTopic = trimmedTopic.isEmpty ? mainTitle : trimmedTopic
        let effectiveMain = mainTitle.isEmpty ? effectiveTopic : mainTitle
        let refURL = activeReferenceImageURL
        let refName = activeReferenceImageName
        let preset = activePromptPreset
        let currentSettings = settings
        let masterAspect = master.aspectRatio
        let masterSize = ImageResolutionCatalog.pixelSize(for: masterAspect, tier: currentSettings.imageGen.resolutionTier)

        let freshSlots = canvasSlots.map { CanvasSlot(aspectRatio: $0.aspectRatio) }
        canvasSlots = freshSlots
        slotImages.removeAll()
        let activeMasterId = freshSlots[0].id

        Task {
            do {
                let masterPrompt = renderTemplate(
                    preset.masterPromptTemplate,
                    topic: effectiveTopic,
                    mainTitle: effectiveMain,
                    subTitle: subTitle,
                    aspectRatio: masterAspect.label,
                    sourceRatio: masterAspect.label
                )

                var record = GenerationRecord(
                    topic: effectiveTopic,
                    mainTitle: effectiveMain,
                    subTitle: subTitle,
                    referenceImageName: refName,
                    promptPresetName: preset.name,
                    slots: freshSlots,
                    createdAt: Date()
                )

                let refDataURI = try refURL.map { try storage.makeDataURI(from: $0) }

                phase = .generatingMaster
                generatingSlotIds.insert(activeMasterId)

                let bytes = try await imageService.generateImage(
                    prompt: masterPrompt,
                    referenceImageDataURI: refDataURI,
                    size: masterSize,
                    config: currentSettings.imageGen
                )

                let filename = makeSlotFilename(slotId: activeMasterId, aspect: masterAspect)
                let savedURL = try storage.saveHistoryImage(bytes, recordId: record.id, filename: filename)

                if let idx = canvasSlots.firstIndex(where: { $0.id == activeMasterId }) {
                    canvasSlots[idx].imageFilename = filename
                    canvasSlots[idx].usedPrompt = masterPrompt
                    canvasSlots[idx].pixelSize = masterSize
                }
                if let img = NSImage(contentsOf: savedURL) {
                    slotImages[activeMasterId] = img
                }

                record.slots = canvasSlots
                upsertHistory(record)
                currentRecord = record
                generatingSlotIds.remove(activeMasterId)
                phase = .completed
            } catch {
                generatingSlotIds.remove(activeMasterId)
                phase = .failed
                errorMessage = error.localizedDescription
            }
        }
    }

    /// Triggers sweeping beam animation from Master slot across all empty right-side slots (or all right-side slots if none empty).
    func generateRemainingExtensions() {
        let pending = pendingExtensionSlotIds
        let targets = pending.isEmpty ? allExtensionSlotIds : pending
        guard !targets.isEmpty else { return }
        triggerExtensionSweep(for: targets, isSingleTarget: false)
    }

    /// Triggers sweeping beam animation from Master slot directly to a single target slot.
    func generateExtension(for slotId: UUID) {
        guard let idx = canvasSlots.firstIndex(where: { $0.id == slotId }) else { return }
        if idx == 0 {
            rerollMasterWithCurrentTitles()
            return
        }
        guard !generatingSlotIds.contains(slotId) else { return }
        triggerExtensionSweep(for: [slotId], isSingleTarget: true)
    }

    private func triggerExtensionSweep(for targetSlotIds: [UUID], isSingleTarget: Bool) {
        guard let record = currentRecord,
              let master = canvasSlots.first,
              let masterURL = storage.historyImageURL(recordId: record.id, filename: master.imageFilename) else {
            errorMessage = "请先生成最左侧母版封面。"
            return
        }

        errorMessage = nil
        clearToast()

        let preset = activePromptPreset
        let currentSettings = settings
        let sourceRatioLabel = master.aspectRatio.label
        let recordId = record.id
        let topicSnap = record.topic
        let mainSnap = record.mainTitle
        let subSnap = record.subTitle

        let sweepEvent = SweepWaveEvent(targetSlotIds: targetSlotIds, isSingleTarget: isSingleTarget)
        activeSweepWave = sweepEvent
        phase = .generatingExtensions

        Task {
            let masterDataURI: String
            do {
                masterDataURI = try storage.makeDataURI(from: masterURL)
            } catch {
                phase = .failed
                errorMessage = error.localizedDescription
                activeSweepWave = nil
                return
            }

            // Stagger ignition along the sweep beam path so each card catches the light wave
            await withTaskGroup(of: Void.self) { group in
                for (order, slotId) in targetSlotIds.enumerated() {
                    guard let slot = canvasSlots.first(where: { $0.id == slotId }) else { continue }
                    let targetAspect = slot.aspectRatio
                    let targetSize = ImageResolutionCatalog.pixelSize(for: targetAspect, tier: currentSettings.imageGen.resolutionTier)
                    let prompt = renderTemplate(
                        preset.extendPromptTemplate,
                        topic: topicSnap,
                        mainTitle: mainSnap,
                        subTitle: subSnap,
                        aspectRatio: targetAspect.label,
                        sourceRatio: sourceRatioLabel
                    )

                    let staggerMs = isSingleTarget ? 220 : (110 + order * 95)

                    group.addTask { @MainActor in
                        self.sweepingSlotIds.insert(slotId)
                        try? await Task.sleep(for: .milliseconds(staggerMs))
                        self.sweepingSlotIds.remove(slotId)
                        self.generatingSlotIds.insert(slotId)

                        do {
                            let bytes = try await self.imageService.generateImage(
                                prompt: prompt,
                                referenceImageDataURI: masterDataURI,
                                size: targetSize,
                                config: currentSettings.imageGen
                            )

                            let filename = self.makeSlotFilename(slotId: slotId, aspect: targetAspect)
                            let savedURL = try self.storage.saveHistoryImage(bytes, recordId: recordId, filename: filename)

                            if let idx = self.canvasSlots.firstIndex(where: { $0.id == slotId }) {
                                self.canvasSlots[idx].imageFilename = filename
                                self.canvasSlots[idx].usedPrompt = prompt
                                self.canvasSlots[idx].pixelSize = targetSize
                            }
                            if let img = NSImage(contentsOf: savedURL) {
                                self.slotImages[slotId] = img
                            }

                            if var latestRecord = self.currentRecord, latestRecord.id == recordId {
                                latestRecord.slots = self.canvasSlots
                                self.currentRecord = latestRecord
                                self.upsertHistory(latestRecord)
                            }
                        } catch {
                            self.errorMessage = error.localizedDescription
                        }

                        self.generatingSlotIds.remove(slotId)
                    }
                }
            }

            if activeSweepWave?.id == sweepEvent.id {
                activeSweepWave = nil
            }
            if !isMasterGenerating && generatingSlotIds.isEmpty {
                phase = errorMessage == nil ? .completed : .failed
            }
        }
    }

    private func makeSlotFilename(slotId: UUID, aspect: CoverAspectRatio) -> String {
        let prefix = String(slotId.uuidString.prefix(8)).lowercased()
        return "cover_\(aspect.fileTag)_\(prefix).png"
    }

    private func renderTemplate(
        _ template: String,
        topic: String,
        mainTitle: String,
        subTitle: String,
        aspectRatio: String,
        sourceRatio: String
    ) -> String {
        template
            .replacingOccurrences(of: "{{topic}}", with: topic)
            .replacingOccurrences(of: "{{main_title}}", with: mainTitle)
            .replacingOccurrences(of: "{{sub_title}}", with: subTitle)
            .replacingOccurrences(of: "{{aspect_ratio}}", with: aspectRatio)
            .replacingOccurrences(of: "{{source_ratio}}", with: sourceRatio)
    }

    // MARK: - History & Export

    func loadRecordIntoStudio(_ record: GenerationRecord) {
        currentRecord = record
        topic = record.topic
        editableMainTitle = record.mainTitle
        editableSubTitle = record.subTitle
        canvasSlots = record.slots.isEmpty ? settings.canvasRatios.map { CanvasSlot(aspectRatio: $0) } : record.slots

        var loadedImages: [UUID: NSImage] = [:]
        for slot in canvasSlots {
            if let url = storage.historyImageURL(recordId: record.id, filename: slot.imageFilename),
               let img = NSImage(contentsOf: url) {
                loadedImages[slot.id] = img
            }
        }
        slotImages = loadedImages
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
                resetCanvasToSavedLayout()
            }
        }
        showToast("已删除历史记录")
    }

    func saveSingleSlotImage(record: GenerationRecord, slot: CanvasSlot) {
        guard let sourceURL = storage.historyImageURL(recordId: record.id, filename: slot.imageFilename) else {
            errorMessage = "找不到对应的图片文件"
            return
        }

        let panel = NSSavePanel()
        panel.allowedContentTypes = [.png]
        let baseName = StorageService.sanitizeFilename(record.topic)
        panel.nameFieldStringValue = "\(baseName)_\(slot.aspectRatio.fileTag).png"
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

    func exportRecordImages(record: GenerationRecord) {
        let validPairs: [(CanvasSlot, URL)] = record.slots.compactMap { slot in
            guard let url = storage.historyImageURL(recordId: record.id, filename: slot.imageFilename) else {
                return nil
            }
            return (slot, url)
        }
        guard !validPairs.isEmpty else {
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
            for (slot, src) in validPairs {
                let dest = uniqueFileURL(in: exportDir, base: "\(baseName)_\(slot.aspectRatio.fileTag)", ext: "png")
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
            masterPromptTemplate: base.masterPromptTemplate,
            extendPromptTemplate: base.extendPromptTemplate,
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
