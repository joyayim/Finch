import Foundation

enum LauncherAIQueryRouting {
    // An unmatched local path or address can still contain private information.
    nonisolated static func allowsAutomaticAnswer(for query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2, trimmed.contains(where: { $0.isLetter || $0.isNumber }) else {
            return false
        }

        let text = trimmed.folding(options: .widthInsensitive, locale: nil)
        let range = NSRange(text.startIndex..., in: text)
        guard address.firstMatch(in: text, range: range) == nil,
              pathStart.firstMatch(in: text, range: range) == nil,
              fileExtension.firstMatch(in: text, range: range) == nil else {
            return false
        }
        return pathSegments.matches(in: text, range: range).allSatisfy { match in
            guard let matchRange = Range(match.range, in: text) else { return false }
            // Treat a numeric fraction such as "3/4" as text, not as a relative path.
            return fraction.firstMatch(in: text, range: NSRange(matchRange, in: text))?.range == match.range
        }
    }

    private static let address = regex(#"""
        (?ix)
        \b[a-z][a-z0-9+.-]*:// | (?:file|https?|ftp|mailto|smb|ssh): | www\. | localhost:\d+
        | (?<![\p{L}\p{N}_.%+\-])[\p{L}\p{N}_.%+\-]+@[\p{L}\p{N}.\-]+
        | (?<!\d)(?:\d{1,3}\.){3}\d{1,3}(?!\d)
        | (?<![a-f0-9:])(?:[a-f0-9]{1,4}:)*[a-f0-9]{0,4}::(?:[a-f0-9]{1,4}:)*[a-f0-9]{0,4}(?![a-f0-9:])
        """#)
    private static let pathStart = regex(
        #"(?i)(?:~[\p{L}\p{N}_-]*[/\\]|(?:^|[^\p{L}\p{N}_.-])(?:\.\.?[/\\]|[/\\](?=\S)|[a-z]:[/\\])|\p{L}[/\\](?=\s|$))"#
    )
    private static let fileExtension = regex(#"(?i)\.(?:[a-z][a-z0-9]{0,15}|7z|3gp|3g2)(?![a-z0-9_])"#)
    private static let pathSegments = regex(#"(?<![\p{L}\p{N}._~%+\-])[\p{L}\p{N}._~%+\-]+(?:[/\\]+[\p{L}\p{N}._~%+\-]+)+"#)
    private static let fraction = regex(#"\d+(?:\.\d+)?/\d+(?:\.\d+)?(?:是多少|等于多少|怎么算)?$"#)

    private static func regex(_ pattern: String) -> NSRegularExpression {
        // All patterns are fixed strings and compiled once.
        try! NSRegularExpression(pattern: pattern)
    }
}
