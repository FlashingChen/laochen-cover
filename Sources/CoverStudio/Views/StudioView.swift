import AppKit
import SwiftUI
import UniformTypeIdentifiers

private struct SlotFramePreferenceKey: PreferenceKey {
    static var defaultValue: [UUID: CGRect] = [:]
    static func reduce(value: inout [UUID: CGRect], nextValue: () -> [UUID: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { _, new in new })
    }
}

struct StudioView: View {
    private enum FocusField: Hashable {
        case topic
        case mainTitle
        case subTitle
    }

    @Bindable var viewModel: StudioViewModel
    let heroNamespace: Namespace.ID

    @Namespace private var filmstripNamespace
    @FocusState private var focusedField: FocusField?
    @State private var showFileImporter = false
    @State private var showPortraitPopover = false
    @State private var showPresetPopover = false
    @State private var ratioPopoverSlotId: UUID?
    @State private var isDropTargeted = false
    @State private var hoveredSlotId: UUID?
    @State private var hoveredAddSlot = false
    @State private var hoveredFilmstripId: UUID?
    @State private var filmstripScrollIndex: Int = 0
    @State private var slotFrames: [UUID: CGRect] = [:]
    @State private var sweepProgress: CGFloat = 0
    @State private var sweepOpacity: Double = 0
    @State private var pendingScrollSlotId: UUID?

    private var showInlineTitleEditor: Bool {
        viewModel.currentRecord != nil || !viewModel.editableMainTitle.isEmpty
    }

    private var masterRatioLabel: String {
        viewModel.masterSlot?.aspectRatio.label ?? "4:3"
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: showInlineTitleEditor ? 10 : 0) {
                floatingCommandBar
                if showInlineTitleEditor {
                    inlineTitleBar
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .padding(.horizontal, 24)
            .padding(.top, 16)
            .padding(.bottom, 8)
            .animation(TheaterTheme.morphSpring, value: showInlineTitleEditor)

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
                    if !viewModel.isMasterGenerating {
                        viewModel.runMasterPipeline()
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
                    .help("清空主题")
                    .accessibilityLabel("清空主题")
                }
            }
            .theaterFieldContainer(
                focused: focusedField == .topic,
                cornerRadius: TheaterTheme.controlRadius,
                height: 40
            )

            Button {
                viewModel.runMasterPipeline()
            } label: {
                HStack(spacing: 7) {
                    if viewModel.isMasterGenerating {
                        ProgressView()
                            .controlSize(.small)
                            .tint(TheaterTheme.accentInk)
                    } else {
                        Image(systemName: "sparkles")
                    }
                    Text(
                        viewModel.isMasterGenerating
                            ? viewModel.phase.shortButtonText
                            : "\(masterRatioLabel) · \(tierTag)"
                    )
                    .monospacedDigit()
                    .lineLimit(1)
                }
            }
            .buttonStyle(TheaterPrimaryButtonStyle(height: 40, minWidth: 132))
            .disabled(viewModel.isMasterGenerating)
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
                        .frame(maxWidth: 108, alignment: .leading)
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
        .help("切换人物底图")
        .accessibilityLabel("选择人物底图，当前：\(viewModel.activeReferenceImageName)")
        .popover(isPresented: $showPortraitPopover, arrowEdge: .bottom) {
            portraitPopoverContent
        }
    }

    private var portraitPopoverContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("人物底图")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button("管理") {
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
                        Text("无底图")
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
                Button("本地照片...") {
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
        .frame(width: 280)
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
                    Text("风格")
                        .font(.system(size: 11, weight: .semibold))
                        .tracking(TheaterTheme.labelTracking)
                        .foregroundStyle(TheaterTheme.textDim)
                    Text(viewModel.activePromptPreset.name)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(TheaterTheme.textPrimary)
                        .lineLimit(1)
                        .frame(maxWidth: 118, alignment: .leading)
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
        .help("切换提示词预设")
        .accessibilityLabel("选择风格预设，当前：\(viewModel.activePromptPreset.name)")
        .popover(isPresented: $showPresetPopover, arrowEdge: .bottom) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("风格预设")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Button("编辑") {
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
            }
            .padding(14)
            .frame(width: 270)
            .background(TheaterTheme.surface)
        }
    }

    // MARK: - Inline Title Bar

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
                    prompt: Text("主标题").foregroundStyle(TheaterTheme.textDim)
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
                    prompt: Text("副标题").foregroundStyle(TheaterTheme.textDim)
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
                viewModel.rerollMasterWithCurrentTitles()
            } label: {
                Label("重抽 \(masterRatioLabel)", systemImage: "arrow.clockwise")
            }
            .buttonStyle(TheaterGhostButtonStyle(height: 36))
            .disabled(viewModel.isMasterGenerating)

            if let rec = viewModel.currentRecord, viewModel.hasAnyGeneratedImage {
                Button {
                    viewModel.revealInFinder(record: rec)
                } label: {
                    Image(systemName: "folder")
                }
                .buttonStyle(TheaterGhostButtonStyle(height: 36))
                .help("在 Finder 中查看")
                .accessibilityLabel("在 Finder 中查看")

                Button {
                    viewModel.exportRecordImages(record: rec)
                } label: {
                    Label("导出全部", systemImage: "square.and.arrow.up")
                }
                .buttonStyle(TheaterGhostButtonStyle(highlighted: true, height: 36))
            }
        }
        .frame(height: 36)
    }

    // MARK: - Multi-Ratio Horizontal Gallery Stage

    private var posterFocusStage: some View {
        GeometryReader { geo in
            let availHeight = max(250, geo.size.height - 86)
            let baseHeight = min(480, availHeight)
            let spacing: CGFloat = 24
            let addCardW = max(92, baseHeight * 0.28)
            let rawTotalWidth = viewModel.canvasSlots.reduce(CGFloat(0)) { partial, slot in
                partial + baseHeight * slot.aspectRatio.numericRatio
            } + addCardW + CGFloat(viewModel.canvasSlots.count) * spacing

            let availWidth = max(400, geo.size.width - 56)
            let fitScale = rawTotalWidth > availWidth
                ? max(0.76, availWidth / rawTotalWidth)
                : 1.0
            let frameH = max(240, baseHeight * fitScale)
            let effectiveAddW = max(84, frameH * 0.26)

            ScrollViewReader { scrollProxy in
                ScrollView(.horizontal, showsIndicators: false) {
                    ZStack(alignment: .leading) {
                        HStack(alignment: .center, spacing: spacing) {
                            ForEach(Array(viewModel.canvasSlots.enumerated()), id: \.element.id) { index, slot in
                                slotCard(slot: slot, index: index, height: frameH)
                                    .id(slot.id)
                                    .transition(
                                        .asymmetric(
                                            insertion: .scale(scale: 0.88, anchor: .leading).combined(with: .opacity),
                                            removal: .scale(scale: 0.85, anchor: .center).combined(with: .opacity)
                                        )
                                    )
                            }

                            addSlotGhostCard(width: effectiveAddW, height: frameH, scrollProxy: scrollProxy)
                                .id("add-slot-ghost")
                        }
                        .padding(.horizontal, 28)
                        .padding(.vertical, 12)
                        .frame(minWidth: geo.size.width, minHeight: geo.size.height, alignment: .center)
                        .coordinateSpace(name: "stageTrack")
                        .onPreferenceChange(SlotFramePreferenceKey.self) { frames in
                            slotFrames = frames
                        }

                        if let wave = viewModel.activeSweepWave, sweepOpacity > 0.01 {
                            sweepBeamLayer(wave: wave, height: frameH)
                                .allowsHitTesting(false)
                        }
                    }
                    .animation(TheaterTheme.morphSpring, value: viewModel.canvasSlots.map(\.id))
                    .animation(TheaterTheme.morphSpring, value: viewModel.canvasSlots.map(\.aspectRatio))
                }
                .onChange(of: pendingScrollSlotId) { _, targetId in
                    guard let targetId else { return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
                        withAnimation(TheaterTheme.morphSpring) {
                            scrollProxy.scrollTo("add-slot-ghost", anchor: .trailing)
                        }
                        if targetId == pendingScrollSlotId {
                            pendingScrollSlotId = nil
                        }
                    }
                }
                .onChange(of: viewModel.activeSweepWave?.id) { _, newWaveId in
                    guard let wave = viewModel.activeSweepWave, wave.id == newWaveId else { return }
                    sweepProgress = 0
                    sweepOpacity = 1
                    let duration = wave.isSingleTarget ? 0.36 : 0.56
                    withAnimation(.easeInOut(duration: duration)) {
                        sweepProgress = 1.0
                    }
                    DispatchQueue.main.asyncAfter(deadline: .now() + duration + 0.08) {
                        guard viewModel.activeSweepWave?.id == newWaveId || viewModel.activeSweepWave == nil else { return }
                        withAnimation(.easeOut(duration: 0.25)) {
                            sweepOpacity = 0
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func sweepBeamLayer(wave: SweepWaveEvent, height: CGFloat) -> some View {
        if let master = viewModel.masterSlot,
           let masterRect = slotFrames[master.id] {
            let targetRects = wave.targetSlotIds.compactMap { slotFrames[$0] }
            if let lastRect = targetRects.max(by: { $0.maxX < $1.maxX }) {
                let startX = masterRect.maxX - 18
                let endX = lastRect.maxX + 12
                let beamX = startX + (endX - startX) * sweepProgress
                let beamHeight = height + 44
                let centerY = masterRect.midY

                ZStack {
                    // Luminous sweeping energy wave
                    LinearGradient(
                        colors: [
                            Color.clear,
                            TheaterTheme.accent.opacity(0.22),
                            TheaterTheme.secondaryAccent.opacity(0.75),
                            Color.white.opacity(0.9),
                            TheaterTheme.secondaryAccent.opacity(0.35),
                            Color.clear
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(width: 96, height: beamHeight)
                    .blur(radius: 10)
                    .position(x: beamX, y: centerY)
                    .opacity(sweepOpacity)

                    // Crisp leading ray line
                    RoundedRectangle(cornerRadius: 2)
                        .fill(
                            LinearGradient(
                                colors: [.clear, TheaterTheme.accent, .white, TheaterTheme.secondaryAccent, .clear],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                        )
                        .frame(width: 3, height: beamHeight)
                        .shadow(color: TheaterTheme.secondaryAccent.opacity(0.9), radius: 14)
                        .position(x: beamX, y: centerY)
                        .opacity(sweepOpacity)
                }
            }
        }
    }

    private func slotCard(slot: CanvasSlot, index: Int, height: CGFloat) -> some View {
        let isMaster = index == 0
        let width = height * slot.aspectRatio.numericRatio
        let image = viewModel.slotImages[slot.id]
        let isGenerating = viewModel.generatingSlotIds.contains(slot.id)
        let isSweeping = viewModel.sweepingSlotIds.contains(slot.id)
        let isBusy = isGenerating || isSweeping
        let isHovered = hoveredSlotId == slot.id
        let accentColor = isMaster ? TheaterTheme.accent : TheaterTheme.secondaryAccent
        let pixelString = slot.pixelSize ?? viewModel.pixelSize(for: slot.aspectRatio)
        let formattedDim = ImageResolutionCatalog.formattedDimension(pixelString)
        let heroId = "studio-\(slot.id.uuidString)"
        let canClickToGenerate = !isMaster && image == nil && viewModel.hasMasterImage && !isBusy

        return VStack(alignment: .leading, spacing: 10) {
            // Top bar: Ratio dropdown pill + dimension + hover delete
            HStack(spacing: 8) {
                ratioSelectorButton(slot: slot, isMaster: isMaster, isBusy: isBusy, accentColor: accentColor)

                Spacer(minLength: 4)

                Text(formattedDim)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .tracking(TheaterTheme.labelTracking)
                    .foregroundStyle(image != nil ? accentColor : TheaterTheme.textDim)
                    .lineLimit(1)

                if viewModel.canvasSlots.count > 1 && !isBusy {
                    Button {
                        withAnimation(TheaterTheme.morphSpring) {
                            viewModel.removeCanvasSlot(id: slot.id)
                        }
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(TheaterTheme.textSecondary)
                            .frame(width: 22, height: 22)
                            .background(TheaterTheme.surfaceElevated, in: Circle())
                            .overlay(Circle().stroke(TheaterTheme.border, lineWidth: 1))
                            .contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .opacity(isHovered ? 1.0 : 0.55)
                    .help("移除此画幅")
                    .accessibilityLabel("移除 \(slot.aspectRatio.label) 画幅")
                }
            }
            .frame(width: width)

            // Proportional Poster Surface
            ZStack {
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .fill(TheaterTheme.surface)

                if let image {
                    Image(nsImage: image)
                        .resizable()
                        .scaledToFill()
                        .frame(width: width, height: height)
                        .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
                        .matchedGeometryEffect(
                            id: heroId,
                            in: heroNamespace,
                            isSource: viewModel.lightboxPayload?.id != heroId
                        )
                        .opacity(viewModel.lightboxPayload?.id == heroId ? 0 : 1)
                        .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
                        .onTapGesture {
                            guard !isBusy else { return }
                            withAnimation(TheaterTheme.heroSpring) {
                                viewModel.lightboxPayload = HeroLightboxPayload(
                                    id: heroId,
                                    title: slot.aspectRatio.label,
                                    subtitle: formattedDim,
                                    image: image
                                )
                            }
                        }

                    if isBusy {
                        RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                            .fill(TheaterTheme.bg.opacity(0.68))
                        slotLoadingView(aspect: slot.aspectRatio, accentColor: accentColor)
                    } else {
                        // Top-right floating icon actions on hover
                        VStack {
                            HStack {
                                Spacer()
                                HStack(spacing: 6) {
                                    slotIconAction("arrow.clockwise", help: "重新生成") {
                                        viewModel.generateExtension(for: slot.id)
                                    }
                                    if let rec = viewModel.currentRecord {
                                        slotIconAction("square.and.arrow.down", help: "另存为") {
                                            viewModel.saveSingleSlotImage(record: rec, slot: slot)
                                        }
                                    }
                                }
                                .padding(8)
                                .opacity(isHovered ? 1 : 0)
                                .scaleEffect(isHovered ? 1 : 0.92)
                                .animation(TheaterTheme.quickSpring, value: isHovered)
                            }
                            Spacer()

                            // On Master card: "继续生成其他" sweep trigger pill
                            if isMaster && viewModel.canvasSlots.count > 1 && !viewModel.isMasterGenerating {
                                HStack {
                                    Spacer()
                                    sweepAllTriggerButton
                                }
                                .padding(10)
                            }
                        }
                    }
                } else if isBusy {
                    slotLoadingView(aspect: slot.aspectRatio, accentColor: accentColor)
                } else {
                    emptySlotSurface(
                        slot: slot,
                        isMaster: isMaster,
                        canClickToGenerate: canClickToGenerate,
                        isHovered: isHovered,
                        accentColor: accentColor
                    )
                }
            }
            .frame(width: width, height: height)
            .background(
                GeometryReader { g in
                    Color.clear.preference(
                        key: SlotFramePreferenceKey.self,
                        value: [slot.id: g.frame(in: .named("stageTrack"))]
                    )
                }
            )
            .overlay(
                RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                    .stroke(
                        slotBorderColor(
                            isHovered: isHovered,
                            isBusy: isBusy,
                            isSweeping: isSweeping,
                            canClickToGenerate: canClickToGenerate,
                            accentColor: accentColor
                        ),
                        lineWidth: (isHovered || isBusy || isSweeping) ? 1.75 : 1
                    )
            )
            .shadow(
                color: isSweeping
                    ? TheaterTheme.secondaryAccent.opacity(0.55)
                    : (image != nil ? .black.opacity(0.45) : .clear),
                radius: isSweeping ? 22 : 18,
                y: isSweeping ? 0 : 8
            )
            .scaleEffect(isHovered && (image != nil || canClickToGenerate) && !isBusy ? 1.012 : (isSweeping ? 1.02 : 1.0))
            .animation(TheaterTheme.quickSpring, value: isHovered)
            .animation(TheaterTheme.quickSpring, value: isBusy)
            .animation(TheaterTheme.quickSpring, value: isSweeping)
        }
        .contentShape(Rectangle())
        .onHover { hovering in
            hoveredSlotId = hovering ? slot.id : (hoveredSlotId == slot.id ? nil : hoveredSlotId)
        }
    }

    private func slotBorderColor(
        isHovered: Bool,
        isBusy: Bool,
        isSweeping: Bool,
        canClickToGenerate: Bool,
        accentColor: Color
    ) -> Color {
        if isSweeping || isBusy {
            return accentColor.opacity(0.95)
        }
        if isHovered {
            return canClickToGenerate || !isBusy ? accentColor.opacity(0.92) : TheaterTheme.border
        }
        return TheaterTheme.border
    }

    private func emptySlotSurface(
        slot: CanvasSlot,
        isMaster: Bool,
        canClickToGenerate: Bool,
        isHovered: Bool,
        accentColor: Color
    ) -> some View {
        ZStack {
            VStack(spacing: 12) {
                ZStack {
                    AspectRatioGlyph(
                        aspect: slot.aspectRatio,
                        maxSide: 38,
                        color: (canClickToGenerate && isHovered) ? accentColor : TheaterTheme.textDim.opacity(0.75),
                        lineWidth: 1.5
                    )

                    if isMaster {
                        Image(systemName: "crown.fill")
                            .font(.system(size: 10))
                            .foregroundStyle(TheaterTheme.accent.opacity(0.85))
                            .offset(y: -26)
                    } else if canClickToGenerate {
                        Image(systemName: "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(isHovered ? TheaterTheme.accentInk : TheaterTheme.secondaryAccent)
                            .frame(width: 28, height: 28)
                            .background(
                                Circle()
                                    .fill(isHovered ? TheaterTheme.secondaryAccent : TheaterTheme.surfaceElevated)
                            )
                            .overlay(
                                Circle()
                                    .stroke(TheaterTheme.secondaryAccent.opacity(isHovered ? 1 : 0.5), lineWidth: 1)
                            )
                            .scaleEffect(isHovered ? 1.08 : 1.0)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
        .onTapGesture {
            if isMaster {
                if !viewModel.topic.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !viewModel.isMasterGenerating {
                    viewModel.runMasterPipeline()
                } else {
                    focusedField = .topic
                }
            } else if canClickToGenerate {
                viewModel.generateExtension(for: slot.id)
            }
        }
        .help(isMaster ? "点击或按顶部按钮生成最左母版" : (canClickToGenerate ? "点击直接延展生成 \(slot.aspectRatio.label)" : "先生成左侧母版"))
    }

    private var sweepAllTriggerButton: some View {
        let pendingCount = viewModel.pendingExtensionSlotIds.count
        let labelText = pendingCount > 0 ? "继续生成其他 (\(pendingCount))" : "重新延展全部"

        return Button {
            viewModel.generateRemainingExtensions()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "wand.and.rays")
                    .font(.system(size: 12, weight: .bold))
                Text(labelText)
                    .font(.system(size: 12, weight: .bold))
                    .monospacedDigit()
            }
            .foregroundStyle(TheaterTheme.accentInk)
            .padding(.horizontal, 13)
            .padding(.vertical, 8)
            .background(
                LinearGradient(
                    colors: [TheaterTheme.accent, Color(hex: 0xFFD97D)],
                    startPoint: .leading,
                    endPoint: .trailing
                ),
                in: Capsule()
            )
            .shadow(color: .black.opacity(0.45), radius: 10, y: 4)
        }
        .buttonStyle(.plain)
        .disabled(!viewModel.generatingSlotIds.isEmpty)
        .opacity(viewModel.generatingSlotIds.isEmpty ? 1 : 0.55)
    }

    private func slotIconAction(_ systemImage: String, help: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(TheaterTheme.textPrimary)
                .frame(width: 30, height: 30)
                .background(.ultraThinMaterial, in: Circle())
                .overlay(Circle().stroke(Color.white.opacity(0.16), lineWidth: 1))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .help(help)
        .accessibilityLabel(help)
    }

    private func ratioSelectorButton(
        slot: CanvasSlot,
        isMaster: Bool,
        isBusy: Bool,
        accentColor: Color
    ) -> some View {
        let isPopoverOpen = ratioPopoverSlotId == slot.id

        return Button {
            if !isBusy {
                ratioPopoverSlotId = isPopoverOpen ? nil : slot.id
            }
        } label: {
            HStack(spacing: 6) {
                Circle()
                    .fill(accentColor)
                    .frame(width: 5, height: 5)

                AspectRatioGlyph(
                    aspect: slot.aspectRatio,
                    maxSide: 12,
                    color: accentColor,
                    lineWidth: 1.3
                )

                Text(slot.aspectRatio.label)
                    .font(.system(size: 12, weight: .bold).monospacedDigit())
                    .foregroundStyle(TheaterTheme.textPrimary)

                Image(systemName: "chevron.down")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(TheaterTheme.textDim)
            }
            .padding(.horizontal, 9)
            .frame(height: 26)
            .background(TheaterTheme.surfaceElevated, in: Capsule())
            .overlay(
                Capsule()
                    .stroke(isPopoverOpen ? accentColor : TheaterTheme.border, lineWidth: 1)
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .disabled(isBusy)
        .help(isMaster ? "最左母版比例（切换将重置此画幅）" : "选择画幅比例")
        .popover(
            isPresented: Binding(
                get: { ratioPopoverSlotId == slot.id },
                set: { if !$0 { ratioPopoverSlotId = nil } }
            ),
            arrowEdge: .bottom
        ) {
            VStack(alignment: .leading, spacing: 4) {
                ForEach(CoverAspectRatio.allCases) { ratio in
                    let isSelected = slot.aspectRatio == ratio
                    let sizeLabel = ImageResolutionCatalog.formattedDimension(viewModel.pixelSize(for: ratio))
                    PopoverRowButton(isSelected: isSelected) {
                        ratioPopoverSlotId = nil
                        withAnimation(TheaterTheme.morphSpring) {
                            viewModel.updateSlotAspectRatio(id: slot.id, to: ratio)
                        }
                    } label: {
                        HStack(spacing: 10) {
                            AspectRatioGlyph(
                                aspect: ratio,
                                maxSide: 14,
                                color: isSelected ? accentColor : TheaterTheme.textSecondary,
                                lineWidth: 1.35
                            )
                            Text(ratio.label)
                                .font(.system(size: 13, weight: isSelected ? .bold : .medium).monospacedDigit())
                                .foregroundStyle(TheaterTheme.textPrimary)
                                .frame(width: 36, alignment: .leading)
                            Text(sizeLabel)
                                .font(.system(size: 11, weight: .medium).monospacedDigit())
                                .foregroundStyle(TheaterTheme.textDim)
                            Spacer()
                            if isSelected {
                                Image(systemName: "checkmark")
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(accentColor)
                            }
                        }
                    }
                }
            }
            .padding(8)
            .frame(width: 224)
            .background(TheaterTheme.surface)
        }
    }

    private func slotLoadingView(aspect: CoverAspectRatio, accentColor: Color) -> some View {
        VStack(spacing: 12) {
            ZStack {
                AspectRatioGlyph(aspect: aspect, maxSide: 32, color: accentColor.opacity(0.45), lineWidth: 1.4)
                ProgressView()
                    .controlSize(.small)
                    .tint(accentColor)
            }
        }
    }

    private func addSlotGhostCard(width: CGFloat, height: CGFloat, scrollProxy: ScrollViewProxy) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Color.clear.frame(width: width, height: 26)

            Button {
                let added = withAnimation(TheaterTheme.morphSpring) {
                    viewModel.addCanvasSlot()
                }
                pendingScrollSlotId = added.id
            } label: {
                ZStack {
                    RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                        .fill(hoveredAddSlot ? TheaterTheme.surfaceElevated.opacity(0.65) : TheaterTheme.surface.opacity(0.45))

                    RoundedRectangle(cornerRadius: TheaterTheme.controlRadius)
                        .strokeBorder(
                            hoveredAddSlot ? TheaterTheme.accent.opacity(0.85) : TheaterTheme.border,
                            style: StrokeStyle(lineWidth: 1.5, dash: [6, 5])
                        )

                    VStack(spacing: 10) {
                        Image(systemName: "plus")
                            .font(.system(size: 24, weight: .light))
                            .foregroundStyle(hoveredAddSlot ? TheaterTheme.accent : TheaterTheme.textSecondary)
                            .scaleEffect(hoveredAddSlot ? 1.12 : 1.0)
                    }
                }
                .frame(width: width, height: height)
                .contentShape(RoundedRectangle(cornerRadius: TheaterTheme.controlRadius))
            }
            .buttonStyle(.plain)
            .scaleEffect(hoveredAddSlot ? 1.015 : 1.0)
            .animation(TheaterTheme.quickSpring, value: hoveredAddSlot)
            .onHover { hovering in
                hoveredAddSlot = hovering
            }
            .help("添加新画幅槽位")
            .accessibilityLabel("添加新画幅槽位")
        }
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
                                withAnimation(TheaterTheme.morphSpring) {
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
                            .help("向左滚动")
                            .accessibilityLabel("向左滚动胶片条")

                            Button {
                                let targetIdx = min(visibleRecords.count - 1, filmstripScrollIndex + 3)
                                filmstripScrollIndex = targetIdx
                                withAnimation(TheaterTheme.morphSpring) {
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
                            .help("向右滚动")
                            .accessibilityLabel("向右滚动胶片条")
                        }
                    }

                    if !viewModel.history.isEmpty {
                        Button {
                            withAnimation(TheaterTheme.morphSpring) {
                                viewModel.selectedSection = .history
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Text("全部档案")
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

                if !visibleRecords.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 14) {
                            ForEach(Array(visibleRecords.enumerated()), id: \.element.id) { idx, record in
                                filmstripTile(record, index: idx)
                                    .id(record.id)
                            }
                        }
                        .padding(.horizontal, 24)
                        .padding(.bottom, 14)
                    }
                } else {
                    Color.clear.frame(height: 12)
                }
            }
            .background(TheaterTheme.bg)
        }
    }

    private func filmstripTile(_ record: GenerationRecord, index: Int) -> some View {
        let isActive = viewModel.currentRecord?.id == record.id
        let isHovered = hoveredFilmstripId == record.id
        let thumbURL = StorageService.shared.historyImageURL(recordId: record.id, filename: record.primaryPreviewFilename)
        let ratioTags = record.generatedRatioLabels

        return Button {
            filmstripScrollIndex = index
            withAnimation(TheaterTheme.morphSpring) {
                viewModel.loadRecordIntoStudio(record)
            }
        } label: {
            ZStack(alignment: .bottomLeading) {
                if let thumbURL, let img = NSImage(contentsOf: thumbURL) {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 152, height: 102)
                        .clipped()
                } else {
                    TheaterTheme.surface
                        .frame(width: 152, height: 102)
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
                            .font(.system(size: 10, weight: .semibold).monospacedDigit())
                            .tracking(TheaterTheme.labelTracking)
                            .foregroundStyle(isActive ? TheaterTheme.accent : TheaterTheme.textSecondary)
                            .lineLimit(1)
                    }
                }
                .padding(8)
            }
            .frame(width: 152, height: 102)
            .clipShape(RoundedRectangle(cornerRadius: TheaterTheme.pillRadius))
            .overlay {
                if isActive {
                    RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                        .stroke(TheaterTheme.accent, lineWidth: 1.75)
                        .matchedGeometryEffect(id: "filmstripActiveRing", in: filmstripNamespace)
                } else {
                    RoundedRectangle(cornerRadius: TheaterTheme.pillRadius)
                        .stroke(isHovered ? TheaterTheme.textSecondary : TheaterTheme.border, lineWidth: 1)
                }
            }
            .scaleEffect(isHovered ? 1.03 : 1.0)
            .opacity(viewModel.currentRecord == nil || isActive || isHovered ? 1.0 : 0.72)
            .animation(TheaterTheme.quickSpring, value: isHovered)
            .animation(TheaterTheme.quickSpring, value: isActive)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredFilmstripId = hovering ? record.id : (hoveredFilmstripId == record.id ? nil : hoveredFilmstripId)
        }
    }

    private var tierTag: String {
        viewModel.settings.imageGen.resolutionTier.label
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
