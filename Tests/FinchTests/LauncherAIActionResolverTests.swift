import Foundation
import Testing
@testable import FinchKit

@MainActor
@Suite("Launcher AI Action Resolution")
struct LauncherAIActionResolverTests {
    @Test("Workbench requests resolve to the right internal destination")
    func resolvesInternalCommands() async {
        let calendar = LauncherSearchResult(
            command: .tab(.calendar), title: "日历", iconName: "calendar", keywords: ["Calendar"]
        )
        let searchService = LauncherSearchService(commands: [calendar])

        let finch = await LauncherAIActionResolver.resolve(.workbench, searchService: searchService, language: .zhHans)
        let agent = await LauncherAIActionResolver.resolve(
            .open(target: "Finch Agent 工作台", inWorkbench: true), searchService: searchService, language: .zhHans
        )
        let tab = await LauncherAIActionResolver.resolve(
            .open(target: "Calendar", inWorkbench: true), searchService: searchService, language: .zhHans
        )
        let external = await LauncherAIActionResolver.resolve(
            .open(target: "Finder", inWorkbench: true), searchService: searchService, language: .zhHans
        )

        guard case .ready(let finchDestination) = finch, case .ready(let agentDestination) = agent else {
            Issue.record("Expected both workbenches to resolve to a confirmation card")
            return
        }
        #expect(finchDestination.destination == .command(.tab(.finch)))
        #expect(agentDestination.destination == .command(.agentWorkbench))
        #expect(tab == .ready(calendar))
        #expect(external == .notAvailableInWorkbench)
    }

    @Test("An explicit web URL retains its full destination and does not open inside Finch")
    func preservesWebDestination() async {
        let searchService = LauncherSearchService()
        let destination = "https://example.com/Finch%20Setup?tab=ai#models"
        let external = await LauncherAIActionResolver.resolve(
            .open(target: destination, inWorkbench: false), searchService: searchService, language: .en
        )
        let internalRequest = await LauncherAIActionResolver.resolve(
            .open(target: destination, inWorkbench: true), searchService: searchService, language: .en
        )
        let withUserInfo = await LauncherAIActionResolver.resolve(
            .open(target: "https://login@example.com/Finch", inWorkbench: false),
            searchService: searchService, language: .en
        )

        guard case .ready(let proposal) = external else {
            Issue.record("Expected the explicit URL to resolve to a confirmation card")
            return
        }
        #expect(proposal.url?.absoluteString == destination)
        #expect(internalRequest == .notAvailableInWorkbench)
        #expect(withUserInfo == .notFound)
    }

    @Test("A local path can stage a document but cannot stage an executable as a document")
    func resolvesLocalDocumentAndRejectsExecutable() async throws {
        let manager = FileManager.default
        let root = manager.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try manager.createDirectory(at: root, withIntermediateDirectories: true)
        defer { try? manager.removeItem(at: root) }
        let document = root.appendingPathComponent("Meeting Notes.txt")
        let executable = root.appendingPathComponent("Executable.txt")
        try Data("Finch test document".utf8).write(to: document)
        try Data("Finch test executable".utf8).write(to: executable)
        try manager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: executable.path)

        let searchService = LauncherSearchService(homeFolder: root)
        let documentResult = await LauncherAIActionResolver.resolve(
            .open(target: document.path, inWorkbench: false), searchService: searchService, language: .en
        )
        let executableResult = await LauncherAIActionResolver.resolve(
            .open(target: executable.path, inWorkbench: false), searchService: searchService, language: .en
        )

        guard case .ready(let proposal) = documentResult else {
            Issue.record("Expected the exact document path to resolve to a confirmation card")
            return
        }
        #expect(proposal.url?.path == document.path)
        #expect(executableResult == .notFound)
    }
}
