import SwiftUI

public struct CompactIslandView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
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

    // MARK: - Mode 1: Twin Companion Pill (Default — Zero overlap behind native island)

    private var companionPillLayout: some View {
        let totalWidth = appState.systemIslandClearanceWidth + 210.0
        let centerGap = appState.systemIslandClearanceWidth

        return HStack(spacing: 8) {
            // Optional Left Companion Pill (when 2 distinct Finch activities coexist)
            Group {
                if appState.showSecondaryLeftCompanion, let meeting = appState.calendar.nextMeeting {
                    leftMeetingCompanionPill(meeting)
                } else {
                    Color.clear
                }
            }
            .frame(width: 97, alignment: .trailing)

            // Pure empty space reserved for MacBook's native Dynamic Island
            Color.clear
                .frame(width: centerGap, height: 36)
                .allowsHitTesting(false)

            // Right Companion Pill (pixel-matched twin of native #000000 Dynamic Island)
            rightCompanionPill
                .frame(width: 97, alignment: .leading)
        }
        .frame(width: totalWidth, height: 36)
        .accessibilityDirectTouch(true)
    }

    private func leftMeetingCompanionPill(_ meeting: CalendarEventItem) -> some View {
        Button {
            appState.activateCompactWing(.left)
        } label: {
            HStack(spacing: 5) {
                Circle()
                    .fill(Color(hex: meeting.calendarColorHex))
                    .frame(width: 6, height: 6)
                Text(meeting.minutesUntil <= 0 ? "进行中" : "\(meeting.minutesUntil)m 会议")
                    .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white.opacity(0.95))
                    .lineLimit(1)
            }
            .frame(width: 84, height: 36)
            .background(nativeTwinCapsuleBackground)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(WingPressButtonStyle())
        .onHover { hovering in
            if hovering { appState.previewWingOnHover(.left) }
        }
        .accessibilityDirectTouch(true)
    }

    private var rightCompanionPill: some View {
        let width = appState.rightCompanionWidth
        return Button {
            appState.activateCompactWing(.right)
        } label: {
            Group {
                if !appState.aiAgents.pendingApprovals.isEmpty {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(hex: "#FBBF24"))
                            .frame(width: 6, height: 6)
                        Text("待审批")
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
                } else if let meeting = appState.calendar.nextMeeting, meeting.minutesUntil <= 60 {
                    HStack(spacing: 5) {
                        Circle()
                            .fill(Color(hex: meeting.calendarColorHex))
                            .frame(width: 6, height: 6)
                        Text(meeting.minutesUntil <= 0 ? "进行中" : "\(meeting.minutesUntil)m 入会")
                            .font(.system(size: 11.5, weight: .semibold, design: .rounded).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.95))
                            .lineLimit(1)
                    }
                } else {
                    ZStack(alignment: .topTrailing) {
                        Image(systemName: "sparkles")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.86))
                        if !appState.trayAndClipboard.currentPocketItems.isEmpty {
                            Text("\(appState.trayAndClipboard.currentPocketItems.count)")
                                .font(.system(size: 8.5, weight: .bold))
                                .foregroundStyle(.black)
                                .padding(.horizontal, 3)
                                .background(Capsule().fill(Color(hex: "#38BDF8")))
                                .offset(x: 9, y: -6)
                        }
                    }
                }
            }
            .frame(width: width, height: 36)
            .background(nativeTwinCapsuleBackground)
            .contentShape(Capsule(style: .continuous))
        }
        .buttonStyle(WingPressButtonStyle())
        .onHover { hovering in
            if hovering { appState.previewWingOnHover(.right) }
        }
        .accessibilityDirectTouch(true)
    }

    private var nativeTwinCapsuleBackground: some View {
        Capsule(style: .continuous)
            .fill(Color.black)
            .overlay(
                Capsule(style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
            )
    }

    // MARK: - Mode 2: Merged Wings (Single seamless #000000 capsule flanking native island)

    private var mergedWingsLayout: some View {
        let totalWidth = appState.systemIslandClearanceWidth + 236.0
        let wingWidth = max(56.0, (totalWidth - appState.systemIslandClearanceWidth) / 2.0)

        return HStack(spacing: 0) {
            mergedLeftWingButton(wingWidth: wingWidth)

            // Center reserved empty gap behind MacBook's native Dynamic Island
            CameraCutoutMask(size: CGSize(width: appState.systemIslandClearanceWidth, height: 36))

            mergedRightWingButton(wingWidth: wingWidth)
        }
        .frame(width: totalWidth, height: 36)
        .background(mergedWingsCapsuleBackground)
        .accessibilityDirectTouch(true)
        .accessibilityLabel("Finch 灵动岛")
    }

    private func mergedLeftWingButton(wingWidth: CGFloat) -> some View {
        let isHovered = appState.hoveredCompactWing == .left
        let meeting = appState.calendar.nextMeeting.flatMap { $0.minutesUntil <= 60 ? $0 : nil }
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
                        Text("进行中")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(Color(hex: "#34D399"))
                            .lineLimit(1)
                    } else {
                        HStack(spacing: 2.5) {
                            Text("\(meeting.minutesUntil)m")
                                .font(.system(size: 11.5, weight: .bold, design: .rounded).monospacedDigit())
                                .foregroundStyle(.white)
                            Text("会议")
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(.white.opacity(0.84))
                        }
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

                    Text("\(pocketCount) 文件")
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

                    Text("连接日历")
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

                    Text("工作台")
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
            .background(
                Capsule(style: .continuous)
                    .fill(isHovered ? Color.white.opacity(0.13) : idleTint)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(Color.white.opacity(isHovered ? 0.20 : 0.07), lineWidth: 0.65)
                    )
            )
            .padding(.leading, 5)
            .padding(.trailing, 6)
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
                    Text("待审批")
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
            .background(
                Capsule(style: .continuous)
                    .fill(isHovered ? Color.white.opacity(0.13) : idleTint)
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(isHovered ? Color.white.opacity(0.20) : idleBorder, lineWidth: 0.65)
                    )
            )
            .padding(.leading, 6)
            .padding(.trailing, 5)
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

    // MARK: - Mode 3: Stealth (Hidden until hovered or urgent activity)

    private var stealthLayout: some View {
        let totalWidth = appState.systemIslandClearanceWidth + 100.0
        let centerGap = appState.systemIslandClearanceWidth

        return HStack(spacing: 8) {
            Spacer(minLength: 0)
            Color.clear
                .frame(width: centerGap, height: 36)
                .allowsHitTesting(false)
            Group {
                if appState.hasUrgentRightActivity || appState.isPointerHoveringIsland {
                    rightCompanionPill
                } else {
                    Color.clear.frame(width: 36, height: 36)
                }
            }
            .frame(width: 90, alignment: .leading)
        }
        .frame(width: totalWidth, height: 36)
    }

    // MARK: - Drag-and-Drop File Staging Target

    private var fileDropTargetView: some View {
        VStack(spacing: 8) {
            CameraCutoutMask(size: CGSize(width: appState.systemIslandClearanceWidth, height: 36))
            HStack(spacing: 12) {
                Image(systemName: "tray.and.arrow.down.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(Color(hex: "#38BDF8"))
                VStack(alignment: .leading, spacing: 2) {
                    Text("松手收纳至 Finch 文件仓")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(.white)
                    Text("支持 AirDrop 速传、格式转换为 PDF/JPG/PNG、以及文本片段暂存")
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
                centerCutoutGapWidth: appState.systemIslandClearanceWidth + 8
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
