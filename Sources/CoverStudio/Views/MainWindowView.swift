import SwiftUI

struct MainWindowView: View {
    @Bindable var viewModel: StudioViewModel
    @Namespace private var navNamespace
    @Namespace private var heroNamespace
    @State private var hoveredSection: SidebarSection?
    @State private var pendingSection: SidebarSection?
    @State private var movingForward: Bool = true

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
                        StudioView(viewModel: viewModel, heroNamespace: heroNamespace)
                    case .presets:
                        PresetsView(viewModel: viewModel)
                    case .history:
                        HistoryView(viewModel: viewModel, heroNamespace: heroNamespace)
                    case .settings:
                        SettingsView(viewModel: viewModel)
                    }
                }
                .id(viewModel.selectedSection)
                .transition(.push(from: movingForward ? .trailing : .leading))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .animation(TheaterTheme.quickSpring, value: viewModel.errorMessage)

            if let toast = viewModel.toast {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(TheaterTheme.success)
                    Text(toast.message)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TheaterTheme.textPrimary)
                    Button {
                        withAnimation(TheaterTheme.quickSpring) {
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
                        withAnimation(TheaterTheme.quickSpring) {
                            viewModel.clearToast()
                        }
                    }
                }
            }

            if let payload = viewModel.lightboxPayload {
                heroLightboxOverlay(payload)
                    .zIndex(100)
            }
        }
        .animation(TheaterTheme.quickSpring, value: viewModel.toast?.id)
        .foregroundStyle(TheaterTheme.textPrimary)
        .onKeyPress(.escape) {
            if viewModel.lightboxPayload != nil {
                withAnimation(TheaterTheme.heroSpring) {
                    viewModel.lightboxPayload = nil
                }
                return .handled
            }
            return .ignored
        }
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
                    performSectionSwitch(target)
                }
                pendingSection = nil
            }
            Button("放弃修改", role: .destructive) {
                viewModel.discardPromptDraft()
                if let target = pendingSection {
                    performSectionSwitch(target)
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

    private func heroLightboxOverlay(_ payload: HeroLightboxPayload) -> some View {
        GeometryReader { geo in
            let maxW = max(460, geo.size.width - 140)
            let maxH = max(360, geo.size.height - 140)
            let imgW = max(payload.image.size.width, 1)
            let imgH = max(payload.image.size.height, 1)
            let ratio = imgW / imgH
            let targetH = min(maxH, maxW / ratio)
            let targetW = targetH * ratio

            ZStack {
                Color.black.opacity(0.86)
                    .ignoresSafeArea()
                    .transition(.opacity)
                    .onTapGesture {
                        withAnimation(TheaterTheme.heroSpring) {
                            viewModel.lightboxPayload = nil
                        }
                    }

                VStack(spacing: 14) {
                    HStack(spacing: 12) {
                        Text(payload.title)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(TheaterTheme.textPrimary)
                        if !payload.subtitle.isEmpty {
                            Text(payload.subtitle)
                                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                                .tracking(TheaterTheme.labelTracking)
                                .foregroundStyle(TheaterTheme.accent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .background(TheaterTheme.surfaceElevated, in: Capsule())
                        }
                        Spacer()
                        Button {
                            withAnimation(TheaterTheme.heroSpring) {
                                viewModel.lightboxPayload = nil
                            }
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 12, weight: .bold))
                                .foregroundStyle(TheaterTheme.textPrimary)
                                .frame(width: 30, height: 30)
                                .background(TheaterTheme.surfaceElevated, in: Circle())
                                .overlay(Circle().stroke(TheaterTheme.border, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                        .help("关闭放大视图 (Esc)")
                    }
                    .frame(width: max(targetW, 280))

                    Image(nsImage: payload.image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: targetW, height: targetH)
                        .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.cardRadius))
                        .matchedGeometryEffect(id: payload.id, in: heroNamespace, isSource: true)
                        .overlay(
                            RoundedRectangle(cornerRadius: TheaterTheme.cardRadius)
                                .stroke(TheaterTheme.border.opacity(0.9), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.65), radius: 32, y: 14)
                        .onTapGesture {
                            withAnimation(TheaterTheme.heroSpring) {
                                viewModel.lightboxPayload = nil
                            }
                        }
                }
            }
        }
    }

    private func requestSectionSwitch(_ target: SidebarSection) {
        guard target != viewModel.selectedSection else { return }
        if viewModel.selectedSection == .presets && viewModel.hasUnsavedPromptDraft {
            pendingSection = target
        } else {
            performSectionSwitch(target)
        }
    }

    private func performSectionSwitch(_ target: SidebarSection) {
        let cases = SidebarSection.allCases
        let oldIdx = cases.firstIndex(of: viewModel.selectedSection) ?? 0
        let newIdx = cases.firstIndex(of: target) ?? 0
        movingForward = newIdx >= oldIdx
        withAnimation(TheaterTheme.morphSpring) {
            viewModel.selectedSection = target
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
                withAnimation(TheaterTheme.quickSpring) {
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
                Text("老陈封面")
                    .font(.system(size: 15, weight: .bold))
                    .tracking(0.6)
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
                        .background {
                            if isSelected {
                                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                    .fill(TheaterTheme.surfaceElevated)
                                    .overlay(
                                        RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                            .stroke(TheaterTheme.accent.opacity(0.85), lineWidth: 1)
                                    )
                                    .matchedGeometryEffect(id: "navActivePill", in: navNamespace)
                            } else if isHovered {
                                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                    .fill(TheaterTheme.surfaceHover.opacity(0.5))
                            }
                        }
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
        viewModel.settings.imageGen.resolutionTier.label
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
