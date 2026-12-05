import SwiftUI

struct SettingsView: View {
    private enum FocusField: Hashable {
        case textBaseURL
        case textAPIKey
        case textModel
        case imageBaseURL
        case imageAPIKey
        case imageModel
    }

    @Bindable var viewModel: StudioViewModel
    @FocusState private var focusedField: FocusField?
    @State private var showTextKey = false
    @State private var showImageKey = false
    @State private var showSize4x3Popover = false
    @State private var showSize3x4Popover = false

    private var options4x3: [ResolutionOption] {
        ImageResolutionCatalog.options4x3(including: viewModel.settings.imageGen.size4x3)
    }

    private var options3x4: [ResolutionOption] {
        ImageResolutionCatalog.options3x4(including: viewModel.settings.imageGen.size3x4)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                HStack(alignment: .center, spacing: 12) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("接口与工作流配置")
                            .font(.system(size: 20, weight: .bold))
                        Text("文本大模型与生图接口完全独立，所有密钥与配置仅保存在本地。")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textSecondary)
                    }
                    Spacer()

                    if viewModel.hasUnsavedSettings {
                        Text("未保存更改")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(TheaterTheme.labelTracking)
                            .foregroundStyle(TheaterTheme.accent)
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(TheaterTheme.accent.opacity(0.14), in: Capsule())
                            .overlay(Capsule().stroke(TheaterTheme.accent.opacity(0.45), lineWidth: 1))

                        Button("还原") {
                            viewModel.revertUnsavedSettings()
                        }
                        .buttonStyle(TheaterGhostButtonStyle(height: 36))

                        Button("保存全部配置") {
                            viewModel.persistSettings()
                        }
                        .buttonStyle(TheaterPrimaryButtonStyle(height: 36))
                    } else {
                        Text("已保存")
                            .font(.system(size: 11, weight: .semibold))
                            .tracking(TheaterTheme.labelTracking)
                            .foregroundStyle(TheaterTheme.textDim)

                        Button("保存全部配置") { }
                            .buttonStyle(TheaterGhostButtonStyle(height: 36))
                            .disabled(true)
                    }
                }

                HStack(alignment: .top, spacing: 16) {
                    textLLMSection
                    imageGenSection
                }
                .fixedSize(horizontal: false, vertical: true)

                workflowSection
            }
            .padding(20)
            .frame(maxWidth: 1120)
        }
        .frame(maxWidth: .infinity)
        .background(TheaterTheme.bg)
        .onChange(of: viewModel.settings.textLLM.baseURL) { _, _ in viewModel.clearTextTestResult() }
        .onChange(of: viewModel.settings.textLLM.apiKey) { _, _ in viewModel.clearTextTestResult() }
        .onChange(of: viewModel.settings.textLLM.model) { _, _ in viewModel.clearTextTestResult() }
        .onChange(of: viewModel.settings.imageGen.baseURL) { _, _ in viewModel.clearImageTestResult() }
        .onChange(of: viewModel.settings.imageGen.apiKey) { _, _ in viewModel.clearImageTestResult() }
        .onChange(of: viewModel.settings.imageGen.model) { _, _ in viewModel.clearImageTestResult() }
    }

    private var textLLMSection: some View {
        settingsCard(title: "文本大模型 · 拆分主副标题", subtitle: "OpenAI 兼容 /chat/completions 接口") {
            Toggle("生成前先用文本大模型自动拆分主副标题", isOn: $viewModel.settings.enableTitleSplitting)
                .toggleStyle(TheaterSwitchToggleStyle())
                .font(.system(size: 13))

            fieldRow("Base URL") {
                TextField("https://api.openai.com/v1", text: $viewModel.settings.textLLM.baseURL)
                    .theaterField(focused: focusedField == .textBaseURL)
                    .focused($focusedField, equals: .textBaseURL)
                if let resolved = try? TextLLMService.resolveChatCompletionsURL(from: viewModel.settings.textLLM.baseURL) {
                    Text(resolved.absoluteString)
                        .font(.system(size: 11, design: .monospaced))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            fieldRow("API Key") {
                HStack(spacing: 8) {
                    if showTextKey {
                        TextField("sk-...", text: $viewModel.settings.textLLM.apiKey)
                            .theaterField(focused: focusedField == .textAPIKey)
                            .focused($focusedField, equals: .textAPIKey)
                    } else {
                        SecureField("sk-...", text: $viewModel.settings.textLLM.apiKey)
                            .theaterField(focused: focusedField == .textAPIKey)
                            .focused($focusedField, equals: .textAPIKey)
                    }
                    Button {
                        showTextKey.toggle()
                    } label: {
                        Image(systemName: showTextKey ? "eye.slash" : "eye")
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(TheaterGhostButtonStyle(height: 36))
                    .help(showTextKey ? "隐藏 API Key" : "显示 API Key")
                    .accessibilityLabel(showTextKey ? "隐藏文本模型 API Key" : "显示文本模型 API Key")
                }
            }

            fieldRow("Model Name") {
                TextField("gpt-4o-mini / deepseek-chat", text: $viewModel.settings.textLLM.model)
                    .theaterField(focused: focusedField == .textModel)
                    .focused($focusedField, equals: .textModel)
            }

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("Temperature")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textSecondary)
                    Spacer()
                    Text(String(format: "%.2f", viewModel.settings.textLLM.temperature))
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.accent)
                }
                Slider(value: $viewModel.settings.textLLM.temperature, in: 0...1.2, step: 0.05)
                    .tint(TheaterTheme.accent)
            }

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Button {
                        viewModel.testTextConnection()
                    } label: {
                        HStack(spacing: 6) {
                            if viewModel.isTestingTextAPI {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(TheaterTheme.textSecondary)
                            }
                            Text(viewModel.isTestingTextAPI ? "测试中..." : "测试文本模型连接")
                        }
                    }
                    .buttonStyle(TheaterGhostButtonStyle(highlighted: true, height: 34))
                    .disabled(viewModel.isTestingTextAPI)
                }

                if let result = viewModel.textTestResult {
                    connectionStatusRow(result)
                }
            }
        }
    }

    private var imageGenSection: some View {
        settingsCard(title: "生图模型 · Seedream 5.5", subtitle: "火山方舟 Ark 或兼容 /images/generations 接口") {
            fieldRow("Base URL") {
                TextField("https://ark.cn-beijing.volces.com/api/v3", text: $viewModel.settings.imageGen.baseURL)
                    .theaterField(focused: focusedField == .imageBaseURL)
                    .focused($focusedField, equals: .imageBaseURL)
                if let resolved = try? ImageGenService.resolveGenerationsURL(from: viewModel.settings.imageGen.baseURL) {
                    Text(resolved.absoluteString)
                        .font(.system(size: 11, design: .monospaced))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            fieldRow("API Key") {
                HStack(spacing: 8) {
                    if showImageKey {
                        TextField("ark-...", text: $viewModel.settings.imageGen.apiKey)
                            .theaterField(focused: focusedField == .imageAPIKey)
                            .focused($focusedField, equals: .imageAPIKey)
                    } else {
                        SecureField("ark-...", text: $viewModel.settings.imageGen.apiKey)
                            .theaterField(focused: focusedField == .imageAPIKey)
                            .focused($focusedField, equals: .imageAPIKey)
                    }
                    Button {
                        showImageKey.toggle()
                    } label: {
                        Image(systemName: showImageKey ? "eye.slash" : "eye")
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(TheaterGhostButtonStyle(height: 36))
                    .help(showImageKey ? "隐藏 API Key" : "显示 API Key")
                    .accessibilityLabel(showImageKey ? "隐藏生图 API Key" : "显示生图 API Key")
                }
            }

            fieldRow("Model ID") {
                TextField("doubao-seedream-5-5-261028", text: $viewModel.settings.imageGen.model)
                    .theaterField(focused: focusedField == .imageModel)
                    .focused($focusedField, equals: .imageModel)
            }

            HStack(spacing: 12) {
                fieldRow("4:3 分辨率") {
                    resolutionDropdown(
                        selection: $viewModel.settings.imageGen.size4x3,
                        options: options4x3,
                        is3x4: false,
                        isPresented: $showSize4x3Popover
                    )
                }

                fieldRow("3:4 分辨率") {
                    resolutionDropdown(
                        selection: $viewModel.settings.imageGen.size3x4,
                        options: options3x4,
                        is3x4: true,
                        isPresented: $showSize3x4Popover
                    )
                }
            }

            Toggle("关闭 AI 水印（watermark = false）", isOn: $viewModel.settings.imageGen.disableWatermark)
                .toggleStyle(TheaterSwitchToggleStyle())
                .font(.system(size: 13))

            Spacer(minLength: 0)

            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 10) {
                    Button {
                        viewModel.testImageConnection()
                    } label: {
                        HStack(spacing: 6) {
                            if viewModel.isTestingImageAPI {
                                ProgressView()
                                    .controlSize(.small)
                                    .tint(TheaterTheme.textSecondary)
                            }
                            Text(viewModel.isTestingImageAPI ? "测试中..." : "测试生图接口连接")
                        }
                    }
                    .buttonStyle(TheaterGhostButtonStyle(highlighted: true, height: 34))
                    .disabled(viewModel.isTestingImageAPI)
                }

                if let result = viewModel.imageTestResult {
                    connectionStatusRow(result)
                }
            }
        }
    }

    private var workflowSection: some View {
        settingsCard(title: "工作流与本地导出", subtitle: "本地数据与批量导出偏好") {
            Toggle("启动时默认开启「4:3 完成后自动连跑 3:4」", isOn: $viewModel.settings.autoChain3x4Default)
                .toggleStyle(TheaterSwitchToggleStyle())
                .font(.system(size: 13))

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("默认导出目录")
                        .font(.system(size: 13, weight: .medium))
                    Text(viewModel.settings.defaultExportPath.isEmpty ? "每次导出时弹窗选择" : viewModel.settings.defaultExportPath)
                        .font(.system(size: 13))
                        .foregroundStyle(TheaterTheme.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Button("选择目录...") {
                    viewModel.chooseDefaultExportDirectory()
                }
                .buttonStyle(TheaterGhostButtonStyle())

                if !viewModel.settings.defaultExportPath.isEmpty {
                    Button("清除") {
                        viewModel.settings.defaultExportPath = ""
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
                        .font(.system(size: 11, design: .monospaced))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                Spacer()
                Button("在 Finder 打开") {
                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: StorageService.shared.baseDirectory.path)
                }
                .buttonStyle(TheaterGhostButtonStyle())
            }
        }
    }

    private func resolutionDropdown(
        selection: Binding<String>,
        options: [ResolutionOption],
        is3x4: Bool,
        isPresented: Binding<Bool>
    ) -> some View {
        Button {
            isPresented.wrappedValue.toggle()
        } label: {
            HStack(spacing: 6) {
                Text(ImageResolutionCatalog.compactLabel(for: selection.wrappedValue, is3x4: is3x4))
                    .font(.system(size: 13).monospacedDigit())
                    .foregroundStyle(TheaterTheme.textPrimary)
                    .lineLimit(1)
                Spacer()
                Image(systemName: "chevron.up.chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(isPresented.wrappedValue ? TheaterTheme.accent : TheaterTheme.textDim)
            }
            .padding(.horizontal, 12)
            .frame(height: 36)
            .frame(maxWidth: .infinity)
            .background(TheaterTheme.bg, in: RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                    .stroke(isPresented.wrappedValue ? TheaterTheme.accent : TheaterTheme.border, lineWidth: isPresented.wrappedValue ? 1.25 : 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
        }
        .buttonStyle(.plain)
        .help(is3x4 ? "选择 3:4 竖版输出分辨率" : "选择 4:3 横版输出分辨率")
        .popover(isPresented: isPresented, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(options) { option in
                    let isSelected = selection.wrappedValue == option.value
                    PopoverRowButton(isSelected: isSelected) {
                        selection.wrappedValue = option.value
                        isPresented.wrappedValue = false
                    } label: {
                        HStack(spacing: 10) {
                            Text(option.menuLabel)
                                .font(.system(size: 13).monospacedDigit())
                                .foregroundStyle(TheaterTheme.textPrimary)
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(TheaterTheme.accent)
                            }
                        }
                    }
                }
            }
            .padding(8)
            .frame(width: 240)
            .background(TheaterTheme.surface)
        }
    }

    private func connectionStatusRow(_ result: ConnectionTestResult) -> some View {
        HStack(alignment: .top, spacing: 6) {
            switch result.status {
            case .testing:
                ProgressView()
                    .controlSize(.mini)
                    .tint(TheaterTheme.textSecondary)
                    .padding(.top, 2)
            case .success:
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(TheaterTheme.success)
                    .padding(.top, 1)
            case .failure:
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 13))
                    .foregroundStyle(TheaterTheme.danger)
                    .padding(.top, 1)
            }
            Text(result.message)
                .font(.system(size: 13))
                .foregroundStyle(result.status == .failure ? TheaterTheme.danger : TheaterTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)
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
                    .font(.system(size: 13))
                    .foregroundStyle(TheaterTheme.textSecondary)
            }
            Divider().overlay(TheaterTheme.borderSubtle)
            content()
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: TheaterTheme.cardRadius))
        .overlay(RoundedRectangle(cornerRadius: TheaterTheme.cardRadius).stroke(TheaterTheme.border, lineWidth: 1))
    }

    private func fieldRow<Content: View>(_ label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .tracking(TheaterTheme.labelTracking)
                .foregroundStyle(TheaterTheme.textSecondary)
            content()
        }
    }
}
