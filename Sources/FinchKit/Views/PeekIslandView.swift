import SwiftUI

public struct PeekIslandView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        let size = appState.currentIslandSize()
        return Group {
            switch resolvedContent {
            case .agentApproval(let id):
                if let req = appState.aiAgents.pendingApprovals.first(where: { $0.id == id }) {
                    approvalPeekBody(req)
                } else {
                    fallbackPeekBody
                }
            case .agentSession:
                agentSessionPeekBody
            case .nowPlaying:
                nowPlayingPeekBody
            case .meeting(let id):
                if let event = appState.calendar.events.first(where: { $0.id == id }) {
                    meetingPeekBody(event)
                } else {
                    fallbackPeekBody
                }
            case .pomodoro:
                pomodoroPeekBody
            case .fileTray:
                fileTrayPeekBody
            case .toast(let toast):
                toastPeekBody(toast)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(width: size.width, height: size.height)
        .background(IslandMaterialBackground(theme: appState.materialTheme, cornerRadius: 28))
        .contentShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
    }

    private var resolvedContent: PeekContentKind {
        if let active = appState.activePeekContent { return active }
        return appState.resolvedPeekContent()
    }

    @ViewBuilder
    private var fallbackPeekBody: some View {
        if let meeting = appState.calendar.nextMeeting {
            meetingPeekBody(meeting)
        } else {
            pomodoroPeekBody
        }
    }

    private func approvalPeekBody(_ req: AgentApprovalRequest) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Color(hex: "#FBBF24"))
                Text("\(req.agent) · 请求 \(req.tool)")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(req.cwd)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.6))
                    .lineLimit(1)
            }

            Text(req.command)
                .font(.system(size: 11.5, design: .monospaced))
                .foregroundStyle(Color(hex: "#FDE68A"))
                .lineLimit(1)
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .frame(maxWidth: .infinity, alignment: .leading)
                .islandCard(cornerRadius: 10, tintOpacity: 0.08)

            HStack(spacing: 10) {
                Button {
                    appState.aiAgents.decideApproval(id: req.id, approved: false)
                } label: {
                    Label("拒绝", systemImage: "xmark")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(hex: "#FDA4AF"))
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: "#FB7185").opacity(0.20)))
                }
                .buttonStyle(.plain)

                Button {
                    appState.aiAgents.decideApproval(id: req.id, approved: true)
                } label: {
                    Label("批准执行", systemImage: "checkmark")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity, minHeight: 38)
                        .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: "#34D399")))
                }
                .buttonStyle(.plain)
            }
            .accessibilityDirectTouch(true)
        }
    }

    private var nowPlayingPeekBody: some View {
        let track = appState.nowPlaying.currentTrack
        let lyric = appState.nowPlaying.currentLyricLine
        return HStack(spacing: 13) {
            Group {
                if let art = appState.nowPlaying.artworkImage {
                    Image(nsImage: art)
                        .resizable()
                        .scaledToFill()
                        .frame(width: 48, height: 48)
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                } else {
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: track.accentStartHex), Color(hex: track.accentEndHex)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 48, height: 48)
                        .overlay {
                            AudioSpectrumView(
                                bins: appState.nowPlaying.spectrumBins,
                                barCount: 4,
                                tintStart: .white,
                                tintEnd: .white.opacity(0.65),
                                maxHeight: 18
                            )
                        }
                }
            }

            VStack(alignment: .leading, spacing: 4) {
                Text("\(track.title) · \(track.artist)")
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(lyric.isEmpty ? track.sourceApp : lyric)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                Button {
                    appState.nowPlaying.togglePlayPause()
                } label: {
                    Image(systemName: appState.nowPlaying.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 34, height: 34)
                        .background(Circle().fill(Color.white.opacity(0.14)))
                }
                .buttonStyle(.plain)

                Button {
                    appState.expand(to: .lyrics, pinned: true)
                } label: {
                    Text("展开歌词")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 14)
                        .frame(minHeight: 34)
                        .background(Capsule(style: .continuous).fill(Color.white))
                }
                .buttonStyle(.plain)
            }
        }
        .accessibilityDirectTouch(true)
    }

    private var agentSessionPeekBody: some View {
        let session = appState.aiAgents.activeSessions.first(where: \.isWorking)
            ?? appState.aiAgents.activeSessions.first

        return HStack(spacing: 13) {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(hex: "#34D399").opacity(0.18))
                .frame(width: 46, height: 46)
                .overlay {
                    Image(systemName: "terminal.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color(hex: "#34D399"))
                }

            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(session?.agent ?? "AI Agent")
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    if let status = session?.status {
                        Text(status)
                            .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                            .foregroundStyle(Color(hex: "#34D399"))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(Color(hex: "#34D399").opacity(0.16)))
                    }
                }
                Text(session?.detail ?? "等待 Claude Code / Codex 会话接入")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.70))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                appState.expand(to: .agents, pinned: true)
            } label: {
                Text("展开控制台")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Capsule(style: .continuous).fill(Color(hex: "#34D399")))
            }
            .buttonStyle(.plain)
        }
        .accessibilityDirectTouch(true)
    }

    private var fileTrayPeekBody: some View {
        let items = appState.trayAndClipboard.currentPocketItems
        let subtitle: String = if let latest = items.first {
            "最新暂存：\(latest.displayName)"
        } else {
            "拖入文件或点击展开剪贴板与格式转换"
        }

        return HStack(spacing: 13) {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(hex: "#38BDF8").opacity(0.18))
                .frame(width: 46, height: 46)
                .overlay {
                    Image(systemName: "tray.full.fill")
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(items.isEmpty ? "Finch 文件仓与剪贴板" : "文件仓 · \(items.count) 个暂存项")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.70))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            Button {
                appState.expand(to: .tray, pinned: true)
            } label: {
                Text("打开文件仓")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 14)
                    .frame(minHeight: 36)
                    .background(Capsule(style: .continuous).fill(Color(hex: "#38BDF8")))
            }
            .buttonStyle(.plain)
        }
        .accessibilityDirectTouch(true)
    }

    private func meetingPeekBody(_ event: CalendarEventItem) -> some View {
        HStack(spacing: 13) {
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(Color(hex: event.calendarColorHex).opacity(0.18))
                .frame(width: 48, height: 48)
                .overlay {
                    Image(systemName: "video.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(Color(hex: event.calendarColorHex))
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(event.title)
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                let platformSuffix = event.meetingLink.map { " · \($0.platform)" } ?? ""
                Text("\(event.countdownLabel) · \(event.timeRangeLabel)\(platformSuffix)")
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.68))
                    .lineLimit(1)
            }

            Spacer(minLength: 8)

            HStack(spacing: 8) {
                Button {
                    appState.expand(to: .calendar, pinned: true)
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 34, height: 34)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(0.11))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75))
                        )
                }
                .buttonStyle(.plain)
                .help("展开日程")

                if let link = event.meetingLink {
                    Button {
                        appState.calendar.joinMeeting(event)
                    } label: {
                        Text("加入会议")
                            .font(.system(size: 12.5, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 16)
                            .frame(minHeight: 36)
                            .background(Capsule(style: .continuous).fill(Color(hex: link.accentHex)))
                    }
                    .buttonStyle(.plain)
                }
            }
        }
        .accessibilityDirectTouch(true)
    }

    private var pomodoroPeekBody: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .stroke(Color.white.opacity(0.12), lineWidth: 4)
                Circle()
                    .trim(from: 0, to: min(1, max(0, appState.widgets.pomodoroProgress)))
                    .stroke(Color(hex: "#FBBF24"), style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    .rotationEffect(.degrees(-90))
                Image(systemName: "timer")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(Color(hex: "#FBBF24"))
            }
            .frame(width: 48, height: 48)

            VStack(alignment: .leading, spacing: 2) {
                Text(appState.widgets.formattedPomodoro)
                    .font(.system(size: 24, weight: .bold, design: .rounded).monospacedDigit())
                    .foregroundStyle(.white)
                Text("\(appState.widgets.pomodoroModeLabel) · \(appState.widgets.isPomodoroRunning ? "计时进行中" : "已暂停")")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.66))
            }

            Spacer()

            HStack(spacing: 8) {
                Button {
                    appState.expand(to: .nook, pinned: true)
                } label: {
                    Image(systemName: "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.85))
                        .frame(width: 34, height: 34)
                        .background(
                            Circle()
                                .fill(Color.white.opacity(0.11))
                                .overlay(Circle().strokeBorder(Color.white.opacity(0.16), lineWidth: 0.75))
                        )
                }
                .buttonStyle(.plain)
                .help("展开工作台")

                Button {
                    appState.widgets.togglePomodoro()
                } label: {
                    Text(appState.widgets.isPomodoroRunning ? "暂停" : "继续")
                        .font(.system(size: 12.5, weight: .bold))
                        .foregroundStyle(.black)
                        .padding(.horizontal, 16)
                        .frame(minHeight: 36)
                        .background(Capsule().fill(Color(hex: "#FBBF24")))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func toastPeekBody(_ toast: IslandToast) -> some View {
        HStack(spacing: 12) {
            Circle()
                .fill(Color(hex: toast.accentHex).opacity(0.20))
                .frame(width: 46, height: 46)
                .overlay {
                    Image(systemName: toast.iconName)
                        .font(.system(size: 19, weight: .semibold))
                        .foregroundStyle(Color(hex: toast.accentHex))
                }
            VStack(alignment: .leading, spacing: 3) {
                Text(toast.title)
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                if let subtitle = toast.subtitle, !subtitle.isEmpty {
                    Text(subtitle)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.70))
                        .lineLimit(1)
                }
            }
            Spacer()
        }
    }
}
