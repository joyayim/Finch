import SwiftUI

struct IslandLauncherNowPlayingView: View {
    let track: NowPlayingService.PlayerTrack?
    let language: ResolvedLanguage
    let accent: Color
    let onRefresh: () -> Void
    let onChooseLyrics: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Label(Copy.playback(language), systemImage: "waveform")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 8)
                if let track {
                    stateBadge(isPlaying: track.isPlaying)
                }
            }
            if let track {
                trackDetails(track)
            } else {
                emptyDetails
            }
            HStack {
                Spacer(minLength: 0)
                Button(action: onRefresh) {
                    Label(Copy.refresh(language), systemImage: "arrow.clockwise")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.8))
                        .padding(.horizontal, 10)
                        .frame(minHeight: 28)
                        .background(.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("launcher-now-playing-refresh")
                if track != nil { lyricsButton }
            }
        }
        .padding(14)
        .frame(maxWidth: 470, alignment: .leading)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 15))
        .overlay {
            RoundedRectangle(cornerRadius: 15)
                .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("launcher-now-playing-result")
    }

    private func stateBadge(isPlaying: Bool) -> some View {
        Label(
            isPlaying ? Copy.playing(language) : Copy.paused(language),
            systemImage: isPlaying ? "play.fill" : "pause.fill"
        )
        .font(.system(size: 10, weight: .semibold))
        .foregroundStyle(isPlaying ? accent : .white.opacity(0.72))
        .padding(.horizontal, 7)
        .padding(.vertical, 4)
        .background(isPlaying ? accent.opacity(0.12) : .white.opacity(0.08), in: Capsule())
        .fixedSize()
    }

    private func trackDetails(_ track: NowPlayingService.PlayerTrack) -> some View {
        HStack(spacing: 11) {
            mediaIcon

            VStack(alignment: .leading, spacing: 4) {
                Text(verbatim: track.title)
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(2)
                    .help(track.title)
                    .accessibilityIdentifier("launcher-now-playing-title")

                let credit = [track.artist, track.album].filter { !$0.isEmpty }.joined(separator: " · ")
                if !credit.isEmpty {
                    Text(verbatim: credit)
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.85))
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .help(credit)
                }

                Text(verbatim: String(format: Copy.source(language), track.source.name))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var emptyDetails: some View {
        HStack(alignment: .top, spacing: 11) {
            mediaIcon

            VStack(alignment: .leading, spacing: 4) {
                Text(Copy.noTrack(language))
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(.white)
                Text(Copy.startPlayback(language))
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.75))
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .accessibilityIdentifier("launcher-now-playing-empty")
    }

    private var mediaIcon: some View {
        Image(systemName: "music.note")
            .font(.system(size: 18, weight: .medium))
            .foregroundStyle(accent)
            .frame(width: 45, height: 45)
            .background(accent.opacity(0.13), in: RoundedRectangle(cornerRadius: 11))
            .accessibilityHidden(true)
    }

    private var lyricsButton: some View {
        Button(action: onChooseLyrics) {
            Label(Copy.openLyrics(language), systemImage: "arrow.up.right")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, 10)
                .frame(minHeight: 28)
                .background(accent.opacity(0.13), in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityHint(Copy.confirmationHint(language))
        .accessibilityIdentifier("launcher-now-playing-lyrics")
    }

    private enum Copy {
        static let refresh = LocalizedText("重新读取", "重新讀取", "Refresh", "再取得")
        static let playback = LocalizedText("本机播放状态", "本機播放狀態", "Playback on this Mac", "この Mac の再生状況")
        static let playing = LocalizedText("正在播放", "播放中", "Playing", "再生中")
        static let paused = LocalizedText("已暂停", "已暫停", "Paused", "一時停止中")
        static let source = LocalizedText("来自 %@", "來自 %@", "From %@", "%@ で取得")
        static let noTrack = LocalizedText(
            "没有检测到可识别的曲目", "未偵測到可辨識的曲目", "No track detected", "曲を検出できませんでした"
        )
        static let startPlayback = LocalizedText(
            "在 Spotify 或 Apple Music 桌面端播放一首歌，再重新读取。",
            "在 Spotify 或 Apple Music 桌面版播放歌曲後，再重新讀取。",
            "Play a song in the Spotify or Apple Music desktop app, then refresh.",
            "Spotify または Apple Music アプリで曲を再生してから、再取得してください。"
        )
        static let openLyrics = LocalizedText("打开歌词", "開啟歌詞", "Open lyrics", "歌詞を開く")
        static let confirmationHint = LocalizedText("先查看打开确认", "先查看開啟確認", "Review before opening", "開く前に確認します")
    }
}
