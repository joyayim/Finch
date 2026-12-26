import SwiftUI

public struct CompactIslandView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    private var shouldHideTransparentVirtualIsland: Bool {
        appState.isUsingVirtualIsland
            && appState.transparentVirtualIsland
            && !appState.isPointerHoveringIsland
            && !appState.hasUrgentRightActivity
            && !appState.isFileDragHovering
    }

    public var body: some View {
        Group {
            if appState.isFileDragHovering {
                fileDropTargetView
            } else {
                switch appState.compactStyle {
                case .companionPill:
                    companionPillLayout
                case .mergedWings:
                    mergedWingsLayout
                case .stealth:
                    stealthLayout
                }
            }
        }
        .opacity(shouldHideTransparentVirtualIsland ? 0.0 : 1.0)
        .animation(.easeInOut(duration: 0.18), value: shouldHideTransparentVirtualIsland)
    }

    // MARK: - Mode 1: Symmetrical Twin Companion Pills (Always Left + Right!)

    private var companionPillLayout: some View {
        let leftW = appState.leftCompanionWidth
        let rightW = appState.rightCompanionWidth
        let sideSlotWidth = max(leftW, rightW) + 8.0
        let centerGap = appState.effectiveClearanceWidth
        let totalWidth = centerGap + sideSlotWidth * 2.0 + 16.0

        return HStack(spacing: 8) {
            // Left Companion Pill — ALWAYS present symmetrically on the left of native Dynamic Island
            leftCompanionPill(width: leftW)
                .frame(width: sideSlotWidth, alignment: .trailing)

            // Pure empty space reserved for MacBook's native Dynamic Island
            Color.clear
                .frame(width: centerGap, height: 36)
                .allowsHitTesting(false)

            // Right Companion Pill (pixel-matched twin of native #000000 Dynamic Island)
            rightCompanionPill(width: rightW)
                .frame(width: sideSlotWidth, alignment: .leading)
        }
        .frame(width: totalWidth, height: 36)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: appState.wingCompactness)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: appState.effectiveClearanceWidth)
        .accessibilityDirectTouch(true)
    }

    private func leftCompanionPill(width: CGFloat) -> some View {
        let isHovered = appState.hoveredCompactWing == .left
        let compactness = appState.wingCompactness
        let meeting = appState.calendar.nextMeeting.flatMap { $0.minutesUntil <= appState.meetingAlertLeadMinutes ? $0 : nil }
        let pocketCount = appState.trayAndClipboard.currentPocketItems.count
        let hasMusic = appState.nowPlaying.hasActiveTrack

        return Button {
            appState.activateCompactWing(.left)
        } label: {
            Group {
                if compactness == .yieldedMicro {
                    if let meeting {
                        Image(systemName: meeting.meetingLink != nil ? "video.fill" : "calendar")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: meeting.calendarColorHex))
                    } else if pocketCount > 0 {
                        Image(systemName: "tray.full.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                    } else if hasMusic {
                        Image(systemName: "quote.bubble.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: appState.nowPlaying.currentTrack.accentStartHex))
                    } else {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                    }
                } else if compactness == .compactIcons {
                    if let meeting {
                        HStack(spacing: 3) {
                            Circle().fill(Color(hex: meeting.calendarColorHex)).frame(width: 6, height: 6)
                            Text(meeting.minutesUntil <= 0 ? "•" : "\(meeting.minutesUntil)m")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                    } else if pocketCount > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "tray.full.fill").font(.system(size: 9.5, weight: .bold)).foregroundStyle(Color(hex: "#38BDF8"))
                            Text("\(pocketCount)").font(.system(size: 10.5, weight: .bold, design: .rounded)).foregroundStyle(.white)
                        }
                    } else if hasMusic {
                        HStack(spacing: 3.5) {
                            Image(systemName: "quote.bubble.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(hex: appState.nowPlaying.currentTrack.accentStartHex))
                            AudioSpectrumView(
                                bins: appState.nowPlaying.spectrumBins,
                                barCount: 3,
                                tintStart: Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                                tintEnd: .white,
                                maxHeight: 11
                            )
                        }
                    } else {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                    }
                } else {
                    if let meeting {
                        HStack(spacing: 5) {
                            Circle()
                                .fill(Color(hex: meeting.calendarColorHex))
                                .frame(width: 6, height: 6)
                            Text(meeting.minutesUntil <= 0 ? L10n.compactInProgress(lang) : L10n.minutesMeeting(meeting.minutesUntil, lang: lang))
                                .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.95))
                                .lineLimit(1)
                        }
                    } else if pocketCount > 0 {
                        HStack(spacing: 5) {
                            Image(systemName: "tray.full.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Color(hex: "#38BDF8"))
                            Text(L10n.filesCount(pocketCount, lang: lang))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                        }
                    } else if !appState.calendar.hasFullAccess {
                        HStack(spacing: 5) {
                            Image(systemName: "calendar").font(.system(size: 10, weight: .bold)).foregroundStyle(Color(hex: "#F87171"))
                            Text(L10n.compactConnectCalendar(lang))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                        }
                    } else {
                        HStack(spacing: 5) {
                            Image(systemName: "sparkles.rectangle.stack.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Color(hex: "#38BDF8"))
                            Text(L10n.compactWorkspace(lang))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.92))
                                .lineLimit(1)
                        }
                    }
                }
            }
            .frame(width: width, height: 36)
            .background(nativeTwinCapsuleBackground(isHovered: isHovered))
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(WingPressButtonStyle())
        .scaleEffect(isHovered ? 1.06 : 1.0)
        .shadow(color: isHovered ? Color.white.opacity(0.14) : .clear, radius: 6, y: 1)
        .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.72), value: isHovered)
        .onHover { hovering in
            if hovering { appState.previewWingOnHover(.left) }
        }
        .accessibilityDirectTouch(true)
    }

    private func rightCompanionPill(width: CGFloat) -> some View {
        let compactness = appState.wingCompactness
        let isHovered = appState.hoveredCompactWing == .right
            || (appState.isPointerHoveringIsland && appState.hoveredCompactWing == nil && appState.expansionMode == .compact)
        return Button {
            appState.activateCompactWing(.right)
        } label: {
            Group {
                if compactness == .yieldedMicro {
                    if !appState.aiAgents.pendingApprovals.isEmpty {
                        Image(systemName: "exclamationmark.shield.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#FBBF24"))
                    } else if appState.widgets.isPomodoroRunning {
                        Image(systemName: "timer")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#FBBF24"))
                    } else if !appState.aiAgents.activeSessions.isEmpty {
                        Image(systemName: "terminal.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#34D399"))
                    } else {
                        Image(systemName: "cpu")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                    }
                } else if compactness == .compactIcons {
                    if !appState.aiAgents.pendingApprovals.isEmpty {
                        HStack(spacing: 3) {
                            Image(systemName: "exclamationmark.shield.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(hex: "#FBBF24"))
                            Text("!").font(.system(size: 11, weight: .bold)).foregroundStyle(Color(hex: "#FDE68A"))
                        }
                    } else if appState.widgets.isPomodoroRunning {
                        HStack(spacing: 3) {
                            Image(systemName: "timer").font(.system(size: 9.5, weight: .bold)).foregroundStyle(Color(hex: "#FBBF24"))
                            Text("\(max(1, Int(ceil(appState.widgets.pomodoroRemaining / 60))))m")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                        }
                    } else if !appState.aiAgents.activeSessions.isEmpty {
                        HStack(spacing: 4) {
                            Image(systemName: "terminal.fill").font(.system(size: 10, weight: .bold)).foregroundStyle(Color(hex: "#34D399"))
                            Circle().fill(Color(hex: "#34D399")).frame(width: 5, height: 5).shadow(color: Color(hex: "#34D399").opacity(0.8), radius: 2.5)
                        }
                    } else {
                        HStack(spacing: 3) {
                            Image(systemName: "cpu").font(.system(size: 9.5, weight: .bold)).foregroundStyle(Color(hex: "#38BDF8"))
                            Text("\(appState.telemetry.cpuPercent)%")
                                .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.9))
                        }
                    }
                } else if !appState.aiAgents.pendingApprovals.isEmpty {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(hex: "#FBBF24"))
                            .frame(width: 6, height: 6)
                        Text(L10n.compactPendingApproval(lang))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(Color(hex: "#FDE68A"))
                            .lineLimit(1)
                    }
                } else if appState.widgets.isPomodoroRunning {
                    HStack(spacing: 5) {
                        Image(systemName: "timer")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(Color(hex: "#FBBF24"))
                        Text(appState.widgets.formattedPomodoro)
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white)
                            .lineLimit(1)
                    }
                } else if !appState.aiAgents.activeSessions.isEmpty {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(hex: "#34D399"))
                            .frame(width: 6, height: 6)
                        Text(appState.aiAgents.shortPrimaryAgentName)
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                    }
                } else if let meeting = appState.calendar.nextMeeting, meeting.minutesUntil <= appState.meetingAlertLeadMinutes {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(hex: meeting.calendarColorHex))
                            .frame(width: 6, height: 6)
                        Text(meeting.minutesUntil <= 0 ? L10n.compactInProgress(lang) : L10n.minutesJoin(meeting.minutesUntil, lang: lang))
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                    }
                } else {
                    HStack(spacing: 5) {
                        Image(systemName: "cpu")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                        Text("CPU \(appState.telemetry.cpuPercent)%")
                            .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.90))
                            .lineLimit(1)
                    }
                }
            }
            .frame(width: width, height: 36)
            .background(nativeTwinCapsuleBackground(isHovered: isHovered))
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(WingPressButtonStyle())
        .scaleEffect(isHovered ? 1.06 : 1.0)
        .shadow(color: isHovered ? Color.white.opacity(0.14) : .clear, radius: 6, y: 1)
        .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.72), value: isHovered)
        .onHover { hovering in
            if hovering { appState.previewWingOnHover(.right) }
        }
        .accessibilityDirectTouch(true)
    }

    private func nativeTwinCapsuleBackground(isHovered: Bool) -> some View {
        Capsule(style: .continuous)
            .fill(Color.black)
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(isHovered ? 0.30 : 0.14), lineWidth: isHovered ? 0.95 : 0.75)
            )
    }

    // MARK: - Mode 2: Merged Wings (Default — Seamless Symmetrical Left + Right Dynamic Wings!)

    private var mergedWingsLayout: some View {
        let wingWidth = appState.mergedSingleWingWidth
        let centerGap = appState.effectiveClearanceWidth
        let totalWidth = centerGap + wingWidth * 2.0
        let isBreathing = appState.isPointerHoveringIsland && appState.expansionMode == .compact

        return HStack(spacing: 0) {
            mergedLeftWingButton(wingWidth: wingWidth)

            // Center reserved empty gap behind MacBook's native Dynamic Island
            CameraCutoutMask(size: CGSize(width: centerGap, height: 36))

            mergedRightWingButton(wingWidth: wingWidth)
        }
        .frame(width: totalWidth, height: 36)
        .background(mergedWingsCapsuleBackground)
        .scaleEffect(x: isBreathing ? 1.022 : 1.0, y: isBreathing ? 1.035 : 1.0)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: appState.wingCompactness)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: centerGap)
        .animation(.interactiveSpring(response: 0.24, dampingFraction: 0.74), value: isBreathing)
        .accessibilityDirectTouch(true)
        .accessibilityLabel(L10n.dynamicIslandName(lang))
    }

    private func mergedLeftWingButton(wingWidth: CGFloat) -> some View {
        let isHovered = appState.hoveredCompactWing == .left
        let meeting = appState.calendar.nextMeeting.flatMap { $0.minutesUntil <= appState.meetingAlertLeadMinutes ? $0 : nil }
        let pocketCount = appState.trayAndClipboard.currentPocketItems.count
        let hasMusic = appState.nowPlaying.hasActiveTrack
        let idleTint: Color = if let meeting {
            Color(hex: meeting.calendarColorHex).opacity(0.09)
        } else if pocketCount > 0 {
            Color(hex: "#38BDF8").opacity(0.09)
        } else if hasMusic {
            Color(hex: appState.nowPlaying.currentTrack.accentStartHex).opacity(0.11)
        } else {
            Color.white.opacity(0.045)
        }

        return Button {
            appState.activateCompactWing(.left)
        } label: {
            Group {
                switch appState.wingCompactness {
                case .yieldedMicro:
                    ZStack {
                        if let meeting {
                            Image(systemName: meeting.meetingLink != nil ? "video.fill" : "calendar")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: meeting.calendarColorHex))
                        } else if pocketCount > 0 {
                            Image(systemName: "tray.full.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                        } else if hasMusic {
                            Image(systemName: "quote.bubble.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: appState.nowPlaying.currentTrack.accentStartHex))
                        } else {
                            Image(systemName: "sparkles.rectangle.stack.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                case .compactIcons:
                    HStack(spacing: 4) {
                        if let meeting {
                            Image(systemName: meeting.meetingLink != nil ? "video.fill" : "calendar")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(Color(hex: meeting.calendarColorHex))
                            Text(meeting.minutesUntil <= 0 ? "•" : "\(meeting.minutesUntil)m")
                                .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        } else if pocketCount > 0 {
                            Image(systemName: "tray.full.fill")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                            Text("\(pocketCount)")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        } else if hasMusic {
                            Image(systemName: "quote.bubble.fill")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(Color(hex: appState.nowPlaying.currentTrack.accentStartHex))
                            AudioSpectrumView(
                                bins: appState.nowPlaying.spectrumBins,
                                barCount: 3,
                                tintStart: Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                                tintEnd: .white,
                                maxHeight: 11
                            )
                        } else {
                            Image(systemName: "sparkles.rectangle.stack.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7, weight: .bold))
                                .foregroundStyle(.white.opacity(isHovered ? 0.85 : 0.40))
                        }
                    }
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                case .expandedWings:
                    HStack(spacing: 5.5) {
                        if let meeting {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: meeting.calendarColorHex).opacity(0.22))
                                    .frame(width: 18, height: 18)
                                Image(systemName: meeting.meetingLink != nil ? "video.fill" : "calendar")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(Color(hex: meeting.calendarColorHex))
                            }

                            if meeting.minutesUntil <= 0 {
                                Text(L10n.compactInProgress(lang))
                                    .font(.system(size: 11, weight: .bold))
                                    .foregroundStyle(Color(hex: "#34D399"))
                                    .lineLimit(1)
                            } else {
                                Text(L10n.minutesMeeting(meeting.minutesUntil, lang: lang))
                                    .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                                    .foregroundStyle(.white.opacity(0.92))
                                    .lineLimit(1)
                            }
                        } else if pocketCount > 0 {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "#38BDF8").opacity(0.20))
                                    .frame(width: 18, height: 18)
                                Image(systemName: "tray.full.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(Color(hex: "#38BDF8"))
                            }

                            Text(L10n.filesCount(pocketCount, lang: lang))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.90))
                                .lineLimit(1)
                        } else if hasMusic {
                            if let art = appState.nowPlaying.artworkImage {
                                Image(nsImage: art)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 18, height: 18)
                                    .clipShape(Circle())
                            } else {
                                ZStack {
                                    Circle()
                                        .fill(Color(hex: appState.nowPlaying.currentTrack.accentStartHex).opacity(0.26))
                                        .frame(width: 18, height: 18)
                                    Image(systemName: "music.note")
                                        .font(.system(size: 8.5, weight: .bold))
                                        .foregroundStyle(.white)
                                }
                            }

                            Text(appState.nowPlaying.currentTrack.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.94))
                                .lineLimit(1)
                        } else if !appState.calendar.hasFullAccess {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "#F87171").opacity(0.20))
                                    .frame(width: 18, height: 18)
                                Image(systemName: "calendar")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(Color(hex: "#F87171"))
                            }

                            Text(L10n.compactConnectCalendar(lang))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.90))
                                .lineLimit(1)
                        } else {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "#38BDF8").opacity(0.20))
                                    .frame(width: 18, height: 18)
                                Image(systemName: "sparkles.rectangle.stack.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(Color(hex: "#38BDF8"))
                            }

                            Text(L10n.compactWorkspace(lang))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.90))
                                .lineLimit(1)
                        }

                        Spacer(minLength: 2)

                        Image(systemName: "chevron.down")
                            .font(.system(size: 7.5, weight: .bold))
                            .foregroundStyle(.white.opacity(isHovered ? 0.80 : 0.34))
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(
                Capsule(style: .continuous)
                    .fill(isHovered ? Color.white.opacity(0.13) : idleTint)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(isHovered ? 0.24 : 0.08), lineWidth: 0.65)
                    )
            )
            .padding(.leading, 4)
            .padding(.trailing, 4)
            .padding(.vertical, 4)
            .frame(width: wingWidth, height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(WingPressButtonStyle())
        .onHover { hovering in
            if hovering { appState.previewWingOnHover(.left) }
        }
        .animation(.easeOut(duration: 0.16), value: isHovered)
    }

    private func mergedRightWingButton(wingWidth: CGFloat) -> some View {
        let isHovered = appState.hoveredCompactWing == .right
        let hasPendingApproval = !appState.aiAgents.pendingApprovals.isEmpty
        let isPomodoroRunning = appState.widgets.isPomodoroRunning
        let isAgentWorking = !appState.aiAgents.activeSessions.isEmpty

        let idleTint: Color = if hasPendingApproval {
            Color(hex: "#FBBF24").opacity(0.15)
        } else if isPomodoroRunning {
            Color(hex: "#FBBF24").opacity(0.10)
        } else if isAgentWorking {
            Color(hex: "#34D399").opacity(0.09)
        } else {
            Color.white.opacity(0.045)
        }

        let idleBorder: Color = if hasPendingApproval {
            Color(hex: "#FBBF24").opacity(0.32)
        } else if isPomodoroRunning {
            Color(hex: "#FBBF24").opacity(0.18)
        } else if isAgentWorking {
            Color(hex: "#34D399").opacity(0.18)
        } else {
            Color.white.opacity(0.07)
        }

        return Button {
            appState.activateCompactWing(.right)
        } label: {
            Group {
                switch appState.wingCompactness {
                case .yieldedMicro:
                    ZStack {
                        if hasPendingApproval {
                            Image(systemName: "exclamationmark.shield.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#FBBF24"))
                        } else if isPomodoroRunning {
                            Image(systemName: "timer")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#FBBF24"))
                        } else if isAgentWorking {
                            Image(systemName: "terminal.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#34D399"))
                        } else {
                            Image(systemName: "cpu")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                case .compactIcons:
                    HStack(spacing: 4) {
                        if hasPendingApproval {
                            Image(systemName: "exclamationmark.shield.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(hex: "#FBBF24"))
                            Text("!")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#FDE68A"))
                        } else if isPomodoroRunning {
                            ZStack {
                                Circle().stroke(Color.white.opacity(0.16), lineWidth: 2)
                                Circle()
                                    .trim(from: 0, to: min(1, max(0, appState.widgets.pomodoroProgress)))
                                    .stroke(Color(hex: "#FBBF24"), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                            }
                            .frame(width: 12, height: 12)
                            Text("\(max(1, Int(ceil(appState.widgets.pomodoroRemaining / 60))))m")
                                .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        } else if isAgentWorking {
                            Image(systemName: "terminal.fill")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(Color(hex: "#34D399"))
                            Circle()
                                .fill(Color(hex: "#34D399"))
                                .frame(width: 5.5, height: 5.5)
                                .shadow(color: Color(hex: "#34D399").opacity(0.9), radius: 3)
                        } else {
                            Image(systemName: "cpu")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                            Text("\(appState.telemetry.cpuPercent)%")
                                .font(.system(size: 10, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.90))
                                .lineLimit(1)
                        }
                    }
                    .padding(.horizontal, 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                case .expandedWings:
                    HStack(spacing: 5.5) {
                        if hasPendingApproval {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "#FBBF24").opacity(0.24))
                                    .frame(width: 18, height: 18)
                                Image(systemName: "exclamationmark.shield.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(Color(hex: "#FBBF24"))
                            }
                            Text(L10n.compactPendingApproval(lang))
                                .font(.system(size: 11, weight: .bold))
                                .foregroundStyle(Color(hex: "#FDE68A"))
                                .lineLimit(1)
                        } else if isPomodoroRunning {
                            ZStack {
                                Circle()
                                    .stroke(Color.white.opacity(0.16), lineWidth: 2)
                                Circle()
                                    .trim(from: 0, to: min(1, max(0, appState.widgets.pomodoroProgress)))
                                    .stroke(Color(hex: "#FBBF24"), style: StrokeStyle(lineWidth: 2, lineCap: .round))
                                    .rotationEffect(.degrees(-90))
                            }
                            .frame(width: 16, height: 16)
                            Text(appState.widgets.formattedPomodoro)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        } else if isAgentWorking {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "#34D399").opacity(0.20))
                                    .frame(width: 18, height: 18)
                                Image(systemName: "terminal.fill")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(Color(hex: "#34D399"))
                            }
                            Text(appState.aiAgents.shortPrimaryAgentName)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.95))
                                .lineLimit(1)
                        } else {
                            ZStack {
                                Circle()
                                    .fill(Color(hex: "#38BDF8").opacity(0.18))
                                    .frame(width: 18, height: 18)
                                Image(systemName: "cpu")
                                    .font(.system(size: 8.5, weight: .bold))
                                    .foregroundStyle(Color(hex: "#38BDF8"))
                            }
                            Text("CPU \(appState.telemetry.cpuPercent)%")
                                .font(.system(size: 11, weight: .semibold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white.opacity(0.88))
                                .lineLimit(1)
                        }

                        Spacer(minLength: 2)

                        if isAgentWorking && !hasPendingApproval && !isPomodoroRunning && !isHovered {
                            Circle()
                                .fill(Color(hex: "#34D399"))
                                .frame(width: 5, height: 5)
                                .shadow(color: Color(hex: "#34D399").opacity(0.85), radius: 3)
                        } else {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5, weight: .bold))
                                .foregroundStyle(.white.opacity(isHovered ? 0.80 : 0.34))
                        }
                    }
                    .padding(.horizontal, 8)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(
                Capsule(style: .continuous)
                    .fill(isHovered ? Color.white.opacity(0.13) : idleTint)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(isHovered ? Color.white.opacity(0.24) : idleBorder, lineWidth: 0.65)
                    )
            )
            .padding(.leading, 4)
            .padding(.trailing, 4)
            .padding(.vertical, 4)
            .frame(width: wingWidth, height: 36)
            .contentShape(Rectangle())
        }
        .buttonStyle(WingPressButtonStyle())
        .onHover { hovering in
            if hovering { appState.previewWingOnHover(.right) }
        }
        .animation(.easeOut(duration: 0.16), value: isHovered)
    }

    private var mergedWingsCapsuleBackground: some View {
        Capsule(style: .continuous)
            .fill(Color.black)
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(0.22), location: 0.00),
                                .init(color: Color.white.opacity(0.14), location: 0.25),
                                .init(color: Color.white.opacity(0.03), location: 0.35),
                                .init(color: Color.white.opacity(0.03), location: 0.65),
                                .init(color: Color.white.opacity(0.14), location: 0.75),
                                .init(color: Color.white.opacity(0.22), location: 1.00)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        lineWidth: 0.8
                    )
            )
            .shadow(color: .black.opacity(0.34), radius: 8, x: 0, y: 2)
    }

    // MARK: - Mode 3: Stealth (Symmetrical — Hidden until hovered or urgent activity)

    private var stealthLayout: some View {
        let centerGap = appState.effectiveClearanceWidth
        let showMicro = appState.hasUrgentRightActivity || appState.isPointerHoveringIsland
        let totalWidth = centerGap + 100.0

        return HStack(spacing: 6) {
            Group {
                if showMicro {
                    leftCompanionPill(width: 42)
                } else {
                    Color.clear.frame(width: 42, height: 36)
                }
            }
            .frame(width: 44, alignment: .trailing)

            Color.clear
                .frame(width: centerGap, height: 36)
                .allowsHitTesting(false)

            Group {
                if showMicro {
                    rightCompanionPill(width: 42)
                } else {
                    Color.clear.frame(width: 42, height: 36)
                }
            }
            .frame(width: 44, alignment: .leading)
        }
        .frame(width: totalWidth, height: 36)
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: showMicro)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: centerGap)
    }

    // MARK: - Drag-and-Drop File Staging Target

    private var fileDropTargetView: some View {
        VStack(spacing: 8) {
            CameraCutoutMask(size: CGSize(width: appState.effectiveClearanceWidth, height: 36))
            HStack(spacing: 12) {
                Image(systemName: "tray.and.arrow.down.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Color(hex: "#38BDF8"))
                VStack(alignment: .leading, spacing: 2) {
                    Text(L10n.compactDropTitle(lang))
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    Text(L10n.compactDropSubtitle(lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.75))
                }
            }
            .padding(.horizontal, 20)
            .padding(.bottom, 16)
        }
        .frame(width: 492, height: 142)
        .background(
            IslandMaterialBackground(
                theme: appState.materialTheme,
                cornerRadius: 30,
                centerCutoutGapWidth: appState.effectiveClearanceWidth + 8
            )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(
                    Color(hex: "#38BDF8").opacity(0.85),
                    style: StrokeStyle(lineWidth: 1.8, dash: [7, 5])
                )
        )
    }
}

private struct WingPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.96 : 1.0)
            .brightness(configuration.isPressed ? 0.08 : 0.0)
            .animation(.spring(response: 0.22, dampingFraction: 0.78), value: configuration.isPressed)
    }
}
