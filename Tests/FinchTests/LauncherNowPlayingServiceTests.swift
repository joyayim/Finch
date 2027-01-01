import Testing
@testable import FinchKit

@Suite("Launcher now playing metadata")
struct LauncherNowPlayingServiceTests {
    @Test("The active player wins over a paused player's track")
    func activePlayerWins() {
        let paused = NowPlayingService.parsePlayerRead(
            "Paused|||Player A|||Album A|||false|||18|||208000|||", source: .spotify
        )
        let playing = NowPlayingService.parsePlayerRead(
            "Active|||Player B|||Album B|||true|||42|||220|||", source: .appleMusic
        )
        let result = NowPlayingService.selectPlayer(sources: [.spotify, .appleMusic]) {
            $0 == .spotify ? paused : playing
        }
        guard case .track(let track) = result else {
            Issue.record("Expected an active track")
            return
        }
        #expect(track.title == "Active")
        #expect(track.source == .appleMusic)
        #expect(track.isPlaying)
    }

    @Test("A paused track retains its metadata and Spotify's milliseconds are converted to seconds")
    func pausedTrack() {
        let paused = NowPlayingService.parsePlayerRead(
            "A track|||An artist|||An album|||false|||12,5|||203000|||", source: .spotify
        )
        let result = NowPlayingService.selectPlayer(sources: [.spotify, .appleMusic]) {
            $0 == .spotify ? paused : .idle
        }
        guard case .track(let track) = result else {
            Issue.record("Expected the paused track")
            return
        }
        #expect(track.title == "A track")
        #expect(track.artist == "An artist")
        #expect(track.album == "An album")
        #expect(!track.isPlaying)
        #expect(track.elapsed == 12.5)
        #expect(track.duration == 203)
        #expect(track.artworkURL == nil)
    }

    @Test("No track, denied Automation, and an unavailable response are distinguished")
    func nonTrackResults() {
        #expect(NowPlayingService.parsePlayerRead("", source: .appleMusic) == .idle)
        #expect(NowPlayingService.parsePlayerRead("FINCH_AUTOMATION_DENIED", source: .spotify) == .permissionDenied)
        #expect(NowPlayingService.parsePlayerRead(nil, source: .spotify) == .unavailable)
        #expect(NowPlayingService.parsePlayerRead("broken metadata", source: .spotify) == .unavailable)
        #expect(NowPlayingService.selectPlayer(sources: [.spotify, .appleMusic]) {
            $0 == .spotify ? .unavailable : .permissionDenied
        } == .permissionDenied)
    }
}
