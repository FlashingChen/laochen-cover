import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PresetsView: View {
    @Bindable var viewModel: StudioViewModel
    @State private var selectedTab: PresetTab = .images

    enum PresetTab: String, CaseIterable {
        case images = "默认人物底图库"
        case prompts = "提示词预设库"
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                HStack(spacing: 4) {
                    ForEach(PresetTab.allCases, id: \.self) { tab in
                        let active = selectedTab == tab
                        Button {
                            selectedTab = tab
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 13, weight: active ? .semibold : .regular))
                                .foregroundStyle(active ? TheaterTheme.accentInk : TheaterTheme.textSecondary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background(
                                    RoundedRectangle(cornerRadius: 7)
                                        .fill(active ? TheaterTheme.accent : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(TheaterTheme.border, lineWidth: 1))

                Spacer()
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 14)

            Divider().overlay(TheaterTheme.borderSubtle)

            switch selectedTab {
            case .images:
                ReferenceImageLibraryView(viewModel: viewModel)
            case .prompts:
                PromptPresetLibraryView(viewModel: viewModel)
            }
        }
        .background(TheaterTheme.bg)
    }
}

private struct ReferenceImageLibraryView: View {
    @Bindable var viewModel: StudioViewModel
    @State private var showImporter = false
    @State private var isDropTargeted = false
    @State private var renamingPreset: ReferenceImagePreset?
    @State private var renameText = ""

    private let columns = [
        GridItem(.adaptive(minimum: 240, maximum: 300), spacing: 18)
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("人物参考底图库")
                            .font(.system(size: 20, weight: .bold))
                        Text("支持保存多张常用人物照，标星的「默认」底图会在启动与新建任务时自动选用。")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textSecondary)
                    }
                    Spacer()
                    Button {
                        showImporter = true
                    } label: {
                        Label("添加底图...", systemImage: "plus")
                    }
                    .buttonStyle(TheaterPrimaryButtonStyle())
                }

                dropZone

                if viewModel.imagePresets.isEmpty {
                    VStack(spacing: 10) {
                        Image(systemName: "person.crop.rectangle.stack")
                            .font(.system(size: 32, weight: .light))
                            .foregroundStyle(TheaterTheme.textDim)
                        Text("暂无保存的人物底图")
                            .font(.system(size: 14, weight: .semibold))
                        Text("点击右上角「添加底图...」或将照片直接拖入上方区域。")
                            .font(.system(size: 12))
                            .foregroundStyle(TheaterTheme.textSecondary)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 60)
                } else {
                    LazyVGrid(columns: columns, spacing: 18) {
                        ForEach(viewModel.imagePresets) { preset in
                            imagePresetCard(preset)
                        }
                    }
                }
            }
            .padding(24)
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.image],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                for url in urls {
                    let accessed = url.startAccessingSecurityScopedResource()
                    defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                    viewModel.importReferenceImage(url: url, makeDefault: viewModel.imagePresets.isEmpty)
                }
            }
        }
        .alert("重命名底图", isPresented: Binding(
            get: { renamingPreset != nil },
            set: { if !$0 { renamingPreset = nil } }
        )) {
            TextField("名称", text: $renameText)
            Button("取消", role: .cancel) { renamingPreset = nil }
            Button("保存") {
                if let target = renamingPreset {
                    viewModel.renameImagePreset(target, newName: renameText)
                }
                renamingPreset = nil
            }
        }
    }

    private var dropZone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12)
                .strokeBorder(
                    isDropTargeted ? TheaterTheme.accent : TheaterTheme.border,
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                )
                .background(
                    RoundedRectangle(cornerRadius: 12)
                        .fill(isDropTargeted ? TheaterTheme.accent.opacity(0.08) : TheaterTheme.surface)
                )
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.doc")
                    .foregroundStyle(isDropTargeted ? TheaterTheme.accent : TheaterTheme.textSecondary)
                Text("将人物照片拖拽到这里，即可存入预设底图库")
                    .font(.system(size: 13))
                    .foregroundStyle(TheaterTheme.textSecondary)
            }
            .padding(.vertical, 18)
        }
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            var handled = false
            for provider in providers where provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                handled = true
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    guard let data = item as? Data,
                          let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
                    DispatchQueue.main.async {
                        viewModel.importReferenceImage(url: url, makeDefault: viewModel.imagePresets.isEmpty)
                    }
                }
            }
            return handled
        }
    }

    private func imagePresetCard(_ preset: ReferenceImagePreset) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                if let img = viewModel.imageForPreset(preset) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(height: 158)
                        .frame(maxWidth: .infinity)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: 9))
                } else {
                    RoundedRectangle(cornerRadius: 9)
                        .fill(TheaterTheme.surfaceElevated)
                        .frame(height: 158)
                        .overlay(Image(systemName: "photo").foregroundStyle(TheaterTheme.textDim))
                }

                if preset.isDefault {
                    Label("默认", systemImage: "star.fill")
                        .font(.system(size: 11, weight: .bold))
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(TheaterTheme.accent, in: Capsule())
                        .foregroundStyle(TheaterTheme.accentInk)
                        .padding(8)
                }
            }

            Text(preset.name)
                .font(.system(size: 14, weight: .semibold))
                .lineLimit(1)

            HStack(spacing: 6) {
                if !preset.isDefault {
                    Button("设为默认") {
                        viewModel.setDefaultImagePreset(preset)
                    }
                    .buttonStyle(TheaterGhostButtonStyle())
                }
                Button("去舞台使用") {
                    viewModel.selectedImagePresetId = preset.id
                    viewModel.temporaryImageURL = nil
                    viewModel.selectedSection = .studio
                }
                .buttonStyle(TheaterGhostButtonStyle(highlighted: true))

                Spacer()

                Menu {
                    Button("重命名") {
                        renameText = preset.name
                        renamingPreset = preset
                    }
                    Button("删除", role: .destructive) {
                        viewModel.deleteImagePreset(preset)
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .foregroundStyle(TheaterTheme.textSecondary)
                }
                .menuStyle(.borderlessButton)
                .frame(width: 24)
            }
        }
        .padding(12)
        .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 12))
        .overlay(
            RoundedRectangle(cornerRadius: 12)
                .stroke(preset.isDefault ? TheaterTheme.accent.opacity(0.75) : TheaterTheme.border, lineWidth: 1)
        )
    }
}

private struct PromptPresetLibraryView: View {
    @Bindable var viewModel: StudioViewModel
    @State private var selectedId: UUID?
    @State private var draftPreset: PromptPreset?

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Text("提示词预设")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(TheaterTheme.textSecondary)
                    Spacer()
                    Button {
                        let created = viewModel.createPromptPreset(copyFrom: draftPreset)
                        selectedId = created.id
                        draftPreset = created
                    } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(TheaterGhostButtonStyle())
                    .help("基于当前预设新建副本")
                }
                .padding(14)

                Divider().overlay(TheaterTheme.borderSubtle)

                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(viewModel.promptPresets) { preset in
                            let isSelected = selectedId == preset.id
                            Button {
                                selectedId = preset.id
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(preset.name)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(TheaterTheme.textPrimary)
                                            .lineLimit(1)
                                        if preset.isDefault {
                                            Text("默认预设")
                                                .font(.system(size: 10, weight: .bold))
                                                .foregroundStyle(TheaterTheme.accent)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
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
            .frame(width: 240)
            .background(TheaterTheme.surface.opacity(0.55))

            Divider().overlay(TheaterTheme.borderSubtle)

            if let binding = Binding($draftPreset) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 10) {
                            TextField("预设名称", text: binding.name)
                                .theaterField()
                                .font(.system(size: 15, weight: .semibold))

                            if !binding.wrappedValue.isDefault {
                                Button("设为默认") {
                                    var updated = binding.wrappedValue
                                    updated.isDefault = true
                                    viewModel.savePromptPreset(updated)
                                    viewModel.setDefaultPromptPreset(updated)
                                    draftPreset = updated
                                }
                                .buttonStyle(TheaterGhostButtonStyle())
                            } else {
                                Label("当前默认", systemImage: "star.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(TheaterTheme.accent)
                                    .padding(.horizontal, 10)
                            }

                            Button("保存修改") {
                                viewModel.savePromptPreset(binding.wrappedValue)
                                viewModel.toastMessage = "已保存预设「\(binding.wrappedValue.name)」"
                            }
                            .buttonStyle(TheaterPrimaryButtonStyle())

                            Button {
                                viewModel.deletePromptPreset(binding.wrappedValue)
                                if let first = viewModel.promptPresets.first {
                                    selectedId = first.id
                                    draftPreset = first
                                }
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(TheaterTheme.danger)
                            }
                            .buttonStyle(TheaterGhostButtonStyle())
                            .disabled(viewModel.promptPresets.count <= 1)
                        }

                        promptEditorSection(
                            title: "1. 文本大模型 · 拆标题系统提示词",
                            subtitle: "指示文本大模型从视频主题提炼 {\"main_title\": \"...\", \"sub_title\": \"...\"} JSON。",
                            text: binding.titleSplitSystemPrompt,
                            height: 150
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("2. 4:3 横版封面提示词模板")
                                    .font(.system(size: 14, weight: .semibold))
                                Spacer()
                                placeholderChip("{{topic}}")
                                placeholderChip("{{main_title}}")
                                placeholderChip("{{sub_title}}")
                            }
                            darkTextEditor(text: binding.prompt4x3Template, height: 150)
                        }

                        promptEditorSection(
                            title: "3. 3:4 竖版延展提示词模板（以 4:3 生成结果为参考图）",
                            subtitle: "保证人物、立体字与风格在 3:4 比例下不压缩、不裁切。",
                            text: binding.prompt3x4Template,
                            height: 125
                        )
                    }
                    .padding(24)
                }
            } else {
                Spacer()
            }
        }
        .onAppear {
            let initial = viewModel.activePromptPreset
            selectedId = initial.id
            draftPreset = initial
        }
        .onChange(of: selectedId) { _, newId in
            if let newId, let found = viewModel.promptPresets.first(where: { $0.id == newId }) {
                draftPreset = found
            }
        }
    }

    private func promptEditorSection(title: String, subtitle: String, text: Binding<String>, height: CGFloat) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 14, weight: .semibold))
            Text(subtitle)
                .font(.system(size: 12))
                .foregroundStyle(TheaterTheme.textSecondary)
            darkTextEditor(text: text, height: height)
        }
    }

    private func darkTextEditor(text: Binding<String>, height: CGFloat) -> some View {
        TextEditor(text: text)
            .scrollContentBackground(.hidden)
            .font(.system(size: 13, design: .monospaced))
            .foregroundStyle(TheaterTheme.textPrimary)
            .frame(minHeight: height)
            .padding(10)
            .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(TheaterTheme.border, lineWidth: 1))
    }

    private func placeholderChip(_ token: String) -> some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(token, forType: .string)
            viewModel.toastMessage = "已复制占位符 \(token)"
        } label: {
            Text(token)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(TheaterTheme.accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(TheaterTheme.accent.opacity(0.12), in: Capsule())
        }
        .buttonStyle(.plain)
        .help("点击复制占位符")
    }
}
