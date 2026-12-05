import Foundation

enum PosterAspect: String, Hashable, Sendable {
    case ratio4x3
    case ratio3x4
}

struct ResolutionOption: Identifiable, Hashable, Sendable {
    let value: String
    let tier: String
    let isDefault: Bool

    var id: String { value }

    var compactLabel: String {
        let formatted = ImageResolutionCatalog.formattedDimension(value)
        return tier.isEmpty ? formatted : "\(formatted) · \(tier)"
    }

    var menuLabel: String {
        isDefault ? "\(compactLabel)（默认）" : compactLabel
    }
}

enum ImageResolutionCatalog {
    static let standard4x3: [ResolutionOption] = [
        ResolutionOption(value: "1152x864", tier: "1K", isDefault: true),
        ResolutionOption(value: "1792x1344", tier: "1.5K", isDefault: false),
        ResolutionOption(value: "2304x1728", tier: "2K", isDefault: false),
        ResolutionOption(value: "2368x1776", tier: "2K Ark", isDefault: false)
    ]

    static let standard3x4: [ResolutionOption] = [
        ResolutionOption(value: "864x1152", tier: "1K", isDefault: true),
        ResolutionOption(value: "1344x1792", tier: "1.5K", isDefault: false),
        ResolutionOption(value: "1728x2304", tier: "2K", isDefault: false),
        ResolutionOption(value: "1776x2368", tier: "2K Ark", isDefault: false)
    ]

    static func options4x3(including current: String) -> [ResolutionOption] {
        let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !standard4x3.contains(where: { $0.value == trimmed }) else {
            return standard4x3
        }
        return standard4x3 + [ResolutionOption(value: trimmed, tier: "自定义", isDefault: false)]
    }

    static func options3x4(including current: String) -> [ResolutionOption] {
        let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !standard3x4.contains(where: { $0.value == trimmed }) else {
            return standard3x4
        }
        return standard3x4 + [ResolutionOption(value: trimmed, tier: "自定义", isDefault: false)]
    }

    static func tierLabel(for size: String) -> String {
        let normalized = size.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let option = (standard4x3 + standard3x4).first(where: { $0.value.lowercased() == normalized }) {
            return option.tier.hasPrefix("2K") ? "2K" : option.tier
        }
        return formattedDimension(size)
    }

    static func compactLabel(for size: String, is3x4: Bool) -> String {
        let list = is3x4 ? options3x4(including: size) : options4x3(including: size)
        if let matched = list.first(where: { $0.value == size }) {
            return matched.compactLabel
        }
        return formattedDimension(size)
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
    var size4x3: String = "1152x864"
    var size3x4: String = "864x1152"
    var disableWatermark: Bool = true
    var timeoutSeconds: Double = 180

    var isConfigured: Bool {
        !baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty &&
        !model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

struct AppSettings: Codable, Equatable, Sendable {
    var textLLM: TextLLMConfig = TextLLMConfig()
    var imageGen: ImageGenConfig = ImageGenConfig()
    var defaultExportPath: String = ""
    var autoChain3x4Default: Bool = false
    var enableTitleSplitting: Bool = true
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
    var prompt4x3Template: String
    var prompt3x4Template: String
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

    static let default4x3Template = """
视频主题：{{topic}}
主标题文字：{{main_title}}
副标题文字：{{sub_title}}

请你帮我制作一个4:3满画幅封面，画面内容铺满整个画幅的四个角落，人物使用14mm超广角镜头近距离拍摄，呈现出强烈的近大远小透视张力，人物摆出自然有表现力的姿势凸显视频主题。采用主标题+副标题的格式，必须足够吸引人，标题文字严格使用上面给出的“{{main_title}}”作为主标题、“{{sub_title}}”作为副标题，不得自行编造或重复文字；标题的文字需要足够巨大，立体感十足，像是真的字一样；不得添加过多的虚拟元素，减少AI味；不得添加你虚构的内容，如电脑实际页面等。配色风格请用橙白色、蓝白色。封面背景为深色系真实室内环境，画面四角完整自然、具有强对比轮廓光，巨大关键词+强纵深空间感。
比例：4:3。人物请使用我提供的参考图中的人物。
"""

    static let default3x4Template = """
基于参考图重新构图并延展制作 3:4 竖版满画幅封面，画面内容完整铺满画幅边缘与四个角落。严禁对参考图中的人物、手部和文字做任何横向或纵向的强制压缩、拉伸变形，严禁裁剪或丢失参考图中的任何元素。完整保留参考图中的人物形象、服装、手势动作和强对比轮廓光，完整保留所有巨大的3D立体文字及其橙白、蓝白配色和真实质感（文字清晰完整、无遮挡、无裁边），保持深色高对比真实室内背景与超广角强纵深空间感。通过上下自然延展深色室内背景与人物构图，使人物与全部标题文字在 3:4 竖版画面中完整呈现、比例正常、无水印。
"""

    static func makeBuiltInDefault() -> PromptPreset {
        PromptPreset(
            name: "暗黑超广角立体字（默认）",
            isDefault: true,
            titleSplitSystemPrompt: defaultTitleSplitPrompt,
            prompt4x3Template: default4x3Template,
            prompt3x4Template: default3x4Template
        )
    }
}

enum GenerationPhase: String, Codable, Sendable {
    case idle
    case splittingTitle
    case generating4x3
    case generating3x4
    case completed
    case failed

    var displayText: String {
        switch self {
        case .idle: return "就绪"
        case .splittingTitle: return "1/3 正在调用文本大模型拆分主副标题..."
        case .generating4x3: return "2/3 正在生成 4:3 横版封面..."
        case .generating3x4: return "3/3 正在基于 4:3 延展生成 3:4 竖版封面..."
        case .completed: return "生成完成"
        case .failed: return "生成失败"
        }
    }

    var shortButtonText: String {
        switch self {
        case .splittingTitle: return "拆分标题中..."
        case .generating4x3: return "生成 4:3 中..."
        case .generating3x4: return "生成 3:4 中..."
        default: return "处理中..."
        }
    }
}

struct GenerationRecord: Codable, Identifiable, Equatable, Sendable {
    var id: UUID = UUID()
    var topic: String
    var mainTitle: String
    var subTitle: String
    var usedPrompt4x3: String
    var usedPrompt3x4: String?
    var referenceImageName: String
    var promptPresetName: String
    var image4x3Filename: String?
    var image3x4Filename: String?
    var errorMessage: String?
    var createdAt: Date = Date()
}

struct TitleSplitResult: Codable, Sendable {
    var mainTitle: String
    var subTitle: String

    enum CodingKeys: String, CodingKey {
        case mainTitle = "main_title"
        case subTitle = "sub_title"
    }
}
