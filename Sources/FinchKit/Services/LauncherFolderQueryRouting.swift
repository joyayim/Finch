import Foundation

enum LauncherFolderQueryRouting {
    enum Folder: Equatable, Sendable {
        case downloads
        case desktop
        case documents
        case path(String)
    }

    /// Recognizes requests to inspect a single folder. Instructions about how
    /// to use Finder and requests to open items have their own routes.
    static func intent(for query: String) -> Folder? {
        let text = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, text.count <= 512,
              !text.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }

        let range = NSRange(text.startIndex..., in: text)
        for pattern in patterns {
            guard let match = pattern.expression.firstMatch(in: text, range: range),
                  let target = Range(match.range(withName: "target"), in: text),
                  let folder = folder(for: String(text[target]), allowBarePath: pattern.allowBarePath) else { continue }
            return folder
        }
        return nil
    }

    private static func folder(for raw: String, allowBarePath: Bool) -> Folder? {
        var name = raw.trimmingCharacters(in: .whitespaces)
        let isQuoted: Bool
        if let first = name.first, let end = closingQuotes[first], name.last == end, name.count > 2 {
            isQuoted = true
            name = String(name.dropFirst().dropLast())
        } else {
            isQuoted = false
        }

        if name.hasPrefix("~/") || (name.hasPrefix("/") && !name.hasPrefix("//")) {
            // An unquoted clause with connectors is not a single path. Quoting
            // allows those exact characters in a filesystem name.
            guard isQuoted || (allowBarePath && !name.contains(where: { "\"'`;；".contains($0) }) &&
                !clauseConnectors.contains(where: name.lowercased().contains)) else { return nil }
            return .path(name)
        }

        let aliasName = !isQuoted && name.hasSuffix(".") ? name.dropLast() : name[...]
        let alias = aliasName.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .folding(options: [.caseInsensitive, .widthInsensitive], locale: nil)
        return aliases[alias]
    }

    private static let closingQuotes: [Character: Character] = [
        "\"": "\"", "'": "'", "`": "`", "“": "”", "‘": "’", "「": "」", "『": "』", "《": "》",
    ]
    private static let clauseConnectors = [" and ", " then ", "然后", "然後", "接着", "接著", "接下来", "接下來", "顺便", "順便", "してから", "その後"]

    private static let aliases: [String: Folder] = [
        "downloads": .downloads, "downloads folder": .downloads, "download folder": .downloads,
        "下载": .downloads, "下載": .downloads,
        "下载文件夹": .downloads, "下載文件夾": .downloads, "下載檔案夾": .downloads,
        "下載資料夾": .downloads, "下载目录": .downloads, "下載目錄": .downloads,
        "ダウンロード": .downloads, "ダウンロードフォルダ": .downloads, "ダウンロードフォルダー": .downloads,

        "desktop": .desktop, "desktop folder": .desktop,
        "桌面": .desktop, "桌面文件夹": .desktop, "桌面文件夾": .desktop, "桌面資料夾": .desktop,
        "桌面目录": .desktop, "桌面目錄": .desktop,
        "デスクトップ": .desktop, "デスクトップフォルダ": .desktop, "デスクトップフォルダー": .desktop,

        "documents": .documents, "documents folder": .documents,
        "文档": .documents, "文檔": .documents, "文稿": .documents,
        "文档文件夹": .documents, "文檔文件夾": .documents, "文件資料夾": .documents,
        "文稿文件夹": .documents, "文稿文件夾": .documents, "文稿資料夾": .documents,
        "文档目录": .documents, "文檔目錄": .documents, "文稿目录": .documents, "文稿目錄": .documents,
        "書類": .documents, "書類フォルダ": .documents, "書類フォルダー": .documents,
        "ドキュメント": .documents, "ドキュメントフォルダ": .documents, "ドキュメントフォルダー": .documents,
    ]

    private static let patterns: [(expression: NSRegularExpression, allowBarePath: Bool)] = {
        let chinesePolite = #"(?:Finch\s*[，,:：]\s*)?(?:我想|请问|請問|可不可以|可以|能不能|能否|能)?\s*(?:请|請|麻烦|麻煩)?\s*(?:帮我|幫我|给我|給我|替我)?\s*"#
        let chineseComputer = #"(?:(?:我(?:的)?|这台|這台|本机|本機)\s*)?(?:(?:电脑|電腦|计算机|計算機|Mac)(?:上|里|裡|中|内|內)?\s*的?\s*)?"#
        let chineseList = #"(?:列出|列一下|查看|看看|看一下|看一看|显示|顯示|给我看|給我看|浏览|瀏覽)\s*"#
        let chineseLocation = #"(?:里面|裡面|里边|裡邊|内部|內部|内|內|里|裡|中|上)"#
        let chineseContents = #"(?:文件|檔案|文件夹|文件夾|資料夾|项目|項目|内容|內容|东西|東西|清单|清單)"#
        let englishPolite = #"(?:Finch\s*[:,]\s*)?(?:(?:can|could|would|will)\s+you\s+)?(?:please\s+)?"#
        let englishDeterminer = #"(?:(?:my|the|this)\s+)?"#
        let englishWhere = #"(?:in|inside|on)\s+"#
        let englishWhat = #"(?:what(?:'s|’s|\s+is)|what\s+(?:files|items|folders)\s+are)\s+"#
        let japaneseComputer = #"(?:(?:私の|この)?\s*(?:Mac|PC|パソコン)の\s*|私の\s*)?"#
        let target = #"(?<target>.+?)"#
        let punctuation = #"[\s?？!！。．]*"#

        let bodies = [
            (chinesePolite + "(?:" + chineseList + ")?" + chineseComputer + target
                + #"\s*(?:"# + chineseLocation + #")?\s*(?:都\s*)?有\s*些?\s*(?:什么|什麼|哪些|啥)\s*(?:"#
                + chineseContents + #")?\s*(?:呢|吗|嗎)?"#, false),
            (chinesePolite + chineseList + chineseComputer + target
                + #"\s*(?:"# + chineseLocation + #")?\s*(?:的?\s*(?:所有\s*)?"# + chineseContents + #")?\s*(?:吧|吗|嗎|呢)?"#, false),
            (englishPolite + englishWhat + englishWhere + englishDeterminer + target, true),
            (englishPolite + #"(?:list|show|display)\s+(?:me\s+)?(?:(?:the\s+)?(?:contents|files|items|folders)\s+(?:of|in|inside|on)\s+|"#
                + englishWhat + englishWhere + ")?" + englishDeterminer + target, true),
            (japaneseComputer + target + #"\s*(?:の\s*中\s*)?(?:に|には)\s*(?:何|なに|どんな(?:ファイル|項目))\s*が\s*(?:ある|あります|入っている|入っています)(?:の|か)?"#, false),
            (japaneseComputer + target + #"\s*の\s*(?:中身|中の(?:ファイル|項目)|内容|一覧|ファイル一覧|ファイル|項目)(?:は(?:何ですか)?|を\s*(?:見せて|表示して|教えて|一覧表示して)(?:ください|下さい)?)"#, false),
        ]
        return bodies.map { body, allowBarePath in
            // All expressions are fixed and compiled once.
            (try! NSRegularExpression(pattern: #"\A"# + body + punctuation + #"\z"#, options: .caseInsensitive), allowBarePath)
        }
    }()
}
