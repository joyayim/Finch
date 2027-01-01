import AppKit
import Foundation
import Observation

public struct LyricLine: Equatable, Identifiable, Sendable {
    public let id: Int
    public let time: TimeInterval
    public let text: String

    public init(id: Int, time: TimeInterval, text: String) {
        self.id = id
        self.time = time
        self.text = text
    }
}

public struct TrackInfo: Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let artist: String
    public let album: String
    public let duration: TimeInterval
    public let accentStartHex: String
    public let accentEndHex: String
    public let sourceApp: String
    public let lyrics: [LyricLine]
    public let artworkURL: String?

    public init(
        id: String,
        title: String,
        artist: String,
        album: String,
        duration: TimeInterval,
        accentStartHex: String,
        accentEndHex: String,
        sourceApp: String,
        lyrics: [LyricLine],
        artworkURL: String? = nil
    ) {
        self.id = id
        self.title = title
        self.artist = artist
        self.album = album
        self.duration = duration
        self.accentStartHex = accentStartHex
        self.accentEndHex = accentEndHex
        self.sourceApp = sourceApp
        self.lyrics = lyrics
        self.artworkURL = artworkURL
    }
}

public enum LyricsParser {
    public static func parse(lrc: String) -> [LyricLine] {
        let pattern = #"\[(\d{1,2}):(\d{2})(?:\.(\d{1,3}))?\]\s*(.*)"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        var lines: [(TimeInterval, String)] = []

        for rawLine in lrc.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
            guard let match = regex.firstMatch(in: trimmed, range: range),
                  let minRange = Range(match.range(at: 1), in: trimmed),
                  let secRange = Range(match.range(at: 2), in: trimmed),
                  let textRange = Range(match.range(at: 4), in: trimmed) else {
                continue
            }
            let minutes = Double(trimmed[minRange]) ?? 0
            let seconds = Double(trimmed[secRange]) ?? 0
            var frac: Double = 0
            if let fracRange = Range(match.range(at: 3), in: trimmed) {
                let rawFrac = String(trimmed[fracRange])
                let denom = pow(10.0, Double(rawFrac.count))
                frac = (Double(rawFrac) ?? 0) / denom
            }
            let text = String(trimmed[textRange]).trimmingCharacters(in: .whitespaces)
            if !text.isEmpty {
                lines.append((minutes * 60.0 + seconds + frac, text))
            }
        }

        return lines
            .sorted(by: { $0.0 < $1.0 })
            .enumerated()
            .map { LyricLine(id: $0.offset, time: $0.element.0, text: $0.element.1) }
    }

    public static func activeLineIndex(in lines: [LyricLine], at elapsed: TimeInterval) -> Int? {
        guard !lines.isEmpty else { return nil }
        var best: Int?
        for (idx, line) in lines.enumerated() {
            if line.time <= elapsed + 0.12 {
                best = idx
            } else {
                break
            }
        }
        return best ?? 0
    }
}

@MainActor
@Observable
public final class NowPlayingService {
    enum PlayerSource: Equatable, Sendable {
        case spotify
        case appleMusic

        var bundleID: String { self == .spotify ? "com.spotify.client" : "com.apple.Music" }
        var name: String { self == .spotify ? "Spotify" : "Apple Music" }
    }

    struct PlayerTrack: Equatable, Sendable {
        let source: PlayerSource
        let title: String
        let artist: String
        let album: String
        let isPlaying: Bool
        let elapsed: Double
        let duration: Double
        let artworkURL: String?
    }

    enum PlayerRead: Equatable, Sendable {
        case track(PlayerTrack)
        case idle
        case noPlayer
        case permissionDenied
        case unavailable
    }

    public var currentTrack: TrackInfo
    public var isPlaying: Bool = false
    public var elapsed: TimeInterval = 0
    public var isUsingRealPlayer: Bool = false
    public var artworkImage: NSImage?
    public var isLoadingLyrics: Bool = false
    public var spectrumBins: [CGFloat] = Array(repeating: 0.20, count: 12)
    public var demoModeEnabled: Bool = false
    public var mediaSourcePreference: MediaSourcePreference = .system
    public var hoveredLyricID: Int? = nil

    private var demoTracks: [TrackInfo]
    private var demoTrackIndex: Int = 0
    private var tickTimer: Timer?
    private var lastTickUptime: TimeInterval = ProcessInfo.processInfo.systemUptime
    private var syncTimer: Timer?
    private var refreshTask: Task<Void, Never>?
    private var metadataTask: Task<Void, Never>?
    private var artworkCache: [String: NSImage] = [:]
    private var accentCache: [String: (String, String)] = [:]
    private var phase: Double = 0
    private var observers: [NSObjectProtocol] = []

    public init() {
        let tracks = Self.buildDemoTracks()
        self.demoTracks = tracks
        self.currentTrack = Self.emptyTrack
    }

    public var hasActiveTrack: Bool {
        isUsingRealPlayer || demoModeEnabled
    }

    public var progress: Double {
        guard hasActiveTrack, currentTrack.duration > 0 else { return 0 }
        return min(1.0, max(0.0, elapsed / currentTrack.duration))
    }

    public var activeLyricIndex: Int {
        LyricsParser.activeLineIndex(in: effectiveLyrics, at: elapsed) ?? 0
    }

    /// Smooth 0...1 progress across the currently active lyric line (for real-time karaoke luminance sweep).
    public var activeLyricProgress: Double {
        let lines = effectiveLyrics
        let idx = activeLyricIndex
        guard idx >= 0 && idx < lines.count else { return 0 }
        let start = lines[idx].time
        let end: TimeInterval
        if idx + 1 < lines.count && lines[idx + 1].time < 9000 {
            end = max(start + 0.6, lines[idx + 1].time)
        } else {
            end = max(start + 3.0, min(currentTrack.duration, start + 5.0))
        }
        return min(1.0, max(0.0, (elapsed - start) / (end - start)))
    }

    /// Persistent-ID lyric window including an outer invisible buffer ring so lines glide in/out smoothly.
    public func visibleLyricWindow(radius: Int = 3) -> [(index: Int, line: LyricLine)] {
        let lines = effectiveLyrics
        guard !lines.isEmpty else { return [] }
        let active = activeLyricIndex
        let low = max(0, active - radius)
        let high = min(lines.count - 1, active + radius)
        guard low <= high else { return [] }
        return (low...high).map { ($0, lines[$0]) }
    }

    public var effectiveLyrics: [LyricLine] {
        guard hasActiveTrack else { return [] }
        if !currentTrack.lyrics.isEmpty {
            return currentTrack.lyrics
        }
        if isLoadingLyrics {
            return [
                LyricLine(id: 0, time: 0, text: L10n.lyricsLoading(L10n.currentLanguage)),
                LyricLine(id: 1, time: 9999, text: "\(currentTrack.title) — \(currentTrack.artist)")
            ]
        }
        let meta = currentTrack.album.isEmpty ? currentTrack.artist : "\(currentTrack.artist) · \(currentTrack.album)"
        return [
            LyricLine(id: 0, time: 0, text: currentTrack.title),
            LyricLine(id: 1, time: 9999, text: "\(meta) · \(L10n.lyricsNoSynced(L10n.currentLanguage))")
        ]
    }

    public func lyricLine(atOffset offset: Int) -> LyricLine? {
        let lines = effectiveLyrics
        guard !lines.isEmpty else { return nil }
        let target = activeLyricIndex + offset
        guard target >= 0 && target < lines.count else { return nil }
        return lines[target]
    }

    public func seekToLyric(_ line: LyricLine) {
        guard hasActiveTrack, line.time < 9000 else { return }
        seek(to: line.time / max(1.0, currentTrack.duration))
    }

    public var currentLyricLine: String {
        let lines = effectiveLyrics
        guard let idx = LyricsParser.activeLineIndex(in: lines, at: elapsed) else {
            return ""
        }
        return lines[idx].text
    }

    public var nextLyricLine: String {
        let lines = effectiveLyrics
        guard let idx = LyricsParser.activeLineIndex(in: lines, at: elapsed),
              idx + 1 < lines.count else {
            return ""
        }
        return lines[idx + 1].text
    }

    public var formattedElapsed: String { Self.formatTime(elapsed) }
    public var formattedDuration: String { Self.formatTime(currentTrack.duration) }

    public func setDemoMode(_ enabled: Bool) {
        demoModeEnabled = enabled
        if !isUsingRealPlayer {
            if enabled {
                currentTrack = demoTracks[demoTrackIndex]
                elapsed = 26.0
                isPlaying = true
                artworkImage = nil
            } else {
                currentTrack = Self.emptyTrack
                elapsed = 0
                isPlaying = false
                artworkImage = nil
            }
        }
    }

    public func start() {
        let dnc = DistributedNotificationCenter.default()
        observers.append(
            dnc.addObserver(forName: NSNotification.Name("com.apple.Music.playerInfo"), object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.pollExternalPlayers() }
            }
        )
        observers.append(
            dnc.addObserver(forName: NSNotification.Name("com.spotify.client.PlaybackStateChanged"), object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in self?.pollExternalPlayers() }
            }
        )

        pollExternalPlayers()

        lastTickUptime = ProcessInfo.processInfo.systemUptime
        tickTimer?.invalidate()
        tickTimer = Timer.scheduledTimer(withTimeInterval: 1.0 / 30.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }

        syncTimer?.invalidate()
        syncTimer = Timer.scheduledTimer(withTimeInterval: 2.5, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollExternalPlayers() }
        }
    }

    public func stop() {
        tickTimer?.invalidate()
        tickTimer = nil
        syncTimer?.invalidate()
        syncTimer = nil
        refreshTask?.cancel()
        refreshTask = nil
        metadataTask?.cancel()
        metadataTask = nil
        let dnc = DistributedNotificationCenter.default()
        for obs in observers { dnc.removeObserver(obs) }
        observers.removeAll()
    }

    private func tick() {
        let now = ProcessInfo.processInfo.systemUptime
        let dt = min(0.20, max(0.0, now - lastTickUptime))
        lastTickUptime = now

        phase += dt * 1.75
        if isPlaying && hasActiveTrack {
            elapsed += dt
            if isUsingRealPlayer && elapsed > currentTrack.duration {
                elapsed = currentTrack.duration
            } else if !isUsingRealPlayer && demoModeEnabled && elapsed >= currentTrack.duration {
                nextTrack()
            }
            spectrumBins = (0..<12).map { i in
                let f = Double(i) * 0.55
                let wave = abs(sin(phase * 1.45 + f)) * 0.62 + abs(cos(phase * 0.72 - f * 0.6)) * 0.30
                return CGFloat(min(1.0, max(0.16, wave)))
            }
        } else {
            spectrumBins = spectrumBins.map { max(0.12, $0 * 0.90) }
        }
    }

    public func togglePlayPause() {
        if isUsingRealPlayer {
            runPlayerCommand(action: "playpause")
            isPlaying.toggle()
        } else if demoModeEnabled {
            isPlaying.toggle()
        }
    }

    public func nextTrack() {
        if isUsingRealPlayer {
            runPlayerCommand(action: "next track")
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                pollExternalPlayers()
            }
        } else if demoModeEnabled {
            demoTrackIndex = (demoTrackIndex + 1) % demoTracks.count
            currentTrack = demoTracks[demoTrackIndex]
            elapsed = 0
            isPlaying = true
        }
    }

    public func previousTrack() {
        if isUsingRealPlayer {
            runPlayerCommand(action: "previous track")
            Task {
                try? await Task.sleep(for: .milliseconds(300))
                pollExternalPlayers()
            }
        } else if demoModeEnabled {
            if elapsed > 3.0 {
                elapsed = 0
            } else {
                demoTrackIndex = (demoTrackIndex - 1 + demoTracks.count) % demoTracks.count
                currentTrack = demoTracks[demoTrackIndex]
                elapsed = 0
                isPlaying = true
            }
        }
    }

    public func seek(to fraction: Double) {
        guard hasActiveTrack else { return }
        let clamped = min(1.0, max(0.0, fraction))
        elapsed = clamped * currentTrack.duration
        if isUsingRealPlayer {
            let targetSec = Int(elapsed)
            guard let bundle = activePlayerBundleID() else { return }
            let appName = bundle == "com.apple.Music" ? "Music" : "Spotify"
            let script = "tell application \"\(appName)\" to set player position to \(targetSec)"
            Task.detached { _ = Self.runOsascript(script) }
        }
    }

    public func launchMusicApp(bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: config)
    }

    public func isAppInstalled(bundleID: String) -> Bool {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) != nil
    }

    private func activePlayerBundleID() -> String? {
        let sources = runningPlayerSources()
        if isUsingRealPlayer, let active = sources.first(where: {
            $0.name == currentTrack.sourceApp || ($0 == .appleMusic && currentTrack.sourceApp == "Music")
        }) { return active.bundleID }
        return sources.first?.bundleID
    }

    private func runPlayerCommand(action: String) {
        guard let bundle = activePlayerBundleID() else { return }
        let appName = bundle == "com.apple.Music" ? "Music" : "Spotify"
        let script = "tell application \"\(appName)\" to \(action)"
        Task.detached { _ = Self.runOsascript(script) }
    }

    private func runningPlayerSources() -> [PlayerSource] {
        let running = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
        let allowed: [PlayerSource] = switch mediaSourcePreference {
        case .system: [.spotify, .appleMusic]
        case .spotify: [.spotify]
        case .appleMusic: [.appleMusic]
        }
        return allowed.filter { running.contains($0.bundleID) }
    }

    /// Reads the desktop player's current metadata. This does not sample audio,
    /// use Finch's demo track, or start the lyrics/artwork enrichment pipeline.
    func readForLauncher() async -> PlayerRead {
        let sources = runningPlayerSources()
        guard !sources.isEmpty else { return .noPlayer }
        let worker = Task.detached(priority: .userInitiated) {
            Self.selectPlayer(sources: sources) { Self.queryPlayer($0, includeArtworkURL: false) }
        }
        return await withTaskCancellationHandler {
            await worker.value
        } onCancel: {
            worker.cancel()
        }
    }

    public func pollExternalPlayers() {
        let sources = runningPlayerSources()
        guard !sources.isEmpty else {
            refreshTask?.cancel()
            refreshTask = nil
            isUsingRealPlayer = false
            if !demoModeEnabled {
                currentTrack = Self.emptyTrack
                artworkImage = nil
                isPlaying = false
                elapsed = 0
                isLoadingLyrics = false
            }
            return
        }

        guard refreshTask == nil else { return }
        let preference = mediaSourcePreference
        refreshTask = Task.detached { [weak self] in
            let t0 = ProcessInfo.processInfo.systemUptime
            let result = Self.selectPlayer(sources: sources) { Self.queryPlayer($0, includeArtworkURL: true) }
            let t1 = ProcessInfo.processInfo.systemUptime
            let queryLatency = max(0, t1 - t0)
            await MainActor.run {
                guard let self, !Task.isCancelled else { return }
                self.refreshTask = nil
                guard self.mediaSourcePreference == preference else {
                    self.pollExternalPlayers()
                    return
                }
                if case .track(let track) = result, self.runningPlayerSources().contains(track.source) {
                    let source = track.source == .spotify ? "Spotify" : "Music"
                    let (title, artist, album, playing, pos, dur) =
                        (track.title, track.artist, track.album, track.isPlaying, track.elapsed, track.duration)
                    let compensatedPos = playing ? (pos + queryLatency * 0.5) : pos
                    let trackID = "\(source)-\(title)-\(artist)"
                    let sameTrack = self.isUsingRealPlayer && self.currentTrack.id == trackID
                    self.isUsingRealPlayer = true
                    self.isPlaying = playing
                    self.lastTickUptime = ProcessInfo.processInfo.systemUptime

                    if sameTrack {
                        let drift = compensatedPos - self.elapsed
                        if !playing || abs(drift) > 1.35 {
                            self.elapsed = compensatedPos
                        } else if drift > 0.06 {
                            self.elapsed += drift * 0.45
                        } else if drift < -0.18 {
                            // Never snap backward across the current active line's start time during smooth playback
                            let lines = self.effectiveLyrics
                            let activeIdx = self.activeLyricIndex
                            let floorTime = lines.indices.contains(activeIdx) ? lines[activeIdx].time : 0
                            self.elapsed = max(floorTime, self.elapsed + drift * 0.35)
                        }
                        if abs(self.currentTrack.duration - dur) > 1.0 && dur > 0 {
                            self.currentTrack = TrackInfo(
                                id: trackID,
                                title: title,
                                artist: artist.isEmpty ? source : artist,
                                album: album,
                                duration: dur,
                                accentStartHex: self.currentTrack.accentStartHex,
                                accentEndHex: self.currentTrack.accentEndHex,
                                sourceApp: source,
                                lyrics: self.currentTrack.lyrics,
                                artworkURL: track.artworkURL ?? self.currentTrack.artworkURL
                            )
                        }
                    } else {
                        let cachedAccent = self.accentCache[trackID]
                        let newTrack = TrackInfo(
                            id: trackID,
                            title: title,
                            artist: artist.isEmpty ? source : artist,
                            album: album,
                            duration: max(dur, 1),
                            accentStartHex: cachedAccent?.0 ?? (source == "Spotify" ? "#1DB954" : "#FA243C"),
                            accentEndHex: cachedAccent?.1 ?? (source == "Spotify" ? "#0EA5E9" : "#7C3AED"),
                            sourceApp: source,
                            lyrics: [],
                            artworkURL: track.artworkURL
                        )
                        self.currentTrack = newTrack
                        self.elapsed = compensatedPos
                        self.hoveredLyricID = nil
                        self.artworkImage = self.artworkCache[trackID]
                        self.loadArtworkAndLyrics(for: newTrack)
                    }
                } else {
                    self.isUsingRealPlayer = false
                    self.isPlaying = self.demoModeEnabled ? self.isPlaying : false
                    if self.demoModeEnabled {
                        self.currentTrack = self.demoTracks[self.demoTrackIndex]
                    } else {
                        self.currentTrack = Self.emptyTrack
                        self.artworkImage = nil
                        self.elapsed = 0
                        self.isLoadingLyrics = false
                    }
                }
            }
        }
    }

    private func loadArtworkAndLyrics(for track: TrackInfo) {
        metadataTask?.cancel()
        isLoadingLyrics = true
        let expectedID = track.id

        metadataTask = Task.detached { [weak self] in
            // 1. Fetch artwork if not cached
            let cachedArt = await MainActor.run { self?.artworkCache[expectedID] }
            if cachedArt == nil {
                if let artData = await Self.fetchArtworkData(for: track),
                   let image = NSImage(data: artData) {
                    let extracted = Self.extractAccentColors(from: image)
                    await MainActor.run {
                        guard let self else { return }
                        self.artworkCache[expectedID] = image
                        if let extracted {
                            self.accentCache[expectedID] = extracted
                        }
                        if self.currentTrack.id == expectedID {
                            self.artworkImage = image
                            if let extracted {
                                self.currentTrack = TrackInfo(
                                    id: self.currentTrack.id,
                                    title: self.currentTrack.title,
                                    artist: self.currentTrack.artist,
                                    album: self.currentTrack.album,
                                    duration: self.currentTrack.duration,
                                    accentStartHex: extracted.startHex,
                                    accentEndHex: extracted.endHex,
                                    sourceApp: self.currentTrack.sourceApp,
                                    lyrics: self.currentTrack.lyrics,
                                    artworkURL: self.currentTrack.artworkURL
                                )
                            }
                        }
                    }
                }
            }

            // 2. Fetch synced lyrics from local disk cache or LRCLIB
            let lyrics = await Self.fetchLyrics(for: track)
            await MainActor.run {
                guard let self, self.currentTrack.id == expectedID else { return }
                self.isLoadingLyrics = false
                if !lyrics.isEmpty {
                    let current = self.currentTrack
                    self.currentTrack = TrackInfo(
                        id: current.id,
                        title: current.title,
                        artist: current.artist,
                        album: current.album,
                        duration: current.duration,
                        accentStartHex: current.accentStartHex,
                        accentEndHex: current.accentEndHex,
                        sourceApp: current.sourceApp,
                        lyrics: lyrics,
                        artworkURL: current.artworkURL
                    )
                }
            }
        }
    }

    private nonisolated static func extractAccentColors(from image: NSImage) -> (startHex: String, endHex: String)? {
        guard let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff) else { return nil }
        let sampleW = 12
        let sampleH = 12
        guard let target = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: sampleW,
            pixelsHigh: sampleH,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return nil }

        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: target) {
            NSGraphicsContext.current = ctx
            bitmap.draw(in: NSRect(x: 0, y: 0, width: sampleW, height: sampleH))
        }
        NSGraphicsContext.restoreGraphicsState()

        var candidates: [(color: NSColor, score: CGFloat)] = []
        for y in 0..<sampleH {
            for x in 0..<sampleW {
                guard let c = target.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
                let h = c.hueComponent
                let s = c.saturationComponent
                let b = c.brightnessComponent
                let score = s * (1.0 - abs(b - 0.58))
                if score > 0.08 && b > 0.14 && b < 0.96 {
                    let tuned = NSColor(
                        hue: h,
                        saturation: min(0.88, max(0.38, s * 1.15)),
                        brightness: min(0.92, max(0.45, b * 1.1)),
                        alpha: 1.0
                    )
                    candidates.append((tuned, score))
                }
            }
        }
        guard !candidates.isEmpty else { return nil }
        candidates.sort { $0.score > $1.score }
        let primary = candidates[0].color
        let secondary = candidates.first(where: { c in
            let dh = abs(c.color.hueComponent - primary.hueComponent)
            return min(dh, 1.0 - dh) > 0.09
        })?.color ?? candidates[min(candidates.count - 1, candidates.count / 2)].color

        func toHex(_ c: NSColor) -> String {
            let r = Int((c.redComponent * 255).rounded())
            let g = Int((c.greenComponent * 255).rounded())
            let b = Int((c.blueComponent * 255).rounded())
            return String(format: "#%02X%02X%02X", max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)))
        }
        return (toHex(primary), toHex(secondary))
    }

    private nonisolated static func fetchArtworkData(for track: TrackInfo) async -> Data? {
        let session = URLSession.shared
        if let urlStr = track.artworkURL, let url = URL(string: urlStr) {
            var req = URLRequest(url: url, timeoutInterval: 5.0)
            req.cachePolicy = .returnCacheDataElseLoad
            if let (data, resp) = try? await session.data(for: req),
               (resp as? HTTPURLResponse)?.statusCode == 200,
               !data.isEmpty {
                return data
            }
        }

        // Fallback to iTunes Search API for Apple Music or tracks without artwork URL
        var comps = URLComponents(string: "https://itunes.apple.com/search")
        comps?.queryItems = [
            URLQueryItem(name: "term", value: "\(track.title) \(track.artist)"),
            URLQueryItem(name: "entity", value: "song"),
            URLQueryItem(name: "limit", value: "1")
        ]
        guard let searchURL = comps?.url,
              let (data, resp) = try? await session.data(for: URLRequest(url: searchURL, timeoutInterval: 5.0)),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let results = json["results"] as? [[String: Any]],
              let first = results.first,
              let art100 = first["artworkUrl100"] as? String else {
            return nil
        }
        let art300 = art100.replacingOccurrences(of: "100x100bb", with: "300x300bb")
        guard let imgURL = URL(string: art300),
              let (imgData, imgResp) = try? await session.data(for: URLRequest(url: imgURL, timeoutInterval: 5.0)),
              (imgResp as? HTTPURLResponse)?.statusCode == 200 else {
            return nil
        }
        return imgData
    }

    private nonisolated static func lyricsCacheURL(for trackID: String) -> URL? {
        guard let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        let dir = caches.appendingPathComponent("Finch/Lyrics", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let allowed = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-_"))
        let sanitized = trackID.unicodeScalars.map { allowed.contains($0) ? Character($0) : "_" }
        let key = String(sanitized.prefix(80))
        let hash = abs(trackID.hashValue)
        return dir.appendingPathComponent("\(key)-\(hash).lrc")
    }

    private nonisolated static func fetchLyrics(for track: TrackInfo) async -> [LyricLine] {
        let cacheURL = lyricsCacheURL(for: track.id)
        if let cacheURL, let cached = try? String(contentsOf: cacheURL, encoding: .utf8), !cached.isEmpty {
            let parsed = LyricsParser.parse(lrc: cached)
            if !parsed.isEmpty {
                return parsed
            }
        }

        let session = URLSession.shared
        // Primary: exact lookup /api/get
        var getComps = URLComponents(string: "https://lrclib.net/api/get")
        getComps?.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist)
        ]
        if let getURL = getComps?.url {
            var req = URLRequest(url: getURL, timeoutInterval: 5.0)
            req.setValue("Finch/1.0 (macOS Dynamic Island)", forHTTPHeaderField: "User-Agent")
            if let (data, resp) = try? await session.data(for: req),
               (resp as? HTTPURLResponse)?.statusCode == 200 {
                let parsed = parseLRCLIBResponse(data, targetDuration: track.duration)
                if !parsed.lines.isEmpty {
                    if let lrc = parsed.lrcToCache, let cacheURL {
                        try? lrc.write(to: cacheURL, atomically: true, encoding: .utf8)
                    }
                    return parsed.lines
                }
            }
        }

        // Fallback: fuzzy search /api/search
        var searchComps = URLComponents(string: "https://lrclib.net/api/search")
        searchComps?.queryItems = [
            URLQueryItem(name: "track_name", value: track.title),
            URLQueryItem(name: "artist_name", value: track.artist)
        ]
        if let searchURL = searchComps?.url {
            var req = URLRequest(url: searchURL, timeoutInterval: 5.0)
            req.setValue("Finch/1.0 (macOS Dynamic Island)", forHTTPHeaderField: "User-Agent")
            if let (data, resp) = try? await session.data(for: req),
               (resp as? HTTPURLResponse)?.statusCode == 200 {
                let parsed = parseLRCLIBResponse(data, targetDuration: track.duration)
                if !parsed.lines.isEmpty {
                    if let lrc = parsed.lrcToCache, let cacheURL {
                        try? lrc.write(to: cacheURL, atomically: true, encoding: .utf8)
                    }
                    return parsed.lines
                }
            }
        }

        return []
    }

    public nonisolated static func parseLRCLIBResponse(
        _ data: Data,
        targetDuration: TimeInterval
    ) -> (lrcToCache: String?, lines: [LyricLine]) {
        guard let obj = try? JSONSerialization.jsonObject(with: data) else {
            return (nil, [])
        }

        let candidates: [[String: Any]]
        if let single = obj as? [String: Any] {
            candidates = [single]
        } else if let array = obj as? [[String: Any]] {
            candidates = array
        } else {
            return (nil, [])
        }

        // Prefer entries with syncedLyrics whose duration matches closest
        let withSynced = candidates.filter {
            guard let s = $0["syncedLyrics"] as? String else { return false }
            return !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        if let best = withSynced.min(by: { lhs, rhs in
            let dL = abs((lhs["duration"] as? Double ?? targetDuration) - targetDuration)
            let dR = abs((rhs["duration"] as? Double ?? targetDuration) - targetDuration)
            return dL < dR
        }), let lrc = best["syncedLyrics"] as? String {
            let parsed = LyricsParser.parse(lrc: lrc)
            if !parsed.isEmpty {
                return (lrc, parsed)
            }
        }

        // Fallback to plainLyrics spread evenly across track duration
        if let plainEntry = candidates.first(where: {
            guard let p = $0["plainLyrics"] as? String else { return false }
            return !p.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }), let plain = plainEntry["plainLyrics"] as? String {
            let rows = plain.components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespaces) }
                .filter { !$0.isEmpty }
            guard !rows.isEmpty else { return (nil, []) }
            let dur = max(targetDuration, 60.0)
            let step = dur / Double(rows.count)
            let lines = rows.enumerated().map { LyricLine(id: $0.offset, time: Double($0.offset) * step, text: $0.element) }
            return (nil, lines)
        }

        return (nil, [])
    }

    nonisolated static func selectPlayer(sources: [PlayerSource], read: (PlayerSource) -> PlayerRead) -> PlayerRead {
        var paused: PlayerTrack?
        var denied = false
        var unreadable = false
        for source in sources {
            guard !Task.isCancelled else { return .unavailable }
            switch read(source) {
            case .track(let track):
                if track.isPlaying { return .track(track) }
                if paused == nil { paused = track }
            case .permissionDenied: denied = true
            case .unavailable: unreadable = true
            case .idle, .noPlayer: break
            }
        }
        if let paused { return .track(paused) }
        if denied { return .permissionDenied }
        return unreadable ? .unavailable : .idle
    }

    private nonisolated static func queryPlayer(_ source: PlayerSource, includeArtworkURL: Bool) -> PlayerRead {
        let readArtwork = includeArtworkURL && source == .spotify ? """
            try
                set tArt to artwork url of current track
            end try
            """ : ""
        let script = """
        if application id "\(source.bundleID)" is not running then return ""
        try
            with timeout of 3 seconds
                tell application id "\(source.bundleID)"
                    set stateNow to player state
                    if stateNow is stopped then return ""
                    set tName to name of current track
                    set tArtist to ""
                    set tAlbum to ""
                    set tPos to 0
                    set tDur to 0
                    set tArt to ""
                    try
                        set tArtist to artist of current track
                    end try
                    try
                        set tAlbum to album of current track
                    end try
                    try
                        set tPos to player position
                    end try
                    try
                        set tDur to duration of current track
                    end try
                    \(readArtwork)
                    set pState to (stateNow is playing)
                    return tName & "|||" & tArtist & "|||" & tAlbum & "|||" & (pState as string) & "|||" & (tPos as string) & "|||" & (tDur as string) & "|||" & tArt
                end tell
            end timeout
        on error errorMessage number errorNumber
            if errorNumber is -1743 then return "FINCH_AUTOMATION_DENIED"
            error errorMessage number errorNumber
        end try
        """
        return parsePlayerRead(runOsascript(script), source: source)
    }

    nonisolated static func parsePlayerRead(_ output: String?, source: PlayerSource) -> PlayerRead {
        guard let output else { return .unavailable }
        if output.isEmpty { return .idle }
        if output == "FINCH_AUTOMATION_DENIED" { return .permissionDenied }
        let parts = output.components(separatedBy: "|||")
        guard parts.count == 7, parts[3] == "true" || parts[3] == "false" else { return .unavailable }
        let title = parts[0].trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return .idle }
        func number(_ text: String) -> Double {
            guard let value = Double(text.replacingOccurrences(of: ",", with: ".")), value.isFinite else { return 0 }
            return max(0, value)
        }
        let duration = number(parts[5]) / (source == .spotify ? 1000 : 1)
        return .track(PlayerTrack(
            source: source, title: title, artist: parts[1], album: parts[2],
            isPlaying: parts[3] == "true", elapsed: number(parts[4]), duration: duration,
            artworkURL: parts[6].isEmpty ? nil : parts[6]
        ))
    }

    private nonisolated static func runOsascript(_ script: String) -> String? {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        process.arguments = ["-e", script]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { return nil }
            return String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
        } catch {
            return nil
        }
    }

    private static func formatTime(_ seconds: TimeInterval) -> String {
        let s = max(0, Int(seconds.rounded()))
        return String(format: "%d:%02d", s / 60, s % 60)
    }

    private static let emptyTrack = TrackInfo(
        id: "none",
        title: "暂无播放",
        artist: "打开 Spotify 或 Apple Music",
        album: "",
        duration: 0,
        accentStartHex: "#64748B",
        accentEndHex: "#334155",
        sourceApp: "",
        lyrics: []
    )

    private static func buildDemoTracks() -> [TrackInfo] {
        [
            TrackInfo(
                id: "demo-1",
                title: "PROLED Midnight",
                artist: "Finch Radio · 深夜流光",
                album: "Dynamic Island Sessions",
                duration: 214,
                accentStartHex: "#8B5CF6",
                accentEndHex: "#EC4899",
                sourceApp: "Apple Music",
                lyrics: LyricsParser.parse(lrc: """
                [00:00.00] 屏幕点亮的那一刻，黑夜化作液态玻璃
                [00:12.00] Light bends softly across the floating glass
                [00:24.00] 指尖轻触灵动岛，旋律在镜头两侧流淌
                [00:38.00] Every note floats just beneath the bezel
                [00:52.00] 一百二十赫兹的呼吸，和心跳同频起伏
                [01:10.00] Midnight echoes inside a 59-point pill
                """)
            )
        ]
    }
}
