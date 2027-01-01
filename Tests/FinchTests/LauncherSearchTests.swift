import Foundation
import Testing
@testable import FinchKit

@Suite("Launcher Search")
struct LauncherSearchTests {
    @Test("Name, abbreviation, and localized aliases find distinct results")
    func matchesAndDeduplicates() {
        let url = URL(fileURLWithPath: "/Applications/Visual Studio Code.app")
        let result = LauncherSearchResult(url: url, title: "Visual Studio Code", kind: .application, keywords: ["编辑器"])
        let duplicate = LauncherSearchResult(url: url, title: "Code", kind: .application)
        let document = LauncherSearchResult(url: URL(fileURLWithPath: "/tmp/studio notes.pdf"), title: "Studio notes", kind: .file)
        let candidates = [result, duplicate, document]

        #expect(LauncherSearchService.rankedResults(candidates, matching: "ＶＳＣ").map(\.id) == [result.id])
        #expect(LauncherSearchService.rankedResults(candidates, matching: "编辑器").map(\.id) == [result.id])
        #expect(LauncherSearchService.rankedResults(candidates, matching: "code").map(\.id) == [result.id])
        #expect(LauncherSearchService.rankedResults(candidates, matching: "studio").count == 2)
    }

    @Test("Opening the launcher with no query returns up to eight unique suggestions")
    @MainActor
    func loadsInitialSuggestions() async {
        let settings = LauncherSearchResult(command: .settings, title: "Settings", iconName: "gearshape")
        let duplicate = LauncherSearchResult(command: .settings, title: "Preferences", iconName: "gearshape")
        let service = LauncherSearchService(commands: [settings, duplicate])

        let suggestions = await service.search("")
        let ids = suggestions.map(\.id)

        #expect(suggestions.contains(settings))
        #expect(ids.count == Set(ids).count)
        #expect(ids.count <= 8)
    }

    @Test("The Files scope finds a real folder and named file without relying on Spotlight")
    @MainActor
    func findsLocalItems() async throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let folder = root.appendingPathComponent("FinchTestFolder", isDirectory: true)
        let file = root.appendingPathComponent("FinchTest File.txt")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("Launcher test".utf8).write(to: file)
        defer { try? FileManager.default.removeItem(at: root) }

        let service = LauncherSearchService(homeFolder: root)
        for query in ["FinchTest", "FinchTest File"] {
            let files = await service.search(query, scope: .files)
            #expect(files.contains { $0.url?.lastPathComponent == file.lastPathComponent && $0.kind == .file })
        }
        let folders = await service.search(folder.path, scope: .files)
        #expect(folders.contains { $0.url?.lastPathComponent == folder.lastPathComponent && $0.kind == .folder })
        let applications = await service.search("Finder", scope: .applications)
        #expect(applications.contains { $0.url?.lastPathComponent == "Finder.app" && $0.kind == .application })
        let filesInApps = await service.search("FinchTest File", scope: .applications)
        #expect(!filesInApps.contains { $0.url?.lastPathComponent == file.lastPathComponent })
    }

    @Test("Fuzzy subsequence matching and recency prioritize matching filenames")
    func fuzzyMatchesAndPrioritizesRecency() {
        let olderDate = Date(timeIntervalSince1970: 1_700_000_000)
        let newerDate = Date(timeIntervalSince1970: 1_700_100_000)

        let swiftFile = LauncherSearchResult(
            url: URL(fileURLWithPath: "/tmp/LauncherSearchService.swift"),
            title: "LauncherSearchService.swift",
            kind: .file,
            modifiedAt: olderDate
        )
        let folder = LauncherSearchResult(
            url: URL(fileURLWithPath: "/tmp/IslandAssets", isDirectory: true),
            title: "IslandAssets",
            kind: .folder
        )
        let recentFile = LauncherSearchResult(
            url: URL(fileURLWithPath: "/tmp/ReportArchive.pdf"),
            title: "ReportArchive.pdf",
            kind: .file,
            modifiedAt: olderDate
        )
        let newerFile = LauncherSearchResult(
            url: URL(fileURLWithPath: "/tmp/ReportCurrent.pdf"),
            title: "ReportCurrent.pdf",
            kind: .file,
            modifiedAt: newerDate
        )
        let keywordOnly = LauncherSearchResult(
            url: URL(fileURLWithPath: "/tmp/Notes.txt"),
            title: "Notes.txt",
            kind: .file,
            keywords: ["report"]
        )

        #expect(LauncherSearchService.rankedResults([swiftFile], matching: "lnch").map(\.id) == [swiftFile.id])
        #expect(LauncherSearchService.rankedResults([swiftFile], matching: "lss").map(\.id) == [swiftFile.id])
        #expect(LauncherSearchService.rankedResults([folder], matching: "isas").map(\.id) == [folder.id])

        let reportRanking = LauncherSearchService.rankedResults(
            [keywordOnly, recentFile, newerFile],
            matching: "report"
        )
        #expect(reportRanking.map(\.id) == [newerFile.id, recentFile.id, keywordOnly.id])

        let recentRanking = LauncherSearchService.rankedResults(
            [keywordOnly, recentFile, newerFile],
            matching: "report",
            recentIDs: [recentFile.id]
        )
        #expect(recentRanking.first?.id == recentFile.id)
    }

    @Test("LauncherFileFilter filters files by capsule category, query prefix, and populates metadata")
    @MainActor
    func filtersFilesAndPopulatesMetadata() async throws {
        let root = FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        let folder = root.appendingPathComponent("FinchDocsFolder", isDirectory: true)
        let docFile = root.appendingPathComponent("FinchGuide.md")
        let imgFile = root.appendingPathComponent("FinchCover.png")
        let codeFile = root.appendingPathComponent("FinchCode.swift")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("# Finch guide".utf8).write(to: docFile)
        try Data([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]).write(to: imgFile)
        try Data("let value = 42\n".utf8).write(to: codeFile)
        defer { try? FileManager.default.removeItem(at: root) }

        let service = LauncherSearchService(homeFolder: root)

        let all = await service.search("Finch", scope: .files, filter: .all)
        #expect(all.contains { $0.url?.lastPathComponent == docFile.lastPathComponent })
        #expect(all.contains { $0.url?.lastPathComponent == imgFile.lastPathComponent })
        #expect(all.contains { $0.url?.lastPathComponent == codeFile.lastPathComponent })
        #expect(all.contains { $0.url?.lastPathComponent == folder.lastPathComponent })

        let loadedCode = try #require(all.first { $0.url?.lastPathComponent == codeFile.lastPathComponent })
        #expect(loadedCode.fileSize == Int64("let value = 42\n".utf8.count))
        #expect(loadedCode.modifiedAt != nil)
        #expect(loadedCode.contentType != nil)

        let docs = await service.search("Finch", scope: .files, filter: .documents)
        #expect(docs.contains { $0.url?.lastPathComponent == docFile.lastPathComponent })
        #expect(!docs.contains { $0.url?.lastPathComponent == codeFile.lastPathComponent })
        #expect(!docs.contains { $0.url?.lastPathComponent == imgFile.lastPathComponent })
        #expect(!docs.contains { $0.url?.lastPathComponent == folder.lastPathComponent })

        let images = await service.search("Finch", scope: .files, filter: .images)
        #expect(images.contains { $0.url?.lastPathComponent == imgFile.lastPathComponent })
        #expect(!images.contains { $0.url?.lastPathComponent == docFile.lastPathComponent })

        let code = await service.search("Finch", scope: .files, filter: .code)
        #expect(code.contains { $0.url?.lastPathComponent == codeFile.lastPathComponent })
        #expect(!code.contains { $0.url?.lastPathComponent == docFile.lastPathComponent })

        let folders = await service.search("Finch", scope: .files, filter: .folders)
        #expect(folders.contains { $0.url?.lastPathComponent == folder.lastPathComponent })
        #expect(!folders.contains { $0.url?.lastPathComponent == docFile.lastPathComponent })

        let prefixCode = await service.search("code: Finch", scope: .files)
        #expect(prefixCode.contains { $0.url?.lastPathComponent == codeFile.lastPathComponent })
        #expect(!prefixCode.contains { $0.url?.lastPathComponent == imgFile.lastPathComponent })

        let prefixDocEN = await service.search("doc: Finch", scope: .files)
        #expect(prefixDocEN.contains { $0.url?.lastPathComponent == docFile.lastPathComponent })
        #expect(!prefixDocEN.contains { $0.url?.lastPathComponent == codeFile.lastPathComponent })

        let prefixDocZH = await service.search("文档: Finch", scope: .files)
        #expect(prefixDocZH.contains { $0.url?.lastPathComponent == docFile.lastPathComponent })
        #expect(!prefixDocZH.contains { $0.url?.lastPathComponent == imgFile.lastPathComponent })

        let prefixImg = await service.search("img: Finch", scope: .files)
        #expect(prefixImg.contains { $0.url?.lastPathComponent == imgFile.lastPathComponent })
        #expect(!prefixImg.contains { $0.url?.lastPathComponent == codeFile.lastPathComponent })

        let prefixDir = await service.search("dir: Finch", scope: .files)
        #expect(prefixDir.contains { $0.url?.lastPathComponent == folder.lastPathComponent })
        #expect(!prefixDir.contains { $0.url?.lastPathComponent == docFile.lastPathComponent })
    }
}
