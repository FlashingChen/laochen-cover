import AppKit
import SwiftUI

struct HistoryView: View {
    @Bindable var viewModel: StudioViewModel
    @FocusState private var isSearchFocused: Bool
    @State private var searchText = ""
    @State private var selectedRecordId: UUID?
    @State private var hoveredRecordId: UUID?
    @State private var deletingRecord: GenerationRecord?

    private var filteredRecords: [GenerationRecord] {
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !query.isEmpty else { return viewModel.history }
        return viewModel.history.filter {
            $0.topic.lowercased().contains(query) ||
            $0.mainTitle.lowercased().contains(query) ||
            $0.subTitle.lowercased().contains(query)
        }
    }

    private var selectedRecord: GenerationRecord? {
        if let selectedRecordId, let found = filteredRecords.first(where: { $0.id == selectedRecordId }) {
            return found
        }
        return filteredRecords.first
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Text("历史档案")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundStyle(TheaterTheme.textPrimary)
                    Text("\(viewModel.history.count)")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(TheaterTheme.bg, in: Capsule())
                    Spacer()
                }
                .padding(.horizontal, 14)
                .padding(.top, 14)
                .padding(.bottom, 10)

                HStack(spacing: 8) {
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 13))
                        .foregroundStyle(isSearchFocused ? TheaterTheme.accent : TheaterTheme.textDim)
                    TextField(
                        "",
                        text: $searchText,
                        prompt: Text("搜索主题或标题...").foregroundStyle(TheaterTheme.textDim)
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(TheaterTheme.textPrimary)
                    .focused($isSearchFocused)

                    if !searchText.isEmpty {
                        Button {
                            searchText = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 13))
                                .foregroundStyle(TheaterTheme.textDim)
                                .frame(width: 20, height: 20)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("清空搜索")
                        .accessibilityLabel("清空搜索")
                    }
                }
                .theaterFieldContainer(
                    focused: isSearchFocused,
                    cornerRadius: TheaterTheme.pillRadius,
                    height: 36,
                    horizontalPadding: 10
                )
                .padding(.horizontal, 12)
                .padding(.bottom, 12)

                Divider().overlay(TheaterTheme.borderSubtle)

                if filteredRecords.isEmpty {
                    VStack(spacing: 8) {
                        Image(systemName: "film.stack")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(TheaterTheme.textDim)
                        Text("暂无匹配的历史档案")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        VStack(spacing: 6) {
                            ForEach(filteredRecords) { record in
                                let isSelected = selectedRecord?.id == record.id
                                let isHovered = hoveredRecordId == record.id
                                Button {
                                    selectedRecordId = record.id
                                } label: {
                                    VStack(alignment: .leading, spacing: 5) {
                                        Text(record.topic)
                                            .font(.system(size: 13, weight: .semibold))
                                            .foregroundStyle(TheaterTheme.textPrimary)
                                            .lineLimit(1)
                                        HStack(spacing: 6) {
                                            ratioBadge("4:3", active: record.image4x3Filename != nil, color: TheaterTheme.accent)
                                            ratioBadge("3:4", active: record.image3x4Filename != nil, color: TheaterTheme.secondaryAccent)
                                            Spacer()
                                            Text(record.createdAt.formatted(date: .abbreviated, time: .shortened))
                                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                                                .tracking(TheaterTheme.labelTracking)
                                                .foregroundStyle(TheaterTheme.textDim)
                                        }
                                    }
                                    .padding(10)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(
                                        RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                            .fill(
                                                isSelected
                                                    ? TheaterTheme.surfaceElevated
                                                    : (isHovered ? TheaterTheme.surfaceHover.opacity(0.55) : Color.clear)
                                            )
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                            .stroke(isSelected ? TheaterTheme.accent.opacity(0.65) : Color.clear, lineWidth: 1)
                                    )
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                                .onHover { hovering in
                                    hoveredRecordId = hovering ? record.id : (hoveredRecordId == record.id ? nil : hoveredRecordId)
                                }
                            }
                        }
                        .padding(10)
                    }
                }
            }
            .frame(width: 290)
            .background(TheaterTheme.surface)

            Divider().overlay(TheaterTheme.borderSubtle)

            if let record = selectedRecord {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        HStack(alignment: .top, spacing: 16) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text(record.topic)
                                    .font(.system(size: 20, weight: .bold))
                                    .foregroundStyle(TheaterTheme.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)

                                VStack(alignment: .leading, spacing: 3) {
                                    HStack(spacing: 6) {
                                        Text("主标题")
                                            .font(.system(size: 11, weight: .semibold))
                                            .tracking(TheaterTheme.labelTracking)
                                            .foregroundStyle(TheaterTheme.accent)
                                        Text(record.mainTitle.isEmpty ? "—" : record.mainTitle)
                                            .font(.system(size: 13))
                                            .foregroundStyle(TheaterTheme.textSecondary)
                                            .lineLimit(2)
                                    }
                                    if !record.subTitle.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                                        HStack(spacing: 6) {
                                            Text("副标题")
                                                .font(.system(size: 11, weight: .semibold))
                                                .tracking(TheaterTheme.labelTracking)
                                                .foregroundStyle(TheaterTheme.secondaryAccent)
                                            Text(record.subTitle)
                                                .font(.system(size: 13))
                                                .foregroundStyle(TheaterTheme.textSecondary)
                                                .lineLimit(2)
                                        }
                                    }
                                }

                                Text("预设：\(record.promptPresetName) · 底图：\(record.referenceImageName)")
                                    .font(.system(size: 11, weight: .medium))
                                    .tracking(TheaterTheme.labelTracking)
                                    .foregroundStyle(TheaterTheme.textDim)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)

                            HStack(spacing: 8) {
                                Button("载入舞台") {
                                    viewModel.loadRecordIntoStudio(record)
                                    viewModel.selectedSection = .studio
                                }
                                .buttonStyle(TheaterGhostButtonStyle(height: 36))

                                Button("一键导出") {
                                    viewModel.exportPair(record: record)
                                }
                                .buttonStyle(TheaterPrimaryButtonStyle(height: 36))

                                Button {
                                    viewModel.revealInFinder(record: record)
                                } label: {
                                    Image(systemName: "folder")
                                }
                                .buttonStyle(TheaterGhostButtonStyle(height: 36))
                                .help("在 Finder 中打开记录目录")
                                .accessibilityLabel("在 Finder 中打开记录目录")

                                Divider()
                                    .frame(height: 20)
                                    .overlay(TheaterTheme.border)
                                    .padding(.horizontal, 4)

                                Button {
                                    deletingRecord = record
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(TheaterTheme.danger)
                                }
                                .buttonStyle(TheaterGhostButtonStyle(height: 36))
                                .help("永久删除该记录")
                                .accessibilityLabel("永久删除该记录")
                            }
                            .fixedSize(horizontal: true, vertical: false)
                        }

                        // Dual equal-height posters (512 + 24 + 288 = 824) aligned with prompt cards below
                        HStack(alignment: .top, spacing: 24) {
                            historyImageBox(
                                title: "4:3 横版",
                                url: StorageService.shared.historyImageURL(recordId: record.id, filename: record.image4x3Filename),
                                width: 512,
                                height: 384,
                                accent: TheaterTheme.accent,
                                onSave: { viewModel.saveSingleImage(record: record, is3x4: false) }
                            )
                            historyImageBox(
                                title: "3:4 竖版",
                                url: StorageService.shared.historyImageURL(recordId: record.id, filename: record.image3x4Filename),
                                width: 288,
                                height: 384,
                                accent: TheaterTheme.secondaryAccent,
                                onSave: { viewModel.saveSingleImage(record: record, is3x4: true) }
                            )
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("本次实际使用提示词")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(TheaterTheme.textSecondary)

                            Text(record.usedPrompt4x3)
                                .font(.system(size: 13, design: .monospaced))
                                .foregroundStyle(TheaterTheme.textSecondary)
                                .textSelection(.enabled)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
                                .overlay(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius).stroke(TheaterTheme.borderSubtle, lineWidth: 1))

                            if let p34 = record.usedPrompt3x4 {
                                Text(p34)
                                    .font(.system(size: 13, design: .monospaced))
                                    .foregroundStyle(TheaterTheme.textSecondary)
                                    .textSelection(.enabled)
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
                                    .overlay(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius).stroke(TheaterTheme.borderSubtle, lineWidth: 1))
                            }
                        }
                    }
                    .frame(maxWidth: 824, alignment: .leading)
                    .padding(24)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                VStack(spacing: 10) {
                    Image(systemName: "photo.stack")
                        .font(.system(size: 32, weight: .light))
                        .foregroundStyle(TheaterTheme.textDim)
                    Text("选择左侧记录查看详情")
                        .font(.system(size: 13))
                        .foregroundStyle(TheaterTheme.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(TheaterTheme.bg)
        .onAppear {
            syncSelection()
        }
        .onChange(of: viewModel.history) { _, _ in
            syncSelection()
        }
        .confirmationDialog(
            "确认永久删除该历史记录？",
            isPresented: Binding(
                get: { deletingRecord != nil },
                set: { if !$0 { deletingRecord = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("永久删除", role: .destructive) {
                if let target = deletingRecord {
                    viewModel.deleteHistoryRecord(target)
                }
                deletingRecord = nil
            }
            Button("取消", role: .cancel) {
                deletingRecord = nil
            }
        } message: {
            Text("将永久删除记录「\(deletingRecord?.topic ?? "")」及其本地 4:3 / 3:4 封面图片文件，此操作不可恢复。")
        }
    }

    private func syncSelection() {
        if let id = selectedRecordId, viewModel.history.contains(where: { $0.id == id }) {
            return
        }
        selectedRecordId = viewModel.history.first?.id
    }

    private func ratioBadge(_ text: String, active: Bool, color: Color) -> some View {
        Text(text)
            .font(.system(size: 11, weight: .semibold).monospacedDigit())
            .tracking(TheaterTheme.labelTracking)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(active ? color.opacity(0.18) : TheaterTheme.bg, in: Capsule())
            .foregroundStyle(active ? color : TheaterTheme.textDim)
    }

    private func historyImageBox(
        title: String,
        url: URL?,
        width: CGFloat,
        height: CGFloat,
        accent: Color,
        onSave: @escaping () -> Void
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                if url != nil {
                    Button("另存为", action: onSave)
                        .buttonStyle(TheaterGhostButtonStyle())
                }
            }
            .frame(width: width)

            ZStack {
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .fill(TheaterTheme.surface)
                if let url, let img = NSImage(contentsOf: url) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
                } else {
                    Text("未生成")
                        .font(.system(size: 13))
                        .foregroundStyle(TheaterTheme.textDim)
                }
            }
            .frame(width: width, height: height)
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .stroke(url != nil ? accent.opacity(0.55) : TheaterTheme.border, lineWidth: 1)
            )
        }
    }
}
