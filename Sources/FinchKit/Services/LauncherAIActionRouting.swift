import Foundation

enum LauncherAIActionRouting {
    enum Intent: Equatable, Sendable {
        case workbench
        case open(target: String, inWorkbench: Bool)
    }

    /// Recognize explicit requests only. Neither an explanation nor an AI reply
    /// can become an action through this method.
    static func intent(for query: String) -> Intent? {
        let query = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty, query.count <= 512,
              !query.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains)
        else { return nil }

        let chinese = captures(chineseRequest, in: query) ?? captures(chineseObjectFirstRequest, in: query)
        guard let parts = chinese ?? captures(englishRequest, in: query) else { return nil }
        let isChinese = chinese != nil
        var target = parts.target.trimmingCharacters(in: .whitespaces)
        var inWorkbench = parts.workspace

        // Explicit URLs may have punctuation inside or at the end. Keep that
        // input unchanged for the resolver to validate rather than repairing it.
        if target.count <= 256, isExplicitWebURL(target) {
            return .open(target: target, inWorkbench: inWorkbench)
        }

        let questionMark = target.last == "?" || target.last == "？"
        if questionMark { target.removeLast() }
        if let last = target.last, "。！!".contains(last) { target.removeLast() }
        target = target.trimmingCharacters(in: .whitespaces)

        let politeEndings = ["可以吗", "可以嗎", "行吗", "行嗎", "好吗", "好嗎", "吗", "嗎"]
        if isChinese, let ending = politeEndings.first(where: { target.hasSuffix($0) }) {
            target.removeLast(ending.count)
        } else if questionMark && !parts.politeQuestion {
            return nil
        }

        if isChinese {
            if let within = chineseWorkbenchTarget.firstMatch(in: target, range: NSRange(target.startIndex..., in: target)),
               let range = Range(within.range(at: 1), in: target) {
                target = String(target[range])
                inWorkbench = true
            }
        } else if let within = englishWorkbenchTarget.firstMatch(in: target, range: NSRange(target.startIndex..., in: target)),
                  let range = Range(within.range(at: 1), in: target) {
            target = String(target[range])
            inWorkbench = true
        }

        target = target.trimmingCharacters(in: .whitespaces)
        if !isChinese, target.lowercased().hasPrefix("the ") {
            target = String(target.dropFirst(4)).trimmingCharacters(in: .whitespaces)
        }
        if let first = target.first, let endQuote = closingQuotes[first], target.last == endQuote, target.count >= 2 {
            target = String(target.dropFirst().dropLast()).trimmingCharacters(in: .whitespaces)
        } else {
            let normalizedTarget = normalized(target)
            guard !blockedTargetStarts.contains(where: normalizedTarget.hasPrefix),
                  !blockedTargetFragments.contains(where: normalizedTarget.contains) else { return nil }
        }

        guard target.count <= 256, target == "~" || target.contains(where: { $0.isLetter || $0.isNumber }) else {
            return nil
        }
        if workbenchNames.contains(normalized(target)) { return .workbench }
        return .open(target: target, inWorkbench: inWorkbench)
    }

    /// Search is useful for discovering candidates, but a fuzzy hit isn't
    /// enough to make an AI approval card for an unrelated destination.
    static func matchingCandidates(
        _ candidates: [LauncherSearchResult], target: String, inWorkbench: Bool
    ) -> [LauncherSearchResult] {
        let isPath = target == "~" || target.hasPrefix("~/") || target.hasPrefix("/")
        let path = isPath ? URL(fileURLWithPath: (target as NSString).expandingTildeInPath).standardizedFileURL.path : nil
        let normalizedTarget = normalized(target)
        var seen: Set<LauncherSearchResult.ID> = []
        return candidates.filter { candidate in
            if inWorkbench && candidate.kind != .command { return false }
            if let path {
                guard candidate.url?.standardizedFileURL.path == path else { return false }
            } else {
                var names = [candidate.title] + candidate.keywords
                if let filename = candidate.url?.lastPathComponent { names.append(filename) }
                guard names.contains(where: { normalized($0) == normalizedTarget }) else { return false }
            }
            return seen.insert(candidate.id).inserted
        }
    }

    private struct Captures {
        let target: String
        let workspace: Bool
        let politeQuestion: Bool
    }

    private static func captures(_ expression: NSRegularExpression, in text: String) -> Captures? {
        guard let match = expression.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
              let target = Range(match.range(withName: "target"), in: text) else { return nil }
        return Captures(
            target: String(text[target]),
            workspace: match.range(withName: "workspace").location != NSNotFound,
            politeQuestion: match.range(withName: "polite").location != NSNotFound
        )
    }

    private static func normalized(_ value: String) -> String {
        value.split(whereSeparator: \.isWhitespace).joined(separator: " ")
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    private static func isExplicitWebURL(_ target: String) -> Bool {
        guard !target.contains(where: \.isWhitespace),
              let components = URLComponents(string: target),
              let scheme = components.scheme?.lowercased(), scheme == "https" || scheme == "http",
              components.host?.isEmpty == false else { return false }
        return true
    }

    private static let workbenchNames: Set<String> = [
        "finch", "finch workspace", "finch workbench", "workbench", "workspace",
        "finch 工作台", "finch 工作臺", "finch 工作区", "finch 工作區",
        "finch工作台", "finch工作臺", "finch工作区", "finch工作區",
        "工作台", "工作臺", "工作区", "工作區",
    ]

    private static let closingQuotes: [Character: Character] = [
        "\"": "\"", "'": "'", "“": "”", "‘": "’", "「": "」", "『": "』", "《": "》",
    ]

    private static let blockedTargetFragments = [
        ";", "；", "然后", "然後", "接着", "接著", "另外", "顺便", "順便",
        "怎么", "怎麼", "如何", "为什么", "為什麼", "什么意思", "什麼意思", "是什么", "是什麼",
        " then ", " and then ", " to explain ", " how ", " means ",
    ]
    private static let blockedTargetStarts = ["how ", "why ", "what ", "source "]

    private static let chinesePreamble = #"""
        \A(?:Finch(?:\s*Agent)?[,:，：]\s*)?
        (?:(?<polite>我想(?:\s*[让讓]\s*(?:Finch(?:\s*Agent)?|你))?|我希望(?:\s*(?:Finch(?:\s*Agent)?|你))?|我要|能不能|可不可以|可以|能否|能|请问|請問)\s*)?
        (?:请你|請你|请|請|麻烦|麻煩|拜托|拜託)?\s*
        (?:帮我|幫我|给我|給我|替我)?\s*
        (?:(?<workspace>在\s*(?:Finch(?:\s*的?\s*工(?:作台|作臺|作区|作區))?|工(?:作台|作臺|作区|作區))\s*(?:里面|裡面|内|內|中|里|裡)?)\s*)?
        (?:帮我|幫我|给我|給我|替我)?\s*
        """#

    private static let chineseRequest = expression(chinesePreamble + #"""
        (?:打开|打開|启动|啟動|展开|展開|进入|進入|前往)\s*(?:一下\s*)?(?<target>.+)\z
        """#)

    private static let chineseObjectFirstRequest = expression(chinesePreamble + #"""
        把\s*(?<target>.+?)\s*(?:打开|打開|启动|啟動|展开|展開)\s*(?:一下)?\s*(?:(?:可以吗|可以嗎|吗|嗎)[?？]?|[。！!])?\z
        """#)

    private static let englishRequest = expression(#"""
        \A(?:finch[,:]\s*)?
        (?:(?<polite>(?:can|could|would|will)\s+you|(?:i\s+would|i['’]d)\s+like\s+you\s+to)\s+)?
        (?:please\s+)?
        (?:(?<workspace>in\s+(?:(?:the\s+)?finch(?:\s+work(?:space|bench))?|the\s+work(?:space|bench)))\s*[,:\-]?\s+)?
        (?:open|launch|show|go\s+to)\s+(?<target>.+)\z
        """#)

    private static let chineseWorkbenchTarget = expression(
        #"\A(?:Finch\s*)?工(?:作台|作臺|作区|作區)\s*(?:里面的?|裡面的?|内的?|內的?|中的?|里的?|裡的?|的)\s*(.+)\z"#
    )
    private static let englishWorkbenchTarget = expression(
        #"\A(.+?)\s+(?:in|inside)\s+(?:(?:the\s+)?finch(?:\s+work(?:space|bench))?|the\s+work(?:space|bench))\z"#
    )

    private static func expression(_ raw: String) -> NSRegularExpression {
        // The patterns are fixed. Removing raw literal line breaks keeps spaces in character classes.
        try! NSRegularExpression(pattern: raw.components(separatedBy: .newlines).joined(), options: .caseInsensitive)
    }
}
