import AppKit
import SwiftUI
import UniformTypeIdentifiers

struct StudioView: View {
    private enum FocusField: Hashable {
        case topic
        case mainTitle
        case subTitle
    }

    @Bindable var viewModel: StudioViewModel
    @FocusState private var focusedField: FocusField?
    @State private var showFileImporter = false
    @State private var showPortraitPopover = false
    @State private var showPresetPopover = false
    @State private var isDropTargeted = false
    @State private var hoveredTile: PosterAspect?
    @State private var hoveredFilmstripId: UUID?
    @State private var filmstripScrollIndex: Int = 0
    @State private var lightboxItem: LightboxPayload?

    private var showInlineTitleEditor: Bool {
        viewModel.currentRecord != nil || !viewModel.editableMainTitle.isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 12) {
                floatingCommandBar
                inlineTitleSlot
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
                viewModel.setTemporaryReferenceImage(url: url)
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

            HStack(alignment: .center, spacing: 8) {
                Image(systemName: "text.quote")
                    .font(.system(size: 13))
                    .foregroundStyle(focusedField == .topic ? TheaterTheme.accent : TheaterTheme.textDim)

                TextField(
                    "",
                    text: $viewModel.topic,
                    prompt: Text("输入视频主题，例如：合法合规让AI访问你的抖音——抖音CLI上手体验")
                        .foregroundStyle(TheaterTheme.textDim)
                )
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(TheaterTheme.textPrimary)
                .focused($focusedField, equals: .topic)
                .onSubmit {
                    if !viewModel.isBusy {
                        viewModel.runFullPipeline()
                    }
                }

                if !viewModel.topic.isEmpty {
                    Button {
                        viewModel.topic = ""
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textDim)
                            .frame(width: 22, height: 22)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .help("清空视频主题")
                    .accessibilityLabel("清空视频主题")
                }
            }
            .theaterFieldContainer(
                focused: focusedField == .topic,
                cornerRadius: TheaterTheme.controlRadius,
                height: 40
            )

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
                    Text(
                        viewModel.isBusy
                            ? viewModel.phase.shortButtonText
                            : (viewModel.autoChain3x4 ? "一键双图 · \(tierTag)" : "生成 4:3 · \(tierTag)")
                    )
                    .lineLimit(1)
                }
            }
            .buttonStyle(TheaterPrimaryButtonStyle(height: 40, minWidth: 148))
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
                    Color.clear
                        .frame(width: 32, height: 24)
                        .overlay(alignment: .top) {
                            Image(nsImage: img)
                                .resizable()
                                .scaledToFill()
                        }
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.microRadius))
                } else {
                    RoundedRectangle(cornerRadius: TheaterTheme.microRadius)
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
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                    Text(viewModel.activeReferenceImageName)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TheaterTheme.textPrimary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: 112, alignment: .leading)
                }

                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(TheaterTheme.textDim)
            }
            .padding(.horizontal, 10)
            .frame(height: 40)
            .background(TheaterTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .stroke(showPortraitPopover ? TheaterTheme.accent : TheaterTheme.border, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
        }
        .buttonStyle(.plain)
        .help("选择或切换人物参考底图")
        .accessibilityLabel("选择人物参考底图，当前：\(viewModel.activeReferenceImageName)")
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
                .font(.system(size: 11, weight: .semibold))
                .tracking(TheaterTheme.labelTracking)
                .foregroundStyle(TheaterTheme.accent)
            }

            Divider().overlay(TheaterTheme.border)

            VStack(spacing: 4) {
                PopoverRowButton(isSelected: viewModel.activeReferenceImageURL == nil) {
                    viewModel.temporaryImageURL = nil
                    viewModel.selectedImagePresetId = nil
                    showPortraitPopover = false
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "nosign")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textSecondary)
                        Text("不使用人物底图（纯文生图）")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textPrimary)
                        Spacer()
                        if viewModel.activeReferenceImageURL == nil {
                            Image(systemName: "checkmark")
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(TheaterTheme.accent)
                        }
                    }
                }

                ForEach(viewModel.imagePresets) { preset in
                    let isSelected = viewModel.temporaryImageURL == nil && viewModel.selectedImagePresetId == preset.id
                    PopoverRowButton(isSelected: isSelected) {
                        viewModel.temporaryImageURL = nil
                        viewModel.selectedImagePresetId = preset.id
                        showPortraitPopover = false
                    } label: {
                        HStack(spacing: 10) {
                            if let thumb = viewModel.imageForPreset(preset) {
                                Color.clear
                                    .frame(width: 36, height: 27)
                                    .overlay(alignment: .top) {
                                        Image(nsImage: thumb)
                                            .resizable()
                                            .scaledToFill()
                                    }
                                    .clipped()
                                    .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.microRadius))
                            }
                            Text(preset.isDefault ? "\(preset.name)（默认）" : preset.name)
                                .font(.system(size: 13))
                                .foregroundStyle(TheaterTheme.textPrimary)
                                .lineLimit(1)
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
        .frame(width: 300)
        .background(TheaterTheme.surface)
    }

    private var presetChip: some View {
        Button {
            showPresetPopover.toggle()
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "wand.and.stars")
                    .font(.system(size: 13))
                    .foregroundStyle(TheaterTheme.accent)

                VStack(alignment: .leading, spacing: 1) {
                    Text(viewModel.autoChain3x4 ? "预设 · 连跑 3:4" : "风格预设")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                    Text(viewModel.activePromptPreset.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TheaterTheme.textPrimary)
                        .lineLimit(1)
                        .frame(maxWidth: 128, alignment: .leading)
                }

                Image(systemName: "chevron.down")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(TheaterTheme.textDim)
            }
            .padding(.horizontal, 10)
            .frame(height: 40)
            .background(TheaterTheme.surfaceElevated, in: RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .stroke(showPresetPopover ? TheaterTheme.accent : TheaterTheme.border, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
        }
        .buttonStyle(.plain)
        .help("切换提示词预设与连跑 3:4 设置")
        .accessibilityLabel("选择风格预设，当前：\(viewModel.activePromptPreset.name)")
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
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(TheaterTheme.labelTracking)
                    .foregroundStyle(TheaterTheme.accent)
                }

                Divider().overlay(TheaterTheme.border)

                VStack(spacing: 4) {
                    ForEach(viewModel.promptPresets) { preset in
                        let isSelected = viewModel.activePromptPreset.id == preset.id
                        PopoverRowButton(isSelected: isSelected) {
                            viewModel.selectedPromptPresetId = preset.id
                            showPresetPopover = false
                        } label: {
                            HStack {
                                Text(preset.isDefault ? "\(preset.name)（默认）" : preset.name)
                                    .font(.system(size: 13))
                                    .foregroundStyle(TheaterTheme.textPrimary)
                                    .lineLimit(1)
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

                Divider().overlay(TheaterTheme.border)

                Toggle("4:3 完成后自动连跑 3:4", isOn: $viewModel.autoChain3x4)
                    .toggleStyle(TheaterSwitchToggleStyle())
                    .font(.system(size: 13))
            }
            .padding(14)
            .frame(width: 290)
            .background(TheaterTheme.surface)
        }
    }

    // MARK: - Inline Split Title Slot (Fixed Height to Prevent Stage Jump)

    private var inlineTitleSlot: some View {
        ZStack {
            if showInlineTitleEditor {
                inlineTitleBar
                    .transition(.opacity)
            } else {
                HStack(spacing: 8) {
                    Image(systemName: "sparkles")
                        .font(.system(size: 11))
                        .foregroundStyle(TheaterTheme.textDim)
                    Text("生成封面后可在此微调主副标题并快速重抽 4:3，或将人像照片直接拖入上方命令栏临时替换底图。")
                        .font(.system(size: 11, weight: .medium))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                    Spacer()
                }
                .padding(.horizontal, 4)
                .transition(.opacity)
            }
        }
        .frame(height: 36)
        .animation(.easeOut(duration: 0.2), value: showInlineTitleEditor)
    }

    private var inlineTitleBar: some View {
        HStack(spacing: 10) {
            HStack(spacing: 8) {
                Text("主标题")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(TheaterTheme.labelTracking)
                    .foregroundStyle(TheaterTheme.accent)
                TextField(
                    "",
                    text: $viewModel.editableMainTitle,
                    prompt: Text("输入或微调主标题...").foregroundStyle(TheaterTheme.textDim)
                )
                .textFieldStyle(.plain)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(TheaterTheme.textPrimary)
                .focused($focusedField, equals: .mainTitle)
            }
            .theaterFieldContainer(
                focused: focusedField == .mainTitle,
                cornerRadius: TheaterTheme.pillRadius,
                height: 36,
                horizontalPadding: 10
            )

            HStack(spacing: 8) {
                Text("副标题")
                    .font(.system(size: 11, weight: .semibold))
                    .tracking(TheaterTheme.labelTracking)
                    .foregroundStyle(TheaterTheme.secondaryAccent)
                TextField(
                    "",
                    text: $viewModel.editableSubTitle,
                    prompt: Text("输入或微调副标题（可选）...").foregroundStyle(TheaterTheme.textDim)
                )
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .foregroundStyle(TheaterTheme.textPrimary)
                .focused($focusedField, equals: .subTitle)
            }
            .theaterFieldContainer(
                focused: focusedField == .subTitle,
                cornerRadius: TheaterTheme.pillRadius,
                height: 36,
                horizontalPadding: 10
            )

            Button {
                viewModel.reroll4x3WithCurrentTitles()
            } label: {
                Label("用当前标题重抽 4:3", systemImage: "arrow.clockwise")
            }
            .buttonStyle(TheaterGhostButtonStyle(height: 36))
            .disabled(viewModel.isBusy)

            if let rec = viewModel.currentRecord,
               (viewModel.preview4x3Image != nil || viewModel.preview3x4Image != nil) {
                Button {
                    viewModel.revealInFinder(record: rec)
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(TheaterGhostButtonStyle(height: 36))
                .help("在 Finder 中查看")
                .accessibilityLabel("在 Finder 中查看")

                Button {
                    viewModel.exportPair(record: rec)
                } label: {
                    Label("一键导出双图", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(TheaterGhostButtonStyle(highlighted: true, height: 36))
            }
        }
    }

    // MARK: - Center Dual-Poster Stage

    private var posterFocusStage: some View {
        GeometryReader { geo in
            let availHeight = max(260, geo.size.height - 76)
            let maxWidthHeightCap = max(260, (geo.size.width - 120) * (12.0 / 25.0))
            let frameH = min(520, availHeight, maxWidthHeightCap)
            let w43 = frameH * (4.0 / 3.0)
            let w34 = frameH * (3.0 / 4.0)

            HStack(alignment: .center, spacing: 36) {
                posterFrame(
                    aspect: .ratio4x3,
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
                        .buttonStyle(TheaterPrimaryButtonStyle(height: 36))
                        .disabled(viewModel.isBusy)

                        Button {
                            viewModel.saveSingleImage(record: rec, is3x4: false)
                        } label: {
                            Label("另存为", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(TheaterGhostButtonStyle(height: 36))
                    }
                }

                posterFrame(
                    aspect: .ratio3x4,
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
                        .buttonStyle(TheaterGhostButtonStyle(height: 36))
                        .disabled(viewModel.isBusy)

                        Button {
                            viewModel.saveSingleImage(record: rec, is3x4: true)
                        } label: {
                            Label("另存为", systemImage: "square.and.arrow.down")
                        }
                        .buttonStyle(TheaterGhostButtonStyle(height: 36))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func posterFrame<Actions: View>(
        aspect: PosterAspect,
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
        let isHovered = hoveredTile == aspect
        let hasImage = image != nil
        let formattedDim = ImageResolutionCatalog.formattedDimension(dimension)

        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(label)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(hasImage ? TheaterTheme.textPrimary : TheaterTheme.textSecondary)
                Spacer()
                Text(formattedDim)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .tracking(TheaterTheme.labelTracking)
                    .foregroundStyle(hasImage ? accentColor : TheaterTheme.textDim)
            }
            .frame(width: width)

            ZStack {
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .fill(TheaterTheme.surface)

                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
                        .onTapGesture {
                            guard !isLoading else { return }
                            lightboxItem = LightboxPayload(title: "\(label) · \(formattedDim)", image: image)
                        }
                        .help("点击全屏放大查看")
                        .accessibilityLabel("\(label)，点击全屏放大查看")
                        .accessibilityAddTraits(.isButton)

                    if isLoading {
                        RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                            .fill(TheaterTheme.bg.opacity(0.68))
                        loadingOverlay(accentColor: accentColor)
                    }
                } else if isLoading {
                    loadingOverlay(accentColor: accentColor)
                } else {
                    VStack(spacing: 8) {
                        Image(systemName: aspect == .ratio4x3 ? "rectangle.ratio.4.to.3" : "rectangle.ratio.3.to.4")
                            .font(.system(size: 28, weight: .light))
                            .foregroundStyle(TheaterTheme.textDim)
                        Text(emptyHint)
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textDim)
                            .multilineTextAlignment(.center)
                            .padding(.horizontal, 16)
                    }
                }
            }
            .frame(width: width, height: height)
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .stroke(
                        (isHovered || isLoading)
                            ? accentColor.opacity(isHovered ? 0.95 : 0.78)
                            : TheaterTheme.border,
                        lineWidth: (isHovered || isLoading) ? 1.5 : 1
                    )
            )
            .shadow(color: hasImage ? .black.opacity(0.45) : .clear, radius: 18, y: 8)
            .scaleEffect(isHovered && hasImage && !isLoading ? 1.012 : 1.0)
            .animation(.easeOut(duration: 0.16), value: isHovered)
            .animation(.easeOut(duration: 0.16), value: isLoading)
            .onHover { hovering in
                hoveredTile = hovering ? aspect : (hoveredTile == aspect ? nil : hoveredTile)
            }

            HStack(spacing: 8) {
                actions()
            }
            .frame(width: width, height: 36, alignment: .leading)
        }
    }

    private func loadingOverlay(accentColor: Color) -> some View {
        VStack(spacing: 12) {
            ProgressView()
                .controlSize(.regular)
                .tint(accentColor)
            Text(viewModel.phase.displayText)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(TheaterTheme.textPrimary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 14)
                .padding(.vertical, 6)
                .background(TheaterTheme.surfaceElevated.opacity(0.92), in: Capsule())
                .overlay(Capsule().stroke(TheaterTheme.border, lineWidth: 1))
        }
        .padding(16)
    }

    // MARK: - Bottom Horizontal Filmstrip

    private var bottomFilmstrip: some View {
        let visibleRecords = Array(viewModel.history.prefix(20))

        return ScrollViewReader { proxy in
            VStack(alignment: .leading, spacing: 10) {
                Divider().overlay(TheaterTheme.borderSubtle)

                HStack(spacing: 10) {
                    Text("近期封面墙")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textSecondary)

                    Text("\(viewModel.history.count)")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(TheaterTheme.surface, in: Capsule())

                    Spacer()

                    if visibleRecords.count > 5 {
                        HStack(spacing: 4) {
                            Button {
                                let targetIdx = max(0, filmstripScrollIndex - 3)
                                filmstripScrollIndex = targetIdx
                                withAnimation(.easeOut(duration: 0.25)) {
                                    proxy.scrollTo(visibleRecords[targetIdx].id, anchor: .leading)
                                }
                            } label: {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 11, weight: .semibold))
                                    .frame(width: 24, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TheaterGhostButtonStyle(height: 24))
                            .disabled(filmstripScrollIndex <= 0)
                            .help("向左滚动胶片条")
                            .accessibilityLabel("向左滚动胶片条")

                            Button {
                                let targetIdx = min(visibleRecords.count - 1, filmstripScrollIndex + 3)
                                filmstripScrollIndex = targetIdx
                                withAnimation(.easeOut(duration: 0.25)) {
                                    proxy.scrollTo(visibleRecords[targetIdx].id, anchor: .trailing)
                                }
                            } label: {
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11, weight: .semibold))
                                    .frame(width: 24, height: 22)
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(TheaterGhostButtonStyle(height: 24))
                            .disabled(filmstripScrollIndex >= visibleRecords.count - 1)
                            .help("向右滚动胶片条")
                            .accessibilityLabel("向右滚动胶片条")
                        }
                    }

                    if !viewModel.history.isEmpty {
                        Button {
                            viewModel.selectedSection = .history
                        } label: {
                            HStack(spacing: 4) {
                                Text("查看全部档案")
                                Image(systemName: "chevron.right")
                                    .font(.system(size: 11))
                            }
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textSecondary)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 4)

                if visibleRecords.isEmpty {
                    HStack {
                        Text("生成后的封面会自动归档到此处胶片条，随时点击切换对比。")
                            .font(.system(size: 13))
                            .foregroundStyle(TheaterTheme.textDim)
                        Spacer()
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 16)
                } else {
                    ScrollView(.horizontal, showsIndicators: true) {
                        HStack(spacing: 14) {
                            ForEach(Array(visibleRecords.enumerated()), id: \.element.id) { idx, record in
                                filmstripTile(record, index: idx)
                                    .id(record.id)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 14)
                    }
                }
            }
            .background(TheaterTheme.bg)
        }
    }

    private func filmstripTile(_ record: GenerationRecord, index: Int) -> some View {
        let isActive = viewModel.currentRecord?.id == record.id
        let isHovered = hoveredFilmstripId == record.id
        let thumbURL = StorageService.shared.historyImageURL(recordId: record.id, filename: record.image4x3Filename)
        let ratioTags: [String] = [
            record.image4x3Filename != nil ? "4:3" : nil,
            record.image3x4Filename != nil ? "3:4" : nil
        ].compactMap { $0 }

        return Button {
            filmstripScrollIndex = index
            withAnimation(.easeOut(duration: 0.18)) {
                viewModel.loadRecordIntoStudio(record)
            }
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
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textPrimary)
                        .lineLimit(1)
                    if !ratioTags.isEmpty {
                        Text(ratioTags.joined(separator: " · "))
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .tracking(TheaterTheme.labelTracking)
                            .foregroundStyle(isActive ? TheaterTheme.accent : TheaterTheme.textSecondary)
                    }
                }
                .padding(8)
            }
            .frame(width: 152, height: 114)
            .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                    .stroke(
                        isActive ? TheaterTheme.accent : (isHovered ? TheaterTheme.textSecondary : TheaterTheme.border),
                        lineWidth: isActive ? 1.5 : 1
                    )
            )
            .scaleEffect(isHovered ? 1.03 : 1.0)
            .opacity(viewModel.currentRecord == nil || isActive || isHovered ? 1.0 : 0.72)
            .animation(.easeOut(duration: 0.15), value: isHovered)
            .animation(.easeOut(duration: 0.18), value: isActive)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredFilmstripId = hovering ? record.id : (hoveredFilmstripId == record.id ? nil : hoveredFilmstripId)
        }
    }

    private var tierTag: String {
        ImageResolutionCatalog.tierLabel(for: viewModel.settings.imageGen.size4x3)
    }

    private func handleImageDrop(providers: [NSItemProvider]) -> Bool {
        guard let provider = providers.first(where: { $0.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) }) else {
            return false
        }
        provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
            guard let data = item as? Data,
                  let url = URL(dataRepresentation: data, relativeTo: nil) else { return }
            DispatchQueue.main.async {
                viewModel.setTemporaryReferenceImage(url: url)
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

    private var preferredFrame: CGSize {
        let imgW = max(image.size.width, 1)
        let imgH = max(image.size.height, 1)
        let ratio = imgW / imgH
        let maxW: CGFloat = 920
        let maxH: CGFloat = 680
        if ratio >= 1 {
            let w = min(maxW, maxH * ratio)
            let h = w / ratio
            return CGSize(width: max(w, 600), height: max(h, 460))
        } else {
            let h = maxH
            let w = h * ratio
            return CGSize(width: max(w, 480), height: max(h, 580))
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title)
                    .font(.system(size: 15, weight: .semibold))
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
                .frame(width: preferredFrame.width, height: preferredFrame.height)
                .background(TheaterTheme.bg)
        }
    }
}
