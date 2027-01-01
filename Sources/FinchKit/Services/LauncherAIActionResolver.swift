import Foundation
import UniformTypeIdentifiers

@MainActor
enum LauncherAIActionResolver {
    enum Resolution: Equatable {
        case ready(LauncherSearchResult)
        case ambiguous([LauncherSearchResult])
        case notFound
        case notAvailableInWorkbench
    }

    static func resolve(
        _ intent: LauncherAIActionRouting.Intent,
        searchService: LauncherSearchService,
        language: ResolvedLanguage
    ) async -> Resolution {
        switch intent {
        case .workbench:
            return .ready(LauncherSearchResult(
                command: .tab(.finch), title: L10n.settingsTabFinchTitle(language), iconName: IslandTab.finch.iconName
            ))
        case .open(let target, let inWorkbench):
            let name = target.folding(options: [.caseInsensitive, .widthInsensitive], locale: .current)
            if agentWorkbenchNames.contains(name) {
                return .ready(LauncherSearchResult(
                    command: .agentWorkbench,
                    title: AgentObservabilityCopy.workbenchTitle(language),
                    iconName: "wrench.and.screwdriver"
                ))
            }

            if let url = explicitWebURL(target) {
                guard !inWorkbench else { return .notAvailableInWorkbench }
                return .ready(LauncherSearchResult(url: url, title: url.host ?? target, kind: .file))
            }

            let candidates: [LauncherSearchResult]
            if inWorkbench {
                candidates = searchService.searchCommands(target)
            } else {
                candidates = await searchService.search(target)
            }
            guard !Task.isCancelled else { return .notFound }
            let matches = LauncherAIActionRouting.matchingCandidates(candidates, target: target, inWorkbench: inWorkbench)
            let safeMatches = matches.filter { canPropose($0) }
            guard let first = safeMatches.first else { return inWorkbench ? .notAvailableInWorkbench : .notFound }
            if safeMatches.count == 1 { return .ready(first) }
            return .ambiguous(safeMatches)
        }
    }

    private static let agentWorkbenchNames: Set<String> = [
        "agent 工作台", "agent工作台", "ai 代理工作台", "ai代理工作台", "finch agent 工作台", "finch agent工作台",
        "agent workbench", "ai agent workbench", "finch agent workbench", "agent ワークベンチ"
    ]

    /// Only explicit web URLs may bypass the local search index, and the URL
    /// shown for confirmation must be the one that will be opened.
    private static func explicitWebURL(_ target: String) -> URL? {
        guard !target.contains("\\"),
              !target.unicodeScalars.contains(where: CharacterSet.whitespacesAndNewlines.union(.controlCharacters).contains),
              let components = URLComponents(string: target),
              let scheme = components.scheme?.lowercased(), scheme == "https" || scheme == "http",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil,
              components.port.map({ (1...65_535).contains($0) }) ?? true,
              let url = components.url, url.absoluteString == target else { return nil }
        return url
    }

    static func canPropose(_ result: LauncherSearchResult, allowSymlinks: Bool = true) -> Bool {
        switch result.destination {
        case .command:
            return true
        case .url(let url):
            guard url.isFileURL else { return false }
            if !allowSymlinks {
                let freshURL = URL(fileURLWithPath: url.path)
                guard let values = try? freshURL.resourceValues(
                    forKeys: [.isSymbolicLinkKey, .isDirectoryKey]
                ), values.isSymbolicLink == false else { return false }
                if result.kind == .folder || result.kind == .application {
                    guard values.isDirectory == true else { return false }
                }
            }
            if result.kind == .application { return url.pathExtension.lowercased() == "app" }
            if result.kind == .folder { return true }

            // NSWorkspace may execute scripts, shortcuts, or other launchable
            // items when opening a filename. Keep the action to documents.
            let file = url.resolvingSymlinksInPath()
            let fileExtension = file.pathExtension.lowercased()
            guard let values = try? file.resourceValues(forKeys: [.isRegularFileKey, .isAliasFileKey]),
                  values.isRegularFile == true, values.isAliasFile != true,
                  !FileManager.default.isExecutableFile(atPath: file.path),
                  !excludedDocumentExtensions.contains(fileExtension) else { return false }
            if let type = (try? file.resourceValues(forKeys: [.contentTypeKey]))?.contentType {
                return !type.conforms(to: .script) && (
                    type.conforms(to: .text) || type.conforms(to: .pdf) || type.conforms(to: .image)
                        || type.conforms(to: .audio) || type.conforms(to: .movie)
                        || documentExtensions.contains(fileExtension)
                )
            }
            // Launch Services may be unavailable even when file metadata can
            // be read. Only known document extensions qualify in that case.
            return documentExtensions.contains(fileExtension)
        }
    }

    private static let excludedDocumentExtensions: Set<String> = [
        "command", "desktop", "inetloc", "mobileconfig", "scpt", "terminal", "url", "webloc", "workflow"
    ]
    private static let documentExtensions: Set<String> = [
        "txt", "md", "markdown", "rtf", "csv", "tsv", "pdf",
        "doc", "docx", "xls", "xlsx", "ppt", "pptx", "pages", "numbers", "key",
        "png", "jpg", "jpeg", "gif", "webp", "heic", "tif", "tiff",
        "mp3", "m4a", "wav", "aiff", "mp4", "mov", "m4v"
    ]
}
