import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct PresetsView: View {
    @Bindable var viewModel: StudioViewModel
    @Namespace private var presetTabNamespace
    @State private var selectedTab: PresetTab = .images
    @State private var hoveredTab: PresetTab?
    @State private var pendingTab: PresetTab?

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
                        let hovered = hoveredTab == tab
                        Button {
                            requestTabSwitch(tab)
                        } label: {
                            Text(tab.rawValue)
                                .font(.system(size: 13, weight: active ? .semibold : .regular))
                                .foregroundStyle(active ? TheaterTheme.textPrimary : TheaterTheme.textSecondary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 6)
                                .background {
                                    if active {
                                        RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                            .fill(TheaterTheme.surfaceElevated)
                                            .overlay(
                                                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                                    .stroke(TheaterTheme.accent.opacity(0.45), lineWidth: 1)
                                            )
                                            .matchedGeometryEffect(id: "presetTabPill", in: presetTabNamespace)
                                    } else if hovered {
                                        RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                                            .fill(TheaterTheme.surfaceHover.opacity(0.5))
                                    }
                                }
                                .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
                        }
                        .buttonStyle(.plain)
                        .onHover { isHovering in
                            hoveredTab = isHovering ? tab : (hoveredTab == tab ? nil : hoveredTab)
                        }
                    }
                }
                .padding(3)
                .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
                .overlay(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius).stroke(TheaterTheme.borderSubtle, lineWidth: 1))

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
        .confirmationDialog(
            "提示词预设尚未保存",
            isPresented: Binding(
                get: { pendingTab != nil },
                set: { if !$0 { pendingTab = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("保存并切换") {
                viewModel.commitPromptDraft()
                if let target = pendingTab {
                    selectedTab = target
                }
                pendingTab = nil
            }
            Button("放弃修改", role: .destructive) {
                viewModel.discardPromptDraft()
                if let target = pendingTab {
                    selectedTab = target
                }
                pendingTab = nil
            }
            Button("取消", role: .cancel) {
                pendingTab = nil
            }
        } message: {
            Text("当前正在编辑的提示词预设「\(viewModel.draftPromptPreset?.name ?? "")」有未保存的修改。")
        }
    }

    private func requestTabSwitch(_ target: PresetTab) {
        guard target != selectedTab else { return }
        if selectedTab == .prompts && viewModel.hasUnsavedPromptDraft {
            pendingTab = target
        } else {
            withAnimation(TheaterTheme.quickSpring) {
                selectedTab = target
            }
        }
    }
}

private struct ReferenceImageLibraryView: View {
    @Bindable var viewModel: StudioViewModel
    @State private var showImporter = false
    @State private var isDropTargeted = false
    @State private var hoveredCardId: UUID?
    @State private var renamingPreset: ReferenceImagePreset?
    @State private var renameText = ""
    @State private var deletingPreset: ReferenceImagePreset?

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
                            .font(.system(size: 15, weight: .bold))
                        Text("点击右上角「添加底图...」或将照片直接拖入上方区域。")
                            .font(.system(size: 13))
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
        .confirmationDialog(
            "确认删除人物底图？",
            isPresented: Binding(
                get: { deletingPreset != nil },
                set: { if !$0 { deletingPreset = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("永久删除", role: .destructive) {
                if let target = deletingPreset {
                    viewModel.deleteImagePreset(target)
                }
                deletingPreset = nil
            }
            Button("取消", role: .cancel) {
                deletingPreset = nil
            }
        } message: {
            Text("将永久删除本地保存的人物参考底图「\(deletingPreset?.name ?? "")」，此操作不可恢复。")
        }
    }

    private var dropZone: some View {
        ZStack {
            RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                .strokeBorder(
                    isDropTargeted ? TheaterTheme.accent : TheaterTheme.border,
                    style: StrokeStyle(lineWidth: 1.5, dash: [6, 4])
                )
                .background(
                    RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                        .fill(isDropTargeted ? TheaterTheme.accent.opacity(0.08) : TheaterTheme.surface)
                )
            HStack(spacing: 8) {
                Image(systemName: "arrow.down.doc")
                    .font(.system(size: 13))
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
        let isCardHovered = hoveredCardId == preset.id

        return VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .topTrailing) {
                if let img = viewModel.imageForPreset(preset) {
                    Color.clear
                        .frame(height: 162)
                        .overlay(alignment: .top) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFill()
                        }
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
                } else {
                    RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                        .fill(TheaterTheme.surfaceElevated)
                        .frame(height: 162)
                        .overlay(Image(systemName: "photo").foregroundStyle(TheaterTheme.textDim))
                }

                if preset.isDefault {
                    Label("默认", systemImage: "star.fill")
                        .font(.system(size: 11, weight: .bold))
                        .tracking(TheaterTheme.labelTracking)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 4)
                        .background(TheaterTheme.accent, in: Capsule())
                        .foregroundStyle(TheaterTheme.accentInk)
                        .padding(8)
                }
            }

            VStack(alignment: .leading, spacing: 10) {
                Text(preset.name)
                    .font(.system(size: 15, weight: .bold))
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
                    .buttonStyle(TheaterGhostButtonStyle(highlighted: isCardHovered))

                    Spacer()

                    Menu {
                        Button("重命名") {
                            renameText = preset.name
                            renamingPreset = preset
                        }
                        Button("删除", role: .destructive) {
                            deletingPreset = preset
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                            .font(.system(size: 15))
                            .foregroundStyle(TheaterTheme.textSecondary)
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 28, height: 28)
                    .help("更多操作")
                    .accessibilityLabel("更多操作")
                }
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 6)
        }
        .padding(6)
        .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: TheaterTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: TheaterTheme.cardRadius)
                .stroke(
                    preset.isDefault
                        ? TheaterTheme.accent.opacity(0.75)
                        : (isCardHovered ? TheaterTheme.textSecondary.opacity(0.6) : TheaterTheme.border),
                    lineWidth: 1
                )
        )
        .animation(.easeOut(duration: 0.14), value: isCardHovered)
        .onHover { hovering in
            hoveredCardId = hovering ? preset.id : (hoveredCardId == preset.id ? nil : hoveredCardId)
        }
    }
}

private struct PromptPresetLibraryView: View {
    private enum EditorFocus: Hashable {
        case name
        case titleSplit
        case promptMaster
        case promptExtend
    }

    @Bindable var viewModel: StudioViewModel
    @FocusState private var focusedField: EditorFocus?
    @State private var selectedId: UUID?
    @State private var hoveredPresetId: UUID?
    @State private var pendingSwitchId: UUID?
    @State private var showDeleteConfirmation = false

    private var isDirty: Bool {
        viewModel.hasUnsavedPromptDraft
    }

    var body: some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                HStack {
                    Text("提示词预设")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(TheaterTheme.textSecondary)
                    Spacer()
                    Button {
                        let created = viewModel.createPromptPreset(copyFrom: viewModel.draftPromptPreset)
                        selectedId = created.id
                        viewModel.draftPromptPreset = created
                    } label: {
                        Image(systemName: "plus")
                    }
                    .buttonStyle(TheaterGhostButtonStyle())
                    .help("基于当前预设新建副本")
                    .accessibilityLabel("基于当前预设新建副本")
                }
                .padding(14)

                Divider().overlay(TheaterTheme.borderSubtle)

                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(viewModel.promptPresets) { preset in
                            let isSelected = selectedId == preset.id
                            let isHovered = hoveredPresetId == preset.id
                            Button {
                                requestPresetSwitch(to: preset.id)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(preset.name)
                                            .font(.system(size: 13, weight: .medium))
                                            .foregroundStyle(TheaterTheme.textPrimary)
                                            .lineLimit(1)
                                        if preset.isDefault {
                                            Text("默认预设")
                                                .font(.system(size: 11, weight: .semibold))
                                                .tracking(TheaterTheme.labelTracking)
                                                .foregroundStyle(TheaterTheme.accent)
                                        }
                                    }
                                    Spacer()
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 9)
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
                                hoveredPresetId = hovering ? preset.id : (hoveredPresetId == preset.id ? nil : hoveredPresetId)
                            }
                        }
                    }
                    .padding(10)
                }
            }
            .frame(width: 240)
            .background(TheaterTheme.surface)

            Divider().overlay(TheaterTheme.borderSubtle)

            if let binding = Binding($viewModel.draftPromptPreset) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        HStack(spacing: 10) {
                            TextField("预设名称", text: binding.name)
                                .theaterField(focused: focusedField == .name)
                                .font(.system(size: 15, weight: .semibold))
                                .focused($focusedField, equals: .name)

                            if isDirty {
                                Text("未保存")
                                    .font(.system(size: 11, weight: .semibold))
                                    .tracking(TheaterTheme.labelTracking)
                                    .foregroundStyle(TheaterTheme.accent)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(TheaterTheme.accent.opacity(0.14), in: Capsule())
                                    .overlay(Capsule().stroke(TheaterTheme.accent.opacity(0.45), lineWidth: 1))
                            }

                            if !binding.wrappedValue.isDefault {
                                Button("设为默认") {
                                    var updated = binding.wrappedValue
                                    updated.isDefault = true
                                    viewModel.savePromptPreset(updated)
                                    viewModel.setDefaultPromptPreset(updated)
                                }
                                .buttonStyle(TheaterGhostButtonStyle(height: 36))
                            } else {
                                Label("当前默认", systemImage: "star.fill")
                                    .font(.system(size: 11, weight: .semibold))
                                    .tracking(TheaterTheme.labelTracking)
                                    .foregroundStyle(TheaterTheme.accent)
                                    .padding(.horizontal, 10)
                            }

                            if isDirty {
                                Button("保存修改") {
                                    viewModel.commitPromptDraft()
                                }
                                .buttonStyle(TheaterPrimaryButtonStyle(height: 36))
                            } else {
                                Button("保存修改") { }
                                    .buttonStyle(TheaterGhostButtonStyle(height: 36))
                                    .disabled(true)
                            }

                            Button {
                                showDeleteConfirmation = true
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(TheaterTheme.danger)
                            }
                            .buttonStyle(TheaterGhostButtonStyle(height: 36))
                            .disabled(viewModel.promptPresets.count <= 1)
                            .help(viewModel.promptPresets.count <= 1 ? "至少保留 1 套提示词预设" : "删除当前提示词预设")
                            .accessibilityLabel("删除当前提示词预设")
                        }

                        promptEditorSection(
                            title: "1. 文本大模型 · 拆标题系统提示词",
                            subtitle: "指示文本大模型从视频主题提炼 {\"main_title\": \"...\", \"sub_title\": \"...\"} JSON。",
                            text: binding.titleSplitSystemPrompt,
                            focusTarget: .titleSplit,
                            height: 150
                        )

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("2. 最左母版封面提示词模板")
                                    .font(.system(size: 15, weight: .bold))
                                Spacer()
                                placeholderChip("{{topic}}")
                                placeholderChip("{{main_title}}")
                                placeholderChip("{{sub_title}}")
                                placeholderChip("{{aspect_ratio}}")
                            }
                            darkTextEditor(text: binding.masterPromptTemplate, focusTarget: .promptMaster, height: 150)
                        }

                        VStack(alignment: .leading, spacing: 8) {
                            HStack {
                                Text("3. 右侧多比例延展提示词模板")
                                    .font(.system(size: 15, weight: .bold))
                                Spacer()
                                placeholderChip("{{aspect_ratio}}")
                                placeholderChip("{{source_ratio}}")
                            }
                            Text("以最左母版为参考图，自适应扩展至任意画幅比例。")
                                .font(.system(size: 13))
                                .foregroundStyle(TheaterTheme.textSecondary)
                            darkTextEditor(text: binding.extendPromptTemplate, focusTarget: .promptExtend, height: 125)
                        }
                    }
                    .padding(24)
                }
            } else {
                Spacer()
            }
        }
        .onAppear {
            if let existing = viewModel.draftPromptPreset,
               viewModel.promptPresets.contains(where: { $0.id == existing.id }) {
                selectedId = existing.id
            } else {
                let initial = viewModel.activePromptPreset
                selectedId = initial.id
                viewModel.draftPromptPreset = initial
            }
        }
        .confirmationDialog(
            "提示词预设尚未保存",
            isPresented: Binding(
                get: { pendingSwitchId != nil },
                set: { if !$0 { pendingSwitchId = nil } }
            ),
            titleVisibility: .visible
        ) {
            Button("保存并切换") {
                viewModel.commitPromptDraft()
                if let targetId = pendingSwitchId {
                    selectedId = targetId
                    viewModel.loadPromptDraft(for: targetId)
                }
                pendingSwitchId = nil
            }
            Button("放弃修改", role: .destructive) {
                viewModel.discardPromptDraft()
                if let targetId = pendingSwitchId {
                    selectedId = targetId
                    viewModel.loadPromptDraft(for: targetId)
                }
                pendingSwitchId = nil
            }
            Button("取消", role: .cancel) {
                pendingSwitchId = nil
            }
        } message: {
            Text("当前正在编辑的提示词预设「\(viewModel.draftPromptPreset?.name ?? "")」有未保存的修改。")
        }
        .confirmationDialog(
            "确认删除提示词预设？",
            isPresented: $showDeleteConfirmation,
            titleVisibility: .visible
        ) {
            Button("删除预设", role: .destructive) {
                if let current = viewModel.draftPromptPreset {
                    viewModel.deletePromptPreset(current)
                    if let first = viewModel.promptPresets.first {
                        selectedId = first.id
                        viewModel.draftPromptPreset = first
                    }
                }
            }
            Button("取消", role: .cancel) { }
        } message: {
            Text("将永久删除提示词预设「\(viewModel.draftPromptPreset?.name ?? "")」，此操作不可恢复。")
        }
    }

    private func requestPresetSwitch(to targetId: UUID) {
        guard targetId != selectedId else { return }
        if isDirty {
            pendingSwitchId = targetId
        } else {
            selectedId = targetId
            viewModel.loadPromptDraft(for: targetId)
        }
    }

    private func promptEditorSection(
        title: String,
        subtitle: String,
        text: Binding<String>,
        focusTarget: EditorFocus,
        height: CGFloat
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 15, weight: .bold))
            Text(subtitle)
                .font(.system(size: 13))
                .foregroundStyle(TheaterTheme.textSecondary)
            darkTextEditor(text: text, focusTarget: focusTarget, height: height)
        }
    }

    private func darkTextEditor(text: Binding<String>, focusTarget: EditorFocus, height: CGFloat) -> some View {
        let isFocused = focusedField == focusTarget
        return TextEditor(text: text)
            .scrollContentBackground(.hidden)
            .font(.system(size: 13, design: .monospaced))
            .foregroundStyle(TheaterTheme.textPrimary)
            .tint(TheaterTheme.accent)
            .focused($focusedField, equals: focusTarget)
            .frame(minHeight: height)
            .padding(10)
            .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .stroke(isFocused ? TheaterTheme.accent : TheaterTheme.border, lineWidth: isFocused ? 1.25 : 1)
            )
            .animation(.easeOut(duration: 0.14), value: isFocused)
    }

    private func placeholderChip(_ token: String) -> some View {
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(token, forType: .string)
            viewModel.showToast("已复制占位符 \(token)")
        } label: {
            Text(token)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .tracking(TheaterTheme.labelTracking)
                .foregroundStyle(TheaterTheme.accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(TheaterTheme.accent.opacity(0.12), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .help("点击复制占位符 \(token)")
        .accessibilityLabel("复制占位符 \(token)")
    }
}
