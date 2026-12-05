import SwiftUI

struct MainWindowView: View {
    @Bindable var viewModel: StudioViewModel
    @State private var hoveredSection: SidebarSection?
    @State private var pendingSection: SidebarSection?

    private enum BadgeState {
        case ready
        case warning
        case off

        var dotColor: Color {
            switch self {
            case .ready: return TheaterTheme.success
            case .warning: return TheaterTheme.danger
            case .off: return TheaterTheme.textDim
            }
        }

        var borderColor: Color {
            switch self {
            case .ready: return TheaterTheme.border
            case .warning: return TheaterTheme.danger.opacity(0.45)
            case .off: return TheaterTheme.borderSubtle
            }
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            TheaterTheme.bg
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topHeaderBar
                Divider().overlay(TheaterTheme.borderSubtle)

                if let error = viewModel.errorMessage {
                    globalErrorStrip(error)
                        .padding(.horizontal, 24)
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                Group {
                    switch viewModel.selectedSection {
                    case .studio:
                        StudioView(viewModel: viewModel)
                    case .presets:
                        PresetsView(viewModel: viewModel)
                    case .history:
                        HistoryView(viewModel: viewModel)
                    case .settings:
                        SettingsView(viewModel: viewModel)
                    }
                }
                .id(viewModel.selectedSection)
                .transition(.opacity)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .animation(.easeOut(duration: 0.16), value: viewModel.errorMessage)
            .animation(.easeOut(duration: 0.16), value: viewModel.selectedSection)

            if let toast = viewModel.toast {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(TheaterTheme.success)
                    Text(toast.message)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TheaterTheme.textPrimary)
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            viewModel.clearToast()
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(TheaterTheme.textSecondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("关闭提示")
                    .accessibilityLabel("关闭提示")
                }
                .padding(.leading, 14)
                .padding(.trailing, 8)
                .padding(.vertical, 6)
                .background(TheaterTheme.surfaceElevated, in: Capsule())
                .overlay(Capsule().stroke(TheaterTheme.border, lineWidth: 1))
                .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                .padding(.top, 60)
                .transition(.move(edge: .top).combined(with: .opacity))
                .task(id: toast.id) {
                    try? await Task.sleep(for: .seconds(3))
                    if !Task.isCancelled && viewModel.toast?.id == toast.id {
                        withAnimation(.easeOut(duration: 0.2)) {
                            viewModel.clearToast()
                        }
                    }
                }
            }
        }
        .animation(.easeOut(duration: 0.18), value: viewModel.toast?.id)
        .foregroundStyle(TheaterTheme.textPrimary)
        .confirmationDialog(
            "提示词预设尚未保存",
            isPresented: Binding(
                get: { pendingSection != nil },
                set: { if !$0 { pendingSection = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("保存并切换") {
                viewModel.commitPromptDraft()
                if let target = pendingSection {
                    withAnimation(.easeOut(duration: 0.16)) {
                        viewModel.selectedSection = target
                    }
                }
                pendingSection = nil
            }
            Button("放弃修改", role: .destructive) {
                viewModel.discardPromptDraft()
                if let target = pendingSection {
                    withAnimation(.easeOut(duration: 0.16)) {
                        viewModel.selectedSection = target
                    }
                }
                pendingSection = nil
            }
            Button("取消", role: .cancel) {
                pendingSection = nil
            }
        } message: {
            Text("当前正在编辑的提示词预设「\(viewModel.draftPromptPreset?.name ?? "")」有未保存的修改。")
        }
    }

    private func requestSectionSwitch(_ target: SidebarSection) {
        guard target != viewModel.selectedSection else { return }
        if viewModel.selectedSection == .presets && viewModel.hasUnsavedPromptDraft {
            pendingSection = target
        } else {
            withAnimation(.easeOut(duration: 0.16)) {
                viewModel.selectedSection = target
            }
        }
    }

    private func globalErrorStrip(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 13))
                .foregroundStyle(TheaterTheme.danger)
            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(TheaterTheme.textPrimary)
                .textSelection(.enabled)
            Spacer()
            if message.contains("API 配置") && viewModel.selectedSection != .settings {
                Button("去配置") {
                    requestSectionSwitch(.settings)
                }
                .buttonStyle(TheaterGhostButtonStyle(highlighted: true))
            }
            Button {
                withAnimation(.easeOut(duration: 0.16)) {
                    viewModel.errorMessage = nil
                }
            } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(TheaterTheme.textSecondary)
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("关闭错误提示")
            .accessibilityLabel("关闭错误提示")
        }
        .padding(.leading, 14)
        .padding(.trailing, 8)
        .padding(.vertical, 8)
        .background(TheaterTheme.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
        .overlay(
            RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                .stroke(TheaterTheme.danger.opacity(0.45), lineWidth: 1)
        )
    }

    private var topHeaderBar: some View {
        HStack(spacing: 18) {
            // Comfortable inset for macOS traffic-light window buttons
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: TheaterTheme.microRadius)
                    .fill(TheaterTheme.accent)
                    .frame(width: 10, height: 10)
                Text("COVERSTUDIO")
                    .font(.system(size: 15, weight: .heavy))
                    .tracking(1.4)
                    .foregroundStyle(TheaterTheme.textPrimary)
            }
            .padding(.leading, 84)

            HStack(spacing: 4) {
                ForEach(SidebarSection.allCases) { section in
                    let isSelected = viewModel.selectedSection == section
                    let isHovered = hoveredSection == section
                    Button {
                        requestSectionSwitch(section)
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: section.systemImage)
                                .font(.system(size: 13))
                            Text(section.rawValue)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                        }
                        .foregroundStyle(isSelected ? TheaterTheme.textPrimary : TheaterTheme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                .fill(
                                    isSelected
                                        ? TheaterTheme.surfaceElevated
                                        : (isHovered ? TheaterTheme.surfaceHover.opacity(0.5) : Color.clear)
                                )
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                .stroke(isSelected ? TheaterTheme.accent.opacity(0.85) : Color.clear, lineWidth: 1)
                        )
                        .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
                    }
                    .buttonStyle(.plain)
                    .onHover { hovering in
                        hoveredSection = hovering ? section : (hoveredSection == section ? nil : hoveredSection)
                    }
                }
            }
            .padding(3)
            .background(TheaterTheme.bg, in: RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
            .overlay(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius).stroke(TheaterTheme.borderSubtle, lineWidth: 1))

            Spacer()

            HStack(spacing: 8) {
                let textBadgeState: BadgeState = !viewModel.settings.enableTitleSplitting
                    ? .off
                    : (viewModel.settings.textLLM.isConfigured ? .ready : .warning)
                let textLabel = !viewModel.settings.enableTitleSplitting
                    ? "拆标题已关闭"
                    : (viewModel.settings.textLLM.isConfigured ? viewModel.settings.textLLM.model : "文本模型未配置")

                statusBadge(
                    label: textLabel,
                    state: textBadgeState,
                    helpText: "文本模型状态：\(textLabel)（点击前往 API 配置）"
                ) {
                    requestSectionSwitch(.settings)
                }

                let imageBadgeState: BadgeState = viewModel.settings.imageGen.isConfigured ? .ready : .warning
                let imageLabel = viewModel.settings.imageGen.isConfigured
                    ? "\(viewModel.settings.imageGen.model) · \(resolutionTierLabel)"
                    : "生图模型未配置"

                statusBadge(
                    label: imageLabel,
                    state: imageBadgeState,
                    helpText: "生图模型状态：\(imageLabel)（点击前往 API 配置）"
                ) {
                    requestSectionSwitch(.settings)
                }
            }
            .padding(.trailing, 16)
        }
        .frame(height: 52)
        .background(TheaterTheme.surface)
    }

    private var resolutionTierLabel: String {
        ImageResolutionCatalog.tierLabel(for: viewModel.settings.imageGen.size4x3)
    }

    private func statusBadge(label: String, state: BadgeState, helpText: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(state.dotColor)
                    .frame(width: 6, height: 6)
                Text(label)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .tracking(TheaterTheme.labelTracking)
                    .foregroundStyle(state == .warning ? TheaterTheme.danger : TheaterTheme.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(TheaterTheme.bg, in: Capsule())
            .overlay(Capsule().stroke(state.borderColor, lineWidth: 1))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help(helpText)
        .accessibilityLabel(helpText)
    }
}
