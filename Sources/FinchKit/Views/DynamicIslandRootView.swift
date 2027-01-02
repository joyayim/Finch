import SwiftUI

public struct DynamicIslandRootView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private static let hardwareIslandHeight: CGFloat = 36.0
    private static let compactCornerRadius: CGFloat = 18.0
    private static let expandedCornerRadius: CGFloat = 28.0

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    private var alignedTopMargin: CGFloat {
        (appState.effectiveTopMargin * 2.0).rounded() / 2.0
    }

    private var morphSpring: Animation {
        reduceResponseMotion ? .easeInOut(duration: 0.16) : .spring(response: 0.34, dampingFraction: 0.82)
    }

    public var body: some View {
        let isCompact = appState.expansionMode == .compact
        let isCompactHovering = isCompact && appState.isPointerHoveringIsland
        let minUpY = -max(0.0, alignedTopMargin - 2.0)

        ZStack(alignment: .top) {
            Color.clear

            if !appState.isFileDragHovering {
                // Compact companion pill / merged wings stays pixel-aligned with MacBook's native Dynamic Island
                CompactIslandView(appState: appState)
                    .contextMenu { contextMenuItems }
                    .padding(.top, alignedTopMargin)
                    .opacity(isCompact ? 1.0 : 0.0)
                    .scaleEffect(
                        x: reduceResponseMotion ? 1.0 : (isCompact ? (isCompactHovering ? 1.016 : 1.0) : 1.03),
                        y: 1.0,
                        anchor: .center
                    )
                    .offset(
                        x: (!reduceResponseMotion && isCompact) ? appState.hoverParallaxOffset.width * 0.35 : 0,
                        y: 0
                    )
                    .allowsHitTesting(isCompact)
                    .animation(morphSpring, value: appState.expansionMode)
                    .animation(reduceResponseMotion ? nil : .interactiveSpring(response: 0.22, dampingFraction: 0.78), value: appState.isPointerHoveringIsland)

                if isCompact && appState.isUsingVirtualIsland {
                    // Center pull-down sensor is ONLY shown for virtual islands (never steals clicks below macOS native Dynamic Island)
                    ZStack {
                        Color.clear
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(appState.isPointerHoveringPullSensor ? 0.38 : 0.0))
                            .frame(width: appState.isPointerHoveringPullSensor ? 48 : 24, height: 3)
                            .animation(reduceResponseMotion ? nil : .interactiveSpring(response: 0.22, dampingFraction: 0.74), value: appState.isPointerHoveringPullSensor)
                    }
                    .frame(width: 136, height: 7.5)
                    .contentShape(Rectangle())
                    .onTapGesture { appState.expand(pinned: true) }
                    .gesture(pullDownGesture)
                    .padding(.top, alignedTopMargin + Self.hardwareIslandHeight + 0.5)
                }

                // Persistent in-place morphing shell anchored directly at effectiveTopMargin (exact Dynamic Island center)
                VStack(spacing: 10) {
                    morphingIslandShell
                    if appState.expansionMode == .expanded && !appState.isLauncherPresented {
                        floatingBottomDockContainer
                            .transition(
                                reduceResponseMotion
                                    ? .opacity
                                    : .asymmetric(
                                        insertion: .offset(y: -12).combined(with: .scale(scale: 0.90, anchor: .top)).combined(with: .opacity),
                                        removal: .offset(y: -8).combined(with: .scale(scale: 0.92, anchor: .top)).combined(with: .opacity)
                                    )
                            )
                    }
                }
                .gesture(verticalCollapseGesture, including: appState.isLauncherPresented ? .subviews : .all)
                .contextMenu { contextMenuItems }
                .padding(.top, alignedTopMargin)
                .offset(
                    x: (!isCompact && !reduceResponseMotion) ? (appState.dragStretchOffset.width * 0.12 + appState.hoverParallaxOffset.width * 0.25) : 0,
                    y: (!isCompact && !reduceResponseMotion) ? max(minUpY, min(10.0, appState.dragStretchOffset.height * 0.20 + appState.hoverParallaxOffset.height * 0.20)) : 0
                )
            } else if isCompact {
                CompactIslandView(appState: appState)
                    .padding(.top, alignedTopMargin)
            }
        }
        .frame(width: AppState.canvasSize.width, height: AppState.canvasSize.height, alignment: .top)
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
        .animation(morphSpring, value: appState.expansionMode)
    }

    // Unified persistent morphing card container for Compact <-> Peek <-> Expanded modes
    @Environment(\.accessibilityReduceMotion) private var reduceResponseMotion

    private var showsAgentProcessingGlow: Bool {
        if appState.expansionMode == .peek {
            guard case .agentSession = appState.activePeekContent ?? appState.resolvedPeekContent() else { return false }
            return appState.hasProcessingAgent
        }
        if appState.isLauncherPresented { return appState.isLauncherAgentProcessing }
        return appState.selectedTab == .agents && appState.hasProcessingAgent
    }

    private var morphingIslandShell: some View {
        let isCompact = appState.expansionMode == .compact
        let contentSize = appState.currentIslandSize()
        let compactOriginWidth: CGFloat = appState.compactStyle == .mergedWings
            ? (appState.effectiveClearanceWidth + appState.mergedSingleWingWidth * 2.0)
            : appState.effectiveClearanceWidth
        let shellWidth: CGFloat = isCompact ? compactOriginWidth : contentSize.width
        let shellHeight: CGFloat = isCompact ? Self.hardwareIslandHeight : (contentSize.height + Self.hardwareIslandHeight)
        let shellRadius: CGFloat = isCompact ? Self.compactCornerRadius : Self.expandedCornerRadius
        let shellShape = RoundedRectangle(cornerRadius: shellRadius, style: .continuous)

        return ZStack(alignment: .top) {
            if !isCompact {
                VStack(spacing: 0) {
                    IslandCrownHeaderView(appState: appState)
                        .frame(width: contentSize.width, height: Self.hardwareIslandHeight)
                        .overlay {
                            if appState.expansionMode == .expanded && !appState.isLauncherPresented && appState.selectedTab == .finch {
                                HStack(spacing: 0) {
                                    Color.clear
                                        .frame(width: (contentSize.width + appState.effectiveClearanceWidth) * 0.5 + 10)
                                        .allowsHitTesting(false)

                                    Button {
                                        withAnimation(morphSpring) {
                                            appState.isEditingNookWorkspace.toggle()
                                        }
                                    } label: {
                                        Image(systemName: appState.isEditingNookWorkspace ? "checkmark" : "slider.horizontal.3")
                                            .font(.system(size: 10, weight: .bold))
                                            .foregroundStyle(appState.isEditingNookWorkspace ? .black : .white.opacity(0.82))
                                            .frame(width: 22, height: 22)
                                            .background(
                                                Circle().fill(
                                                    appState.isEditingNookWorkspace
                                                        ? Color(hex: "#F59E0B")
                                                        : Color.white.opacity(0.11)
                                                )
                                            )
                                    }
                                    .buttonStyle(.plain)
                                    .help(
                                        appState.isEditingNookWorkspace
                                            ? resolveNookText(LocalizedText("完成编辑", "完成編輯", "Done Editing", "編集を完了"), in: lang)
                                            : resolveNookText(LocalizedText("编辑工作台", "編輯工作台", "Edit Workspace", "ワークスペースを編集"), in: lang)
                                    )

                                    Spacer(minLength: 0)
                                        .allowsHitTesting(false)
                                }
                                .frame(width: contentSize.width, height: Self.hardwareIslandHeight)
                            }
                        }

                    activeExpandedOrPeekBody
                        .frame(width: contentSize.width, height: contentSize.height)
                }
                .transition(
                    reduceResponseMotion
                        ? .opacity
                        : .opacity.combined(with: .scale(scale: 0.95, anchor: .top))
                )
            }
        }
        .frame(width: shellWidth, height: shellHeight, alignment: .top)
        .clipShape(shellShape)
        .background(IslandMaterialBackground(theme: appState.materialTheme, cornerRadius: shellRadius))
        .overlay {
            if !isCompact && showsAgentProcessingGlow {
                FinchEdgeGlow(shape: shellShape, intensity: .prominent)
            }
        }
        .opacity(isCompact ? 0.0 : 1.0)
        .allowsHitTesting(!isCompact)
        .animation(morphSpring, value: appState.launcherAIResponseLayout?.size)
        .simultaneousGesture(horizontalTabSwipeGesture, including: appState.isLauncherPresented ? .subviews : .all)
        .animation(morphSpring, value: appState.selectedTab)
        .animation(morphSpring, value: appState.lyricsImmersiveMode)
        .animation(morphSpring, value: appState.expansionMode)
    }

    @ViewBuilder
    private var activeExpandedOrPeekBody: some View {
        if appState.expansionMode == .peek {
            PeekIslandView(appState: appState, showsBackground: false)
                .contentShape(RoundedRectangle(cornerRadius: Self.expandedCornerRadius, style: .continuous))
                .onTapGesture {
                    appState.expandFromActivePeek()
                }
                .transition(reduceResponseMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
        } else if appState.isLauncherPresented {
            IslandLauncherView(
                language: lang,
                searchService: appState.launcherSearchService,
                onClose: { appState.dismissLauncher() },
                onCommand: { appState.runLauncherCommand($0) },
                onOpenAISettings: { appState.openSettingsFromDock(selecting: .general) },
                initialScope: appState.launcherInitialScope,
                readNowPlaying: { await appState.nowPlaying.readForLauncher() },
                onLocalReadActivityChanged: { appState.isLauncherReadingLocalContext = $0 },
                onAgentProcessingChanged: { isProcessing in
                    if appState.isLauncherPresented { appState.isLauncherAgentProcessing = isProcessing }
                },
                onResponseLayoutChanged: { layout in
                    if appState.isLauncherPresented { appState.launcherAIResponseLayout = layout }
                },
                aiAgents: appState.aiAgents
            )
            .transition(reduceResponseMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
        } else {
            expandedTabContent
                .transition(reduceResponseMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
        }
    }

    @ViewBuilder
    private var expandedTabContent: some View {
        switch appState.selectedTab {
        case .finch:
            FinchWorkspaceView(appState: appState)
        case .lyrics:
            LyricsStudioView(appState: appState)
        case .calendar:
            CalendarAgendaView(appState: appState)
        case .tray:
            TrayAndClipboardView(appState: appState)
        case .prompter:
            PrompterView(appState: appState)
        case .widgets:
            WidgetsBentoView(appState: appState)
        case .agents:
            AIAgentsView(appState: appState)
        case .mirror:
            MirrorView(appState: appState)
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
        }
    }

    // MARK: - Mac Dock-Style Customizable Floating Bottom Dock

    private var floatingBottomDockContainer: some View {
        VStack(spacing: 8) {
            floatingBottomDock
            if appState.isCustomizingDock {
                dockCustomizationPalette
                    .transition(
                        .asymmetric(
                            insertion: .offset(y: -10).combined(with: .scale(scale: 0.94, anchor: .top)).combined(with: .opacity),
                            removal: .offset(y: -8).combined(with: .scale(scale: 0.95, anchor: .top)).combined(with: .opacity)
                        )
                    )
            }
        }
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: appState.isCustomizingDock)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: appState.isPointerHoveringDockZone)
        .animation(.spring(response: 0.28, dampingFraction: 0.82), value: appState.dockAutoHideEnabled)
    }

    private func dockSlotMagnification(for slotIndex: Int) -> (scale: CGFloat, liftY: CGFloat) {
        guard appState.dockMagnificationEnabled,
              appState.draggingDockTab == nil,
              let hovered = appState.hoveredDockSlotIndex else {
            return (1.0, 0.0)
        }
        switch abs(slotIndex - hovered) {
        case 0: return (1.22, -4.5)
        case 1: return (1.10, -2.0)
        case 2: return (1.03, -0.6)
        default: return (1.0, 0.0)
        }
    }

    @ViewBuilder
    private var floatingBottomDock: some View {
        if appState.dockAutoHideEnabled && !appState.isPointerHoveringDockZone && !appState.isCustomizingDock {
            ZStack {
                Capsule(style: .continuous)
                    .fill(Color.white.opacity(0.32))
                    .frame(width: 58, height: 5)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.5)
                    )
            }
            .frame(width: 140, height: 22)
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                        appState.isPointerHoveringDockZone = true
                    }
                }
            }
            .onTapGesture {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                    appState.isPointerHoveringDockZone = true
                }
            }
            .contextMenu { generalDockContextMenu }
            .accessibilityDirectTouch(true)
        } else {
            let scale = appState.dockScale
            let showMirrorButton = appState.showMirrorInDock && !appState.dockTabs.contains(.mirror)
            let mirrorSlotIndex = appState.dockTabs.count
            let settingsSlotIndex = mirrorSlotIndex + (showMirrorButton ? 1 : 0)
            let collapseSlotIndex = settingsSlotIndex + (appState.showSettingsInDock ? 1 : 0)

            HStack(spacing: 4 * scale) {
                dockUtilityButton(
                    systemImage: "magnifyingglass",
                    foreground: Color(hex: "#8BD8B5"),
                    backgroundOpacity: appState.hoveredDockSlotIndex == -1 ? 0.18 : 0.08,
                    slotIndex: -1,
                    dockScale: scale,
                    tooltip: L10n.launcherTitle(lang),
                    action: { appState.toggleLauncher() }
                )
                ForEach(appState.dockTabs) { tab in
                    let slotIndex = appState.dockTabs.firstIndex(of: tab) ?? 0
                    dockPillItem(tab, slotIndex: slotIndex, dockScale: scale)
                }

                Rectangle()
                    .fill(Color.white.opacity(0.18))
                    .frame(width: 1, height: 18 * scale)
                    .padding(.horizontal, 4 * scale)

                // Quick Mirror button
                if showMirrorButton {
                    dockUtilityButton(
                        systemImage: IslandTab.mirror.iconName,
                        foreground: appState.selectedTab == .mirror ? Color(hex: "#34D399") : .white.opacity(0.78),
                        backgroundOpacity: appState.selectedTab == .mirror ? 0.22 : (appState.hoveredDockSlotIndex == mirrorSlotIndex ? 0.14 : 0.0),
                        slotIndex: mirrorSlotIndex,
                        dockScale: scale,
                        tooltip: L10n.tabMirror(lang),
                        action: { appState.selectTab(.mirror) }
                    )
                    .contextMenu {
                        Button(L10n.dockOpenItem(lang)) { appState.selectTab(.mirror) }
                        Button(L10n.dockHideMirror(lang)) { appState.showMirrorInDock = false }
                        Divider()
                        generalDockContextMenu
                    }
                }

                // Quick Settings button (right of Mirror!)
                if appState.showSettingsInDock {
                    dockUtilityButton(
                        systemImage: "gearshape.fill",
                        foreground: appState.hoveredDockSlotIndex == settingsSlotIndex ? .white : .white.opacity(0.82),
                        backgroundOpacity: appState.hoveredDockSlotIndex == settingsSlotIndex ? 0.18 : 0.06,
                        slotIndex: settingsSlotIndex,
                        dockScale: scale,
                        tooltip: L10n.dockSettingsTooltip(lang),
                        action: { appState.openSettingsFromDock() }
                    )
                    .contextMenu {
                        Button(L10n.dockSettingsTooltip(lang)) { appState.openSettingsFromDock() }
                        Button(L10n.dockPreferencesMenu(lang)) { appState.openSettingsFromDock(selecting: .liquid) }
                        Button(L10n.dockHideSettings(lang)) { appState.showSettingsInDock = false }
                        Divider()
                        generalDockContextMenu
                    }
                }

                // Collapse button
                dockUtilityButton(
                    systemImage: "chevron.up",
                    foreground: .white.opacity(0.80),
                    backgroundOpacity: appState.hoveredDockSlotIndex == collapseSlotIndex ? 0.18 : 0.08,
                    slotIndex: collapseSlotIndex,
                    dockScale: scale,
                    tooltip: L10n.actionCollapse(lang),
                    action: { appState.collapse() }
                )
            }
            .padding(.horizontal, 10 * scale)
            .frame(height: 42 * scale)
            .background(FloatingDockBackground())
            .coordinateSpace(name: "FloatingDockHStack")
            .onHover { hovering in
                if !hovering {
                    appState.hoveredDockSlotIndex = nil
                }
            }
            .contextMenu { generalDockContextMenu }
            .accessibilityDirectTouch(true)
            .animation(.spring(response: 0.28, dampingFraction: 0.80), value: appState.dockTabs)
            .animation(.spring(response: 0.28, dampingFraction: 0.82), value: appState.selectedTab)
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: appState.showMirrorInDock)
            .animation(.spring(response: 0.24, dampingFraction: 0.78), value: appState.showSettingsInDock)
            .animation(.spring(response: 0.24, dampingFraction: 0.80), value: appState.dockScale)
            .animation(.interactiveSpring(response: 0.18, dampingFraction: 0.76), value: appState.hoveredDockSlotIndex)
        }
    }

    private func dockUtilityButton(
        systemImage: String,
        foreground: Color,
        backgroundOpacity: Double,
        slotIndex: Int,
        dockScale: CGFloat,
        tooltip: String,
        action: @escaping () -> Void
    ) -> some View {
        let mag = dockSlotMagnification(for: slotIndex)
        return Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12.2 * dockScale, weight: .semibold))
                .foregroundStyle(foreground)
                .frame(width: 30 * dockScale, height: 30 * dockScale)
                .background(Circle().fill(Color.white.opacity(backgroundOpacity)))
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .scaleEffect(mag.scale)
        .offset(y: mag.liftY)
        .zIndex(appState.hoveredDockSlotIndex == slotIndex ? 4 : 0)
        .onHover { hovering in
            if hovering {
                appState.hoveredDockSlotIndex = slotIndex
            } else if appState.hoveredDockSlotIndex == slotIndex {
                appState.hoveredDockSlotIndex = nil
            }
        }
        .help(tooltip)
        .accessibilityLabel(tooltip)
    }

    private func dockPillItem(_ tab: IslandTab, slotIndex: Int, dockScale: CGFloat) -> some View {
        let selected = appState.selectedTab == tab
        let hasBadge = tab == .agents && !appState.aiAgents.pendingApprovals.isEmpty
        let isDragging = appState.draggingDockTab == tab
        let mag = dockSlotMagnification(for: slotIndex)
        let isHovered = appState.hoveredDockSlotIndex == slotIndex
        let canRemove = appState.dockTabs.count > 1

        return ZStack(alignment: .topLeading) {
            Button {
                guard appState.draggingDockTab == nil else { return }
                appState.selectTab(tab)
            } label: {
                HStack(spacing: 5 * dockScale) {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: tab.iconName)
                            .font(.system(size: 12 * dockScale, weight: .semibold))
                            .foregroundStyle(selected ? .white : (isHovered ? .white.opacity(0.92) : .white.opacity(0.68)))
                        if hasBadge && !selected {
                            Circle()
                                .fill(Color(hex: "#FBBF24"))
                                .frame(width: 6 * dockScale, height: 6 * dockScale)
                                .offset(x: 4 * dockScale, y: -3 * dockScale)
                        }
                    }
                    if selected {
                        Text(tab.localizedTitle(in: lang))
                            .font(.system(size: 11.5 * dockScale, weight: .semibold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                            .transition(.opacity.combined(with: .scale(scale: 0.85)))
                    }
                }
                .padding(.horizontal, (selected ? 12 : 8) * dockScale)
                .frame(height: 30 * dockScale)
                .background(
                    Capsule(style: .continuous)
                        .fill(selected ? Color.white.opacity(0.22) : (isHovered || isDragging ? Color.white.opacity(0.10) : Color.clear))
                )
                .contentShape(Capsule(style: .continuous))
            }
            .buttonStyle(.plain)

            if appState.isCustomizingDock && canRemove {
                Button {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.80)) {
                        appState.toggleDockTab(tab)
                    }
                } label: {
                    Image(systemName: "minus")
                        .font(.system(size: 7.5, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 13, height: 13)
                        .background(Circle().fill(Color(hex: "#FB7185")))
                        .overlay(Circle().strokeBorder(Color.black.opacity(0.45), lineWidth: 0.7))
                }
                .buttonStyle(.plain)
                .offset(x: -2, y: -4)
                .help(L10n.dockRemoveFromDock(lang))
            }
        }
        .scaleEffect(isDragging ? 1.12 : mag.scale)
        .offset(
            x: isDragging ? appState.draggingDockVisualOffsetX : 0,
            y: isDragging ? -3.0 : mag.liftY
        )
        .zIndex(isDragging ? 10 : (isHovered ? 5 : 0))
        .onHover { hovering in
            if hovering {
                appState.hoveredDockSlotIndex = slotIndex
            } else if appState.hoveredDockSlotIndex == slotIndex {
                appState.hoveredDockSlotIndex = nil
            }
        }
        .simultaneousGesture(dockReorderDragGesture(for: tab, dockScale: dockScale))
        .contextMenu { dockItemContextMenu(for: tab) }
        .help(tab.localizedTitle(in: lang))
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: selected)
    }

    private func dockReorderDragGesture(for tab: IslandTab, dockScale: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 8, coordinateSpace: .named("FloatingDockHStack"))
            .onChanged { value in
                if appState.draggingDockTab == nil {
                    appState.draggingDockTab = tab
                    appState.draggingDockAnchorX = value.startLocation.x
                    appState.hoveredDockSlotIndex = nil
                }
                guard appState.draggingDockTab == tab,
                      let currentIdx = appState.dockTabs.firstIndex(of: tab) else {
                    return
                }
                let deltaX = value.location.x - appState.draggingDockAnchorX
                let threshold = 32.0 * dockScale
                if deltaX > threshold && currentIdx < appState.dockTabs.count - 1 {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                        appState.moveDockTab(from: currentIdx, to: currentIdx + 1)
                    }
                    appState.draggingDockAnchorX += threshold
                    appState.draggingDockVisualOffsetX = value.location.x - appState.draggingDockAnchorX
                } else if deltaX < -threshold && currentIdx > 0 {
                    withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                        appState.moveDockTab(from: currentIdx, to: currentIdx - 1)
                    }
                    appState.draggingDockAnchorX -= threshold
                    appState.draggingDockVisualOffsetX = value.location.x - appState.draggingDockAnchorX
                } else {
                    appState.draggingDockVisualOffsetX = max(-threshold * 0.85, min(threshold * 0.85, deltaX))
                }
            }
            .onEnded { _ in
                withAnimation(.spring(response: 0.26, dampingFraction: 0.80)) {
                    appState.draggingDockTab = nil
                    appState.draggingDockVisualOffsetX = 0
                }
            }
    }

    private var dockCustomizationPalette: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "square.grid.2x2.fill")
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(Color(hex: "#38BDF8"))
                VStack(alignment: .leading, spacing: 1) {
                    Text(L10n.dockCustomizeTitle(lang))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(L10n.dockCustomizeHint(lang))
                        .font(.system(size: 9.8))
                        .foregroundStyle(.white.opacity(0.62))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Button(L10n.dockResetDefault(lang)) {
                    withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                        appState.resetDockToDefault()
                    }
                }
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.78))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(Capsule(style: .continuous).fill(Color.white.opacity(0.10)))
                .buttonStyle(.plain)

                Button {
                    appState.openSettingsFromDock(selecting: .liquid)
                } label: {
                    Image(systemName: "gearshape.fill")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.84))
                        .frame(width: 24, height: 22)
                        .background(Capsule(style: .continuous).fill(Color.white.opacity(0.12)))
                }
                .buttonStyle(.plain)
                .help(L10n.dockPreferencesMenu(lang))

                Button(L10n.dockFinishCustomize(lang)) {
                    withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                        appState.isCustomizingDock = false
                    }
                }
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(.black)
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(Capsule(style: .continuous).fill(Color.white))
                .buttonStyle(.plain)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(IslandTab.allCases) { tab in
                        let included = appState.dockTabs.contains(tab)
                        let disabled = included && appState.dockTabs.count <= 1
                        Button {
                            withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                                appState.toggleDockTab(tab)
                            }
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: included ? "checkmark" : "plus")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(included ? Color(hex: "#34D399") : .white.opacity(0.58))
                                Image(systemName: tab.iconName)
                                    .font(.system(size: 10.5, weight: .semibold))
                                Text(tab.localizedTitle(in: lang))
                                    .font(.system(size: 10.5, weight: .medium))
                            }
                            .foregroundStyle(included ? .white : .white.opacity(0.66))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 5)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(included ? Color.white.opacity(0.18) : Color.white.opacity(0.06))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(included ? Color(hex: "#34D399").opacity(0.45) : Color.white.opacity(0.10), lineWidth: 0.7)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                        .disabled(disabled)
                        .opacity(disabled ? 0.55 : 1.0)
                    }

                    Rectangle()
                        .fill(Color.white.opacity(0.16))
                        .frame(width: 1, height: 18)
                        .padding(.horizontal, 2)

                    dockCustomizeUtilityChip(
                        title: L10n.tabMirror(lang),
                        systemImage: IslandTab.mirror.iconName,
                        isOn: appState.showMirrorInDock,
                        action: {
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                                appState.showMirrorInDock.toggle()
                            }
                        }
                    )

                    dockCustomizeUtilityChip(
                        title: L10n.dockSettingsTooltip(lang),
                        systemImage: "gearshape.fill",
                        isOn: appState.showSettingsInDock,
                        action: {
                            withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                                appState.showSettingsInDock.toggle()
                            }
                        }
                    )
                }
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(width: 520)
        .background(IslandMaterialBackground(theme: appState.materialTheme, cornerRadius: 20))
    }

    private func dockCustomizeUtilityChip(
        title: String,
        systemImage: String,
        isOn: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: isOn ? "checkmark" : "plus")
                    .font(.system(size: 8.5, weight: .bold))
                    .foregroundStyle(isOn ? Color(hex: "#38BDF8") : .white.opacity(0.58))
                Image(systemName: systemImage)
                    .font(.system(size: 10.5, weight: .semibold))
                Text(title)
                    .font(.system(size: 10.5, weight: .medium))
            }
            .foregroundStyle(isOn ? .white : .white.opacity(0.66))
            .padding(.horizontal, 9)
            .padding(.vertical, 5)
            .background(
                Capsule(style: .continuous)
                    .fill(isOn ? Color.white.opacity(0.18) : Color.white.opacity(0.06))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(isOn ? Color(hex: "#38BDF8").opacity(0.45) : Color.white.opacity(0.10), lineWidth: 0.7)
                    )
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func dockItemContextMenu(for tab: IslandTab) -> some View {
        Button(L10n.dockOpenItem(lang)) {
            appState.selectTab(tab)
        }
        if appState.dockTabs.count > 1 {
            Button(L10n.dockRemoveFromDock(lang)) {
                withAnimation(.spring(response: 0.26, dampingFraction: 0.82)) {
                    appState.toggleDockTab(tab)
                }
            }
        }
        Divider()
        generalDockContextMenu
    }

    @ViewBuilder
    private var generalDockContextMenu: some View {
        Button(appState.isCustomizingDock ? L10n.dockFinishCustomize(lang) : L10n.dockCustomizeMenu(lang)) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                appState.isCustomizingDock.toggle()
            }
        }
        Toggle(L10n.settingsDockMagnification(lang), isOn: $appState.dockMagnificationEnabled)
        Toggle(L10n.settingsDockAutoHide(lang), isOn: $appState.dockAutoHideEnabled)
        Toggle(L10n.settingsShowMirrorInDock(lang), isOn: $appState.showMirrorInDock)
        Toggle(L10n.settingsShowSettingsInDock(lang), isOn: $appState.showSettingsInDock)
        Divider()
        Button(L10n.dockPreferencesMenu(lang)) {
            appState.openSettingsFromDock(selecting: .liquid)
        }
        Button(L10n.menuSettings(lang)) {
            appState.openSettingsFromDock()
        }
        Divider()
        Button(L10n.dockResetDefault(lang)) {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.82)) {
                appState.resetDockToDefault()
            }
        }
    }

    private var pullDownGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onEnded { value in
                guard appState.pullDownToExpandEnabled else { return }
                if value.translation.height > 14 {
                    appState.expand(pinned: true)
                }
            }
    }

    private var verticalCollapseGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                guard appState.swipeUpToCollapseEnabled else { return }
                if value.translation.height < 0 {
                    appState.dragStretchOffset = CGSize(width: 0, height: max(-30, value.translation.height * 0.45))
                }
            }
            .onEnded { value in
                guard appState.swipeUpToCollapseEnabled else { return }
                let dy = value.translation.height
                let dx = value.translation.width
                withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                    appState.dragStretchOffset = .zero
                }
                if abs(dy) > abs(dx) && dy < -30 {
                    appState.collapse()
                }
            }
    }

    private var horizontalTabSwipeGesture: some Gesture {
        DragGesture(minimumDistance: 24)
            .onEnded { value in
                guard appState.horizontalSwipeTabsEnabled else { return }
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > 52 && abs(dx) > abs(dy) * 1.45 else { return }
                appState.cycleTab(delta: dx < 0 ? 1 : -1)
            }
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        Button(L10n.launcherTitle(lang)) { appState.toggleLauncher() }
        Button(appState.expansionMode == .expanded ? L10n.menuCollapseFinch(lang) : L10n.menuExpandFinch(lang)) {
            appState.toggleExpand()
        }
        Divider()
        Menu(L10n.menuVisualMaterial(lang)) {
            ForEach(MaterialTheme.allCases) { theme in
                Button {
                    appState.materialTheme = theme
                } label: {
                    if appState.materialTheme == theme {
                        Label(theme.localizedTitle(in: lang), systemImage: "checkmark")
                    } else {
                        Text(theme.localizedTitle(in: lang))
                    }
                }
            }
        }
        Menu(L10n.menuCompactStyle(lang)) {
            ForEach(CompactStyle.allCases) { style in
                Button {
                    appState.compactStyle = style
                } label: {
                    if appState.compactStyle == style {
                        Label(style.localizedTitle(in: lang), systemImage: "checkmark")
                    } else {
                        Text(style.localizedTitle(in: lang))
                    }
                }
            }
        }
        Menu(L10n.languageLabel(lang)) {
            ForEach(AppLanguage.allCases) { option in
                Button {
                    appState.appLanguage = option
                } label: {
                    if appState.appLanguage == option {
                        Label(option.displayName(in: lang), systemImage: "checkmark")
                    } else {
                        Text(option.displayName(in: lang))
                    }
                }
            }
        }
        Menu(L10n.menuDemoActivitiesShort(lang)) {
            Button(L10n.menuDemoApproval(lang)) { appState.triggerDemoApproval() }
            Button(L10n.menuDemoMeeting(lang)) { appState.triggerDemoMeetingPeek() }
            Button(L10n.menuDemoFile(lang)) { appState.triggerDemoFileToast() }
        }
        Toggle(L10n.menuLockOpen(lang), isOn: $appState.isLockedOpen)
        Toggle(L10n.menuHoverPreview(lang), isOn: $appState.hoverToOpenEnabled)
        Divider()
        Button(L10n.menuSettings(lang)) { appState.onOpenSettings?() }
        Button(L10n.menuQuit(lang)) { appState.onQuitApp?() }
    }
}
