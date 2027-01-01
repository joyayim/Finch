import Testing
@testable import FinchKit

@Suite("Launcher now playing query routing")
struct LauncherNowPlayingQueryRoutingTests {
    @Test("Identification questions ask for local playback metadata", arguments: [
        "我正在听什么歌",
        "我现在听的是哪首歌？",
        "我正在聽什麼歌？",
        "現在播放的是哪一首歌",
        "正在放的是什么音乐",
        "请问我正在听的这首歌叫什么名字？",
        "告诉我现在播放的歌名是什么",
        "电脑上正在播放什么歌",
        "我电脑现在播放的是哪首歌",
        "What song am I listening to?",
        "What's playing on my Mac right now?",
        "What’s the name of the song I’m listening to?",
        "What track is currently playing?",
        "Could you tell me what song is playing?",
        "Show me the current track",
        "今聴いている曲は何ですか？",
        "今このMacで再生している曲の名前を教えてください",
        "今何の曲が流れていますか？",
    ])
    func currentTrack(_ query: String) {
        #expect(LauncherNowPlayingQueryRouting.intent(for: query) == .identify)
    }

    @Test("Explanations use the current track as context", arguments: [
        "我听的歌创作背景是什么",
        "请问我正在听的这首歌的创作背景是什么？",
        "介绍一下现在播放的歌的创作背景",
        "這首歌背後的故事是什麼？",
        "What’s the background of the song I am listening to?",
        "Could you tell me the story behind this song?",
        "What inspired the track that's playing now?",
        "今聴いている曲の制作背景を教えてください",
    ])
    func explainCurrentTrack(_ query: String) {
        #expect(LauncherNowPlayingQueryRouting.intent(for: query) == .explain)
    }

    @Test("Recommendations, identifying supplied audio or lyrics, and playback commands use other paths", arguments: [
        "",
        "我现在该听什么歌",
        "我听什么歌",
        "我想听什么歌都可以，推荐一下",
        "根据这句歌词猜我正在听什么歌",
        "我正在听什么歌？然后帮我切下一首",
        "为什么我正在听的歌这么安静",
        "我昨天听的歌创作背景是什么",
        "《晴天》的创作背景是什么",
        "我听的歌创作背景是什么？然后帮我切下一首",
        "What is the story behind the song I was listening to yesterday?",
        "帮我暂停现在播放的歌",
        "如何知道电脑正在播放什么歌？",
        "What song should I listen to?",
        "What song am I listening to? Here are the lyrics: la la la.",
        "What song is this recording?",
        "Can you identify what song I am humming?",
        "How can I find the current track?",
        "Play the current song",
        "'What song am I listening to?'",
        "今おすすめの曲はありますか？",
        "今流れている曲を止めてください",
    ])
    func otherQueries(_ query: String) {
        #expect(!LauncherNowPlayingQueryRouting.matches(query))
    }
}
