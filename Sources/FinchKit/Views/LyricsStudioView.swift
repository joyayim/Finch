import SwiftUI

public struct LyricsStudioView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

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
                Text(L10n.lyricsEmptyTitle(lang))
                    .font(.system(size: 14.5, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                Text(L10n.lyricsEmptySubtitle(lang))
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white.opacity(0.55))
                    .multilineTextAlignment(.center)
            }
            HStack(spacing: 10) {
                if appState.nowPlaying.isAppInstalled(bundleID: "com.spotify.client") {
                    Button {
                        appState.nowPlaying.launchMusicApp(bundleID: "com.spotify.client")
                    } label: {
                        Label(L10n.lyricsOpenSpotify(lang), systemImage: "play.circle.fill")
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
                    Label(L10n.lyricsOpenAppleMusic(lang), systemImage: "music.note")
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

    // Apple Music-style immersive cascading wave lyrics over subtle album-tinted glass
    private var immersiveKaraokeView: some View {
        let startAccent = Color(hex: appState.nowPlaying.currentTrack.accentStartHex)
        let endAccent = Color(hex: appState.nowPlaying.currentTrack.accentEndHex)

        return ZStack {
            // Subtle ambient album palette glow (pure gradient, zero CABackdropLayer)
            ZStack {
                RadialGradient(
                    colors: [startAccent.opacity(0.18), Color.clear],
                    center: .topLeading,
                    startRadius: 10,
                    endRadius: 340
                )
                RadialGradient(
                    colors: [endAccent.opacity(0.12), Color.clear],
                    center: .bottomTrailing,
                    startRadius: 10,
                    endRadius: 320
                )
            }
            .animation(.easeInOut(duration: 0.8), value: appState.nowPlaying.currentTrack.accentStartHex)
            .allowsHitTesting(false)

            CascadingLyricsViewport(appState: appState, isCompactSplit: false)
                .padding(.horizontal, 36)
                .frame(maxWidth: .infinity, maxHeight: .infinity)

            // Top-left subtle track badge & split-view toggle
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
                                .fill(startAccent)
                                .frame(width: 6, height: 6)
                        }
                        Text("\(appState.nowPlaying.currentTrack.title) · \(appState.nowPlaying.currentTrack.artist)")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.58))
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

    // Split Player + Cascading Synced Lyrics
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

            // Right: Live cascading synced lyrics + expand toggle
            ZStack(alignment: .topTrailing) {
                CascadingLyricsViewport(appState: appState, isCompactSplit: true)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .padding(.trailing, 32)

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
        .help(appState.lyricsImmersiveMode ? L10n.lyricsToggleSplitHelp(lang) : L10n.lyricsToggleImmersiveHelp(lang))
        .accessibilityDirectTouch(true)
    }

    private var formatRemaining: String {
        let rem = max(0, Int((appState.nowPlaying.currentTrack.duration - appState.nowPlaying.elapsed).rounded()))
        return String(format: "%d:%02d", rem / 60, rem % 60)
    }
}

// MARK: - Apple Music-Style Cascading Wave Lyrics Viewport

/// Uses persistent `line.id` identity, a single constant GPU-scaled base font, staggered spring wave
/// delays, and a soft top/bottom melt mask so lyric lines genuinely glide upward like Apple Music.
/// Does NOT observe `elapsed` / `activeLyricProgress` directly so 30fps luminance sweeps never interrupt the spring!
private struct CascadingLyricsViewport: View {
    @Bindable var appState: AppState
    let isCompactSplit: Bool

    private var baseFontSize: CGFloat { isCompactSplit ? 15.5 : 19.5 }

    var body: some View {
        let windowLines = appState.nowPlaying.visibleLyricWindow(radius: 3)
        let activeIdx = appState.nowPlaying.activeLyricIndex
        let alignment: Alignment = isCompactSplit ? .leading : .center
        let scaleAnchor: UnitPoint = isCompactSplit ? .leading : .center

        return ZStack(alignment: alignment) {
            ForEach(windowLines, id: \.line.id) { item in
                let delta = item.index - activeIdx
                let isActive = delta == 0
                let isHovered = appState.nowPlaying.hoveredLyricID == item.line.id

                Button {
                    appState.nowPlaying.seekToLyric(item.line)
                    appState.triggerHaptic(.alignment)
                } label: {
                    ActiveKaraokeLyricText(
                        nowPlaying: appState.nowPlaying,
                        text: item.line.text,
                        fontSize: baseFontSize,
                        isActive: isActive,
                        alignment: isCompactSplit ? .leading : .center
                    )
                    .padding(.vertical, 2)
                    .frame(maxWidth: .infinity, alignment: alignment)
                }
                .buttonStyle(.plain)
                .scaleEffect(scale(for: delta), anchor: scaleAnchor)
                .offset(y: yOffset(for: delta))
                .opacity(opacity(for: delta, isHovered: isHovered))
                .zIndex(isActive ? 10 : Double(6 - min(5, abs(delta))))
                .onHover { hovering in
                    if hovering {
                        appState.nowPlaying.hoveredLyricID = item.line.id
                    } else if appState.nowPlaying.hoveredLyricID == item.line.id {
                        appState.nowPlaying.hoveredLyricID = nil
                    }
                }
                .animation(.spring(response: 0.24, dampingFraction: 0.84), value: isHovered)
                .animation(
                    .spring(response: 0.48, dampingFraction: 0.86)
                        .delay(cascadeDelay(for: delta)),
                    value: activeIdx
                )
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .mask(
            LinearGradient(
                stops: [
                    .init(color: .clear, location: 0.00),
                    .init(color: .black, location: 0.13),
                    .init(color: .black, location: 0.87),
                    .init(color: .clear, location: 1.00)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
        )
    }

    private func scale(for delta: Int) -> CGFloat {
        switch abs(delta) {
        case 0: return 1.00
        case 1: return isCompactSplit ? 0.84 : 0.80
        case 2: return isCompactSplit ? 0.75 : 0.69
        default: return 0.62
        }
    }

    private func yOffset(for delta: Int) -> CGFloat {
        if isCompactSplit {
            switch delta {
            case ...(-3): return -80
            case -2: return -57
            case -1: return -31
            case 0: return 0
            case 1: return 31
            case 2: return 57
            default: return 80
            }
        } else {
            switch delta {
            case ...(-3): return -88
            case -2: return -62
            case -1: return -34
            case 0: return 0
            case 1: return 34
            case 2: return 62
            default: return 88
            }
        }
    }

    private func opacity(for delta: Int, isHovered: Bool) -> Double {
        switch abs(delta) {
        case 0: return 1.0
        case 1: return isHovered ? 0.74 : 0.44
        case 2: return isHovered ? 0.52 : 0.18
        default: return 0.0
        }
    }

    private func cascadeDelay(for delta: Int) -> Double {
        if delta < 0 { return 0.0 }
        switch delta {
        case 0: return 0.018
        case 1: return 0.042
        case 2: return 0.066
        default: return 0.085
        }
    }
}

/// Isolated 30fps karaoke luminance sweep across the currently singing lyric line.
private struct ActiveKaraokeLyricText: View {
    @Bindable var nowPlaying: NowPlayingService
    let text: String
    let fontSize: CGFloat
    let isActive: Bool
    let alignment: Alignment

    var body: some View {
        let font = Font.system(size: fontSize, weight: .bold, design: .rounded)
        if isActive {
            let p = nowPlaying.activeLyricProgress
            let lead = max(0.0, min(1.0, p - 0.08))
            let trail = max(0.0, min(1.0, p + 0.08))
            Text(text)
                .font(font)
                .foregroundStyle(Color.white.opacity(0.58))
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .overlay(alignment: alignment) {
                    Text(text)
                        .font(font)
                        .foregroundStyle(Color.white)
                        .shadow(color: Color.white.opacity(0.28), radius: 10)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .mask(
                            LinearGradient(
                                stops: [
                                    .init(color: .white, location: 0.0),
                                    .init(color: .white, location: lead),
                                    .init(color: .clear, location: trail),
                                    .init(color: .clear, location: 1.0)
                                ],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                }
        } else {
            Text(text)
                .font(font)
                .foregroundStyle(Color.white)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}
