import Foundation

/// Plans and reviews Desktop tasks without speaking to a model.
enum FinchDesktopAgent {
    static let maximumSelectedSources = 5
    static let maximumContextCharacters = 20_000
    private static let maximumPaths = 12
    private static let maximumCharactersPerSource = 12_000

    enum Mode: Equatable, Sendable { case browse, analyze }

    struct Request: Equatable, Sendable {
        let question: String
        let mode: Mode
        let folder: String?
        let matching: String?
        let relativePaths: [String]

        func refined(folder: String?, matching: String?) -> Request {
            // A new scope can find alternatives to renamed or moved files.
            .init(
                question: question, mode: mode,
                folder: folder.flatMap(FinchDesktopAgent.nonempty),
                matching: matching.flatMap(FinchDesktopAgent.nonempty),
                relativePaths: []
            )
        }
    }

    struct Source: Identifiable, Hashable, Sendable {
        fileprivate let candidate: FinchDesktopFileAccess.Candidate
        var id: String { relativePath }
        var relativePath: String { candidate.relativePath }
        var name: String { candidate.name }
        var size: Int64 { candidate.size }
        var format: FinchDesktopFileAccess.Format { candidate.format }
        var modifiedAt: Date { candidate.modifiedAt }

        func hash(into hasher: inout Hasher) { hasher.combine(id) }
    }

    struct Discovery: Sendable {
        let request: Request
        let sources: [Source]
        let folders: [String]
        let isPartial: Bool
        let missingPaths: [String]
        fileprivate let desktop: URL
    }

    struct Excerpt: Identifiable, Sendable {
        let id: String
        let source: Source
        let sections: [FinchDesktopFileAccess.Section]
        let isTruncated: Bool
    }

    struct Unavailable: Identifiable, Sendable {
        let source: Source
        let failure: FinchDesktopFileAccess.Failure
        var id: Source.ID { source.id }
    }

    struct Review: Sendable {
        let request: Request
        let excerpts: [Excerpt]
        let unavailable: [Unavailable]
        let isPartial: Bool
    }

    enum Failure: Error, Equatable, Sendable {
        case noSelection, tooManySources, invalidSelection
    }

    /// An ambiguous local request should stay out of automatic AI answers, too.
    static func hasDesktopScope(_ query: String) -> Bool {
        guard query.utf8.count <= LauncherAIClient.maximumQuestionBytes else { return false }
        let range = whole(query)
        guard desktopScope.firstMatch(in: query, range: range) != nil else { return false }
        return unrelatedDesktop.firstMatch(in: query, range: range) == nil ||
            localFileWords.firstMatch(in: query, range: range) != nil || !explicitPaths(in: query).isEmpty
    }

    static func request(for query: String, explicitlyScoped: Bool = false) -> Request? {
        guard query.utf8.count <= LauncherAIClient.maximumQuestionBytes else { return nil }
        guard let input = nonempty(query) else {
            return explicitlyScoped ? .init(question: "", mode: .browse, folder: nil, matching: nil, relativePaths: []) : nil
        }
        guard !input.unicodeScalars.contains(where: {
                  CharacterSet.controlCharacters.contains($0) && !"\n\r\t".unicodeScalars.contains($0)
              }),
              explicitlyScoped || hasDesktopScope(input) else { return nil }

        var paths = explicitPaths(in: input)
        // Preserve the existing shortcut for an unquoted filename with spaces.
        if let name = LauncherDesktopDocumentService.intent(for: input),
           paths.isEmpty || (paths.count == 1 && name.hasSuffix(" " + paths[0])) {
            paths = [name]
        }

        let mode: Mode
        if browseCommand.firstMatch(in: input, range: whole(input)) != nil ||
            ["desktop", "桌面", "デスクトップ"].contains(input.lowercased()) {
            mode = .browse
        } else if analysisWords.firstMatch(in: input, range: whole(input)) != nil {
            mode = .analyze
        } else if browseWords.firstMatch(in: input, range: whole(input)) != nil {
            mode = .browse
        } else if explicitlyScoped {
            mode = .analyze
        } else {
            return nil
        }
        let folder = capture(folderQualifier, in: input).map(stripDesktopPrefix).flatMap(nonempty)
        let filter = capture(nameQualifier, in: input)
            ?? capture(naturalNameFilter, in: input)
            ?? (mode == .browse && paths.isEmpty ? capture(browseFilter, in: input) : nil)
        return .init(question: input, mode: mode, folder: folder, matching: filter, relativePaths: paths)
    }

    static func discover(_ request: Request, desktop: URL) async throws -> Discovery {
        let desktop = desktop.standardizedFileURL
        if request.relativePaths.isEmpty {
            let found = try await FinchDesktopFileAccess.discover(
                desktop: desktop, folder: request.folder, matching: request.matching
            )
            return .init(
                request: request, sources: found.files.map(Source.init), folders: found.folders,
                isPartial: found.isLimited, missingPaths: [], desktop: desktop
            )
        }

        var sources: [Source] = []
        var missingPaths: [String] = []
        for rawPath in request.relativePaths.prefix(maximumPaths) {
            try Task.checkCancellation()
            let path = request.folder.map {
                rawPath.hasPrefix($0 + "/") ? rawPath : $0 + "/" + rawPath
            } ?? rawPath
            do {
                let candidate = try await FinchDesktopFileAccess.locate(path, desktop: desktop)
                if !sources.contains(where: { $0.id == candidate.relativePath }) {
                    sources.append(.init(candidate: candidate))
                }
            } catch let error as FinchDesktopFileAccess.Failure {
                try Task.checkCancellation()
                if error == .accessDenied { throw error }
                missingPaths.append(path)
            }
        }
        try Task.checkCancellation()
        return .init(
            request: request, sources: sources, folders: [],
            isPartial: !missingPaths.isEmpty || request.relativePaths.count > maximumPaths,
            missingPaths: missingPaths, desktop: desktop
        )
    }

    static func prepare(_ selected: [Source], from discovery: Discovery, desktop: URL) async throws -> Review {
        guard !selected.isEmpty else { throw Failure.noSelection }
        guard selected.count <= maximumSelectedSources else { throw Failure.tooManySources }
        let ids = Set(selected.map(\.id))
        guard ids.count == selected.count, desktop.standardizedFileURL == discovery.desktop,
              selected.allSatisfy(discovery.sources.contains) else { throw Failure.invalidSelection }

        // Discovery order keeps citations stable regardless of click order.
        let ordered = discovery.sources.filter { ids.contains($0.id) }
        var remaining = maximumContextCharacters
        var excerpts: [Excerpt] = []
        var unavailable: [Unavailable] = []
        for (index, source) in ordered.enumerated() {
            try Task.checkCancellation()
            let budget = min(maximumCharactersPerSource, remaining / (ordered.count - index))
            do {
                let file = try await FinchDesktopFileAccess.read(source.candidate, desktop: discovery.desktop, maxCharacters: budget)
                remaining -= file.sections.reduce(0) { $0 + $1.text.unicodeScalars.count }
                excerpts.append(.init(
                    id: "S\(excerpts.count + 1)", source: source,
                    sections: file.sections, isTruncated: file.isTruncated
                ))
            } catch let failure as FinchDesktopFileAccess.Failure {
                try Task.checkCancellation()
                unavailable.append(.init(source: source, failure: failure))
            }
        }
        try Task.checkCancellation()
        return .init(
            request: discovery.request, excerpts: excerpts, unavailable: unavailable,
            isPartial: discovery.isPartial || !unavailable.isEmpty || excerpts.contains(where: \.isTruncated)
        )
    }

    private static func nonempty(_ text: String) -> String? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func whole(_ text: String) -> NSRange {
        NSRange(text.startIndex..., in: text)
    }

    private static func capture(_ pattern: NSRegularExpression, in text: String) -> String? {
        guard let result = pattern.firstMatch(in: text, range: whole(text)),
              let range = Range(result.range(at: 1), in: text) else { return nil }
        return nonempty(unquote(String(text[range])))
    }

    private static func explicitPaths(in input: String) -> [String] {
        let references = quoted.matches(in: input, range: whole(input))
        let bare = barePath.matches(in: input, range: whole(input))
            .filter { match in !references.contains { NSIntersectionRange(match.range, $0.range).length > 0 } }
        var seen: Set<String> = []
        return (references + bare).sorted { $0.range.location < $1.range.location }.compactMap { match in
            guard let range = Range(match.range, in: input) else { return nil }
            let name = stripDesktopPrefix(unquote(String(input[range])))
            guard FinchDesktopFileAccess.supports(relativePath: name), seen.insert(name).inserted else { return nil }
            return name
        }
    }

    private static func unquote(_ input: String) -> String {
        let pairs: [Character: Character] = [
            "\"": "\"", "'": "'", "`": "`", "“": "”", "‘": "’", "「": "」", "『": "』", "《": "》"
        ]
        guard let first = input.first, let close = pairs[first], input.last == close, input.count >= 2 else {
            return input
        }
        return String(input.dropFirst().dropLast())
    }

    private static func stripDesktopPrefix(_ value: String) -> String {
        for prefix in ["~/Desktop/", "Desktop/", "桌面/", "デスクトップ/"] where value.lowercased().hasPrefix(prefix.lowercased()) {
            return String(value.dropFirst(prefix.count))
        }
        let range = whole(value)
        if let prefix = cjkBarePrefix.firstMatch(in: value, range: range),
           let span = Range(prefix.range, in: value) {
            return String(value[span.upperBound...])
        }
        return value
    }

    private static func regex(_ pattern: String) -> NSRegularExpression {
        try! NSRegularExpression(pattern: pattern)
    }

    private static let desktopScope = regex(#"(?i)\bdesktop\b|桌面|デスクトップ"#)
    private static let unrelatedDesktop = regex(#"""
        (?ix)
        \b(?:remote\s+desktop|desktop\s+(?:app(?:lication)?s?|wallpapers?|environment|computer))\b
        | 远程桌面 | 遠端桌面 | 桌面(?:应用|應用|壁纸|壁紙) | リモートデスクトップ | デスクトップ(?:アプリ|壁紙)
        """#)
    private static let localFileWords = regex(#"(?i)\b(?:files?|folders?|documents?|notes?|reports?)\b|文件|檔案|資料夾|文档|文檔|文件夹|ファイル|フォルダ|書類"#)
    private static let analysisWords = regex(#"""
        (?ix)
        \b(?:summari[sz]\w*|summary|compare|comparison|analy[sz]\w*|analysis|synthesi[sz]\w*|extract|read|
        draft|synthesis|outline|review|explain|answer|checklist|action\s+items|what\s+does|brief\s+me|write\s+(?:a\s+)?report)\b
        | 总结 | 總結 | 概括 | 摘要 | 归纳 | 歸納 | 整理 | 对比 | 對比 | 比较 | 比較 | 分析 |
        综合 | 綜合 | 阅读 | 閱讀 | 读取 | 讀取 | 提炼 | 提煉 | 提取 | 撰写 | 撰寫 | 起草 | 回答 | 解读 | 解讀
        | 要約 | まとめ | 比較 | 分析 | 読ん | 読み | 抽出 | 説明 | レポート
        """#)
    private static let browseWords = regex(#"""
        (?ix)
        \b(?:browse|list|find|search|locate|show|what(?:['’]s|\s+is|\s+are)|where\s+(?:is|are))\b
        | 查找 | 找 | 浏览 | 瀏覽 | 列出 | 显示 | 顯示 | 看看 | 有什么 | 有什麼 | 有哪些
        | 探す | 探して | 検索 | 一覧 | 表示 | 見せて | 何が
        """#)
    private static let browseCommand = regex(#"(?i)\A(?:please\s+)?(?:browse|list|locate|show(?:\s+me)?)\b"#)
    private static let quotedValue = ##"(?:"[^"\r\n]+"|'[^'\r\n]+'|`[^`\r\n]+`|“[^”\r\n]+”|‘[^’\r\n]+’|「[^」\r\n]+」|『[^』\r\n]+』|《[^》\r\n]+》)"##
    private static let quoted = regex(quotedValue)
    private static let barePath = regex(#"""
        (?x)
        (?:(?<![\p{L}\p{N}_~./-])|(?<=[和与與及と]))(?:~/|\.{1,2}/|/)?
        [\p{L}\p{N}_~.\-]+?(?:/[\p{L}\p{N}_~.\-]+)*?\.[A-Za-z0-9]{1,12}
        (?=\s|[,;!?，。；？！、）)和与與及と]|\.(?=\s|$)|$)
        """#)
    private static let cjkBarePrefix = regex(#"\A(?:请|請)?(?:帮我|幫我)?(?:总结|總結|分析|比较|比較|对比|對比|找|查看)?(?:我的|我|电脑的|電腦的)?(?:桌面(?:上)?(?:的)?|デスクトップ(?:の|にある)?)"#)
    private static let folderQualifier = regex(
        #"(?i)(?:\bfolder|文件夹|資料夾|フォルダ)\s*[:：]\s*("# + quotedValue + #"|[^\s,;，；]+)"#
    )
    private static let nameQualifier = regex(
        #"(?i)(?:\bfile\s*name|\bmatching|\bkeyword|文件名|檔名|关键词|關鍵字|ファイル名)\s*[:：]\s*("#
        + quotedValue + #"|[^\s,;，；]+)"#
    )
    private static let naturalNameFilter = regex(
        #"(?i)(?:\b(?:files?|documents?|folders?)\s+(?:named|matching)|(?:文件名|檔名)(?:包含|含有)|名前に)\s*("#
        + quotedValue + #"|[^,;，。；!?？！]+?)(?=\s+(?:(?:on|in|from)\s+(?:my\s+|the\s+)?desktop|and\s+)|(?:的(?:文件|文档|文檔|檔案)|を含む)|[.,;，。；!?？！]|$)"#
    )
    private static let browseFilter = regex(
        #"(?i)\A(?:please\s+)?(?:find|search\s+for|list|show(?:\s+me)?|locate)\s+(?:the\s+)?(.+?)\s+(?:files?|documents?|folders?)\s+(?:on|in|from)\s+(?:my\s+|the\s+)?desktop[.?!]*\z"#
    )
}
