import Foundation

public struct RaycastSnippet: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var keyword: String
    public var content: String
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        keyword: String,
        content: String,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.keyword = keyword
        self.content = content
        self.updatedAt = updatedAt
    }
}

public struct RaycastQuicklink: Identifiable, Codable, Hashable, Sendable {
    public let id: UUID
    public var name: String
    public var keyword: String
    public var urlTemplate: String
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        keyword: String,
        urlTemplate: String,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.keyword = keyword
        self.urlTemplate = urlTemplate
        self.updatedAt = updatedAt
    }

    public var triggerKeyword: String {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        if let range = trimmed.range(of: "{query}", options: [.caseInsensitive]) {
            return trimmed[..<range.lowerBound].trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return trimmed
    }

    public var isParameterized: Bool {
        urlTemplate.localizedCaseInsensitiveContains("{query}")
    }
}

private struct PersistedRaycastShortcuts: Codable {
    var snippets: [RaycastSnippet]
    var quicklinks: [RaycastQuicklink]
}

@MainActor
public final class SnippetsAndQuicklinksService {
    public static let shared = SnippetsAndQuicklinksService()

    public let storageFileURL: URL
    public private(set) var snippets: [RaycastSnippet] = []
    public private(set) var quicklinks: [RaycastQuicklink] = []

    private static let placeholderRegex = try? NSRegularExpression(
        pattern: #"\{(date|time|datetime|clipboard)\}"#,
        options: [.caseInsensitive]
    )

    private static let queryPlaceholderRegex = try? NSRegularExpression(
        pattern: #"\{query\}"#,
        options: [.caseInsensitive]
    )

    private static let queryComponentAllowed: CharacterSet = {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+#/?")
        return allowed
    }()

    public init(storageFileURL: URL? = nil, seedDefaultsIfMissing: Bool = true) {
        if let storageFileURL {
            self.storageFileURL = storageFileURL
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.storageFileURL = appSupport
                .appendingPathComponent("Finch", isDirectory: true)
                .appendingPathComponent("raycast_shortcuts.json")
        }

        if FileManager.default.fileExists(atPath: self.storageFileURL.path) {
            reload()
        } else if seedDefaultsIfMissing {
            self.snippets = []
            self.quicklinks = [
                RaycastQuicklink(
                    name: "GitHub Search",
                    keyword: "gh {query}",
                    urlTemplate: "https://github.com/search?q={query}"
                ),
                RaycastQuicklink(
                    name: "Google Search",
                    keyword: "g {query}",
                    urlTemplate: "https://www.google.com/search?q={query}"
                ),
            ]
            save()
        }
    }

    // MARK: - Pure Expansion Helpers

    public static func expandSnippet(
        _ template: String,
        now: Date = Date(),
        clipboardText: String? = nil,
        dateFormatter: DateFormatter? = nil
    ) -> String {
        guard let regex = placeholderRegex else { return template }
        let nsRange = NSRange(template.startIndex..<template.endIndex, in: template)
        let matches = regex.matches(in: template, options: [], range: nsRange)
        guard !matches.isEmpty else { return template }

        let dateFmt: DateFormatter = {
            if let dateFormatter { return dateFormatter }
            let fmt = DateFormatter()
            fmt.locale = Locale(identifier: "en_US_POSIX")
            fmt.dateFormat = "yyyy-MM-dd"
            return fmt
        }()

        let timeFmt = DateFormatter()
        timeFmt.locale = Locale(identifier: "en_US_POSIX")
        timeFmt.dateFormat = "HH:mm"

        let dateTimeFmt = DateFormatter()
        dateTimeFmt.locale = Locale(identifier: "en_US_POSIX")
        dateTimeFmt.dateFormat = "yyyy-MM-dd HH:mm"

        let nsString = template as NSString
        var output = ""
        var cursor = 0

        for match in matches {
            if match.range.location > cursor {
                output.append(nsString.substring(with: NSRange(location: cursor, length: match.range.location - cursor)))
            }
            let key = nsString.substring(with: match.range(at: 1)).lowercased()
            switch key {
            case "date":
                output.append(dateFmt.string(from: now))
            case "time":
                output.append(timeFmt.string(from: now))
            case "datetime":
                output.append(dateTimeFmt.string(from: now))
            case "clipboard":
                output.append(clipboardText ?? "")
            default:
                output.append(nsString.substring(with: match.range))
            }
            cursor = match.range.location + match.range.length
        }

        if cursor < nsString.length {
            output.append(nsString.substring(from: cursor))
        }
        return output
    }

    public static func expandQuicklinkURL(template: String, query: String? = nil) -> URL? {
        let trimmedTemplate = template.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTemplate.isEmpty else { return nil }

        guard let regex = queryPlaceholderRegex else {
            return URL(string: trimmedTemplate)
        }
        let rawQuery = (query ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let encoded = rawQuery.addingPercentEncoding(withAllowedCharacters: queryComponentAllowed) ?? ""
        let range = NSRange(trimmedTemplate.startIndex..<trimmedTemplate.endIndex, in: trimmedTemplate)
        let expanded = regex.stringByReplacingMatches(
            in: trimmedTemplate,
            options: [],
            range: range,
            withTemplate: NSRegularExpression.escapedTemplate(for: encoded)
        )
        return URL(string: expanded)
    }

    // MARK: - Persistence

    public func reload() {
        guard let data = try? Data(contentsOf: storageFileURL),
              let decoded = try? JSONDecoder().decode(PersistedRaycastShortcuts.self, from: data) else {
            return
        }
        snippets = decoded.snippets
        quicklinks = decoded.quicklinks
    }

    private func save() {
        let dir = storageFileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(PersistedRaycastShortcuts(snippets: snippets, quicklinks: quicklinks)) {
            try? data.write(to: storageFileURL, options: .atomic)
        }
    }

    // MARK: - Snippet CRUD

    @discardableResult
    public func createSnippet(name: String, keyword: String, content: String) -> RaycastSnippet {
        let snippet = RaycastSnippet(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            keyword: keyword.trimmingCharacters(in: .whitespacesAndNewlines),
            content: content
        )
        snippets.insert(snippet, at: 0)
        save()
        return snippet
    }

    @discardableResult
    public func updateSnippet(id: UUID, name: String, keyword: String, content: String) -> RaycastSnippet? {
        guard let idx = snippets.firstIndex(where: { $0.id == id }) else { return nil }
        snippets[idx].name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        snippets[idx].keyword = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        snippets[idx].content = content
        snippets[idx].updatedAt = Date()
        let updated = snippets[idx]
        save()
        return updated
    }

    public func upsertSnippet(_ snippet: RaycastSnippet) {
        if let idx = snippets.firstIndex(where: { $0.id == snippet.id }) {
            snippets[idx] = snippet
        } else {
            snippets.insert(snippet, at: 0)
        }
        save()
    }

    @discardableResult
    public func deleteSnippet(id: UUID) -> Bool {
        let before = snippets.count
        snippets.removeAll { $0.id == id }
        let removed = snippets.count != before
        if removed { save() }
        return removed
    }

    // MARK: - Quicklink CRUD

    @discardableResult
    public func createQuicklink(name: String, keyword: String, urlTemplate: String) -> RaycastQuicklink {
        let quicklink = RaycastQuicklink(
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            keyword: keyword.trimmingCharacters(in: .whitespacesAndNewlines),
            urlTemplate: urlTemplate.trimmingCharacters(in: .whitespacesAndNewlines)
        )
        quicklinks.insert(quicklink, at: 0)
        save()
        return quicklink
    }

    @discardableResult
    public func updateQuicklink(id: UUID, name: String, keyword: String, urlTemplate: String) -> RaycastQuicklink? {
        guard let idx = quicklinks.firstIndex(where: { $0.id == id }) else { return nil }
        quicklinks[idx].name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        quicklinks[idx].keyword = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        quicklinks[idx].urlTemplate = urlTemplate.trimmingCharacters(in: .whitespacesAndNewlines)
        quicklinks[idx].updatedAt = Date()
        let updated = quicklinks[idx]
        save()
        return updated
    }

    public func upsertQuicklink(_ quicklink: RaycastQuicklink) {
        if let idx = quicklinks.firstIndex(where: { $0.id == quicklink.id }) {
            quicklinks[idx] = quicklink
        } else {
            quicklinks.insert(quicklink, at: 0)
        }
        save()
    }

    @discardableResult
    public func deleteQuicklink(id: UUID) -> Bool {
        let before = quicklinks.count
        quicklinks.removeAll { $0.id == id }
        let removed = quicklinks.count != before
        if removed { save() }
        return removed
    }

    // MARK: - Fast In-Memory Search Matchers

    public func matchSnippetPrefixQuery(_ rawQuery: String) -> [RaycastSnippet]? {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        let lower = trimmed.lowercased()
        let remainder: String
        if lower == "snip" || lower == "snippet" {
            remainder = ""
        } else if lower.hasPrefix("snip ") {
            remainder = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespacesAndNewlines)
        } else if lower.hasPrefix("snippet ") {
            remainder = String(trimmed.dropFirst(8)).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            return nil
        }

        if remainder.isEmpty {
            return snippets
        }
        return snippets.filter {
            $0.name.localizedCaseInsensitiveContains(remainder)
                || $0.keyword.localizedCaseInsensitiveContains(remainder)
                || $0.content.localizedCaseInsensitiveContains(remainder)
        }
    }

    public func matchExactKeywordSnippet(_ rawQuery: String) -> RaycastSnippet? {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        return snippets.first {
            !$0.keyword.isEmpty && $0.keyword.caseInsensitiveCompare(trimmed) == .orderedSame
        }
    }

    public func matchParameterizedQuicklink(
        _ rawQuery: String
    ) -> [(quicklink: RaycastQuicklink, argument: String, url: URL)] {
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        let head: String
        let argument: String
        if let spaceIdx = trimmed.firstIndex(where: \.isWhitespace) {
            head = String(trimmed[..<spaceIdx])
            argument = String(trimmed[spaceIdx...]).trimmingCharacters(in: .whitespacesAndNewlines)
        } else {
            head = trimmed
            argument = ""
        }

        var results: [(quicklink: RaycastQuicklink, argument: String, url: URL)] = []
        for quicklink in quicklinks {
            let trigger = quicklink.triggerKeyword
            guard !trigger.isEmpty, trigger.caseInsensitiveCompare(head) == .orderedSame else {
                continue
            }
            if !argument.isEmpty {
                if let url = Self.expandQuicklinkURL(template: quicklink.urlTemplate, query: argument) {
                    results.append((quicklink, argument, url))
                }
            } else if !quicklink.isParameterized {
                if let url = Self.expandQuicklinkURL(template: quicklink.urlTemplate) {
                    results.append((quicklink, "", url))
                }
            }
        }
        return results
    }
}
