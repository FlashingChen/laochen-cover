import SwiftUI

struct SettingsView: View {
    @Bindable var viewModel: StudioViewModel
    @State private var showTextKey = false
    @State private var showImageKey = false

    private let sizes4x3: [(value: String, label: String)] = [
        ("1152x864", "1152 × 864 · 1K（默认推荐）"),
        ("1792x1344", "1792 × 1344 · 1.5K"),
        ("2304x1728", "2304 × 1728 · 2K")
    ]

    private let sizes3x4: [(value: String, label: String)] = [
        ("864x1152", "864 × 1152 · 1K（默认推荐）"),
        ("1344x1792", "1344 × 1792 · 1.5K"),
        ("1728x2304", "1728 × 2304 · 2K")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("接口与工作流配置")
                            .font(.system(size: 20, weight: .bold))
                        Text("文本大模型与生图接口完全独立，所有密钥与配置仅保存在本地。")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textSecondary)
                    }
                    Spacer()
                    Button("保存全部配置") {
                        viewModel.persistSettings()
                    }
                    .buttonStyle(TheaterPrimaryButtonStyle())
                }

                HStack(alignment: .top, spacing: 20) {
                    textLLMSection
                    imageGenSection
                }

                workflowSection
            }
            .padding(24)
            .frame(maxWidth: 1120)
        }
        .frame(maxWidth: .infinity)
        .background(TheaterTheme.bg)
    }

    private var textLLMSection: some View {
        settingsCard(title: "文本大模型 · 拆分主副标题", subtitle: "OpenAI 兼容 /chat/completions 接口") {
            Toggle("生成前先用文本大模型自动拆分主副标题", isOn: $viewModel.settings.enableTitleSplitting)
                .toggleStyle(.switch)
                .font(.system(size: 13))
                .onChange(of: viewModel.settings.enableTitleSplitting) { _, _ in viewModel.persistSettings() }

            fieldRow("Base URL") {
                TextField("https://api.openai.com/v1", text: $viewModel.settings.textLLM.baseURL)
                    .theaterField()
                if let resolved = try? TextLLMService.resolveChatCompletionsURL(from: viewModel.settings.textLLM.baseURL) {
                    Text(resolved.absoluteString)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(TheaterTheme.textDim)
                }
            }

            fieldRow("API Key") {
                HStack(spacing: 8) {
                    if showTextKey {
                        TextField("sk-...", text: $viewModel.settings.textLLM.apiKey)
                            .theaterField()
                    } else {
                        SecureField("sk-...", text: $viewModel.settings.textLLM.apiKey)
                            .theaterField()
                    }
                    Button {
                        showTextKey.toggle()
                    } label: {
                        Image(systemName: showTextKey ? "eye.slash" : "eye")
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(TheaterGhostButtonStyle())
                }
            }

            fieldRow("Model Name") {
                TextField("gpt-4o-mini / deepseek-chat", text: $viewModel.settings.textLLM.model)
                    .theaterField()
            }

            fieldRow("Temperature (\(String(format: "%.2f", viewModel.settings.textLLM.temperature)))") {
                Slider(value: $viewModel.settings.textLLM.temperature, in: 0...1.2, step: 0.05)
                    .tint(TheaterTheme.accent)
            }

            HStack(spacing: 10) {
                Button {
                    viewModel.persistSettings()
                    viewModel.testTextConnection()
                } label: {
                    if viewModel.isTestingTextAPI {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("测试文本模型连接")
                    }
                }
                .buttonStyle(TheaterGhostButtonStyle(highlighted: true))
                .disabled(viewModel.isTestingTextAPI)

                if let status = viewModel.textTestStatus {
                    Text(status)
                        .font(.system(size: 12))
                        .foregroundStyle(TheaterTheme.textSecondary)
                        .lineLimit(2)
                }
            }
        }
    }

    private var imageGenSection: some View {
        settingsCard(title: "生图模型 · Seedream 5.5", subtitle: "火山方舟 Ark 或兼容 /images/generations 接口") {
            fieldRow("Base URL") {
                TextField("https://ark.cn-beijing.volces.com/api/v3", text: $viewModel.settings.imageGen.baseURL)
                    .theaterField()
                if let resolved = try? ImageGenService.resolveGenerationsURL(from: viewModel.settings.imageGen.baseURL) {
                    Text(resolved.absoluteString)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(TheaterTheme.textDim)
                }
            }

            fieldRow("API Key") {
                HStack(spacing: 8) {
                    if showImageKey {
                        TextField("ark-...", text: $viewModel.settings.imageGen.apiKey)
                            .theaterField()
                    } else {
                        SecureField("ark-...", text: $viewModel.settings.imageGen.apiKey)
                            .theaterField()
                    }
                    Button {
                        showImageKey.toggle()
                    } label: {
                        Image(systemName: showImageKey ? "eye.slash" : "eye")
                            .frame(width: 28, height: 28)
                    }
                    .buttonStyle(TheaterGhostButtonStyle())
                }
            }

            fieldRow("Model ID") {
                TextField("doubao-seedream-5-5-261028", text: $viewModel.settings.imageGen.model)
                    .theaterField()
            }

            HStack(spacing: 12) {
                fieldRow("4:3 分辨率") {
                    Picker("", selection: $viewModel.settings.imageGen.size4x3) {
                        ForEach(sizes4x3, id: \.value) { item in
                            Text(item.label).tag(item.value)
                        }
                    }
                    .labelsHidden()
                }

                fieldRow("3:4 分辨率") {
                    Picker("", selection: $viewModel.settings.imageGen.size3x4) {
                        ForEach(sizes3x4, id: \.value) { item in
                            Text(item.label).tag(item.value)
                        }
                    }
                    .labelsHidden()
                }
            }

            Toggle("关闭 AI 水印（watermark = false）", isOn: $viewModel.settings.imageGen.disableWatermark)
                .toggleStyle(.switch)
                .font(.system(size: 13))

            HStack(spacing: 10) {
                Button {
                    viewModel.persistSettings()
                    viewModel.testImageConnection()
                } label: {
                    if viewModel.isTestingImageAPI {
                        ProgressView().controlSize(.small)
                    } else {
                        Text("测试生图接口连接")
                    }
                }
                .buttonStyle(TheaterGhostButtonStyle(highlighted: true))
                .disabled(viewModel.isTestingImageAPI)

                if let status = viewModel.imageTestStatus {
                    Text(status)
                        .font(.system(size: 12))
                        .foregroundStyle(TheaterTheme.textSecondary)
                        .lineLimit(2)
                }
            }
        }
    }

    private var workflowSection: some View {
        settingsCard(title: "工作流与本地导出", subtitle: "本地数据与批量导出偏好") {
            Toggle("启动时默认开启「4:3 完成后自动连跑 3:4」", isOn: $viewModel.settings.autoChain3x4Default)
                .toggleStyle(.switch)
                .font(.system(size: 13))

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("默认导出目录")
                        .font(.system(size: 13, weight: .medium))
                    Text(viewModel.settings.defaultExportPath.isEmpty ? "每次导出时弹窗选择" : viewModel.settings.defaultExportPath)
                        .font(.system(size: 12))
                        .foregroundStyle(TheaterTheme.textSecondary)
                }
                Spacer()
                Button("选择目录...") {
                    viewModel.chooseDefaultExportDirectory()
                }
                .buttonStyle(TheaterGhostButtonStyle())

                if !viewModel.settings.defaultExportPath.isEmpty {
                    Button("清除") {
                        viewModel.settings.defaultExportPath = ""
                        viewModel.persistSettings()
                    }
                    .buttonStyle(TheaterGhostButtonStyle())
                }
            }

            Divider().overlay(TheaterTheme.borderSubtle)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("本地应用数据目录")
                        .font(.system(size: 13, weight: .medium))
                    Text(StorageService.shared.baseDirectory.path)
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(TheaterTheme.textDim)
                }
                Spacer()
                Button("在 Finder 打开") {
                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: StorageService.shared.baseDirectory.path)
                }
                .buttonStyle(TheaterGhostButtonStyle())
            }
        }
    }

    private func settingsCard<Content: View>(
        title: String,
        subtitle: String,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.system(size: 15, weight: .bold))
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(TheaterTheme.textSecondary)
            }
            Divider().overlay(TheaterTheme.borderSubtle)
            content()
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).stroke(TheaterTheme.border, lineWidth: 1))
    }

    private func fieldRow<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(TheaterTheme.textSecondary)
            content()
        }
    }
}
