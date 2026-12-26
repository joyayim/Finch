import SwiftUI

public struct DynamicIslandRootView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    private var bloomAnchor: UnitPoint {
        switch appState.lastExpansionAnchorSide {
        case .left: UnitPoint(x: 0.38, y: 0.0)
        case .right: UnitPoint(x: 0.62, y: 0.0)
        case nil: .top
        }
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            if !appState.isFileDragHovering {
                let isExpanded = appState.expansionMode == .expanded
                let isCompactHovering = appState.expansionMode == .compact && appState.isPointerHoveringIsland

                // Compact companion pill / merged wings stays aligned with MacBook's native Dynamic Island (y = 5..41 pt)
                CompactIslandView(appState: appState)
                    .contextMenu { contextMenuItems }
                    .padding(.top, appState.effectiveTopMargin)
                    .opacity(isExpanded ? 0.0 : (appState.expansionMode == .peek ? 0.96 : 1.0))
                    .scaleEffect(
                        x: isExpanded ? 0.92 : (isCompactHovering ? 1.025 : 1.0),
                        y: isExpanded ? 0.82 : (isCompactHovering ? 1.02 : 1.0),
                        anchor: .top
                    )
                    .offset(
                        x: isExpanded ? 0 : appState.hoverParallaxOffset.width * 0.65,
                        y: isExpanded ? 10 : appState.hoverParallaxOffset.height * 0.45
                    )
                    .allowsHitTesting(!isExpanded)
                    .animation(.spring(response: 0.34, dampingFraction: 0.80), value: appState.expansionMode)
                    .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.76), value: appState.isPointerHoveringIsland)

                if appState.expansionMode == .compact && appState.isUsingVirtualIsland {
                    // Center pull-down sensor is ONLY shown for virtual islands (never steals clicks below macOS native Dynamic Island)
                    ZStack {
                        Color.clear
                        Capsule(style: .continuous)
                            .fill(Color.white.opacity(appState.isPointerHoveringPullSensor ? 0.38 : 0.0))
                            .frame(width: appState.isPointerHoveringPullSensor ? 48 : 24, height: 3)
                            .animation(.interactiveSpring(response: 0.22, dampingFraction: 0.74), value: appState.isPointerHoveringPullSensor)
                    }
                    .frame(width: 136, height: 7.5)
                    .contentShape(Rectangle())
                    .onTapGesture { appState.expand(pinned: true) }
                    .gesture(pullDownGesture)
                    .padding(.top, 41.5)
                }
            }

            if appState.isFileDragHovering && appState.expansionMode == .compact {
                CompactIslandView(appState: appState)
                    .padding(.top, appState.expandedTopOffset)
            } else if appState.expansionMode == .peek || appState.expansionMode == .expanded {
                // Unified Single-Shell Liquid Bloom container (Peek <-> Expanded morph seamlessly in-place!)
                VStack(spacing: 10) {
                    morphingIslandShell
                    if appState.expansionMode == .expanded {
                        floatingBottomDock
                            .transition(
                                .asymmetric(
                                    insertion: .offset(y: -14).combined(with: .scale(scale: 0.88, anchor: .top)).combined(with: .opacity),
                                    removal: .offset(y: -10).combined(with: .scale(scale: 0.90, anchor: .top)).combined(with: .opacity)
                                )
                            )
                    }
                }
                .gesture(verticalCollapseGesture)
                .contextMenu { contextMenuItems }
                .padding(.top, appState.expandedTopOffset)
                .offset(
                    x: appState.dragStretchOffset.width * 0.14 + appState.hoverParallaxOffset.width * 0.45,
                    y: max(-18, appState.dragStretchOffset.height * 0.22 + appState.hoverParallaxOffset.height * 0.35)
                )
                .transition(
                    .asymmetric(
                        insertion: .offset(y: -32).combined(with: .scale(scale: 0.38, anchor: bloomAnchor)).combined(with: .opacity),
                        removal: .offset(y: -28).combined(with: .scale(scale: 0.36, anchor: bloomAnchor)).combined(with: .opacity)
                    )
                )
            }
        }
        .frame(width: AppState.canvasSize.width, height: AppState.canvasSize.height, alignment: .top)
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
        .animation(.spring(response: 0.38, dampingFraction: 0.80, blendDuration: 0.14), value: appState.expansionMode)
    }

    // Unified persistent morphing card container for both Peek and Expanded modes
    private var morphingIslandShell: some View {
        let size = appState.currentIslandSize()
        return Group {
            if appState.expansionMode == .peek {
                PeekIslandView(appState: appState, showsBackground: false)
                    .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .onTapGesture {
                        appState.expandFromActivePeek()
                    }
                    .transition(.opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            } else {
                expandedTabContent
                    .transition(.opacity.combined(with: .scale(scale: 0.97, anchor: .top)))
            }
        }
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .background(IslandMaterialBackground(theme: appState.materialTheme, cornerRadius: 28))
        .simultaneousGesture(horizontalTabSwipeGesture)
        .animation(.spring(response: 0.38, dampingFraction: 0.82), value: appState.selectedTab)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: appState.lyricsImmersiveMode)
        .animation(.spring(response: 0.36, dampingFraction: 0.80), value: appState.expansionMode)
    }

    @ViewBuilder
    private var expandedTabContent: some View {
        switch appState.selectedTab {
        case .nook:
            NookWorkspaceView(appState: appState)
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

    // Detached Floating Bottom Pill Navigation Dock (exact replica of NotchNook Pro 2.0 Image 1!)
    private var floatingBottomDock: some View {
        HStack(spacing: 4) {
            ForEach(IslandTab.allCases.filter(\.isPrimaryDockTab)) { tab in
                dockPillItem(tab)
            }

            Rectangle()
                .fill(Color.white.opacity(0.18))
                .frame(width: 1, height: 18)
                .padding(.horizontal, 4)

            // Quick Mirror button
            if appState.showMirrorInDock {
                Button {
                    appState.selectTab(.mirror)
                } label: {
                    Image(systemName: IslandTab.mirror.iconName)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(appState.selectedTab == .mirror ? Color(hex: "#34D399") : .white.opacity(0.76))
                        .frame(width: 30, height: 30)
                        .background(Circle().fill(appState.selectedTab == .mirror ? Color.white.opacity(0.20) : Color.clear))
                }
                .buttonStyle(.plain)
                .help(L10n.tabMirror(lang))
            }

            // Collapse button
            Button {
                appState.collapse()
            } label: {
                Image(systemName: "chevron.up")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white.opacity(0.78))
                    .frame(width: 30, height: 30)
                    .background(Circle().fill(Color.white.opacity(0.08)))
            }
            .buttonStyle(.plain)
            .help(L10n.actionCollapse(lang))
        }
        .padding(.horizontal, 8)
        .frame(width: 436, height: 42)
        .background(FloatingDockBackground())
        .accessibilityDirectTouch(true)
    }

    private func dockPillItem(_ tab: IslandTab) -> some View {
        let selected = appState.selectedTab == tab
        let hasBadge = tab == .agents && !appState.aiAgents.pendingApprovals.isEmpty
        return Button {
            appState.selectTab(tab)
        } label: {
            HStack(spacing: 5) {
                ZStack(alignment: .topTrailing) {
                    Image(systemName: tab.iconName)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(selected ? .white : .white.opacity(0.68))
                    if hasBadge && !selected {
                        Circle()
                            .fill(Color(hex: "#FBBF24"))
                            .frame(width: 6, height: 6)
                            .offset(x: 4, y: -3)
                    }
                }
                if selected {
                    Text(tab.localizedTitle(in: lang))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .transition(.opacity.combined(with: .scale(scale: 0.85)))
                }
            }
            .padding(.horizontal, selected ? 12 : 8)
            .frame(height: 30)
            .background(
                Capsule(style: .continuous)
                    .fill(selected ? Color.white.opacity(0.22) : Color.clear)
            )
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(.plain)
        .help(tab.localizedTitle(in: lang))
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: selected)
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
