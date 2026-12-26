import SwiftUI

public struct DynamicIslandRootView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        ZStack(alignment: .top) {
            Color.clear

            if (appState.expansionMode == .compact || appState.expansionMode == .peek) && !appState.isFileDragHovering {
                // Compact companion pill / merged wings stays aligned with MacBook's native Dynamic Island (y = 5..41 pt)
                CompactIslandView(appState: appState)
                    .contextMenu { contextMenuItems }
                    .padding(.top, appState.effectiveTopMargin)

                if appState.expansionMode == .compact {
                    // Subtle 136×7.5 pt pull-down touch/hover trigger strip strictly below native island
                    Color.clear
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
            } else if appState.expansionMode == .peek {
                PeekIslandView(appState: appState)
                    .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
                    .onTapGesture {
                        appState.expandFromActivePeek()
                    }
                    .gesture(verticalCollapseGesture)
                    .contextMenu { contextMenuItems }
                    .padding(.top, appState.expandedTopOffset)
                    .offset(
                        x: appState.dragStretchOffset.width * 0.14,
                        y: max(0, appState.dragStretchOffset.height * 0.25)
                    )
                    .transition(.opacity.combined(with: .scale(scale: 0.95, anchor: .top)))
            } else if appState.expansionMode == .expanded {
                // Expanded NotchNook Pro 2.0: drops cleanly BELOW macOS 45pt Menu Bar (y = 49 pt)
                // with detached floating bottom pill navigation dock (Image 1!)
                VStack(spacing: 10) {
                    expandedCard
                    floatingBottomDock
                }
                .gesture(verticalCollapseGesture)
                .contextMenu { contextMenuItems }
                .padding(.top, appState.expandedTopOffset)
                .offset(
                    x: appState.dragStretchOffset.width * 0.14,
                    y: max(-18, appState.dragStretchOffset.height * 0.22)
                )
            }
        }
        .frame(width: AppState.canvasSize.width, height: AppState.canvasSize.height, alignment: .top)
        .environment(\.colorScheme, .dark)
        .ignoresSafeArea()
    }

    // Pure content card — zero top menu bar overlap, zero top tab bar!
    private var expandedCard: some View {
        let size = appState.currentIslandSize()
        return Group {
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
        .frame(width: size.width, height: size.height)
        .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        .background(IslandMaterialBackground(theme: appState.materialTheme, cornerRadius: 28))
        .simultaneousGesture(horizontalTabSwipeGesture)
        .animation(.spring(response: 0.38, dampingFraction: 0.84), value: appState.selectedTab)
        .animation(.spring(response: 0.36, dampingFraction: 0.84), value: appState.lyricsImmersiveMode)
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
            .help("镜子")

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
            .help("收起")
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
                    Text(tab.rawValue)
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
        .help(tab.rawValue)
        .animation(.spring(response: 0.30, dampingFraction: 0.82), value: selected)
    }

    private var pullDownGesture: some Gesture {
        DragGesture(minimumDistance: 6)
            .onEnded { value in
                if value.translation.height > 14 {
                    appState.expand(pinned: true)
                }
            }
    }

    private var verticalCollapseGesture: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { value in
                if value.translation.height < 0 {
                    appState.dragStretchOffset = CGSize(width: 0, height: max(-30, value.translation.height * 0.45))
                }
            }
            .onEnded { value in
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
                let dx = value.translation.width
                let dy = value.translation.height
                guard abs(dx) > 52 && abs(dx) > abs(dy) * 1.45 else { return }
                appState.cycleTab(delta: dx < 0 ? 1 : -1)
            }
    }

    @ViewBuilder
    private var contextMenuItems: some View {
        Button(appState.expansionMode == .expanded ? "收起 Finch" : "展开 Finch") {
            appState.toggleExpand()
        }
        Divider()
        Menu("视觉材质") {
            ForEach(MaterialTheme.allCases) { theme in
                Button {
                    appState.materialTheme = theme
                } label: {
                    if appState.materialTheme == theme {
                        Label(theme.rawValue, systemImage: "checkmark")
                    } else {
                        Text(theme.rawValue)
                    }
                }
            }
        }
        Menu("收起态样式") {
            ForEach(CompactStyle.allCases) { style in
                Button {
                    appState.compactStyle = style
                } label: {
                    if appState.compactStyle == style {
                        Label(style.rawValue, systemImage: "checkmark")
                    } else {
                        Text(style.rawValue)
                    }
                }
            }
        }
        Menu("演示实时活动") {
            Button("模拟 Claude Code 审批") { appState.triggerDemoApproval() }
            Button("模拟会议入会提醒") { appState.triggerDemoMeetingPeek() }
            Button("模拟文件收纳提醒") { appState.triggerDemoFileToast() }
        }
        Toggle("锁定展开状态", isOn: $appState.isLockedOpen)
        Toggle("鼠标悬停自动预览", isOn: $appState.hoverToOpenEnabled)
        Divider()
        Button("Finch 设置…") { appState.onOpenSettings?() }
        Button("退出 Finch") { appState.onQuitApp?() }
    }
}
