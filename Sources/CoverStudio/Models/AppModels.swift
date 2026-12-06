import CoreGraphics
import Foundation

enum CoverAspectRatio: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case r4x3 = "4:3"
    case r3x4 = "3:4"
    case r16x9 = "16:9"
    case r9x16 = "9:16"
    case r1x1 = "1:1"
    case r3x2 = "3:2"
    case r2x3 = "2:3"

    var id: String { rawValue }
    var label: String { rawValue }

    var fileTag: String {
        rawValue.replacingOccurrences(of: ":", with: "x")
    }

    var numericRatio: CGFloat {
        switch self {
        case .r4x3: return 4.0 / 3.0
        case .r3x4: return 3.0 / 4.0
        case .r16x9: return 16.0 / 9.0
        case .r9x16: return 9.0 / 16.0
        case .r1x1: return 1.0
        case .r3x2: return 3.0 / 2.0
        case .r2x3: return 2.0 / 3.0
        }
    }

    var orientationTag: String {
        if numericRatio > 1.01 { return "横" }
        if numericRatio < 0.99 { return "竖" }
        return "方"
    }

    func glyphSize(maxSide: CGFloat = 14) -> CGSize {
        if numericRatio >= 1 {
            return CGSize(width: maxSide, height: max(6, (maxSide / numericRatio).rounded()))
        } else {
            return CGSize(width: max(6, (maxSide * numericRatio).rounded()), height: maxSide)
        }
    }
}

enum ResolutionTier: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case tier1K = "1K"
    case tier1_5K = "1.5K"
    case tier2K = "2K"

    var id: String { rawValue }
    var label: String { rawValue }

    var menuDescription: String {
        switch self {
        case .tier1K: return "1K · 极速推荐（默认）"
        case .tier1_5K: return "1.5K · 高清"
        case .tier2K: return "2K · 超清"
        }
    }
}

enum ImageResolutionCatalog {
    static func pixelSize(for aspect: CoverAspectRatio, tier: ResolutionTier) -> String {
        switch (aspect, tier) {
        case (.r4x3, .tier1K): return "1152x864"
        case (.r4x3, .tier1_5K): return "1792x1344"
        case (.r4x3, .tier2K): return "2304x1728"

        case (.r3x4, .tier1K): return "864x1152"
        case (.r3x4, .tier1_5K): return "1344x1792"
        case (.r3x4, .tier2K): return "1728x2304"

        case (.r16x9, .tier1K): return "1280x720"
        case (.r16x9, .tier1_5K): return "1920x1080"
        case (.r16x9, .tier2K): return "2560x1440"

        case (.r9x16, .tier1K): return "720x1280"
        case (.r9x16, .tier1_5K): return "1080x1920"
        case (.r9x16, .tier2K): return "1440x2560"

        case (.r1x1, .tier1K): return "1024x1024"
        case (.r1x1, .tier1_5K): return "1536x1536"
        case (.r1x1, .tier2K): return "2048x2048"

        case (.r3x2, .tier1K): return "1248x832"
        case (.r3x2, .tier1_5K): return "1872x1248"
        case (.r3x2, .tier2K): return "2496x1664"

        case (.r2x3, .tier1K): return "832x1248"
        case (.r2x3, .tier1_5K): return "1248x1872"
        case (.r2x3, .tier2K): return "1664x2496"
        }
    }

    static func formattedDimension(_ raw: String) -> String {
        let separators = CharacterSet(charactersIn: "xX×*")
        let parts = raw
            .components(separatedBy: separators)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        if parts.count == 2 {
            return "\(parts[0]) × \(parts[1])"
        }
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func inferTier(fromLegacySize raw: String) -> ResolutionTier {
        let lower = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if lower.contains("2304") || lower.contains("2368") || lower.contains("2560") || lower.contains("2048") {
            return .tier2K
        }
        if lower.contains("1792") || lower.contains("1920") || lower.contains("1536") {
            return .tier1_5K
        }
        return .tier1K
    }
}

struct CanvasSlot: Identifiable, Codable, Equatable, Sendable {
    var id: UUID = UUID()
    var aspectRatio: CoverAspectRatio
    var imageFilename: String?
    var usedPrompt: String?
    var pixelSize: String?

    var hasImage: Bool {
        if let imageFilename, !imageFilename.isEmpty {
            return true
        }
        return false
    }
}

struct ConnectionTestResult: Equatable, Sendable {
    enum Status: Equatable, Sendable {
        case testing
        case success
        case failure
    }

    var status: Status
    var message: String
}

struct ToastPayload: Equatable, Sendable {
    let id: UUID
    let message: String

    init(message: String) {
        self.id = UUID()
        self.message = message
    }
}

struct TextLLMConfig: Codable, Equatable, Sendable {
    var baseURL: String = "https://api.openai.com/v1"
    var apiKey: String = ""
    var model: String = "gpt-4o-mini"
    var temperature: Double = 0.7

    var isConfigured: Bool {
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct ImageGenConfig: Codable, Equatable, Sendable {
    var baseURL: String = "https://ark.cn-beijing.volces.com/api/v3"
    var apiKey: String = ""
    var model: String = "doubao-seedream-5-5-261028"
    var resolutionTier: ResolutionTier = .tier1K
    var disableWatermark: Bool = true
    var timeoutSeconds: Double = 180

    var isConfigured: Bool {
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private enum CodingKeys: String, CodingKey {
        case baseURL, apiKey, model, resolutionTier, disableWatermark, timeoutSeconds
        case size4x3
    }

    init(
        baseURL: String = "https://ark.cn-beijing.volces.com/api/v3",
        apiKey: String = "",
        model: String = "doubao-seedream-5-5-261028",
        resolutionTier: ResolutionTier = .tier1K,
        disableWatermark: Bool = true,
        timeoutSeconds: Double = 180
    ) {
        self.baseURL = baseURL
        self.apiKey = apiKey
        self.model = model
        self.resolutionTier = resolutionTier
        self.disableWatermark = disableWatermark
        self.timeoutSeconds = timeoutSeconds
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.baseURL = try container.decodeIfPresent(String.self, forKey: .baseURL) ?? "https://ark.cn-beijing.volces.com/api/v3"
        self.apiKey = try container.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        self.model = try container.decodeIfPresent(String.self, forKey: .model) ?? "doubao-seedream-5-5-261028"
        self.disableWatermark = try container.decodeIfPresent(Bool.self, forKey: .disableWatermark) ?? true
        self.timeoutSeconds = try container.decodeIfPresent(Double.self, forKey: .timeoutSeconds) ?? 180

        if let tier = try container.decodeIfPresent(ResolutionTier.self, forKey: .resolutionTier) {
            self.resolutionTier = tier
        } else if let legacySize = try container.decodeIfPresent(String.self, forKey: .size4x3) {
            self.resolutionTier = ImageResolutionCatalog.inferTier(fromLegacySize: legacySize)
        } else {
            self.resolutionTier = .tier1K
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(baseURL, forKey: .baseURL)
        try container.encode(apiKey, forKey: .apiKey)
        try container.encode(model, forKey: .model)
        try container.encode(resolutionTier, forKey: .resolutionTier)
        try container.encode(disableWatermark, forKey: .disableWatermark)
        try container.encode(timeoutSeconds, forKey: .timeoutSeconds)
    }
}

struct AppSettings: Codable, Equatable, Sendable {
    var textLLM: TextLLMConfig = TextLLMConfig()
    var imageGen: ImageGenConfig = ImageGenConfig()
    var defaultExportPath: String = ""
    var enableTitleSplitting: Bool = true
    var canvasRatios: [CoverAspectRatio] = [.r4x3, .r3x4]

    private enum CodingKeys: String, CodingKey {
        case textLLM, imageGen, defaultExportPath, enableTitleSplitting, canvasRatios
    }

    init(
        textLLM: TextLLMConfig = TextLLMConfig(),
        imageGen: ImageGenConfig = ImageGenConfig(),
        defaultExportPath: String = "",
        enableTitleSplitting: Bool = true,
        canvasRatios: [CoverAspectRatio] = [.r4x3, .r3x4]
    ) {
        self.textLLM = textLLM
        self.imageGen = imageGen
        self.defaultExportPath = defaultExportPath
        self.enableTitleSplitting = enableTitleSplitting
        self.canvasRatios = canvasRatios.isEmpty ? [.r4x3] : canvasRatios
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.textLLM = try container.decodeIfPresent(TextLLMConfig.self, forKey: .textLLM) ?? TextLLMConfig()
        self.imageGen = try container.decodeIfPresent(ImageGenConfig.self, forKey: .imageGen) ?? ImageGenConfig()
        self.defaultExportPath = try container.decodeIfPresent(String.self, forKey: .defaultExportPath) ?? ""
        self.enableTitleSplitting = try container.decodeIfPresent(Bool.self, forKey: .enableTitleSplitting) ?? true
        let decodedRatios = try container.decodeIfPresent([CoverAspectRatio].self, forKey: .canvasRatios) ?? [.r4x3, .r3x4]
        self.canvasRatios = decodedRatios.isEmpty ? [.r4x3, .r3x4] : decodedRatios
    }
}

struct ReferenceImagePreset: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var name: String
    var filename: String
    var isDefault: Bool = false
    var createdAt: Date = Date()
}

struct PromptPreset: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var name: String
    var isDefault: Bool = false
    var titleSplitSystemPrompt: String
    var masterPromptTemplate: String
    var extendPromptTemplate: String
    var createdAt: Date = Date()

    static let defaultTitleSplitPrompt = """
你是爆款短视频/科技博主封面文案策划专家。
用户会给你一个【视频主题】，请你提炼出适合放在封面上的「主标题」和「副标题」。

要求：
1. 主标题（main_title）：极其抓人眼球、冲击力强、适合用巨大3D立体字排版，控制在 4~12 个字以内（可适当用换行或空格区分视觉重心，但不要加多余标点）。
2. 副标题（sub_title）：承接主标题、点明看点或具体工具/场景，控制在 6~16 个字以内。
3. 严禁出现文字重复！主标题和副标题之间不要重复同一个关键词或前后啰嗦（例如不要既在主标题结尾写“抖音CLI”，又在副标题开头写“抖音CLI”）。
4. 只返回严格的 JSON 对象，不要包含 Markdown 代码块或任何多余解释，格式如下：
{"main_title": "...", "sub_title": "..."}
"""

    static let legacyDefault4x3Template = """
视频主题：{{topic}}
主标题文字：{{main_title}}
副标题文字：{{sub_title}}

请你帮我制作一个4:3满画幅封面，画面内容铺满整个画幅的四个角落，人物使用14mm超广角镜头近距离拍摄，呈现出强烈的近大远小透视张力，人物摆出自然有表现力的姿势凸显视频主题。采用主标题+副标题的格式，必须足够吸引人，标题文字严格使用上面给出的“{{main_title}}”作为主标题、“{{sub_title}}”作为副标题，不得自行编造或重复文字；标题的文字需要足够巨大，立体感十足，像是真的字一样；不得添加过多的虚拟元素，减少AI味；不得添加你虚构的内容，如电脑实际页面等。配色风格请用橙白色、蓝白色。封面背景为深色系真实室内环境，画面四角完整自然、具有强对比轮廓光，巨大关键词+强纵深空间感。
比例：4:3。人物请使用我提供的参考图中的人物。
"""

    static let legacyDefault3x4Template = """
基于参考图重新构图并延展制作 3:4 竖版满画幅封面，画面内容完整铺满画幅边缘与四个角落。严禁对参考图中的人物、手部和文字做任何横向或纵向的强制压缩、拉伸变形，严禁裁剪或丢失参考图中的任何元素。完整保留参考图中的人物形象、服装、手势动作和强对比轮廓光，完整保留所有巨大的3D立体文字及其橙白、蓝白配色和真实质感（文字清晰完整、无遮挡、无裁边），保持深色高对比真实室内背景与超广角强纵深空间感。通过上下自然延展深色室内背景与人物构图，使人物与全部标题文字在 3:4 竖版画面中完整呈现、比例正常、无水印。
"""

    static let defaultMasterTemplate = """
视频主题：{{topic}}
主标题文字：{{main_title}}
副标题文字：{{sub_title}}

请你帮我制作一个{{aspect_ratio}}满画幅封面，画面内容铺满整个画幅的四个角落，人物使用14mm超广角镜头近距离拍摄，呈现出强烈的近大远小透视张力，人物摆出自然有表现力的姿势凸显视频主题。采用主标题+副标题的格式，必须足够吸引人，标题文字严格使用上面给出的“{{main_title}}”作为主标题、“{{sub_title}}”作为副标题，不得自行编造或重复文字；标题的文字需要足够巨大，立体感十足，像是真的字一样；不得添加过多的虚拟元素，减少AI味；不得添加你虚构的内容，如电脑实际页面等。配色风格请用橙白色、蓝白色。封面背景为深色系真实室内环境，画面四角完整自然、具有强对比轮廓光，巨大关键词+强纵深空间感。
比例：{{aspect_ratio}}。人物请使用我提供的参考图中的人物。
"""

    static let defaultExtendTemplate = """
基于参考图（{{source_ratio}}）重新构图并延展制作 {{aspect_ratio}} 满画幅封面，画面内容完整铺满画幅边缘与四个角落。严禁对参考图中的人物、手部和文字做任何横向或纵向的强制压缩、拉伸变形，严禁裁剪或丢失参考图中的任何元素。完整保留参考图中的人物形象、服装、手势动作和强对比轮廓光，完整保留所有巨大的3D立体文字及其橙白、蓝白配色和真实质感（文字清晰完整、无遮挡、无裁边），保持深色高对比真实室内背景与超广角强纵深空间感。通过合理延展深色室内背景与人物构图，使人物与全部标题文字在 {{aspect_ratio}} 画面中完整呈现、比例正常、无水印。
"""

    private enum CodingKeys: String, CodingKey {
        case id, name, isDefault, titleSplitSystemPrompt, masterPromptTemplate, extendPromptTemplate, createdAt
        case prompt4x3Template, prompt3x4Template
    }

    init(
        id: UUID = UUID(),
        name: String,
        isDefault: Bool = false,
        titleSplitSystemPrompt: String,
        masterPromptTemplate: String,
        extendPromptTemplate: String,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.isDefault = isDefault
        self.titleSplitSystemPrompt = titleSplitSystemPrompt
        self.masterPromptTemplate = masterPromptTemplate
        self.extendPromptTemplate = extendPromptTemplate
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.name = try container.decodeIfPresent(String.self, forKey: .name) ?? "未命名预设"
        self.isDefault = try container.decodeIfPresent(Bool.self, forKey: .isDefault) ?? false
        self.titleSplitSystemPrompt = try container.decodeIfPresent(String.self, forKey: .titleSplitSystemPrompt) ?? Self.defaultTitleSplitPrompt
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()

        if let master = try container.decodeIfPresent(String.self, forKey: .masterPromptTemplate) {
            self.masterPromptTemplate = master
        } else if let legacyMaster = try container.decodeIfPresent(String.self, forKey: .prompt4x3Template) {
            let trimmed = legacyMaster.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed == Self.legacyDefault4x3Template.trimmingCharacters(in: .whitespacesAndNewlines) {
                self.masterPromptTemplate = Self.defaultMasterTemplate
            } else if legacyMaster.contains("{{aspect_ratio}}") {
                self.masterPromptTemplate = legacyMaster
            } else {
                self.masterPromptTemplate = legacyMaster.replacingOccurrences(of: "4:3", with: "{{aspect_ratio}}")
            }
        } else {
            self.masterPromptTemplate = Self.defaultMasterTemplate
        }

        if let extend = try container.decodeIfPresent(String.self, forKey: .extendPromptTemplate) {
            self.extendPromptTemplate = extend
        } else if let legacyExtend = try container.decodeIfPresent(String.self, forKey: .prompt3x4Template) {
            let trimmed = legacyExtend.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed == Self.legacyDefault3x4Template.trimmingCharacters(in: .whitespacesAndNewlines) {
                self.extendPromptTemplate = Self.defaultExtendTemplate
            } else if legacyExtend.contains("{{aspect_ratio}}") {
                self.extendPromptTemplate = legacyExtend
            } else {
                self.extendPromptTemplate = legacyExtend.replacingOccurrences(of: "3:4", with: "{{aspect_ratio}}")
            }
        } else {
            self.extendPromptTemplate = Self.defaultExtendTemplate
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(name, forKey: .name)
        try container.encode(isDefault, forKey: .isDefault)
        try container.encode(titleSplitSystemPrompt, forKey: .titleSplitSystemPrompt)
        try container.encode(masterPromptTemplate, forKey: .masterPromptTemplate)
        try container.encode(extendPromptTemplate, forKey: .extendPromptTemplate)
        try container.encode(createdAt, forKey: .createdAt)
    }

    static func makeBuiltInDefault() -> PromptPreset {
        PromptPreset(
            name: "暗黑超广角立体字（默认）",
            isDefault: true,
            titleSplitSystemPrompt: defaultTitleSplitPrompt,
            masterPromptTemplate: defaultMasterTemplate,
            extendPromptTemplate: defaultExtendTemplate
        )
    }
}

enum GenerationPhase: String, Codable, Sendable {
    case idle
    case splittingTitle
    case generatingMaster
    case generatingExtensions
    case completed
    case failed

    var shortButtonText: String {
        switch self {
        case .splittingTitle: return "拆标题..."
        case .generatingMaster: return "生成中..."
        case .generatingExtensions: return "延展中..."
        default: return "处理中..."
        }
    }
}

struct GenerationRecord: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var topic: String
    var mainTitle: String
    var subTitle: String
    var referenceImageName: String
    var promptPresetName: String
    var slots: [CanvasSlot]
    var errorMessage: String?
    var createdAt: Date = Date()

    var masterSlot: CanvasSlot? {
        slots.first
    }

    var primaryPreviewFilename: String? {
        slots.first(where: { $0.imageFilename != nil })?.imageFilename
    }

    var generatedRatioLabels: [String] {
        slots.filter { $0.hasImage }.map(\.aspectRatio.label)
    }

    private enum CodingKeys: String, CodingKey {
        case id, topic, mainTitle, subTitle, referenceImageName, promptPresetName, slots, errorMessage, createdAt
        case usedPrompt4x3, usedPrompt3x4, image4x3Filename, image3x4Filename
    }

    init(
        id: UUID = UUID(),
        topic: String,
        mainTitle: String,
        subTitle: String,
        referenceImageName: String,
        promptPresetName: String,
        slots: [CanvasSlot],
        errorMessage: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.topic = topic
        self.mainTitle = mainTitle
        self.subTitle = subTitle
        self.referenceImageName = referenceImageName
        self.promptPresetName = promptPresetName
        self.slots = slots
        self.errorMessage = errorMessage
        self.createdAt = createdAt
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try container.decodeIfPresent(UUID.self, forKey: .id) ?? UUID()
        self.topic = try container.decodeIfPresent(String.self, forKey: .topic) ?? ""
        self.mainTitle = try container.decodeIfPresent(String.self, forKey: .mainTitle) ?? ""
        self.subTitle = try container.decodeIfPresent(String.self, forKey: .subTitle) ?? ""
        self.referenceImageName = try container.decodeIfPresent(String.self, forKey: .referenceImageName) ?? ""
        self.promptPresetName = try container.decodeIfPresent(String.self, forKey: .promptPresetName) ?? ""
        self.errorMessage = try container.decodeIfPresent(String.self, forKey: .errorMessage)
        self.createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()

        if let decodedSlots = try container.decodeIfPresent([CanvasSlot].self, forKey: .slots), !decodedSlots.isEmpty {
            self.slots = decodedSlots
        } else {
            let prompt4x3 = try container.decodeIfPresent(String.self, forKey: .usedPrompt4x3)
            let prompt3x4 = try container.decodeIfPresent(String.self, forKey: .usedPrompt3x4)
            let file4x3 = try container.decodeIfPresent(String.self, forKey: .image4x3Filename)
            let file3x4 = try container.decodeIfPresent(String.self, forKey: .image3x4Filename)

            var migrated: [CanvasSlot] = [
                CanvasSlot(
                    aspectRatio: .r4x3,
                    imageFilename: file4x3,
                    usedPrompt: prompt4x3,
                    pixelSize: ImageResolutionCatalog.pixelSize(for: .r4x3, tier: .tier1K)
                )
            ]
            if file3x4 != nil || prompt3x4 != nil {
                migrated.append(
                    CanvasSlot(
                        aspectRatio: .r3x4,
                        imageFilename: file3x4,
                        usedPrompt: prompt3x4,
                        pixelSize: ImageResolutionCatalog.pixelSize(for: .r3x4, tier: .tier1K)
                    )
                )
            }
            self.slots = migrated
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(topic, forKey: .topic)
        try container.encode(mainTitle, forKey: .mainTitle)
        try container.encode(subTitle, forKey: .subTitle)
        try container.encode(referenceImageName, forKey: .referenceImageName)
        try container.encode(promptPresetName, forKey: .promptPresetName)
        try container.encode(slots, forKey: .slots)
        try container.encodeIfPresent(errorMessage, forKey: .errorMessage)
        try container.encode(createdAt, forKey: .createdAt)
    }
}

struct TitleSplitResult: Codable, Sendable {
    var mainTitle: String
    var subTitle: String

    enum CodingKeys: String, CodingKey {
        case mainTitle = "main_title"
        case subTitle = "sub_title"
    }
}
