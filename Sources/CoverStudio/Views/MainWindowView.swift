import SwiftUI

struct MainWindowView: View {
    @Bindable var viewModel: StudioViewModel

    var body: some View {
        ZStack(alignment: .top) {
            TheaterTheme.bg
                .ignoresSafeArea()

            VStack(spacing: 0) {
                topHeaderBar
                Divider().overlay(TheaterTheme.borderSubtle)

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
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            if let toast = viewModel.toastMessage {
                HStack(spacing: 8) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(TheaterTheme.success)
                    Text(toast)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TheaterTheme.textPrimary)
                    Button {
                        viewModel.toastMessage = nil
                    } label: {
                        Image(systemName: "xmark")
                            .font(.caption2)
                            .foregroundStyle(TheaterTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 9)
                .background(TheaterTheme.surfaceElevated, in: Capsule())
                .overlay(Capsule().stroke(TheaterTheme.border, lineWidth: 1))
                .shadow(color: .black.opacity(0.45), radius: 14, y: 6)
                .padding(.top, 14)
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .foregroundStyle(TheaterTheme.textPrimary)
    }

    private var topHeaderBar: some View {
        HStack(spacing: 18) {
            // Leave comfortable inset for macOS traffic-light window buttons
            HStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 4)
                    .fill(TheaterTheme.accent)
                    .frame(width: 10, height: 10)
                Text("COVERSTUDIO")
                    .font(.system(size: 14, weight: .heavy))
                    .tracking(1.4)
                    .foregroundStyle(TheaterTheme.textPrimary)
            }
            .padding(.leading, 68)

            HStack(spacing: 4) {
                ForEach(SidebarSection.allCases) { section in
                    let isSelected = viewModel.selectedSection == section
                    Button {
                        withAnimation(.easeOut(duration: 0.16)) {
                            viewModel.selectedSection = section
                        }
                    } label: {
                        HStack(spacing: 6) {
                            Image(systemName: section.systemImage)
                                .font(.system(size: 12))
                            Text(section.rawValue)
                                .font(.system(size: 13, weight: isSelected ? .semibold : .regular))
                        }
                        .foregroundStyle(isSelected ? TheaterTheme.textPrimary : TheaterTheme.textSecondary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .background(
                            RoundedRectangle(cornerRadius: 7)
                                .fill(isSelected ? TheaterTheme.surfaceElevated : Color.clear)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 7)
                                .stroke(isSelected ? TheaterTheme.accent.opacity(0.6) : Color.clear, lineWidth: 1)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(3)
            .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 9))
            .overlay(RoundedRectangle(cornerRadius: 9).stroke(TheaterTheme.borderSubtle, lineWidth: 1))

            Spacer()

            HStack(spacing: 8) {
                statusBadge(
                    label: viewModel.settings.enableTitleSplitting
                        ? (viewModel.settings.textLLM.isConfigured ? viewModel.settings.textLLM.model : "文本模型未配置")
                        : "拆标题已关闭",
                    ok: !viewModel.settings.enableTitleSplitting || viewModel.settings.textLLM.isConfigured
                ) {
                    viewModel.selectedSection = .settings
                }

                statusBadge(
                    label: viewModel.settings.imageGen.isConfigured
                        ? "\(viewModel.settings.imageGen.model) · \(resolutionTierLabel)"
                        : "生图模型未配置",
                    ok: viewModel.settings.imageGen.isConfigured
                ) {
                    viewModel.selectedSection = .settings
                }
            }
            .padding(.trailing, 16)
        }
        .frame(height: 52)
        .background(TheaterTheme.surface.opacity(0.75))
    }

    private var resolutionTierLabel: String {
        switch viewModel.settings.imageGen.size4x3 {
        case "1152x864": return "1K"
        case "1792x1344": return "1.5K"
        case "2304x1728", "2368x1776": return "2K"
        default: return viewModel.settings.imageGen.size4x3
        }
    }

    private func statusBadge(label: String, ok: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Circle()
                    .fill(ok ? TheaterTheme.success : TheaterTheme.accent)
                    .frame(width: 6, height: 6)
                Text(label)
                    .font(.system(size: 11, weight: .medium).monospacedDigit())
                    .foregroundStyle(TheaterTheme.textSecondary)
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(TheaterTheme.bg, in: Capsule())
            .overlay(Capsule().stroke(TheaterTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }
}
