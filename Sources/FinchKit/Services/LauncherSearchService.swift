import AppKit
import Foundation
import UniformTypeIdentifiers

enum LauncherSearchScope: String, CaseIterable, Identifiable, Sendable {
    case all
    case applications
    case files
    case ai
    case desktopAgent

    var id: Self { self }

    func includes(_ kind: LauncherSearchResult.Kind) -> Bool {
        switch self {
        case .all: true
        case .applications: kind == .application
        case .files: kind == .file || kind == .folder
        case .ai, .desktopAgent: false
        }
    }
}

enum LauncherFileFilter: String, CaseIterable, Identifiable, Sendable {
    case all
    case documents
    case images
    case code
    case folders

    var id: Self { self }

    func matches(_ result: LauncherSearchResult) -> Bool {
        switch self {
        case .all:
            result.kind == .file || result.kind == .folder
        case .folders:
            result.kind == .folder
        case .images:
            result.kind == .file && Self.isImage(result)
        case .code:
            result.kind == .file && Self.isCode(result)
        case .documents:
            result.kind == .file && Self.isDocument(result)
        }
    }

    func filter(_ results: [LauncherSearchResult]) -> [LauncherSearchResult] {
        results.filter(matches)
    }

    static func extractPrefix(from query: String) -> (filter: LauncherFileFilter?, query: String) {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let separatorIndex = trimmed.firstIndex(where: { $0 == ":" || $0 == "：" }) else {
            return (nil, trimmed)
        }
        let token = trimmed[..<separatorIndex].trimmingCharacters(in: .whitespaces).lowercased()
        guard let filter = prefixMap[token] else { return (nil, trimmed) }
        let remainder = trimmed[trimmed.index(after: separatorIndex)...]
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (filter, String(remainder))
    }

    static func removingPrefix(from rawInput: String) -> String? {
        let (filter, remainder) = extractPrefix(from: rawInput)
        guard filter != nil else { return nil }
        return remainder
    }

    private static let prefixMap: [String: LauncherFileFilter] = [
        "all": .all, "file": .all, "files": .all, "全部": .all, "文件": .all, "檔案": .all,
        "doc": .documents, "docs": .documents, "document": .documents, "documents": .documents,
        "文档": .documents, "文稿": .documents,
        "img": .images, "imgs": .images, "image": .images, "images": .images,
        "pic": .images, "photo": .images, "图片": .images, "圖片": .images, "图像": .images,
        "code": .code, "src": .code, "source": .code, "代码": .code, "代碼": .code, "源码": .code,
        "dir": .folders, "dirs": .folders, "folder": .folders, "folders": .folders,
        "文件夹": .folders, "資料夾": .folders, "目录": .folders, "目錄": .folders,
    ]

    private static let imageExtensions: Set<String> = [
        "png", "jpg", "jpeg", "gif", "webp", "heic", "heif", "svg", "tiff", "tif",
        "bmp", "ico", "icns", "raw", "cr2", "nef", "arw", "psd", "exr", "avif",
    ]

    private static let codeExtensions: Set<String> = [
        "swift", "m", "mm", "c", "cc", "cpp", "cxx", "h", "hpp", "py", "js", "jsx",
        "mjs", "cjs", "ts", "tsx", "rs", "go", "java", "kt", "kts", "rb", "php", "cs",
        "scala", "lua", "r", "sql", "sh", "bash", "zsh", "fish", "ps1", "html", "htm",
        "css", "scss", "sass", "less", "vue", "svelte", "json", "jsonc", "yaml", "yml",
        "toml", "xml", "plist", "ini", "cfg", "conf", "env", "dockerfile", "makefile",
        "cmake", "gradle", "proto", "graphql", "gql",
    ]

    private static let codeBasenames: Set<String> = [
        "dockerfile", "makefile", "podfile", "gemfile",
    ]

    private static let documentExtensions: Set<String> = [
        "pdf", "txt", "md", "markdown", "rtf", "rtfd", "doc", "docx", "odt", "pages",
        "xls", "xlsx", "ods", "numbers", "csv", "tsv", "ppt", "pptx", "odp", "key",
        "epub", "mobi", "tex", "org", "log",
    ]

    private static func isImage(_ result: LauncherSearchResult) -> Bool {
        if let ext = result.url?.pathExtension.lowercased(), imageExtensions.contains(ext) {
            return true
        }
        if let type = result.contentType.flatMap(UTType.init), type.conforms(to: .image) {
            return true
        }
        return false
    }

    private static func isCode(_ result: LauncherSearchResult) -> Bool {
        if let ext = result.url?.pathExtension.lowercased() {
            if ext == "md" || ext == "markdown" { return false }
            if codeExtensions.contains(ext) { return true }
        }
        if let name = result.url?.lastPathComponent.lowercased(), codeBasenames.contains(name) {
            return true
        }
        if let type = result.contentType.flatMap(UTType.init) {
            return type.conforms(to: .sourceCode)
                || type.conforms(to: .script)
                || type.conforms(to: .json)
                || type.conforms(to: .yaml)
                || type.conforms(to: .xml)
                || type.conforms(to: .propertyList)
                || type.conforms(to: .html)
        }
        return false
    }

    private static func isDocument(_ result: LauncherSearchResult) -> Bool {
        if isImage(result) || isCode(result) { return false }
        if let ext = result.url?.pathExtension.lowercased(), documentExtensions.contains(ext) {
            return true
        }
        if let type = result.contentType.flatMap(UTType.init) {
            return type.conforms(to: .pdf)
                || type.conforms(to: .text)
                || type.conforms(to: .rtf)
                || type.conforms(to: .rtfd)
                || type.conforms(to: .spreadsheet)
                || type.conforms(to: .presentation)
                || type.conforms(to: .epub)
                || type.conforms(to: .compositeContent)
        }
        return false
    }
}

enum LauncherCommand: Hashable, Sendable {
    case tab(IslandTab)
    case settings
    case agentWorkbench

    var id: String {
        switch self {
        case .tab(let tab): "tab:\(tab.id)"
        case .settings: "settings"
        case .agentWorkbench: "agent-workbench"
        }
    }
}

enum LauncherRaycastAction: Hashable, Sendable {
    case copyCalculatorAnswer(String)
    case windowManagement(WindowManagementAction)
    case expandSnippet(RaycastSnippet)
    case openQuicklink(URL)
}

struct LauncherSearchResult: Identifiable, Hashable, Sendable {
    enum Kind: String, Sendable {
        case application
        case folder
        case file
        case command
    }

    enum Destination: Hashable, Sendable {
        case url(URL)
        case command(LauncherCommand)
    }

    let title: String
    let subtitle: String
    let kind: Kind
    let destination: Destination
    let raycastAction: LauncherRaycastAction?
    let iconName: String
    let keywords: [String]
    let fileSize: Int64?
    let modifiedAt: Date?
    let contentType: String?

    var id: String {
        switch destination {
        case .url(let url): "url:\(url.isFileURL ? url.standardizedFileURL.path : url.absoluteString)"
        case .command(let command): "command:\(command.id)"
        }
    }

    var url: URL? {
        if raycastAction != nil { return nil }
        guard case .url(let url) = destination else { return nil }
        return url
    }

    init(
        url: URL, title: String, kind: Kind, keywords: [String] = [],
        fileSize: Int64? = nil, modifiedAt: Date? = nil, contentType: String? = nil
    ) {
        self.title = title
        subtitle = (url.deletingLastPathComponent().path as NSString).abbreviatingWithTildeInPath
        self.kind = kind
        destination = .url(url)
        raycastAction = nil
        iconName = switch kind {
        case .application: "app"
        case .folder: "folder"
        case .file: "doc"
        case .command: "command"
        }
        self.keywords = keywords
        self.fileSize = fileSize
        self.modifiedAt = modifiedAt
        self.contentType = contentType
    }

    init(command: LauncherCommand, title: String, subtitle: String = "Finch", iconName: String, keywords: [String] = []) {
        self.title = title
        self.subtitle = subtitle
        kind = .command
        destination = .command(command)
        raycastAction = nil
        self.iconName = iconName
        self.keywords = keywords
        fileSize = nil
        modifiedAt = nil
        contentType = nil
    }

    init(
        raycastID: String,
        title: String,
        subtitle: String,
        iconName: String,
        keywords: [String] = [],
        raycastAction: LauncherRaycastAction
    ) {
        self.title = title
        self.subtitle = subtitle
        self.kind = .command
        let encoded = raycastID.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? raycastID
        self.destination = .url(URL(string: "finch-raycast://\(encoded)")!)
        self.raycastAction = raycastAction
        self.iconName = iconName
        self.keywords = keywords
        self.fileSize = nil
        self.modifiedAt = nil
        self.contentType = nil
    }
}

@MainActor
final class LauncherSearchService {
    private let applicationIndex = LauncherApplicationIndex()
    private let commands: [LauncherSearchResult]
    private let homeFolder: URL
    let shortcutsService: SnippetsAndQuicklinksService
    private var recentResults: [LauncherSearchResult] = []
    private static let suggestionLimit = 8
    private nonisolated static let resultLimit = 24

    init(
        commands: [LauncherSearchResult] = [],
        homeFolder: URL = FileManager.default.homeDirectoryForCurrentUser,
        shortcutsService: SnippetsAndQuicklinksService = .shared
    ) {
        self.commands = commands
        self.homeFolder = homeFolder
        self.shortcutsService = shortcutsService
    }

    func instantPriorityResults(for rawQuery: String, scope: LauncherSearchScope = .all) -> [LauncherSearchResult] {
        guard scope == .all else { return [] }
        let trimmed = rawQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }
        let lang = L10n.currentLanguage
        var priority: [LauncherSearchResult] = []

        if let eval = LauncherCalculatorService.evaluate(trimmed) {
            let isConversion: Bool
            switch eval.kind {
            case .math: isConversion = false
            case .unitConversion: isConversion = true
            }
            let copyHint = resolveNookText(
                LocalizedText("回车复制答案", "按 Enter 複製答案", "Return to copy", "Enter でコピー"),
                in: lang
            )
            priority.append(
                LauncherSearchResult(
                    raycastID: "calc/\(eval.formattedResult)",
                    title: "= \(eval.formattedResult)",
                    subtitle: "\(eval.expression) · \(copyHint)",
                    iconName: isConversion ? "arrow.left.arrow.right" : "function",
                    raycastAction: .copyCalculatorAnswer(eval.formattedResult)
                )
            )
        }

        for match in shortcutsService.matchParameterizedQuicklink(trimmed) {
            let title = match.argument.isEmpty ? match.quicklink.name : "\(match.quicklink.name): \(match.argument)"
            priority.append(
                LauncherSearchResult(
                    raycastID: "quicklink/\(match.quicklink.id.uuidString)",
                    title: title,
                    subtitle: match.url.absoluteString,
                    iconName: "globe",
                    keywords: [match.quicklink.triggerKeyword, match.quicklink.name],
                    raycastAction: .openQuicklink(match.url)
                )
            )
        }

        if let matchedSnippets = shortcutsService.matchSnippetPrefixQuery(trimmed) {
            for snippet in matchedSnippets {
                let preview = snippet.content.replacingOccurrences(of: "\n", with: " ")
                let subtitle = snippet.keyword.isEmpty ? preview : "\(snippet.keyword) · \(preview)"
                priority.append(
                    LauncherSearchResult(
                        raycastID: "snippet/\(snippet.id.uuidString)",
                        title: snippet.name,
                        subtitle: subtitle,
                        iconName: "text.quote",
                        keywords: [snippet.name, snippet.keyword],
                        raycastAction: .expandSnippet(snippet)
                    )
                )
            }
        } else if let exactSnippet = shortcutsService.matchExactKeywordSnippet(trimmed) {
            let preview = exactSnippet.content.replacingOccurrences(of: "\n", with: " ")
            priority.append(
                LauncherSearchResult(
                    raycastID: "snippet/\(exactSnippet.id.uuidString)",
                    title: exactSnippet.name,
                    subtitle: "\(exactSnippet.keyword) · \(preview)",
                    iconName: "text.quote",
                    keywords: [exactSnippet.name, exactSnippet.keyword],
                    raycastAction: .expandSnippet(exactSnippet)
                )
            )
        }

        return priority
    }

    private func raycastSearchableCandidates() -> [LauncherSearchResult] {
        let lang = L10n.currentLanguage
        var items: [LauncherSearchResult] = WindowManagementAction.allCases.map { action in
            LauncherSearchResult(
                raycastID: "window/\(action.rawValue)",
                title: action.localizedTitle(in: lang),
                subtitle: action.localizedSubtitle(in: lang),
                iconName: action.iconName,
                keywords: action.searchKeywords,
                raycastAction: .windowManagement(action)
            )
        }

        for snippet in shortcutsService.snippets {
            let preview = snippet.content.replacingOccurrences(of: "\n", with: " ")
            let subtitle = snippet.keyword.isEmpty ? preview : "\(snippet.keyword) · \(preview)"
            items.append(
                LauncherSearchResult(
                    raycastID: "snippet/\(snippet.id.uuidString)",
                    title: snippet.name,
                    subtitle: subtitle,
                    iconName: "text.quote",
                    keywords: [snippet.keyword, "snippet", "snip"],
                    raycastAction: .expandSnippet(snippet)
                )
            )
        }

        for quicklink in shortcutsService.quicklinks {
            if !quicklink.isParameterized, let url = SnippetsAndQuicklinksService.expandQuicklinkURL(template: quicklink.urlTemplate) {
                items.append(
                    LauncherSearchResult(
                        raycastID: "quicklink/\(quicklink.id.uuidString)",
                        title: quicklink.name,
                        subtitle: url.absoluteString,
                        iconName: "globe",
                        keywords: [quicklink.triggerKeyword, "quicklink", "link"],
                        raycastAction: .openQuicklink(url)
                    )
                )
            }
        }

        return items
    }

    @discardableResult
    func executeRaycastAction(_ action: LauncherRaycastAction, onClose: @escaping () -> Void) -> Bool {
        switch action {
        case .copyCalculatorAnswer(let answer):
            LauncherCalculatorService.copyToClipboard(answer)
            onClose()
            return true
        case .windowManagement(let windowAction):
            if !WindowManagementService.isAccessibilityTrusted {
                WindowManagementService.promptForAccessibilityPermission()
                onClose()
                return true
            }
            onClose()
            _ = WindowManagementService.perform(windowAction)
            return true
        case .expandSnippet(let snippet):
            let clipboard = NSPasteboard.general.string(forType: .string)
            let expanded = SnippetsAndQuicklinksService.expandSnippet(snippet.content, clipboardText: clipboard)
            LauncherCalculatorService.copyToClipboard(expanded)
            onClose()
            if ClipboardDirectPasteService.shared.isAccessibilityTrusted {
                Task { @MainActor in
                    _ = await ClipboardDirectPasteService.shared.pasteIntoPreviousApp(preparePanelForFocusReturn: {})
                }
            }
            return true
        case .openQuicklink(let url):
            let opened = NSWorkspace.shared.open(url)
            if opened { onClose() }
            return opened
        }
    }

    func searchCommands(_ query: String) -> [LauncherSearchResult] {
        Self.rankedResults(commands, matching: query)
    }

    func folderLocation(_ folder: LauncherFolderQueryRouting.Folder) -> URL {
        switch folder {
        case .downloads: homeFolder.appendingPathComponent("Downloads", isDirectory: true)
        case .desktop: homeFolder.appendingPathComponent("Desktop", isDirectory: true)
        case .documents: homeFolder.appendingPathComponent("Documents", isDirectory: true)
        case .path(let path) where path == "~": homeFolder
        case .path(let path) where path.hasPrefix("~/"):
            homeFolder.appendingPathComponent(String(path.dropFirst(2)), isDirectory: true).standardizedFileURL
        case .path(let path): URL(fileURLWithPath: path, isDirectory: true).standardizedFileURL
        }
    }

    func search(
        _ query: String, scope: LauncherSearchScope = .all, filter: LauncherFileFilter = .all
    ) async -> [LauncherSearchResult] {
        guard scope != .ai, scope != .desktopAgent else { return [] }
        let rawQuery = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        let effectiveFilter: LauncherFileFilter
        let effectiveQuery: String
        if scope == .files {
            let extracted = LauncherFileFilter.extractPrefix(from: rawQuery)
            effectiveFilter = extracted.filter ?? filter
            effectiveQuery = extracted.filter != nil ? extracted.query : rawQuery
        } else {
            effectiveFilter = .all
            effectiveQuery = rawQuery
        }
        if effectiveQuery.isEmpty {
            return await suggestions(in: scope, filter: effectiveFilter)
        }
        if scope != .applications, effectiveQuery.hasPrefix("/") || effectiveQuery.hasPrefix("~/") || effectiveQuery == "~" {
            let directResult = await Task.detached(priority: .userInitiated) {
                LauncherFileCatalog.result(atPath: effectiveQuery)
            }.value
            if let directResult, scope.includes(directResult.kind),
               (scope != .files || effectiveFilter.matches(directResult)), !Task.isCancelled {
                return [directResult]
            }
            return []
        }

        let priorityResults = scope == .all ? instantPriorityResults(for: effectiveQuery, scope: scope) : []
        if scope == .all, shortcutsService.matchSnippetPrefixQuery(effectiveQuery) != nil {
            return priorityResults
        }

        async let applications = applicationResults(in: scope)
        async let files = fileResults(for: effectiveQuery, in: scope)
        var candidates = await applications + files + (scope == .all ? (commands + raycastSearchableCandidates()) : [])
        guard !Task.isCancelled else { return [] }
        if scope == .files, effectiveFilter != .all {
            candidates = candidates.filter(effectiveFilter.matches)
        }
        let ranked = Self.rankedResults(candidates, matching: effectiveQuery, recentIDs: recentResults.map(\.id))
        guard !priorityResults.isEmpty else { return ranked }
        var seen = Set(priorityResults.map(\.id))
        let tail = ranked.filter { seen.insert($0.id).inserted }
        return Array((priorityResults + tail).prefix(Self.resultLimit))
    }

    @discardableResult
    func open(_ result: LauncherSearchResult) async -> Bool {
        guard let url = result.url else { return false }
        do {
            let workspace = NSWorkspace.shared
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            if result.kind == .application {
                _ = try await workspace.openApplication(at: url, configuration: configuration)
            } else {
                _ = try await workspace.open(url, configuration: configuration)
            }
            if url.isFileURL {
                recentResults.removeAll { $0.id == result.id }
                recentResults.insert(result, at: 0)
                if recentResults.count > Self.resultLimit { recentResults.removeLast() }
            }
            return true
        } catch {
            return false
        }
    }

    func revealInFinder(_ result: LauncherSearchResult) -> Bool {
        guard let url = result.url else { return false }
        NSWorkspace.shared.activateFileViewerSelecting([url])
        return true
    }

    private func suggestions(in scope: LauncherSearchScope, filter: LauncherFileFilter = .all) async -> [LauncherSearchResult] {
        var results = recentResults.filter { scope.includes($0.kind) }
        if scope != .applications {
            results += await applicationIndex.folders()
        }
        if scope == .files, filter != .all {
            results += await applicationIndex.homeItems(in: homeFolder)
            results = results.filter(filter.matches)
        }
        if scope != .files {
            let running = NSWorkspace.shared.runningApplications.compactMap { application -> LauncherSearchResult? in
                guard application.activationPolicy == .regular,
                      let url = application.bundleURL, let title = application.localizedName else { return nil }
                return LauncherSearchResult(url: url, title: title, kind: .application)
            }
            results += running
            if results.count < Self.suggestionLimit {
                results += await applicationResults(in: scope)
            }
        }
        if scope == .all { results.insert(contentsOf: commands.prefix(2), at: min(4, results.count)) }
        var seen: Set<String> = []
        // A lazy filter can revisit elements while computing collection indices.
        // Deduplicate eagerly so those reads never change which elements are visible.
        return Array(results.filter { seen.insert($0.id).inserted }.prefix(Self.suggestionLimit))
    }

    private func applicationResults(in scope: LauncherSearchScope) async -> [LauncherSearchResult] {
        guard scope != .files else { return [] }
        let installed = await applicationIndex.applications()
        let running = NSWorkspace.shared.runningApplications.compactMap { application -> LauncherSearchResult? in
            guard application.activationPolicy == .regular, let url = application.bundleURL,
                  let title = application.localizedName else { return nil }
            return LauncherSearchResult(url: url, title: title, kind: .application)
        }
        return installed + running
    }

    private func fileResults(for query: String, in scope: LauncherSearchScope) async -> [LauncherSearchResult] {
        guard scope != .applications else { return [] }
        async let folders = applicationIndex.folders()
        async let indexed = LauncherSpotlightQuery(query: query).results()
        let homeFolder = homeFolder
        async let homeItems = applicationIndex.homeItems(in: homeFolder)
        return await folders + indexed + homeItems
    }

    nonisolated static func rankedResults(
        _ candidates: [LauncherSearchResult], matching query: String, recentIDs: [String] = []
    ) -> [LauncherSearchResult] {
        var byID: [String: (result: LauncherSearchResult, score: Int)] = [:]
        let query = normalized(query)
        guard !query.isEmpty else { return [] }
        let terms = words(in: query)
        let compactQuery = terms.joined()
        for result in candidates {
            var primaryRaw: [String] = [result.title]
            if result.kind == .file || result.kind == .folder, let url = result.url, url.isFileURL {
                primaryRaw.append(url.lastPathComponent)
                primaryRaw.append(url.deletingPathExtension().lastPathComponent)
            }
            var seenNormalized: Set<String> = []
            var primaryOptions: [(raw: String, normalized: String)] = []
            for raw in primaryRaw where !raw.isEmpty {
                let folded = normalized(raw)
                if seenNormalized.insert(folded).inserted {
                    primaryOptions.append((raw, folded))
                }
            }
            var secondaryOptions: [(raw: String, normalized: String)] = []
            for raw in result.keywords where !raw.isEmpty {
                let folded = normalized(raw)
                if seenNormalized.insert(folded).inserted {
                    secondaryOptions.append((raw, folded))
                }
            }

            func optionScore(_ entry: (raw: String, normalized: String), isPrimary: Bool) -> Int {
                let option = entry.normalized
                let optionWords = rawWords(in: entry.raw)
                let compactOption = words(in: option).joined()
                let penalty = isPrimary ? 0 : 3
                if option == query { return isPrimary ? 100 : 78 }
                if option.hasPrefix(query) { return 85 - penalty }
                if option.contains(query) { return 70 - penalty }
                if !compactQuery.isEmpty, compactOption.hasPrefix(compactQuery) { return 68 - penalty }
                if !compactQuery.isEmpty, compactQuery.count >= 3, compactOption.contains(compactQuery) {
                    return 65 - penalty
                }
                if !terms.isEmpty, terms.allSatisfy({ option.contains($0) }) { return 62 - penalty }
                if compactQuery.count >= 2, String(optionWords.compactMap(\.first)).hasPrefix(compactQuery) {
                    return 60 - penalty
                }
                if compactQuery.count >= 3, let subScore = subsequenceScore(compactQuery, of: compactOption) {
                    return isPrimary ? subScore : max(30, subScore - penalty)
                }
                return 0
            }

            var best = 0
            for entry in primaryOptions { best = max(best, optionScore(entry, isPrimary: true)) }
            for entry in secondaryOptions { best = max(best, optionScore(entry, isPrimary: false)) }
            guard best > 0 else { continue }
            if let index = recentIDs.firstIndex(of: result.id) { best += max(3, 12 - index * 2) }
            if result.kind == .application || result.kind == .command { best += 2 }
            if let existing = byID[result.id] {
                if best > existing.score || (best == existing.score && existing.result.modifiedAt == nil && result.modifiedAt != nil) {
                    byID[result.id] = (result, best)
                }
            } else {
                byID[result.id] = (result, best)
            }
        }
        return byID.values.sorted {
            if $0.score != $1.score { return $0.score > $1.score }
            if let lhsMod = $0.result.modifiedAt, let rhsMod = $1.result.modifiedAt, lhsMod != rhsMod {
                return lhsMod > rhsMod
            }
            let order = $0.result.title.localizedStandardCompare($1.result.title)
            if order != .orderedSame { return order == .orderedAscending }
            return $0.result.id < $1.result.id
        }.prefix(resultLimit).map(\.result)
    }

    private nonisolated static func normalized(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: .current)
    }

    private nonisolated static func words(in value: String) -> [String] {
        value.split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    private nonisolated static func rawWords(in raw: String) -> [String] {
        var result: [String] = []
        var current = ""
        var previous: Character?
        for character in raw {
            if !character.isLetter && !character.isNumber {
                if !current.isEmpty {
                    result.append(normalized(current))
                    current.removeAll(keepingCapacity: true)
                }
                previous = nil
                continue
            }
            if let prev = previous, (prev.isLowercase || prev.isNumber), character.isUppercase, !current.isEmpty {
                result.append(normalized(current))
                current.removeAll(keepingCapacity: true)
            }
            current.append(character)
            previous = character
        }
        if !current.isEmpty { result.append(normalized(current)) }
        return result
    }

    private nonisolated static func subsequenceScore(_ query: String, of option: String) -> Int? {
        var remaining = query[...]
        var firstIndex: Int?
        var lastIndex = 0
        for (index, character) in option.enumerated() where character == remaining.first {
            if firstIndex == nil { firstIndex = index }
            lastIndex = index
            remaining.removeFirst()
            if remaining.isEmpty {
                let start = firstIndex ?? 0
                let gap = max(0, (lastIndex - start + 1) - query.count)
                let tightnessBonus = max(0, 6 - gap / 2)
                let startBonus = max(0, 4 - start / 2)
                return min(45, 35 + tightnessBonus + startBonus)
            }
        }
        return nil
    }
}

private actor LauncherApplicationIndex {
    private var cachedApplications: [LauncherSearchResult] = []
    private var refreshedAt: ContinuousClock.Instant?

    func applications() -> [LauncherSearchResult] {
        if let refreshedAt, refreshedAt.duration(to: .now) < .seconds(60) { return cachedApplications }
        let fileManager = FileManager.default
        let home = fileManager.homeDirectoryForCurrentUser
        let roots = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            home.appendingPathComponent("Applications", isDirectory: true),
            URL(fileURLWithPath: "/System/Applications", isDirectory: true),
        ]
        var appURLs = [URL(fileURLWithPath: "/System/Library/CoreServices/Finder.app", isDirectory: true)]
        for directory in roots {
            guard let enumerator = fileManager.enumerator(
                at: directory, includingPropertiesForKeys: [.isDirectoryKey],
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            ) else { continue }
            for case let url as URL in enumerator {
                if url.pathExtension.lowercased() == "app" {
                    appURLs.append(url)
                    enumerator.skipDescendants()
                } else if enumerator.level >= 4 {
                    enumerator.skipDescendants()
                }
            }
        }
        cachedApplications = appURLs.compactMap(LauncherFileCatalog.application(at:)).sorted {
            $0.title.localizedStandardCompare($1.title) == .orderedAscending
        }
        refreshedAt = .now
        return cachedApplications
    }

    func homeItems(in home: URL) -> [LauncherSearchResult] {
        // An independent, shallow fallback when Spotlight is unavailable. Do not
        // traverse protected folders (Documents, Desktop, Downloads) on typing.
        let children = (try? FileManager.default.contentsOfDirectory(
            at: home,
            includingPropertiesForKeys: [.isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey, .contentTypeKey],
            options: [.skipsHiddenFiles]
        )) ?? []
        return children.prefix(300).compactMap {
            guard !Task.isCancelled, $0.pathExtension.lowercased() != "app" else { return nil }
            return LauncherFileCatalog.result(atURL: $0)
        }
    }

    func folders() -> [LauncherSearchResult] {
        let manager = FileManager.default
        let directories: [FileManager.SearchPathDirectory] = [.downloadsDirectory, .documentDirectory, .desktopDirectory, .applicationDirectory]
        return directories.compactMap { directory in
            guard let url = manager.urls(for: directory, in: .userDomainMask).first else { return nil }
            return LauncherFileCatalog.result(atPath: url.path)
        }
    }
}

private enum LauncherFileCatalog {
    static func application(at url: URL) -> LauncherSearchResult? {
        guard let bundle = Bundle(url: url) else { return nil }
        let bundleName = url.deletingPathExtension().lastPathComponent
        let displayName = bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? bundleName
        return LauncherSearchResult(url: url, title: displayName, kind: .application,
                                    keywords: [bundleName, FileManager.default.displayName(atPath: url.path)])
    }

    static func result(atPath input: String) -> LauncherSearchResult? {
        let path = (input as NSString).expandingTildeInPath
        var directory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: path, isDirectory: &directory) else { return nil }
        let url = URL(fileURLWithPath: path, isDirectory: directory.boolValue).standardizedFileURL
        return result(atURL: url)
    }

    static func result(atURL url: URL) -> LauncherSearchResult {
        let attributes = try? url.resourceValues(
            forKeys: [.isDirectoryKey, .isPackageKey, .fileSizeKey, .contentModificationDateKey, .contentTypeKey]
        )
        let isDirectory = attributes?.isDirectory ?? url.hasDirectoryPath
        if isDirectory, url.pathExtension.lowercased() == "app", let application = application(at: url) {
            return application
        }
        let kind: LauncherSearchResult.Kind = isDirectory && attributes?.isPackage != true ? .folder : .file
        let name = FileManager.default.displayName(atPath: url.path)
        let fileSize = kind == .file ? attributes?.fileSize.map(Int64.init) : nil
        return LauncherSearchResult(
            url: url,
            title: name,
            kind: kind,
            keywords: [url.lastPathComponent],
            fileSize: fileSize,
            modifiedAt: attributes?.contentModificationDate,
            contentType: attributes?.contentType?.identifier
        )
    }
}

@MainActor
private final class LauncherSpotlightQuery {
    private let query = NSMetadataQuery()
    private var continuation: CheckedContinuation<[LauncherSearchResult], Never>?
    private var observer: NSObjectProtocol?
    private var timeout: Task<Void, Never>?

    init(query text: String) {
        query.searchScopes = [NSMetadataQueryIndexedLocalComputerScope]
        let terms = text.split(whereSeparator: \.isWhitespace).prefix(8)
        let predicates = terms.map { term in
            NSCompoundPredicate(orPredicateWithSubpredicates: [
                NSPredicate(format: "%K CONTAINS[cd] %@", NSMetadataItemFSNameKey, String(term)),
                NSPredicate(format: "%K CONTAINS[cd] %@", NSMetadataItemDisplayNameKey, String(term)),
            ])
        }
        query.predicate = predicates.count == 1 ? predicates[0] : NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
        query.sortDescriptors = [NSSortDescriptor(key: NSMetadataItemLastUsedDateKey, ascending: false)]
        query.notificationBatchingInterval = 0.15
    }

    func results() async -> [LauncherSearchResult] {
        await withTaskCancellationHandler {
            guard !Task.isCancelled else { return [] }
            return await withCheckedContinuation { continuation in
                self.continuation = continuation
                observer = NotificationCenter.default.addObserver(
                    forName: .NSMetadataQueryDidFinishGathering, object: query, queue: .main
                ) { [weak self] _ in
                    MainActor.assumeIsolated { self?.finish(collecting: true) }
                }
                timeout = Task { [weak self] in
                    do { try await Task.sleep(for: .milliseconds(800)) } catch { return }
                    self?.finish(collecting: true)
                }
                if !query.start() { finish(collecting: false) }
            }
        } onCancel: {
            Task { @MainActor [weak self] in self?.finish(collecting: false) }
        }
    }

    private func finish(collecting: Bool) {
        guard let continuation else { return }
        self.continuation = nil
        if let observer {
            NotificationCenter.default.removeObserver(observer)
            self.observer = nil
        }
        timeout?.cancel()
        timeout = nil
        var results: [LauncherSearchResult] = []
        if collecting {
            query.disableUpdates()
            results = (0..<min(query.resultCount, 160)).compactMap(result(at:))
            query.enableUpdates()
        }
        query.stop()
        continuation.resume(returning: results)
    }

    private func result(at index: Int) -> LauncherSearchResult? {
        guard let item = query.result(at: index) as? NSMetadataItem,
              let path = item.value(forAttribute: NSMetadataItemPathKey) as? String,
              let fileName = item.value(forAttribute: NSMetadataItemFSNameKey) as? String,
              !fileName.hasPrefix("."), fileName != ".DS_Store",
              !path.contains("/."), !path.contains(".app/"), !path.hasSuffix(".app") else { return nil }
        let contentTypes = item.value(forAttribute: NSMetadataItemContentTypeTreeKey) as? [String] ?? []
        let isFolder = contentTypes.contains("public.folder") && !contentTypes.contains("com.apple.package")
        let url = URL(fileURLWithPath: path, isDirectory: isFolder)
        let title = item.value(forAttribute: NSMetadataItemDisplayNameKey) as? String ?? fileName
        let fileSize = isFolder ? nil : (item.value(forAttribute: NSMetadataItemFSSizeKey) as? NSNumber)?.int64Value
        let modifiedAt = (item.value(forAttribute: NSMetadataItemContentModificationDateKey) as? Date)
            ?? (item.value(forAttribute: NSMetadataItemFSContentChangeDateKey) as? Date)
        let contentType = (item.value(forAttribute: NSMetadataItemContentTypeKey) as? String) ?? contentTypes.first
        return LauncherSearchResult(
            url: url,
            title: title,
            kind: isFolder ? .folder : .file,
            keywords: [fileName],
            fileSize: fileSize,
            modifiedAt: modifiedAt,
            contentType: contentType
        )
    }
}
