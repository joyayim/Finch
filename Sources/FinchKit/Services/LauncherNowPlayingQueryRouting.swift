import Foundation

enum LauncherNowPlayingQueryRouting {
    enum Intent: Equatable {
        case identify
        case explain
    }

    /// Use the on-device player for questions about the current track.
    /// Quoted lyrics, song suggestions, and playback commands have separate intents.
    static func matches(_ query: String) -> Bool {
        intent(for: query) != nil
    }

    static func intent(for query: String) -> Intent? {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, query.count <= 256,
              !query.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }
        let normalized = query.folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
        let words = normalized.split(whereSeparator: \.isWhitespace)
        let spaced = words.joined(separator: " ")
        let compact = words.joined()
        if matches(english, in: spaced) || matches(eastAsian, in: compact) { return .identify }
        if matches(englishExplanation, in: spaced) || matches(eastAsianExplanation, in: compact) { return .explain }
        return nil
    }

    private static func matches(_ expressions: [NSRegularExpression], in text: String) -> Bool {
        let range = NSRange(text.startIndex..., in: text)
        return expressions.contains { $0.firstMatch(in: text, range: range) != nil }
    }

    private static let eastAsian: [NSRegularExpression] = {
        let polite = #"(?:finch[,:、])?(?:请问|請問|告诉我|告訴我|帮我查一下|幫我查一下|帮我看看|幫我看看)?"#
        let current = #"(?:现在|現在|目前|此刻)"#
        let what = #"(?:什么(?:歌(?:曲)?|音乐)|什麼(?:歌(?:曲)?|音樂)|哪(?:一)?(?:首|支)(?:歌(?:曲)?|音乐|音樂|曲子))"#
        let progressive = #"(?:正在|在|正)"#
        let listening = "我(?:" + current + "(?:" + progressive + ")?|" + progressive + #")[听聽][著着]?"#
        let computer = #"(?:(?:我(?:的)?|这台|這台)?(?:mac|电脑|電腦)(?:上|里|裡)?)?"#
        let playing = "(?:" + current + computer + "(?:" + progressive + ")?|" + computer + "(?:" + current + "(?:" + progressive + ")?|" + progressive + "))(?:播放|播|放)"
        let japaneseDevice = #"(?:(?:この|私の)?(?:mac|パソコン|pc)で)?"#
        let japanesePlaying = #"今(?:現在)?"# + japaneseDevice + #"(?:流れて|再生されて|再生して|聴いて|聞いて)いる(?:音楽|曲|楽曲)"#
        return compile([
            polite + "(?:" + listening + "|" + playing + #")的?(?:是)?"# + what + #"(?:呢|啊|呀|吗|嗎)?"#,
            polite + "(?:" + listening + "|" + playing + #")的?(?:这|這)?(?:首)?(?:歌(?:曲)?|音乐|音樂|曲子)(?:叫(?:做)?(?:什么|什麼)(?:名字)?|(?:的)?(?:歌名|曲名)(?:是)?(?:什么|什麼)|(?:是)?谁唱的|(?:是)?誰唱的|(?:是)?什么歌|(?:是)?什麼歌)(?:呢|啊|呀)?"#,
            polite + "(?:" + listening + "|" + playing + #")的?(?:歌名|曲名)(?:是)?(?:什么|什麼)(?:呢|啊|呀)?"#,
            polite + current + #"(?:正在|正|在)?[听聽]的?(?:是)?"# + what + #"(?:呢|啊|呀)?"#,
            japanesePlaying + #"(?:は)?(?:何|なに|なん)(?:という曲|の曲)?(?:ですか|なの|です|か)?"#,
            japanesePlaying + #"の(?:名前|曲名|タイトル)(?:は(?:何|なに)(?:ですか)?|を教えて(?:ください|下さい)?)"#,
            #"今"# + japaneseDevice + #"(?:何|なに|なん)の曲(?:が|を)(?:流れて|再生されて|再生して|聴いて|聞いて)い(?:る(?:の)?|ますか)"#,
        ])
    }()

    private static let english: [NSRegularExpression] = {
        let ask = #"(?:finch[:,] *)?(?:(?:can|could|would) you (?:please )?(?:tell|show) me )?(?:please )?"#
        let whatIs = #"(?:what['’]s|what is)"#
        let song = #"(?:song|track|music|tune)"#
        let currently = #"(?:(?:right )?now|currently|at the moment)"#
        let device = #"(?:on (?:my|this|the) (?:mac|computer|device))"#
        let whereAndWhen = "(?: " + device + ")?(?: " + currently + ")?"
        let playing = #"(?:(?:currently )?playing|(?:currently )?being played)"#
        let listening = #"(?:am i (?:currently )?listening to|(?:i['’]m|i am) (?:currently )?listening to)"#
        return compile([
            ask + "(?:what|which) " + song + " (?:(?:is )?" + playing + "|" + listening + ")" + whereAndWhen,
            ask + whatIs + " " + playing + whereAndWhen,
            ask + whatIs + #" (?:the )?(?:name|title) of (?:the|this) "# + song + " (?:" + playing + "|" + listening + ")" + whereAndWhen,
            ask + #"(?:who['’]s|who is) (?:singing|performing) (?:the |this )?"# + song + " " + playing + whereAndWhen,
            #"(?:(?:please )?(?:tell|show) me )(?:(?:the )?(?:(?:currently |now )?playing (?:song|track)|current (?:song|track)|now playing))"# + whereAndWhen,
        ])
    }()

    private static let eastAsianExplanation: [NSRegularExpression] = {
        let polite = #"(?:finch[,:、])?(?:请问|請問|告诉我|告訴我|帮我查一下|幫我查一下|帮我看看|幫我看看)?"#
        let lead = #"(?:介绍(?:一下)?|介紹(?:一下)?|讲讲|講講|说说|說說)"#
        let track = #"(?:我(?:现在|現在|此刻|目前)?(?:正在|正|在)?[听聽][着著]?的(?:(?:这|這|那)?首)?(?:歌(?:曲)?|音乐|音樂|曲子)|(?:(?:现在|現在|目前|此刻)(?:正在|正|在)?|(?:正在|正|在))(?:播放|播|放)的(?:(?:这|這|那)?首)?(?:歌(?:曲)?|音乐|音樂|曲子)|(?:这|這)首(?:歌(?:曲)?|音乐|音樂|曲子))"#
        let topic = #"(?:创作背景|創作背景|创作故事|創作故事|创作灵感|創作靈感|创作过程|創作過程|创作来历|創作來歷|由来|由來|背景故事|背后的故事|背後的故事|创作历史|創作歷史|背景|含义|含義|寓意)"#
        let japaneseTrack = #"(?:この(?:曲|楽曲)|今(?:(?:この|私の)?(?:mac|パソコン|pc)で)?(?:流れて|再生されて|再生して|聴いて|聞いて)いる(?:音楽|曲|楽曲))"#
        return compile([
            polite + lead + track + "的?" + topic,
            polite + track + "的?" + topic + #"(?:(?:究竟)?(?:是)?(?:什么|什麼)(?:呢|啊|呀)?|(?:是什么样的|是什麼樣的)|(?:是)?怎样的|(?:是)?怎樣的|呢)?"#,
            japaneseTrack + #"の(?:制作背景|創作背景|作曲の背景|由来|意味|背景|制作秘話)(?:を教えて(?:ください|下さい)?|は(?:何|なに)(?:ですか)?|は|とは)?"#,
        ])
    }()

    private static let englishExplanation: [NSRegularExpression] = {
        let ask = #"(?:finch[:,] *)?(?:(?:can|could|would) you (?:please )?)?(?:please )?"#
        let whatIs = #"(?:what['’]s|what is)"#
        let topic = #"(?:story|backstory|creation story|background|history|meaning|inspiration)"#
        let track = #"(?:this (?:song|track)|the (?:current|currently playing) (?:song|track)|the (?:song|track) (?:(?:i['’]m|i am) (?:currently )?listening to|(?:that is |that['’]s |is )?(?:currently )?playing)(?: (?:right )?now)?)"#
        let subject = "(?:the )?" + topic + " (?:behind|of|for) " + track
        return compile([
            ask + whatIs + " " + subject,
            ask + #"(?:(?:tell|show) me|explain|describe) (?:about )?"# + subject,
            ask + #"(?:tell me about|explain) "# + track,
            ask + "what inspired " + track,
            ask + "what (?:does|is) " + track + " (?:mean|about)",
        ])
    }()

    private static func compile(_ patterns: [String]) -> [NSRegularExpression] {
        // All expressions are fixed strings.
        patterns.map { try! NSRegularExpression(pattern: #"\A"# + $0 + #"[?？!！。.]*\z"#) }
    }
}
