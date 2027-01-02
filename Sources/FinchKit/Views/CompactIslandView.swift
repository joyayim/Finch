import SwiftUI

public struct CompactIslandView: View {
    public static let compactPillHeight: CGFloat = 36.0

    @Bindable public var appState: AppState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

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
                IslandDropZonesView(appState: appState)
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
                .frame(width: centerGap, height: Self.compactPillHeight)
                .allowsHitTesting(false)

            // Right Companion Pill (pixel-matched twin of native #000000 Dynamic Island)
            rightCompanionPill(width: rightW)
                .frame(width: sideSlotWidth, alignment: .leading)
        }
        .frame(width: totalWidth, height: Self.compactPillHeight)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: appState.wingCompactness)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: appState.effectiveClearanceWidth)
        .accessibilityDirectTouch(true)
    }

    private func leftCompanionPill(width: CGFloat) -> some View {
        let isHovered = appState.hoveredCompactWing == .left
        let compactness = appState.wingCompactness
        let meeting = appState.calendar.nextMeeting.flatMap { $0.minutesUntil < 15 ? $0 : nil }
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
                    } else if hasMusic {
                        compactMusicArtwork(size: 17)
                    } else if pocketCount > 0 {
                        Image(systemName: "tray.full.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                    } else {
                        Image(systemName: "sparkles.rectangle.stack.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#38BDF8"))
                    }
                } else if compactness == .compactIcons {
                    if let meeting {
                        HStack(spacing: 3) {
                            Image(systemName: meeting.meetingLink != nil ? "video.fill" : "calendar")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(Color(hex: meeting.calendarColorHex))
                            Text(meeting.minutesUntil <= 0 ? "•" : "\(meeting.minutesUntil)m")
                                .font(.system(size: 10.5, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)
                        }
                    } else if hasMusic {
                        HStack(spacing: 4) {
                            compactMusicArtwork(size: 15)
                            AudioSpectrumView(
                                bins: appState.nowPlaying.spectrumBins,
                                barCount: 3,
                                tintStart: Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                                tintEnd: .white,
                                maxHeight: 10
                            )
                        }
                    } else if pocketCount > 0 {
                        HStack(spacing: 3) {
                            Image(systemName: "tray.full.fill").font(.system(size: 9.5, weight: .bold)).foregroundStyle(Color(hex: "#38BDF8"))
                            Text("\(pocketCount)").font(.system(size: 10.5, weight: .bold, design: .rounded)).foregroundStyle(.white)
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
                    } else if hasMusic {
                        HStack(spacing: 5) {
                            compactMusicArtwork(size: 17)
                            Text(appState.nowPlaying.currentTrack.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.94))
                                .lineLimit(1)
                            AudioSpectrumView(
                                bins: appState.nowPlaying.spectrumBins,
                                barCount: 3,
                                tintStart: Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                                tintEnd: .white,
                                maxHeight: 10
                            )
                        }
                        .padding(.horizontal, 8)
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
            .frame(width: width, height: Self.compactPillHeight)
            .background(nativeTwinCapsuleBackground(isHovered: isHovered))
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(WingPressButtonStyle())
        .scaleEffect(x: (!reduceMotion && isHovered) ? 1.04 : 1.0, y: 1.0)
        .shadow(color: isHovered ? Color.white.opacity(0.14) : .clear, radius: 6, y: 1)
        .animation(reduceMotion ? nil : .interactiveSpring(response: 0.24, dampingFraction: 0.72), value: isHovered)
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
                        compactPomodoroRing(size: 14, lineWidth: 2.0)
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
                        HStack(spacing: 3.5) {
                            compactPomodoroRing(size: 12, lineWidth: 1.8)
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
                        compactPomodoroRing(size: 15, lineWidth: 2.0)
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
            .frame(width: width, height: Self.compactPillHeight)
            .background(nativeTwinCapsuleBackground(isHovered: isHovered))
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(WingPressButtonStyle())
        .scaleEffect(x: (!reduceMotion && isHovered) ? 1.04 : 1.0, y: 1.0)
        .shadow(color: isHovered ? Color.white.opacity(0.14) : .clear, radius: 6, y: 1)
        .animation(reduceMotion ? nil : .interactiveSpring(response: 0.24, dampingFraction: 0.72), value: isHovered)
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
                    .strokeBorder(Color.white.opacity(isHovered ? 0.28 : 0.14), lineWidth: 0.75)
            )
    }

    // MARK: - Mode 2: Merged Wings (Default — One Continuous Unified Dynamic Island Capsule)

    private var mergedWingsLayout: some View {
        let wingWidth = appState.mergedSingleWingWidth
        let centerGap = appState.effectiveClearanceWidth
        let totalWidth = centerGap + wingWidth * 2.0
        let isBreathing = appState.isPointerHoveringIsland && appState.expansionMode == .compact

        return HStack(spacing: 0) {
            mergedLeftWingButton(wingWidth: wingWidth)

            // Center reserved empty gap behind MacBook's native Dynamic Island
            CameraCutoutMask(size: CGSize(width: centerGap, height: Self.compactPillHeight))

            mergedRightWingButton(wingWidth: wingWidth)
        }
        .frame(width: totalWidth, height: Self.compactPillHeight)
        .clipShape(Capsule(style: .continuous))
        .background(mergedWingsCapsuleBackground)
        .scaleEffect(x: (!reduceMotion && isBreathing) ? 1.014 : 1.0, y: 1.0)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: appState.wingCompactness)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: centerGap)
        .animation(reduceMotion ? nil : .interactiveSpring(response: 0.24, dampingFraction: 0.74), value: isBreathing)
        .accessibilityDirectTouch(true)
        .accessibilityLabel(L10n.dynamicIslandName(lang))
    }

    private func mergedLeftWingButton(wingWidth: CGFloat) -> some View {
        let isHovered = appState.hoveredCompactWing == .left
        let meeting = appState.calendar.nextMeeting.flatMap { $0.minutesUntil < 15 ? $0 : nil }
        let pocketCount = appState.trayAndClipboard.currentPocketItems.count
        let hasMusic = appState.nowPlaying.hasActiveTrack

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
                        } else if hasMusic {
                            compactMusicArtwork(size: 17)
                        } else if pocketCount > 0 {
                            Image(systemName: "tray.full.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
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
                        } else if hasMusic {
                            compactMusicArtwork(size: 15)
                            AudioSpectrumView(
                                bins: appState.nowPlaying.spectrumBins,
                                barCount: 3,
                                tintStart: Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                                tintEnd: .white,
                                maxHeight: 10
                            )
                        } else if pocketCount > 0 {
                            Image(systemName: "tray.full.fill")
                                .font(.system(size: 9.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                            Text("\(pocketCount)")
                                .font(.system(size: 10, weight: .bold, design: .rounded))
                                .foregroundStyle(.white)
                        } else {
                            Image(systemName: "sparkles.rectangle.stack.fill")
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(Color(hex: "#38BDF8"))
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7, weight: .bold))
                                .foregroundStyle(.white.opacity(isHovered ? 0.80 : 0.0))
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

                            Spacer(minLength: 2)

                            if meeting.minutesUntil <= 5 && !isHovered {
                                Circle()
                                    .fill(Color(hex: meeting.calendarColorHex))
                                    .frame(width: 5, height: 5)
                                    .shadow(color: Color(hex: meeting.calendarColorHex).opacity(0.85), radius: 3)
                            } else {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 7.5, weight: .bold))
                                    .foregroundStyle(.white.opacity(isHovered ? 0.72 : 0.0))
                            }
                        } else if hasMusic {
                            compactMusicArtwork(size: 18)

                            Text(appState.nowPlaying.currentTrack.title)
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(.white.opacity(0.94))
                                .lineLimit(1)

                            Spacer(minLength: 3)

                            AudioSpectrumView(
                                bins: appState.nowPlaying.spectrumBins,
                                barCount: 3,
                                tintStart: Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                                tintEnd: .white,
                                maxHeight: 10.5
                            )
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

                            Spacer(minLength: 2)

                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5, weight: .bold))
                                .foregroundStyle(.white.opacity(isHovered ? 0.72 : 0.0))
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

                            Spacer(minLength: 2)

                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5, weight: .bold))
                                .foregroundStyle(.white.opacity(isHovered ? 0.72 : 0.0))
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

                            Spacer(minLength: 2)

                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5, weight: .bold))
                                .foregroundStyle(.white.opacity(isHovered ? 0.72 : 0.0))
                        }
                    }
                    .padding(.leading, 11)
                    .padding(.trailing, 7)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: wingWidth, height: Self.compactPillHeight)
            .background(
                LinearGradient(
                    colors: [
                        Color.white.opacity(isHovered ? 0.13 : 0.0),
                        Color.white.opacity(isHovered ? 0.04 : 0.0),
                        Color.clear
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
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
                            compactPomodoroRing(size: 14, lineWidth: 2.0)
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
                            compactPomodoroRing(size: 12, lineWidth: 1.8)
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

                            Spacer(minLength: 2)

                            if isPomodoroRunning {
                                compactPomodoroRing(size: 12, lineWidth: 1.7)
                            } else {
                                Circle()
                                    .fill(Color(hex: "#FBBF24"))
                                    .frame(width: 5.5, height: 5.5)
                                    .shadow(color: Color(hex: "#FBBF24").opacity(0.9), radius: 3)
                            }
                        } else if isPomodoroRunning {
                            compactPomodoroRing(size: 16, lineWidth: 2.0)
                            Text(appState.widgets.formattedPomodoro)
                                .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                                .lineLimit(1)

                            Spacer(minLength: 2)

                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5, weight: .bold))
                                .foregroundStyle(.white.opacity(isHovered ? 0.72 : 0.0))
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

                            Spacer(minLength: 2)

                            if !isHovered {
                                Circle()
                                    .fill(Color(hex: "#34D399"))
                                    .frame(width: 5, height: 5)
                                    .shadow(color: Color(hex: "#34D399").opacity(0.85), radius: 3)
                            } else {
                                Image(systemName: "chevron.down")
                                    .font(.system(size: 7.5, weight: .bold))
                                    .foregroundStyle(.white.opacity(0.72))
                            }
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

                            Spacer(minLength: 2)

                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5, weight: .bold))
                                .foregroundStyle(.white.opacity(isHovered ? 0.72 : 0.0))
                        }
                    }
                    .padding(.leading, 7)
                    .padding(.trailing, 11)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .frame(width: wingWidth, height: Self.compactPillHeight)
            .background(
                LinearGradient(
                    colors: [
                        Color.clear,
                        hasPendingApproval
                            ? Color(hex: "#FBBF24").opacity(isHovered ? 0.14 : 0.07)
                            : Color.white.opacity(isHovered ? 0.04 : 0.0),
                        hasPendingApproval
                            ? Color(hex: "#FBBF24").opacity(isHovered ? 0.22 : 0.13)
                            : Color.white.opacity(isHovered ? 0.13 : 0.0)
                    ],
                    startPoint: .leading,
                    endPoint: .trailing
                )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(WingPressButtonStyle())
        .onHover { hovering in
            if hovering { appState.previewWingOnHover(.right) }
        }
        .animation(.easeOut(duration: 0.16), value: isHovered)
    }

    @ViewBuilder
    private func compactMusicArtwork(size: CGFloat) -> some View {
        let cornerRadius = size * 0.28
        if let art = appState.nowPlaying.artworkImage {
            Image(nsImage: art)
                .resizable()
                .scaledToFill()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.5)
                )
        } else {
            ZStack {
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .fill(Color(hex: appState.nowPlaying.currentTrack.accentStartHex).opacity(0.32))
                Image(systemName: "music.note")
                    .font(.system(size: size * 0.48, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.18), lineWidth: 0.5)
            )
        }
    }

    private func compactPomodoroRing(size: CGFloat, lineWidth: CGFloat) -> some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(1, max(0, appState.widgets.pomodoroProgress)))
                .stroke(Color(hex: "#FBBF24"), style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .frame(width: size, height: size)
    }

    private var mergedWingsCapsuleBackground: some View {
        let edgeOpacity = appState.isPointerHoveringIsland ? 0.26 : 0.18
        let shoulderOpacity = appState.isPointerHoveringIsland ? 0.14 : 0.09
        return Capsule(style: .continuous)
            .fill(Color.black)
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            stops: [
                                .init(color: Color.white.opacity(edgeOpacity), location: 0.00),
                                .init(color: Color.white.opacity(shoulderOpacity), location: 0.24),
                                .init(color: Color.white.opacity(0.0), location: 0.36),
                                .init(color: Color.white.opacity(0.0), location: 0.64),
                                .init(color: Color.white.opacity(shoulderOpacity), location: 0.76),
                                .init(color: Color.white.opacity(edgeOpacity), location: 1.00)
                            ],
                            startPoint: .leading,
                            endPoint: .trailing
                        ),
                        lineWidth: 0.75
                    )
            )
            .shadow(color: .black.opacity(0.32), radius: 7, x: 0, y: 2)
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
                    Color.clear.frame(width: 42, height: Self.compactPillHeight)
                }
            }
            .frame(width: 44, alignment: .trailing)

            Color.clear
                .frame(width: centerGap, height: Self.compactPillHeight)
                .allowsHitTesting(false)

            Group {
                if showMicro {
                    rightCompanionPill(width: 42)
                } else {
                    Color.clear.frame(width: 42, height: Self.compactPillHeight)
                }
            }
            .frame(width: 44, alignment: .leading)
        }
        .frame(width: totalWidth, height: Self.compactPillHeight)
        .animation(.spring(response: 0.34, dampingFraction: 0.82), value: showMicro)
        .animation(.spring(response: 0.36, dampingFraction: 0.82), value: centerGap)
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
