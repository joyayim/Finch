import SwiftUI

public struct LyricsStudioView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    public var body: some View {
        if !appState.nowPlaying.hasActiveTrack {
            emptyMusicView
        } else if appState.lyricsImmersiveMode {
            immersiveKaraokeView
        } else {
            splitPlayerAndLyricsView
        }
    }

    private var emptyMusicView: some View {
        VStack(spacing: 12) {
            ZStack {
                Circle()
                    .fill(Color.white.opacity(0.08))
                    .frame(width: 48, height: 48)
                Image(systemName: "waveform")
                    .font(.system(size: 20, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.65))
            }
            VStack(spacing: 4) {
                Text("当前暂无正在播放的音乐")
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                Text("在 Spotify 或 Apple Music 中播放音乐后，这里将自动同步真实封面与逐行歌词")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 10) {
                if appState.nowPlaying.isAppInstalled(bundleID: "com.spotify.client") {
                    Button {
                        appState.nowPlaying.launchMusicApp(bundleID: "com.spotify.client")
                    } label: {
                        Label("打开 Spotify", systemImage: "play.circle.fill")
                            .font(.system(size: 11.5, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 14)
                            .frame(height: 30)
                            .background(Capsule().fill(Color(hex: "#1DB954")))
                    }
                    .buttonStyle(.plain)
                }
                Button {
                    appState.nowPlaying.launchMusicApp(bundleID: "com.apple.Music")
                } label: {
                    Label("打开 Apple Music", systemImage: "music.note")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 14)
                        .frame(height: 30)
                        .background(Capsule().fill(Color.white.opacity(0.14)))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 28)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // Exact replica of User's Image 1: 5-line scrolling karaoke lyrics over Liquid Glass
    private var immersiveKaraokeView: some View {
        ZStack {
            VStack(spacing: 7) {
                ForEach([-2, -1, 0, 1, 2], id: \.self) { offset in
                    if let line = appState.nowPlaying.lyricLine(atOffset: offset) {
                        let isActive = offset == 0
                        Button {
                            appState.nowPlaying.seekToLyric(line)
                            appState.triggerHaptic(.alignment)
                        } label: {
                            Text(line.text)
                                .font(.system(
                                    size: isActive ? 19.5 : (abs(offset) == 1 ? 15.0 : 13.0),
                                    weight: isActive ? .bold : (abs(offset) == 1 ? .semibold : .medium)
                                ))
                                .foregroundStyle(lyricColor(offset: offset))
                                .shadow(color: isActive ? Color.white.opacity(0.22) : .clear, radius: 10)
                                .lineLimit(1)
                                .minimumScaleFactor(0.75)
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                    } else {
                        Text(" ")
                            .font(.system(size: 13))
                    }
                }
            }
            .padding(.horizontal, 42)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .animation(.spring(response: 0.42, dampingFraction: 0.86), value: appState.nowPlaying.activeLyricIndex)

            // Top-left subtle track badge
            VStack {
                HStack {
                    HStack(spacing: 6) {
                        if let art = appState.nowPlaying.artworkImage {
                            Image(nsImage: art)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 16, height: 16)
                                .clipShape(RoundedRectangle(cornerRadius: 4, style: .continuous))
                        } else {
                            Circle()
                                .fill(Color(hex: appState.nowPlaying.currentTrack.accentStartHex))
                                .frame(width: 6, height: 6)
                        }
                        Text("\(appState.nowPlaying.currentTrack.title) · \(appState.nowPlaying.currentTrack.artist)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                            .lineLimit(1)
                    }
                    Spacer()
                    modeToggleButton(icon: "arrow.down.right.and.arrow.up.left")
                }
                Spacer()
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // Split Player + Synced Lyrics (NotchNook Pro video 0:09–0:14)
    private var splitPlayerAndLyricsView: some View {
        HStack(spacing: 14) {
            // Left: Album art + controls + scrubber
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 11) {
                    Group {
                        if let art = appState.nowPlaying.artworkImage {
                            Image(nsImage: art)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 56, height: 56)
                                .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Color.white.opacity(0.14), lineWidth: 0.75)
                                )
                                .overlay(alignment: .bottomTrailing) {
                                    if appState.nowPlaying.isPlaying {
                                        AudioSpectrumView(
                                            bins: appState.nowPlaying.spectrumBins,
                                            barCount: 3,
                                            tintStart: .white,
                                            tintEnd: .white.opacity(0.75),
                                            maxHeight: 10
                                        )
                                        .padding(4)
                                        .background(RoundedRectangle(cornerRadius: 6).fill(Color.black.opacity(0.55)))
                                        .padding(4)
                                    }
                                }
                        } else {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(
                                    LinearGradient(
                                        colors: [
                                            Color(hex: appState.nowPlaying.currentTrack.accentStartHex),
                                            Color(hex: appState.nowPlaying.currentTrack.accentEndHex)
                                        ],
                                        startPoint: .topLeading,
                                        endPoint: .bottomTrailing
                                    )
                                )
                                .frame(width: 56, height: 56)
                                .overlay {
                                    AudioSpectrumView(
                                        bins: appState.nowPlaying.spectrumBins,
                                        barCount: 5,
                                        tintStart: .white.opacity(0.95),
                                        tintEnd: .white.opacity(0.6),
                                        maxHeight: 22
                                    )
                                }
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Text(appState.nowPlaying.currentTrack.title)
                            .font(.system(size: 14.5, weight: .bold))
                            .foregroundStyle(.white)
                            .lineLimit(1)
                        Text(appState.nowPlaying.currentTrack.artist)
                            .font(.system(size: 11.5))
                            .foregroundStyle(.white.opacity(0.64))
                            .lineLimit(1)
                        Text(appState.nowPlaying.currentTrack.sourceApp)
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.5))
                            .padding(.horizontal, 6)
                            .padding(.vertical, 1.5)
                            .background(Capsule().fill(Color.white.opacity(0.09)))
                    }
                }

                // Scrubber
                VStack(spacing: 4) {
                    GeometryReader { geo in
                        ZStack(alignment: .leading) {
                            Capsule().fill(Color.white.opacity(0.16)).frame(height: 5)
                            Capsule()
                                .fill(Color.white.opacity(0.95))
                                .frame(width: max(6, geo.size.width * appState.nowPlaying.progress), height: 5)
                        }
                        .frame(height: 16)
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 0)
                                .onChanged { val in
                                    appState.nowPlaying.seek(to: val.location.x / max(1, geo.size.width))
                                }
                        )
                    }
                    .frame(height: 16)

                    HStack {
                        Text(appState.nowPlaying.formattedElapsed)
                        Spacer()
                        Text("-\(formatRemaining)")
                    }
                    .font(.system(size: 9.5, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.52))
                }

                // Transport buttons
                HStack(spacing: 14) {
                    Spacer()
                    Button { appState.nowPlaying.previousTrack() } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.88))
                            .frame(width: 36, height: 34)
                    }
                    .buttonStyle(.plain)

                    Button { appState.nowPlaying.togglePlayPause() } label: {
                        Image(systemName: appState.nowPlaying.isPlaying ? "pause.fill" : "play.fill")
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(.black)
                            .frame(width: 44, height: 34)
                            .background(Capsule().fill(Color.white))
                    }
                    .buttonStyle(.plain)

                    Button { appState.nowPlaying.nextTrack() } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(.white.opacity(0.88))
                            .frame(width: 36, height: 34)
                    }
                    .buttonStyle(.plain)
                    Spacer()
                }
                .accessibilityDirectTouch(true)
            }
            .frame(width: 232)

            Divider().overlay(Color.white.opacity(0.10)).padding(.vertical, 12)

            // Right: Live scrolling lyrics + expand toggle
            ZStack(alignment: .topTrailing) {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach([-2, -1, 0, 1, 2], id: \.self) { offset in
                        if let line = appState.nowPlaying.lyricLine(atOffset: offset) {
                            let isActive = offset == 0
                            Button {
                                appState.nowPlaying.seekToLyric(line)
                            } label: {
                                Text(line.text)
                                    .font(.system(size: isActive ? 15.5 : 12.5, weight: isActive ? .bold : .medium))
                                    .foregroundStyle(lyricColor(offset: offset))
                                    .lineLimit(1)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
                .padding(.trailing, 32)
                .animation(.spring(response: 0.42, dampingFraction: 0.86), value: appState.nowPlaying.activeLyricIndex)

                modeToggleButton(icon: "arrow.up.left.and.arrow.down.right")
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func modeToggleButton(icon: String) -> some View {
        Button {
            withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
                appState.lyricsImmersiveMode.toggle()
            }
        } label: {
            Image(systemName: icon)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.85))
                .frame(width: 28, height: 28)
                .background(Circle().fill(Color.white.opacity(0.14)))
        }
        .buttonStyle(.plain)
        .help(appState.lyricsImmersiveMode ? "切换分栏播放与歌词" : "切换沉浸全屏歌词")
        .accessibilityDirectTouch(true)
    }

    private func lyricColor(offset: Int) -> Color {
        switch abs(offset) {
        case 0: .white
        case 1: .white.opacity(0.46)
        default: .white.opacity(0.20)
        }
    }

    private var formatRemaining: String {
        let rem = max(0, Int((appState.nowPlaying.currentTrack.duration - appState.nowPlaying.elapsed).rounded()))
        return String(format: "%d:%02d", rem / 60, rem % 60)
    }
}
