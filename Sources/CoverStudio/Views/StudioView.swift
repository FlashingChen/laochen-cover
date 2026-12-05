import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct StudioView: View {
    @Bindable var viewModel: StudioViewModel
    @State private var showFileImporter = false
    @State private var showPortraitPopover = false
    @State private var showPresetPopover = false
    @State private var isDropTargeted = false
    @State private var hoveredTile: String?
    @State private var hoveredFilmstripId: UUID?
    @State private var lightboxItem: LightboxPayload?

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                floatingCommandBar
                if let error = viewModel.errorMessage {
                    errorStrip(error)
                }
                if viewModel.currentRecord != nil || !viewModel.editableMainTitle.isEmpty {
                    inlineTitleBar
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 10)

            posterFocusStage
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            bottomFilmstrip
        }
        .background(TheaterTheme.bg)
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.image],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                let accessed = url.startAccessingSecurityScopedResource()
                defer { if accessed { url.stopAccessingSecurityScopedResource() } }
                viewModel.temporaryImageURL = url
            }
        }
        .sheet(item: $lightboxItem) { payload in
            LightboxView(title: payload.title, image: payload.image)
        }
    }

    // MARK: - Top Floating Command Bar

    private var floatingCommandBar: some View {
        HStack(spacing: 10) {
            portraitChip
            presetChip

            HStack(spacing: 8) {
                Image(systemName: "text.quote")
                    .font(.system(size: 13))
                    .foregroundStyle(TheaterTheme.textDim)

                ZStack(alignment: .leading) {
                    if viewModel.topic.isEmpty {
                        Text("输入视频主题，例如：合法合规让AI访问你的抖音——抖音CLI上手体验")
                            .font(.system(size: 14))
                            .foregroundStyle(TheaterTheme.textSecondary.opacity(0.75))
                            .allowsHitTesting(false)
                    }
                    TextField("", text: $viewModel.topic)
                        .textFieldStyle(.plain)
                        .font(.system(size: 14))
                        .foregroundStyle(TheaterTheme.textPrimary)
                        .onSubmit {
                            if !viewModel.isBusy {
                                viewModel.runFullPipeline()
                            }
                        }
                }

                if !viewModel.topic.isEmpty {
                    Button {
                        viewModel.topic = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textDim)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(TheaterTheme.bg, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(TheaterTheme.border, lineWidth: 1))

            Button {
                viewModel.runFullPipeline()
            } label: {
                HStack(spacing: 7) {
                    if viewModel.isBusy {
                        ProgressView()
                            .controlSize(.small)
                            .tint(TheaterTheme.accentInk)
                    } else {
                        Image(systemName: "sparkles")
                    }
                    Text(viewModel.isBusy
                         ? viewModel.phase.displayText
                         : (viewModel.autoChain3x4 ? "一键双图 · \(tierTag)" : "生成 4:3 · \(tierTag)"))
                }
            }
            .buttonStyle(TheaterPrimaryButtonStyle(isDisabled: viewModel.isBusy))
            .disabled(viewModel.isBusy)
        }
        .padding(10)
        .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: TheaterTheme.cardRadius))
        .overlay(
            RoundedRectangle(cornerRadius: TheaterTheme.cardRadius)
                .stroke(isDropTargeted ? TheaterTheme.accent : TheaterTheme.border, lineWidth: isDropTargeted ? 1.5 : 1)
        )
        .onDrop(of: [.fileURL], isTargeted: $isDropTargeted) { providers in
            handleImageDrop(providers: providers)
        }
    }

    private var portraitChip: some View {
        Button {
            showPortraitPopover.toggle()
        } label: {
            HStack(spacing: 8) {
                if let url = viewModel.activeReferenceImageURL, let img = NSImage(contentsOf: url) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 32, height: 24)
                        .clipShape(RoundedRectangle(cornerRadius: 5))
                } else {
                    RoundedRectangle(cornerRadius: 5)
                        .fill(TheaterTheme.surfaceHover)
                        .frame(width: 32, height: 24)
                        .overlay(
                            Image(systemName: "person.crop.rectangle")
                                .font(.system(size: 11))
                                .foregroundStyle(TheaterTheme.textSecondary)
                        )
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text("底图")
                        .font(.system(size: 10))
                        .foregroundStyle(TheaterTheme.textDim)
                    Text(viewModel.activeReferenceImageName)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(TheaterTheme.textPrimary)
                        .lineLimit(1)
                        .frame(maxWidth: 110, alignment: .leading)
                }

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(TheaterTheme.textDim)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(TheaterTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(TheaterTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showPortraitPopover, arrowEdge: .bottom) {
            portraitPopoverContent
        }
    }

    private var portraitPopoverContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("选择人物参考底图")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button("管理底图库") {
                    showPortraitPopover = false
                    viewModel.selectedSection = .presets
                }
                .buttonStyle(.plain)
                .font(.caption)
                .foregroundStyle(TheaterTheme.accent)
            }

            Divider().overlay(TheaterTheme.border)

            Button {
                viewModel.temporaryImageURL = nil
                viewModel.selectedImagePresetId = nil
                showPortraitPopover = false
            } label: {
                HStack {
                    Image(systemName: "nosign")
                    Text("不使用人物底图（纯文生图）")
                    Spacer()
                    if viewModel.activeReferenceImageURL == nil {
                        Image(systemName: "checkmark").foregroundStyle(TheaterTheme.accent)
                    }
                }
                .font(.system(size: 12))
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)

            ForEach(viewModel.imagePresets) { preset in
                let isSelected = viewModel.temporaryImageURL == nil && viewModel.selectedImagePresetId == preset.id
                Button {
                    viewModel.temporaryImageURL = nil
                    viewModel.selectedImagePresetId = preset.id
                    showPortraitPopover = false
                } label: {
                    HStack(spacing: 10) {
                        if let thumb = viewModel.imageForPreset(preset) {
                            Image(nsImage: thumb)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 36, height: 27)
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        }
                        Text(preset.isDefault ? "\(preset.name)（默认）" : preset.name)
                            .font(.system(size: 12))
                            .lineLimit(1)
                        Spacer()
                        if isSelected {
                            Image(systemName: "checkmark").foregroundStyle(TheaterTheme.accent)
                        }
                    }
                    .padding(.vertical, 3)
                }
                .buttonStyle(.plain)
            }

            Divider().overlay(TheaterTheme.border)

            HStack {
                Button("选择本地照片...") {
                    showPortraitPopover = false
                    showFileImporter = true
                }
                .buttonStyle(TheaterGhostButtonStyle())

                if let temp = viewModel.temporaryImageURL {
                    Button("存为预设") {
                        viewModel.importReferenceImage(url: temp, makeDefault: viewModel.imagePresets.isEmpty)
                        showPortraitPopover = false
                    }
                    .buttonStyle(TheaterGhostButtonStyle(highlighted: true))
                }
            }
        }
        .padding(14)
        .frame(width: 290)
        .background(TheaterTheme.surface)
    }

    private var presetChip: some View {
        Button {
            showPresetPopover.toggle()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 12))
                    .foregroundStyle(TheaterTheme.accent)

                VStack(alignment: .leading, spacing: 1) {
                    Text(viewModel.autoChain3x4 ? "预设 · 连跑3:4" : "风格预设")
                        .font(.system(size: 10))
                        .foregroundStyle(TheaterTheme.textDim)
                    Text(viewModel.activePromptPreset.name)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(TheaterTheme.textPrimary)
                        .lineLimit(1)
                        .frame(maxWidth: 125, alignment: .leading)
                }

                Image(systemName: "chevron.down")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(TheaterTheme.textDim)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(TheaterTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(TheaterTheme.border, lineWidth: 1))
        }
        .buttonStyle(.plain)
        .popover(isPresented: $showPresetPopover, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("提示词与流程")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button("编辑预设") {
                        showPresetPopover = false
                        viewModel.selectedSection = .presets
                    }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(TheaterTheme.accent)
                }

                Divider().overlay(TheaterTheme.border)

                ForEach(viewModel.promptPresets) { preset in
                    let isSelected = viewModel.activePromptPreset.id == preset.id
                    Button {
                        viewModel.selectedPromptPresetId = preset.id
                        showPresetPopover = false
                    } label: {
                        HStack {
                            Text(preset.isDefault ? "\(preset.name)（默认）" : preset.name)
                                .font(.system(size: 12))
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark").foregroundStyle(TheaterTheme.accent)
                            }
                        }
                        .padding(.vertical, 4)
                    }
                    .buttonStyle(.plain)
                }

                Divider().overlay(TheaterTheme.border)

                Toggle("4:3 完成后自动连跑 3:4", isOn: $viewModel.autoChain3x4)
                    .toggleStyle(.switch)
                    .font(.system(size: 12))
            }
            .padding(14)
            .frame(width: 280)
            .background(TheaterTheme.surface)
        }
    }

    // MARK: - Inline Split Title Bar & Errors

    private var inlineTitleBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Text("主标题")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(TheaterTheme.accent)
                TextField("主标题", text: $viewModel.editableMainTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(TheaterTheme.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(TheaterTheme.borderSubtle, lineWidth: 1))

            HStack(spacing: 6) {
                Text("副标题")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(TheaterTheme.secondaryAccent)
                TextField("副标题", text: $viewModel.editableSubTitle)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .foregroundStyle(TheaterTheme.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(TheaterTheme.surface, in: RoundedRectangle(cornerRadius: 8))
            .overlay(RoundedRectangle(cornerRadius: 8).stroke(TheaterTheme.borderSubtle, lineWidth: 1))

            Button {
                viewModel.reroll4x3WithCurrentTitles()
            } label: {
                Label("用当前标题重抽 4:3", systemImage: "arrow.clockwise")
            }
            .buttonStyle(TheaterGhostButtonStyle())
            .disabled(viewModel.isBusy)

            if let rec = viewModel.currentRecord,
               (viewModel.preview4x3Image != nil || viewModel.preview3x4Image != nil) {
                Button {
                    viewModel.revealInFinder(record: rec)
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(TheaterGhostButtonStyle())
                .help("在 Finder 中查看")

                Button {
                    viewModel.exportPair(record: rec)
                } label: {
                    Label("一键导出双图", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(TheaterGhostButtonStyle(highlighted: true))
            }
        }
    }

    private func errorStrip(_ message: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(TheaterTheme.danger)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(TheaterTheme.textPrimary)
                .textSelection(.enabled)
            Spacer()
            if message.contains("API 配置") {
                Button("去配置") {
                    viewModel.selectedSection = .settings
                }
                .buttonStyle(TheaterGhostButtonStyle(highlighted: true))
            }
            Button {
                viewModel.errorMessage = nil
            } label: {
                Image(systemName: "xmark")
                    .font(.caption)
                    .foregroundStyle(TheaterTheme.textSecondary)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
        .background(TheaterTheme.danger.opacity(0.12), in: RoundedRectangle(cornerRadius: 10))
        .overlay(RoundedRectangle(cornerRadius: 10).stroke(TheaterTheme.danger.opacity(0.45), lineWidth: 1))
    }

    // MARK: - Center Dual-Poster Stage

    private var posterFocusStage: some View {
        GeometryReader { geo in
            let availHeight = max(280, geo.size.height - 92)
            let maxWidthHeightCap = max(280, (geo.size.width - 120) * (12.0 / 25.0))
            let frameH = min(430, availHeight, maxWidthHeightCap)
            let w43 = frameH * (4.0 / 3.0)
            let w34 = frameH * (3.0 / 4.0)

            HStack(alignment: .center, spacing: 36) {
                posterFrame(
                    key: "4x3",
                    label: "4:3 横版母版",
                    dimension: viewModel.settings.imageGen.size4x3,
                    width: w43,
                    height: frameH,
                    image: viewModel.preview4x3Image,
                    isLoading: viewModel.phase == .splittingTitle || viewModel.phase == .generating4x3,
                    accentColor: TheaterTheme.accent,
                    emptyHint: "输入视频主题后点击「生成 4:3 · \(tierTag)」"
                ) {
                    if let rec = viewModel.currentRecord, viewModel.preview4x3Image != nil {
                        Button {
                            viewModel.generate3x4FromCurrent()
                        } label: {
                            Label("基于此图生成 3:4", systemImage: "rectangle.portrait.and.arrow.right")
                        }
                        .buttonStyle(TheaterPrimaryButtonStyle(isDisabled: viewModel.isBusy))
                        .disabled(viewModel.isBusy)

                        Button {
                            viewModel.saveSingleImage(record: rec, is3x4: false)
                        } label: {
                            Label("另存为", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(TheaterGhostButtonStyle())
                    }
                }

                posterFrame(
                    key: "3x4",
                    label: "3:4 竖版延展",
                    dimension: viewModel.settings.imageGen.size3x4,
                    width: w34,
                    height: frameH,
                    image: viewModel.preview3x4Image,
                    isLoading: viewModel.phase == .generating3x4,
                    accentColor: TheaterTheme.secondaryAccent,
                    emptyHint: viewModel.preview4x3Image == nil ? "基于 4:3 无损延展为竖版" : "点击左侧「基于此图生成 3:4」"
                ) {
                    if let rec = viewModel.currentRecord, viewModel.preview3x4Image != nil {
                        Button {
                            viewModel.generate3x4FromCurrent()
                        } label: {
                            Label("重抽 3:4", systemImage: "arrow.clockwise")
                        }
                        .buttonStyle(TheaterGhostButtonStyle())
                        .disabled(viewModel.isBusy)

                        Button {
                            viewModel.saveSingleImage(record: rec, is3x4: true)
                        } label: {
                            Label("另存为", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(TheaterGhostButtonStyle())
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func posterFrame<Actions: View>(
        key: String,
        label: String,
        dimension: String,
        width: CGFloat,
        height: CGFloat,
        image: NSImage?,
        isLoading: Bool,
        accentColor: Color,
        emptyHint: String,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        let isHovered = hoveredTile == key
        let hasImage = image != nil

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(hasImage ? TheaterTheme.textPrimary : TheaterTheme.textSecondary)
                Spacer()
                Text(dimension.replacingOccurrences(of: "x", with: " × "))
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(hasImage ? accentColor : TheaterTheme.textDim)
            }
            .frame(width: width)

            ZStack {
                RoundedRectangle(cornerRadius: 12)
                    .fill(TheaterTheme.surface)

                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .onTapGesture {
                            lightboxItem = LightboxPayload(title: "\(label) · \(dimension)", image: image)
                        }
                        .help("点击全屏放大查看")
                } else if isLoading {
                    VStack(spacing: 12) {
                        ProgressView()
                            .tint(accentColor)
                        Text(viewModel.phase.displayText)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(TheaterTheme.textSecondary)
                    }
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: key == "4x3" ? "rectangle.ratio.4.to.3" : "rectangle.ratio.3.to.4")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(TheaterTheme.textDim)
                        Text(emptyHint)
                            .font(.system(size: 12))
                            .foregroundStyle(TheaterTheme.textDim)
                    }
                }
            }
            .frame(width: width, height: height)
            .overlay(
                RoundedRectangle(cornerRadius: 12)
                    .stroke(
                        (hasImage && (isHovered || key == "4x3")) || (isHovered && !hasImage)
                            ? accentColor.opacity(isHovered ? 0.95 : 0.72)
                            : TheaterTheme.border,
                        lineWidth: isHovered ? 1.5 : 1
                    )
            )
            .shadow(color: hasImage ? .black.opacity(0.45) : .clear, radius: 18, y: 8)
            .scaleEffect(isHovered && hasImage ? 1.012 : 1.0)
            .animation(.easeOut(duration: 0.16), value: isHovered)
            .onHover { hovering in
                hoveredTile = hovering ? key : (hoveredTile == key ? nil : hoveredTile)
            }

            HStack(spacing: 8) {
                actions()
            }
            .frame(width: width, height: 34, alignment: .leading)
        }
    }

    // MARK: - Bottom Horizontal Filmstrip

    private var bottomFilmstrip: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider().overlay(TheaterTheme.borderSubtle)

            HStack {
                Text("近期封面墙")
                    .font(.system(size: 12, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(TheaterTheme.textSecondary)

                Text("\(viewModel.history.count)")
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(TheaterTheme.textDim)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(TheaterTheme.surface, in: Capsule())

                Spacer()

                if !viewModel.history.isEmpty {
                    Button {
                        viewModel.selectedSection = .history
                    } label: {
                        HStack(spacing: 4) {
                            Text("查看全部档案")
                            Image(systemName: "chevron.right")
                                .font(.system(size: 10))
                        }
                        .font(.system(size: 12))
                        .foregroundStyle(TheaterTheme.textSecondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)

            if viewModel.history.isEmpty {
                HStack {
                    Text("生成后的封面会自动归档到此处胶片条，随时点击切换对比。")
                        .font(.system(size: 12))
                        .foregroundStyle(TheaterTheme.textDim)
                    Spacer()
                }
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 14) {
                        ForEach(viewModel.history.prefix(20)) { record in
                            filmstripTile(record)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                }
            }
        }
        .background(TheaterTheme.bg)
    }

    private func filmstripTile(_ record: GenerationRecord) -> some View {
        let isActive = viewModel.currentRecord?.id == record.id
        let isHovered = hoveredFilmstripId == record.id
        let thumbURL = StorageService.shared.historyImageURL(recordId: record.id, filename: record.image4x3Filename)

        return Button {
            viewModel.loadRecordIntoStudio(record)
        } label: {
            ZStack(alignment: .bottomLeading) {
                if let thumbURL, let img = NSImage(contentsOf: thumbURL) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 152, height: 114)
                        .clipped()
                } else {
                    TheaterTheme.surface
                        .frame(width: 152, height: 114)
                        .overlay(Image(systemName: "photo").foregroundStyle(TheaterTheme.textDim))
                }

                LinearGradient(
                    colors: [.clear, .black.opacity(0.85)],
                    startPoint: .center,
                    endPoint: .bottom
                )

                VStack(alignment: .leading, spacing: 2) {
                    Text(record.mainTitle.isEmpty ? record.topic : record.mainTitle)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(TheaterTheme.textPrimary)
                        .lineLimit(1)
                    HStack(spacing: 4) {
                        if record.image4x3Filename != nil {
                            Text("4:3")
                        }
                        if record.image3x4Filename != nil {
                            Text("· 3:4")
                        }
                    }
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundStyle(isActive ? TheaterTheme.accent : TheaterTheme.textSecondary)
                }
                .padding(8)
            }
            .frame(width: 152, height: 114)
            .clipShape(RoundedRectangle(cornerRadius: 9))
            .overlay(
                RoundedRectangle(cornerRadius: 9)
                    .stroke(
                        isActive ? TheaterTheme.accent : (isHovered ? TheaterTheme.textSecondary : TheaterTheme.border),
                        lineWidth: isActive ? 1.5 : 1
                    )
            )
            .scaleEffect(isHovered ? 1.03 : 1.0)
            .opacity(viewModel.currentRecord == nil || isActive || isHovered ? 1.0 : 0.72)
            .animation(.easeOut(duration: 0.15), value: isHovered)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredFilmstripId = hovering ? record.id : (hoveredFilmstripId == record.id ? nil : hoveredFilmstripId)
        }
    }

    private var tierTag: String {
        switch viewModel.settings.imageGen.size4x3 {
        case "1152x864": return "1K"
        case "1792x1344": return "1.5K"
        case "2304x1728", "2368x1776": return "2K"
        default: return viewModel.settings.imageGen.size4x3
        }
    }

    private func handleImageDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            DispatchQueue.main.async {
                viewModel.temporaryImageURL = url
            }
        }
        return true
    }
}

private struct LightboxPayload: Identifiable {
    let id = UUID()
    let title: String
    let image: NSImage
}

private struct LightboxView: View {
    let title: String
    let image: NSImage
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(TheaterTheme.textPrimary)
                Spacer()
                Button("关闭") { dismiss() }
                    .buttonStyle(TheaterGhostButtonStyle())
                    .keyboardShortcut(.cancelAction)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 14)
            .background(TheaterTheme.surface)

            Divider().overlay(TheaterTheme.border)

            Image(nsImage: image)
                .resizable()
                .scaledToFit()
                .padding(24)
                .frame(minWidth: 780, minHeight: 620)
                .background(TheaterTheme.bg)
        }
    }
}
