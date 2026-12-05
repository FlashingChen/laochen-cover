import AppKit
import SwiftUI

struct HistoryView: View {
    @Bindable var viewModel: StudioViewModel
    @State private var searchText = ""
    @State private var selectedRecordId: UUID?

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
                    Image(systemName: "magnifyingglass")
                        .font(.system(size: 12))
                        .foregroundStyle(TheaterTheme.textDim)
                    TextField("搜索主题或标题...", text: $searchText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13))
                }
                .padding(10)
                .background(TheaterTheme.bg, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).stroke(TheaterTheme.border, lineWidth: 1))
                .padding(12)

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
                                                .font(.system(size: 10).monospacedDigit())
                                                .foregroundStyle(TheaterTheme.textDim)
                                        }
                                    }
                                    .padding(10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 8)
                                            .fill(isSelected ? TheaterTheme.surfaceElevated : Color.clear)
                                    )
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 8)
                                            .stroke(isSelected ? TheaterTheme.accent.opacity(0.65) : Color.clear, lineWidth: 1)
                                    )
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(10)
                    }
                }
            }
            .frame(width: 290)
            .background(TheaterTheme.surface.opacity(0.55))

            Divider().overlay(TheaterTheme.borderSubtle)

            if let record = selectedRecord {
                ScrollView {
                    VStack(alignment: .leading, spacing: 20) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 5) {
                                Text(record.topic)
                                    .font(.system(size: 19, weight: .bold))
                                Text("主标题：\(record.mainTitle)   ·   副标题：\(record.subTitle)")
                                    .font(.system(size: 13))
                                    .foregroundStyle(TheaterTheme.textSecondary)
                                Text("预设：\(record.promptPresetName) · 底图：\(record.referenceImageName)")
                                    .font(.system(size: 12))
                                    .foregroundStyle(TheaterTheme.textDim)
                            }
                            Spacer()

                            HStack(spacing: 8) {
                                Button("载入舞台") {
                                    viewModel.loadRecordIntoStudio(record)
                                    viewModel.selectedSection = .studio
                                }
                                .buttonStyle(TheaterGhostButtonStyle())

                                Button("一键导出") {
                                    viewModel.exportPair(record: record)
                                }
                                .buttonStyle(TheaterPrimaryButtonStyle())

                                Button {
                                    viewModel.revealInFinder(record: record)
                                } label: {
                                    Image(systemName: "folder")
                                }
                                .buttonStyle(TheaterGhostButtonStyle())

                                Button {
                                    viewModel.deleteHistoryRecord(record)
                                } label: {
                                    Image(systemName: "trash")
                                        .foregroundStyle(TheaterTheme.danger)
                                }
                                .buttonStyle(TheaterGhostButtonStyle())
                            }
                        }

                        HStack(alignment: .top, spacing: 24) {
                            historyImageBox(
                                title: "4:3 横版",
                                url: StorageService.shared.historyImageURL(recordId: record.id, filename: record.image4x3Filename),
                                aspect: 4.0 / 3.0,
                                accent: TheaterTheme.accent,
                                onSave: { viewModel.saveSingleImage(record: record, is3x4: false) }
                            )
                            historyImageBox(
                                title: "3:4 竖版",
                                url: StorageService.shared.historyImageURL(recordId: record.id, filename: record.image3x4Filename),
                                aspect: 3.0 / 4.0,
                                accent: TheaterTheme.secondaryAccent,
                                onSave: { viewModel.saveSingleImage(record: record, is3x4: true) }
                            )
                        }

                        VStack(alignment: .leading, spacing: 10) {
                            Text("本次实际使用提示词")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(TheaterTheme.textSecondary)

                            Text(record.usedPrompt4x3)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundStyle(TheaterTheme.textSecondary)
                                .textSelection(.enabled)
                                .padding(12)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 8))
                                .overlay(RoundedRectangle(cornerRadius: 8).stroke(TheaterTheme.borderSubtle, lineWidth: 1))

                            if let p34 = record.usedPrompt3x4 {
                                Text(p34)
                                    .font(.system(size: 12, design: .monospaced))
                                    .foregroundStyle(TheaterTheme.textSecondary)
                                    .textSelection(.enabled)
                                    .padding(12)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 8))
                                    .overlay(RoundedRectangle(cornerRadius: 8).stroke(TheaterTheme.borderSubtle, lineWidth: 1))
                            }
                        }
                    }
                    .padding(24)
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
            selectedRecordId = viewModel.history.first?.id
        }
    }

    private func ratioBadge(_ text: String, active: Bool, color: Color) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold).monospacedDigit())
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(active ? color.opacity(0.18) : TheaterTheme.surface, in: Capsule())
            .foregroundStyle(active ? color : TheaterTheme.textDim)
    }

    private func historyImageBox(title: String, url: URL?, aspect: CGFloat, accent: Color, onSave: @escaping () -> Void) -> some View {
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

            ZStack {
                RoundedRectangle(cornerRadius: 10)
                    .fill(TheaterTheme.surface)
                if let url, let img = NSImage(contentsOf: url) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                } else {
                    Text("未生成")
                        .font(.system(size: 12))
                        .foregroundStyle(TheaterTheme.textDim)
                }
            }
            .aspectRatio(aspect, contentMode: .fit)
            .frame(maxWidth: aspect > 1 ? 460 : 345)
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(url != nil ? accent.opacity(0.55) : TheaterTheme.border, lineWidth: 1))
        }
    }
}
