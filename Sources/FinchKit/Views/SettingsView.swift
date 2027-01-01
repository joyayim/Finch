import AppKit
import AVFoundation
import EventKit
import SwiftUI

public struct SettingsView: View {
    @Bindable public var appState: AppState
    public var onSelectTab: ((SettingsTab) -> Void)?
    @State private var launcherAISettingsRevision = 0

    public init(appState: AppState, onSelectTab: ((SettingsTab) -> Void)? = nil) {
        self.appState = appState
        self.onSelectTab = onSelectTab
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    private var hookSnippet: String {
        """
        curl -s -X POST http://127.0.0.1:\(appState.aiAgents.listeningPort)/api/agent/approval \\
          -H 'Content-Type: application/json' \\
          -d '{"agent":"Claude Code","tool":"Bash","command":"swift test","cwd":"~/Desktop/Finch","wait":true}'
        """
    }

    public var body: some View {
        VStack(spacing: 0) {
            preferencesToolbar
            ScrollView(.vertical, showsIndicators: true) {
                VStack(alignment: .leading, spacing: 0) {
                    tabContent
                }
                .frame(maxWidth: .infinity, alignment: .top)
                .padding(.horizontal, 28)
                .padding(.top, 18)
                .padding(.bottom, 24)
            }
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(width: SettingsWindowController.defaultWidth)
        .ignoresSafeArea(edges: .top)
        .alert(L10n.settingsResetConfirmTitle(lang), isPresented: $appState.showResetSettingsAlert) {
            Button(L10n.actionCancel(lang), role: .cancel) {}
            Button(L10n.actionReset(lang), role: .destructive) {
                appState.resetAllSettings()
                launcherAISettingsRevision += 1
            }
        } message: {
            Text(L10n.settingsResetConfirmMessage(lang))
        }
        .onChange(of: appState.selectedSettingsTab) { _, newTab in
            onSelectTab?(newTab)
        }
        .onChange(of: appState.appLanguage) { _, _ in
            onSelectTab?(appState.selectedSettingsTab)
        }
    }

    // MARK: - Unified macOS Preferences Toolbar (10 icon-above-label tabs)

    private var preferencesToolbar: some View {
        VStack(spacing: 0) {
            // Reserve room for native traffic lights & centered window title
            Color.clear.frame(height: 30)

            HStack(spacing: 4) {
                ForEach(SettingsTab.allCases) { tab in
                    toolbarTabButton(tab)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
        }
        .background(
            Color(nsColor: .controlBackgroundColor).opacity(0.65)
                .background(.ultraThinMaterial)
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
        }
    }

    private func toolbarTabButton(_ tab: SettingsTab) -> some View {
        let isSelected = appState.selectedSettingsTab == tab
        let isHovered = appState.hoveredSettingsTab == tab
        return Button {
            appState.selectedSettingsTab = tab
            onSelectTab?(tab)
        } label: {
            VStack(spacing: 4) {
                Image(systemName: tab.iconName)
                    .font(.system(size: 19, weight: isSelected ? .semibold : .regular))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .frame(height: 22)

                Text(tab.toolbarTitle(in: lang))
                    .font(.system(size: 11, weight: isSelected ? .medium : .regular))
                    .foregroundStyle(isSelected ? Color.accentColor : Color.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .frame(width: 61, height: 50)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(
                        isSelected
                            ? Color(nsColor: .controlBackgroundColor)
                            : (isHovered ? Color.primary.opacity(0.05) : Color.clear)
                    )
                    .shadow(
                        color: isSelected ? Color.black.opacity(0.08) : .clear,
                        radius: 2,
                        x: 0,
                        y: 1
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(
                        isSelected ? Color(nsColor: .separatorColor).opacity(0.85) : Color.clear,
                        lineWidth: 0.75
                    )
            )
            .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            appState.hoveredSettingsTab = hovering ? tab : (appState.hoveredSettingsTab == tab ? nil : appState.hoveredSettingsTab)
        }
    }

    // MARK: - Active Tab Content

    @ViewBuilder
    private var tabContent: some View {
        switch appState.selectedSettingsTab {
        case .general: generalTab
        case .liquid: liquidTab
        case .gestures: gesturesTab
        case .liveActivities: liveActivitiesTab
        case .finch: finchTab
        case .tray: trayTab
        case .dropZone: dropZoneTab
        case .aiAgents: aiAgentsTab
        case .permissions: permissionsTab
        case .about: aboutTab
        }
    }

    // MARK: - 1. General Tab (Native macOS Preferences Layout)

    private var generalTab: some View {
        let launchBinding = Binding<Bool>(
            get: { appState.launchAtLogin },
            set: { appState.setLaunchAtLogin($0) }
        )
        let disableHapticsBinding = Binding<Bool>(
            get: { !appState.hapticsEnabled },
            set: { appState.hapticsEnabled = !$0 }
        )
        let widthOffsetBinding = Binding<Double>(
            get: { Double(appState.systemIslandClearanceWidth - 144.0) },
            set: { appState.systemIslandClearanceWidth = 144.0 + CGFloat($0) }
        )
        let heightOffsetBinding = Binding<Double>(
            get: { Double(appState.topMarginOffset) },
            set: { appState.topMarginOffset = CGFloat($0) }
        )
        let widgetMarginBinding = Binding<Double>(
            get: { Double(appState.widgetPadding) },
            set: { appState.widgetPadding = CGFloat($0) }
        )
        let virtualWidthBinding = Binding<Double>(
            get: { Double(appState.virtualIslandWidth) },
            set: { appState.virtualIslandWidth = CGFloat($0) }
        )
        let virtualHeightBinding = Binding<Double>(
            get: { Double(appState.virtualIslandHeightOffset) },
            set: { appState.virtualIslandHeightOffset = CGFloat($0) }
        )

        return VStack(alignment: .leading, spacing: 11) {
            // Top Block: Launch at login, Menu bar icon, Language
            MacSettingsRow(label: "") {
                VStack(alignment: .leading, spacing: 9) {
                    MacCheckboxRow(title: L10n.settingsLaunchAtLogin(lang), isOn: launchBinding)
                    MacCheckboxRow(title: L10n.settingsShowMenuBarIcon(lang), isOn: $appState.showMenuBarIcon)
                }
            }

            MacSettingsRow(label: L10n.languageLabel(lang)) {
                Picker("", selection: $appState.appLanguage) {
                    ForEach(AppLanguage.allCases) { option in
                        Text(option.displayName(in: lang)).tag(option)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }

            MacSectionDivider()

            MacSettingsRow(label: LauncherAISettingsView.sectionTitle(lang), topAligned: true) {
                LauncherAISettingsView(language: lang)
                    .id(launcherAISettingsRevision)
            }

            MacSectionDivider()

            // Main Block: Fullscreen, Media Source, Island, Typing, Margin, Fine Tune
            MacSettingsRow(label: L10n.settingsShowInFullscreen(lang)) {
                Picker("", selection: $appState.fullscreenBehavior) {
                    ForEach(FullscreenDisplayBehavior.allCases) { option in
                        Text(option.localizedTitle(in: lang)).tag(option)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }

            MacSettingsRow(label: L10n.settingsMediaSource(lang)) {
                Picker("", selection: $appState.mediaSourcePreference) {
                    ForEach(MediaSourcePreference.allCases) { source in
                        Text(source.localizedTitle(in: lang)).tag(source)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }

            MacSettingsRow(label: L10n.settingsSectionNotch(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    MacCheckboxRow(
                        title: L10n.settingsPreferRoundButtons(lang),
                        caption: L10n.settingsPreferRoundButtonsCaption(lang),
                        isOn: $appState.preferRoundButtons
                    )
                    MacCheckboxRow(
                        title: L10n.settingsAlwaysOpenOnHover(lang),
                        caption: L10n.settingsAlwaysOpenOnHoverCaption(lang),
                        isOn: $appState.hoverToOpenEnabled
                    )
                    MacCheckboxRow(
                        title: L10n.settingsDisableHaptics(lang),
                        isOn: disableHapticsBinding
                    )
                }
            }

            MacSettingsRow(label: L10n.settingsSectionTyping(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    MacCheckboxRow(
                        title: L10n.settingsPreventCloseTyping(lang),
                        isOn: $appState.preventCloseOnMouseLeaveWhileTyping
                    )
                    MacCheckboxRow(
                        title: L10n.settingsLockWhileTyping(lang),
                        isOn: $appState.lockWhileTyping
                    )
                }
            }

            MacSettingsRow(label: L10n.settingsWidgetMargin(lang)) {
                MacSliderBoxRow(
                    value: widgetMarginBinding,
                    range: 6...18,
                    step: 1,
                    format: "%.0f"
                )
            }

            MacSettingsRow(label: L10n.settingsNotchFineTune(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    Text(L10n.settingsNotchFineTuneCaption(lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    HStack(spacing: 10) {
                        Text("\(L10n.settingsWidth(lang))\(lang.colon)")
                            .font(.system(size: 12.5))
                            .frame(width: 58, alignment: .trailing)
                        Slider(value: widthOffsetBinding, in: -24...56, step: 2)
                        Text(String(format: "%.0f", widthOffsetBinding.wrappedValue))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }

                    HStack(spacing: 10) {
                        Text("\(L10n.settingsHeight(lang))\(lang.colon)")
                            .font(.system(size: 12.5))
                            .frame(width: 58, alignment: .trailing)
                        Slider(value: heightOffsetBinding, in: -3...8, step: 0.5)
                        Text(String(format: "%.1f", heightOffsetBinding.wrappedValue))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundStyle(.secondary)
                            .frame(width: 36, alignment: .trailing)
                    }
                }
            }

            MacSectionDivider()

            // Virtual Island Block (non-notched displays)
            MacSettingsRow(label: L10n.settingsVirtualIslandLabel(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    MacCheckboxRow(title: L10n.settingsEnable(lang), isOn: $appState.virtualIslandEnabled)

                    HStack(spacing: 10) {
                        Text(L10n.settingsWidth(lang))
                            .font(.system(size: 12.5))
                            .foregroundStyle(appState.virtualIslandEnabled ? .primary : .secondary)
                            .frame(width: 44, alignment: .trailing)
                        MacSliderBoxRow(
                            value: virtualWidthBinding,
                            range: 120...260,
                            step: 2,
                            format: "%.0f",
                            disabled: !appState.virtualIslandEnabled
                        )
                    }

                    HStack(spacing: 10) {
                        Text(L10n.settingsHeight(lang))
                            .font(.system(size: 12.5))
                            .foregroundStyle(appState.virtualIslandEnabled ? .primary : .secondary)
                            .frame(width: 44, alignment: .trailing)
                        MacSliderBoxRow(
                            value: virtualHeightBinding,
                            range: 2...24,
                            step: 1,
                            format: "%.0f",
                            disabled: !appState.virtualIslandEnabled
                        )
                    }

                    MacCheckboxRow(
                        title: L10n.settingsTransparentVirtual(lang),
                        caption: L10n.settingsTransparentVirtualCaption(lang),
                        isOn: $appState.transparentVirtualIsland,
                        disabled: !appState.virtualIslandEnabled
                    )
                }
            }

            MacSectionDivider()

            // Other Block: Showcase Mode & Reset All Settings
            MacSettingsRow(label: L10n.settingsSectionOther(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 11) {
                    MacCheckboxRow(
                        title: L10n.settingsShowcaseMode(lang),
                        caption: L10n.settingsShowcaseModeCaption(lang),
                        isOn: Binding(
                            get: { appState.demoModeEnabled },
                            set: { newVal in
                                appState.demoModeEnabled = newVal
                                appState.applyDemoModeChange()
                            }
                        )
                    )

                    Button(L10n.settingsResetAll(lang)) {
                        appState.showResetSettingsAlert = true
                    }
                    .controlSize(.regular)
                }
            }
        }
    }

    // MARK: - 2. Liquid Appearance Tab

    private var liquidTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            MacSettingsRow(label: L10n.settingsPreview(lang), topAligned: true) {
                ZStack {
                    LinearGradient(
                        colors: [Color(hex: "#0F172A"), Color(hex: "#312E81"), Color(hex: "#0EA5E9")],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .frame(height: 118)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                    VStack(spacing: 6) {
                        HStack(spacing: 8) {
                            Circle()
                                .fill(Color(hex: "#34D399"))
                                .frame(width: 8, height: 8)
                            Text("Finch · \(appState.materialTheme.localizedTitle(in: lang))")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(.white)
                            Spacer()
                            Text(L10n.settingsSampleTrack(lang))
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.white.opacity(0.68))
                        }
                        Text(appState.materialTheme.localizedDescription(in: lang))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.75))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .padding(14)
                    .frame(width: 320)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(previewFill)
                            .overlay(
                                RoundedRectangle(cornerRadius: 18, style: .continuous)
                                    .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.85)
                            )
                    )
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsThemeLabel(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("", selection: $appState.materialTheme) {
                        ForEach(MaterialTheme.allCases) { theme in
                            Text(theme.localizedTitle(in: lang)).tag(theme)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    Text(appState.materialTheme.localizedDescription(in: lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }

            MacSettingsRow(label: L10n.settingsCompactStyleLabel(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 8) {
                    Picker("", selection: $appState.compactStyle) {
                        ForEach(CompactStyle.allCases) { style in
                            Text(style.localizedTitle(in: lang)).tag(style)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    Text(appState.compactStyle.localizedDescription(in: lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsFloatingDock(lang), topAligned: true) {
                let dockSizeBinding = Binding<Double>(
                    get: { Double(appState.dockScale * 100.0) },
                    set: { appState.dockScale = CGFloat($0 / 100.0) }
                )
                VStack(alignment: .leading, spacing: 9) {
                    HStack(spacing: 8) {
                        Text(L10n.settingsDockSize(lang))
                            .font(.system(size: 12))
                        MacSliderBoxRow(
                            value: dockSizeBinding,
                            range: 85...118,
                            step: 1,
                            format: "%.0f",
                            suffix: "%"
                        )
                    }
                    MacCheckboxRow(
                        title: L10n.settingsDockMagnification(lang),
                        isOn: $appState.dockMagnificationEnabled
                    )
                    MacCheckboxRow(
                        title: L10n.settingsDockAutoHide(lang),
                        isOn: $appState.dockAutoHideEnabled
                    )
                    MacCheckboxRow(
                        title: L10n.settingsShowMirrorInDock(lang),
                        isOn: $appState.showMirrorInDock
                    )
                    MacCheckboxRow(
                        title: L10n.settingsShowSettingsInDock(lang),
                        isOn: $appState.showSettingsInDock
                    )
                    MacCheckboxRow(
                        title: L10n.settingsDynamicWingShrink(lang),
                        caption: L10n.settingsDynamicWingShrinkCaption(lang),
                        isOn: $appState.dynamicWingShrinkEnabled
                    )
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsDockItemsOrder(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(appState.orderedCustomizeDockTabs) { tab in
                        let isEnabled = appState.dockTabs.contains(tab)
                        let idx = appState.dockTabs.firstIndex(of: tab)
                        HStack(spacing: 8) {
                            Toggle(isOn: Binding(
                                get: { isEnabled },
                                set: { _ in appState.toggleDockTab(tab) }
                            )) {
                                Label(tab.localizedTitle(in: lang), systemImage: tab.iconName)
                                    .font(.system(size: 12.5))
                            }
                            .toggleStyle(.checkbox)
                            .disabled(isEnabled && appState.dockTabs.count <= 1)

                            Spacer()

                            if isEnabled, let idx {
                                Button {
                                    appState.moveDockTab(tab, direction: -1)
                                } label: {
                                    Image(systemName: "chevron.up")
                                        .font(.system(size: 10, weight: .semibold))
                                }
                                .buttonStyle(.borderless)
                                .disabled(idx == 0)

                                Button {
                                    appState.moveDockTab(tab, direction: 1)
                                } label: {
                                    Image(systemName: "chevron.down")
                                        .font(.system(size: 10, weight: .semibold))
                                }
                                .buttonStyle(.borderless)
                                .disabled(idx == appState.dockTabs.count - 1)
                            }
                        }
                        .frame(maxWidth: 320)
                    }

                    Button(L10n.dockResetDefault(lang)) {
                        appState.resetDockToDefault()
                    }
                    .controlSize(.small)
                    .padding(.top, 4)
                }
            }
        }
    }

    private var previewFill: Color {
        switch appState.materialTheme {
        case .liquidGlass: return Color.black.opacity(0.62)
        case .clearGlass: return Color.white.opacity(0.18)
        case .proledBlack: return Color.black
        }
    }

    // MARK: - 3. Gestures & Touch Tab

    private var gesturesTab: some View {
        let hoverDelayBinding = Binding<Double>(
            get: { Double(appState.hoverDelayMs) },
            set: { appState.hoverDelayMs = Int($0) }
        )

        return VStack(alignment: .leading, spacing: 14) {
            MacSettingsRow(label: L10n.menuHoverPreview(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    MacCheckboxRow(title: L10n.settingsAlwaysOpenOnHover(lang), isOn: $appState.hoverToOpenEnabled)
                    MacCheckboxRow(
                        title: L10n.settingsHoverOpensWorkspace(lang),
                        caption: L10n.settingsHoverOpensWorkspaceCaption(lang),
                        isOn: $appState.hoverOpensWorkspace,
                        disabled: !appState.hoverToOpenEnabled
                    )
                    HStack(spacing: 8) {
                        Text(L10n.settingsHoverDelay(lang))
                            .font(.system(size: 12))
                            .foregroundStyle(appState.hoverToOpenEnabled ? .primary : .secondary)
                        MacSliderBoxRow(
                            value: hoverDelayBinding,
                            range: 80...450,
                            step: 10,
                            format: "%.0f",
                            suffix: "ms",
                            disabled: !appState.hoverToOpenEnabled
                        )
                    }
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsSwipeGestures(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    MacCheckboxRow(title: L10n.settingsPullDownExpand(lang), isOn: $appState.pullDownToExpandEnabled)
                    MacCheckboxRow(title: L10n.settingsSwipeUpCollapse(lang), isOn: $appState.swipeUpToCollapseEnabled)
                    MacCheckboxRow(title: L10n.settingsHorizontalSwipeTabs(lang), isOn: $appState.horizontalSwipeTabsEnabled)
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsHapticsFeedback(lang)) {
                MacCheckboxRow(title: L10n.settingsEnableHaptics(lang), isOn: $appState.hapticsEnabled)
            }

            MacSettingsRow(label: L10n.settingsHardwareStatus(lang)) {
                HStack(spacing: 8) {
                    Image(systemName: appState.metrics.supportsDirectTouch ? "hand.tap.fill" : "cursorarrow")
                        .foregroundStyle(appState.metrics.supportsDirectTouch ? Color.green : Color.secondary)
                    Text(appState.metrics.supportsDirectTouch ? L10n.settingsDirectTouchReady(lang) : L10n.settingsPointerMode(lang))
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Text("· \(appState.metrics.displayName)")
                        .font(.system(size: 12))
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }

    // MARK: - 4. Live Activities Tab

    private var liveActivitiesTab: some View {
        let leadBinding = Binding<Double>(
            get: { Double(appState.meetingAlertLeadMinutes) },
            set: { appState.meetingAlertLeadMinutes = Int($0) }
        )

        return VStack(alignment: .leading, spacing: 14) {
            MacSettingsRow(label: L10n.settingsLyricsLayout(lang)) {
                Picker("", selection: $appState.lyricsImmersiveMode) {
                    Text(L10n.settingsLyricsImmersive(lang)).tag(true)
                    Text(L10n.settingsLyricsSplit(lang)).tag(false)
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }

            MacSettingsRow(label: L10n.settingsMediaSource(lang)) {
                Picker("", selection: $appState.mediaSourcePreference) {
                    ForEach(MediaSourcePreference.allCases) { source in
                        Text(source.localizedTitle(in: lang)).tag(source)
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsMeetingLeadTime(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 6) {
                    MacSliderBoxRow(
                        value: leadBinding,
                        range: 15...120,
                        step: 5,
                        format: "%.0f",
                        suffix: "m"
                    )
                    Text(L10n.settingsMeetingLeadCaption(lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsQuickTest(lang)) {
                HStack(spacing: 8) {
                    Button(L10n.settingsTestApproval(lang)) { appState.triggerDemoApproval() }
                    Button(L10n.settingsTestMeeting(lang)) { appState.triggerDemoMeetingPeek() }
                    Button(L10n.settingsTestFile(lang)) { appState.triggerDemoFileToast() }
                }
            }
        }
    }

    // MARK: - 5. Finch Workspace Tab

    private var finchTab: some View {
        @Bindable var prompter = appState.prompter
        @Bindable var mirror = appState.mirror

        return VStack(alignment: .leading, spacing: 14) {
            MacSettingsRow(label: L10n.settingsEnabledWidgets(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(FinchWidgetID.allCases) { widget in
                        let isEnabled = appState.enabledWidgets.contains(widget)
                        HStack(spacing: 8) {
                            Toggle(isOn: Binding(
                                get: { isEnabled },
                                set: { _ in appState.toggleWidget(widget) }
                            )) {
                                Label(widget.localizedTitle(in: lang), systemImage: widget.iconName)
                                    .font(.system(size: 12.5))
                            }
                            .toggleStyle(.checkbox)

                            Spacer()

                            if isEnabled {
                                Button {
                                    appState.moveWidget(widget, direction: -1)
                                } label: {
                                    Image(systemName: "chevron.up").font(.system(size: 10, weight: .semibold))
                                }
                                .buttonStyle(.borderless)
                                Button {
                                    appState.moveWidget(widget, direction: 1)
                                } label: {
                                    Image(systemName: "chevron.down").font(.system(size: 10, weight: .semibold))
                                }
                                .buttonStyle(.borderless)
                            }
                        }
                        .frame(maxWidth: 320)
                    }
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsPrompter(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    MacCheckboxRow(
                        title: L10n.settingsPrompterCountdown(lang),
                        isOn: $prompter.useThreeSecondCountdown
                    )
                    HStack(spacing: 10) {
                        Text(L10n.settingsPrompterFontSize(lang))
                            .font(.system(size: 12.5))
                        MacSliderBoxRow(
                            value: $prompter.fontSize,
                            range: 14...28,
                            step: 1,
                            format: "%.0f",
                            suffix: "pt"
                        )
                    }
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsMirrorRingLight(lang)) {
                Picker("", selection: $mirror.ringLightMode) {
                    ForEach(MirrorRingLightMode.allCases) { mode in
                        Text(mode.localizedTitle(in: lang)).tag(mode)
                    }
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: 340)
            }
        }
    }

    // MARK: - 6. Tray & Clipboard Tab

    private var trayTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            MacSettingsRow(label: L10n.settingsTrayDefaultView(lang)) {
                Picker("", selection: $appState.traySubMode) {
                    Text(L10n.settingsFilePockets(lang)).tag(0)
                    Text(L10n.settingsClipboardHistory(lang)).tag(1)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .frame(maxWidth: 300)
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsActivePockets(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    Text("\(L10n.pocketItemCount(appState.trayAndClipboard.pockets.count, lang: lang)) · \(L10n.filesCount(appState.trayAndClipboard.items.count, lang: lang))")
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                    Button(L10n.settingsClearCurrentPocket(lang)) {
                        appState.trayAndClipboard.clearCurrentPocket()
                    }
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsClipboardMonitor(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 9) {
                    MacCheckboxRow(
                        title: L10n.settingsEnableClipboardMonitor(lang),
                        isOn: $appState.clipboardMonitoringEnabled
                    )
                    HStack(spacing: 12) {
                        Text(L10n.clipboardEntryCount(appState.trayAndClipboard.clipboardHistory.count, lang: lang))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                        Button(L10n.settingsClearUnpinnedHistory(lang)) {
                            appState.trayAndClipboard.clearUnpinnedClipboard()
                        }
                    }
                }
            }
        }
    }

    // MARK: - 7. Drop Zone Tab

    private var dropZoneTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            MacSettingsRow(label: L10n.settingsDragBehavior(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 10) {
                    MacCheckboxRow(
                        title: L10n.settingsDragToTop(lang),
                        isOn: $appState.dragToTopOpensTray
                    )
                    MacCheckboxRow(
                        title: L10n.settingsShakeToOpen(lang),
                        caption: L10n.settingsShakeCaption(lang),
                        isOn: $appState.shakeToOpenTray
                    )
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsSupportedFormats(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 6) {
                    Label(L10n.settingsFormatsImages(lang), systemImage: "photo")
                    Label(L10n.settingsFormatsText(lang), systemImage: "doc.text")
                    Label(L10n.settingsFormatsVideo(lang), systemImage: "film")
                }
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
            }
        }
    }

    // MARK: - 8. AI Agents Tab

    private var aiAgentsTab: some View {
        VStack(alignment: .leading, spacing: 14) {
            MacSettingsRow(label: L10n.settingsBridgeStatus(lang)) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(appState.aiAgents.isServerRunning ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text("\(appState.aiAgents.isServerRunning ? L10n.settingsBridgeRunning(lang) : L10n.settingsBridgeStopped(lang)) · 127.0.0.1:\(appState.aiAgents.listeningPort)")
                        .font(.system(size: 12.5, design: .monospaced))
                }
            }

            MacSettingsRow(label: L10n.settingsAdvancedTelemetry(lang)) {
                MacCheckboxRow(
                    title: L10n.settingsAdvancedTelemetryToggle(lang),
                    isOn: $appState.agentsAdvancedMode
                )
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsDetectedTools(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 8) {
                    if appState.aiAgents.activeSessions.isEmpty {
                        Text(L10n.settingsNoDetectedTools(lang))
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                    } else {
                        ForEach(appState.aiAgents.activeSessions.prefix(4)) { session in
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(session.isWorking ? Color.green : Color.secondary)
                                    .frame(width: 7, height: 7)
                                Text(session.agent)
                                    .font(.system(size: 12.5, weight: .medium))
                                Text(session.statusLabel(in: lang))
                                    .font(.system(size: 11))
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    HStack(spacing: 8) {
                        Button(L10n.settingsRefreshNow(lang)) {
                            appState.aiAgents.refreshLocalAIProcesses()
                        }
                        Button(L10n.settingsTestApproval(lang)) {
                            appState.triggerDemoApproval()
                        }
                    }
                }
            }

            MacSectionDivider()

            MacSettingsRow(label: L10n.settingsHookSnippet(lang), topAligned: true) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(hookSnippet)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                        .padding(10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 8, style: .continuous)
                                .fill(Color(nsColor: .textBackgroundColor))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                                        .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.75)
                                )
                        )

                    Button(appState.copiedHook ? L10n.settingsCopiedHook(lang) : L10n.settingsCopyHook(lang)) {
                        let pb = NSPasteboard.general
                        pb.clearContents()
                        pb.setString(hookSnippet, forType: .string)
                        appState.copiedHook = true
                    }
                }
            }
        }
    }

    // MARK: - 9. Permissions & Privacy Tab

    private var permissionsTab: some View {
        let calStatus = EKEventStore.authorizationStatus(for: .event)
        let remStatus = EKEventStore.authorizationStatus(for: .reminder)
        let camStatus = AVCaptureDevice.authorizationStatus(for: .video)
        let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)

        return VStack(alignment: .leading, spacing: 12) {
            permissionRow(
                icon: "calendar",
                title: L10n.permCalendar(lang),
                description: L10n.permCalendarDesc(lang),
                status: ekStatusText(calStatus),
                isGranted: calStatus == .fullAccess,
                actionTitle: calStatus == .notDetermined ? L10n.permAuthorize(lang) : L10n.permOpenSettings(lang)
            ) {
                if calStatus == .notDetermined {
                    Task { await appState.calendar.requestAccess() }
                } else {
                    appState.calendar.openSystemCalendarSettings()
                }
            }

            permissionRow(
                icon: "checklist",
                title: L10n.permReminders(lang),
                description: L10n.permRemindersDesc(lang),
                status: ekStatusText(remStatus),
                isGranted: remStatus == .fullAccess,
                actionTitle: remStatus == .notDetermined ? L10n.permAuthorize(lang) : L10n.permOpenSettings(lang)
            ) {
                if remStatus == .notDetermined {
                    Task { await appState.widgets.syncAppleReminders() }
                } else {
                    openPrivacyURL("x-apple.systempreferences:com.apple.preference.security?Privacy_Reminders")
                }
            }

            permissionRow(
                icon: "camera.aperture",
                title: L10n.permCamera(lang),
                description: L10n.permCameraDesc(lang),
                status: avStatusText(camStatus),
                isGranted: camStatus == .authorized,
                actionTitle: L10n.permOpenSettings(lang)
            ) {
                appState.mirror.openSystemCameraSettings()
            }

            permissionRow(
                icon: "mic.fill",
                title: L10n.permMicrophone(lang),
                description: L10n.permMicrophoneDesc(lang),
                status: avStatusText(micStatus),
                isGranted: micStatus == .authorized,
                actionTitle: L10n.permOpenSettings(lang)
            ) {
                openPrivacyURL("x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone")
            }

            permissionRow(
                icon: "music.note",
                title: L10n.permAutomation(lang),
                description: L10n.permAutomationDesc(lang),
                status: L10n.permOnDemand(lang),
                isGranted: false,
                neutralBadge: true,
                actionTitle: L10n.permOpenSettings(lang)
            ) {
                openPrivacyURL("x-apple.systempreferences:com.apple.preference.security?Privacy_Automation")
            }

            MacSectionDivider()

            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .foregroundStyle(Color.green)
                Text(L10n.permPrivacyBanner(lang))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 12)
        }
    }

    private func permissionRow(
        icon: String,
        title: String,
        description: String,
        status: String,
        isGranted: Bool,
        neutralBadge: Bool = false,
        actionTitle: String,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17))
                .foregroundStyle(Color.accentColor)
                .frame(width: 28, height: 28)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 8) {
                    Text(title)
                        .font(.system(size: 13, weight: .semibold))
                    Text(status)
                        .font(.system(size: 10.5, weight: .medium))
                        .foregroundStyle(neutralBadge ? Color.secondary : (isGranted ? Color.green : Color.orange))
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1.5)
                        .background(
                            Capsule().fill(
                                (neutralBadge ? Color.secondary : (isGranted ? Color.green : Color.orange))
                                    .opacity(0.14)
                            )
                        )
                }
                Text(description)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }

            Spacer()

            Button(actionTitle, action: action)
                .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(Color(nsColor: .separatorColor).opacity(0.65), lineWidth: 0.75)
                )
        )
    }

    private func ekStatusText(_ status: EKAuthorizationStatus) -> String {
        switch status {
        case .fullAccess: return L10n.permAuthorized(lang)
        case .notDetermined: return L10n.permNotDetermined(lang)
        default: return L10n.permDenied(lang)
        }
    }

    private func avStatusText(_ status: AVAuthorizationStatus) -> String {
        switch status {
        case .authorized: return L10n.permAuthorized(lang)
        case .notDetermined: return L10n.permNotDetermined(lang)
        default: return L10n.permDenied(lang)
        }
    }

    private func openPrivacyURL(_ raw: String) {
        if let url = URL(string: raw) {
            NSWorkspace.shared.open(url)
        }
    }

    // MARK: - 10. About Tab

    private var aboutTab: some View {
        let version = (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "1.0.1"
        let build = (Bundle.main.infoDictionary?["CFBundleVersion"] as? String) ?? "2"

        return VStack(spacing: 16) {
            VStack(spacing: 8) {
                Image(nsImage: NSApp.applicationIconImage ?? NSImage())
                    .resizable()
                    .frame(width: 72, height: 72)
                    .shadow(color: .black.opacity(0.18), radius: 8, y: 3)

                Text(L10n.appName(lang))
                    .font(.system(size: 20, weight: .bold))

                Text(L10n.aboutTagline(lang))
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)

                Text(L10n.versionLabel(version, build: build, lang: lang))
                    .font(.system(size: 11.5, design: .monospaced))
                    .foregroundStyle(.tertiary)
            }
            .frame(maxWidth: .infinity)
            .padding(.top, 4)

            MacSectionDivider()

            VStack(alignment: .leading, spacing: 10) {
                MacSettingsRow(label: L10n.aboutDisplay(lang)) {
                    Text(appState.metrics.displayName)
                        .font(.system(size: 12.5))
                        .foregroundStyle(.secondary)
                }
                MacSettingsRow(label: L10n.aboutCutout(lang)) {
                    Text(L10n.cutoutDimensions(
                        width: appState.metrics.cutoutRectInScreen.width,
                        height: appState.metrics.cutoutRectInScreen.height,
                        midX: appState.metrics.cutoutRectInScreen.midX,
                        lang: lang
                    ))
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(.secondary)
                }
                MacSettingsRow(label: L10n.settingsHardwareStatus(lang)) {
                    Label(
                        appState.metrics.supportsDirectTouch ? L10n.settingsDirectTouchReady(lang) : L10n.settingsPointerMode(lang),
                        systemImage: appState.metrics.supportsDirectTouch ? "hand.tap.fill" : "cursorarrow"
                    )
                    .font(.system(size: 12.5))
                    .foregroundStyle(appState.metrics.supportsDirectTouch ? Color.green : Color.secondary)
                }
            }

            MacSectionDivider()

            HStack(spacing: 10) {
                Button(L10n.aboutOpenGitHub(lang)) {
                    if let url = URL(string: "https://github.com/joyayim/Finch") {
                        NSWorkspace.shared.open(url)
                    }
                }
                Button(L10n.aboutOpenDataFolder(lang)) {
                    if let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?.appendingPathComponent("Finch") {
                        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
                        NSWorkspace.shared.open(dir)
                    }
                }
                Button(L10n.aboutLicense(lang)) {
                    if let url = URL(string: "https://github.com/joyayim/Finch/blob/main/LICENSE") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }
        }
    }
}

// MARK: - Native macOS Two-Column Preferences Layout Helpers

private struct MacSettingsRow<Content: View>: View {
    let label: String
    var topAligned: Bool = false
    @ViewBuilder var content: () -> Content

    var body: some View {
        HStack(alignment: topAligned ? .top : .center, spacing: 14) {
            Text(label.isEmpty ? "" : "\(label)\(L10n.currentLanguage.colon)")
                .font(.system(size: 13))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.trailing)
                .frame(width: 196, alignment: .trailing)
                .padding(.top, topAligned ? 1 : 0)

            content()
                .frame(maxWidth: 400, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct MacCheckboxRow: View {
    let title: String
    var caption: String? = nil
    @Binding var isOn: Bool
    var disabled: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Toggle(title, isOn: $isOn)
                .toggleStyle(.checkbox)
                .font(.system(size: 13))
                .disabled(disabled)
            if let caption, !caption.isEmpty {
                Text(caption)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 20)
            }
        }
    }
}

private struct MacSliderBoxRow: View {
    @Binding var value: Double
    let range: ClosedRange<Double>
    let step: Double
    var format: String = "%.0f"
    var suffix: String = ""
    var disabled: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            Slider(value: $value, in: range, step: step)
                .disabled(disabled)

            Text(suffix.isEmpty ? String(format: format, value) : "\(String(format: format, value)) \(suffix)")
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(disabled ? .tertiary : .primary)
                .frame(minWidth: suffix.isEmpty ? 48 : 60, minHeight: 24)
                .padding(.horizontal, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(Color(nsColor: .textBackgroundColor).opacity(disabled ? 0.45 : 1.0))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.9)
                )
        }
    }
}

private struct MacSectionDivider: View {
    var body: some View {
        Divider()
            .padding(.vertical, 6)
    }
}
