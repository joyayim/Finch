import Foundation
import Testing
@testable import FinchKit

@Suite("Launcher Folder Listing")
struct LauncherFolderListingTests {
    @Test("Returns direct visible items without following packages or symbolic links")
    func listsVisibleChildren() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let directory = try createDirectory("Child Folder", in: fixture)
        let app = try createDirectory("Example.app", in: fixture)
        _ = try write("Nested.txt", in: directory)
        _ = try write("Package Content.txt", in: app)
        _ = try write(".Hidden.txt", in: fixture)
        let report = try write("Project Report.txt", in: fixture)
        let link = fixture.appendingPathComponent("Folder Link")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: directory)

        let result = try await LauncherFolderListingService.list(fixture)
        #expect(result.folder.url?.path == fixture.path)
        #expect(result.folder.kind == .folder)
        #expect(result.totalCount == 4)
        let entries = Dictionary(uniqueKeysWithValues: result.entries.map { ($0.result.title, $0) })
        #expect(entries["Child Folder"]?.result.kind == .folder)
        #expect(entries["Example.app"]?.result.kind == .application)
        #expect(entries["Project Report.txt"]?.result.url?.resolvingSymlinksInPath().path == report.resolvingSymlinksInPath().path)
        #expect(entries["Project Report.txt"]?.canOpen == true)
        #expect(entries["Folder Link"]?.canOpen == false)
        await #expect(throws: LauncherFolderListingService.Failure.notFolder) {
            try await LauncherFolderListingService.list(app)
        }
    }

    @Test("Keeps the newest 30 items while counting every visible item")
    func distinguishesCountAndPreview() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let manager = FileManager.default
        for number in 1...35 {
            let name = String(format: "Note %02d.txt", number)
            let item = try write(name, in: fixture)
            // Two entries share the newest timestamp, so their names break the tie.
            let date = Date(timeIntervalSince1970: TimeInterval(min(number, 34)))
            try manager.setAttributes([.modificationDate: date], ofItemAtPath: item.path)
        }

        let result = try await LauncherFolderListingService.list(fixture)
        #expect(result.totalCount == 35)
        #expect(result.entries.count == 30)
        #expect(result.entries.prefix(3).map(\.result.title) == ["Note 34.txt", "Note 35.txt", "Note 33.txt"])
        #expect(result.entries.last?.result.title == "Note 06.txt")
    }

    @Test("An empty folder differs from a missing, non-folder, or denied path")
    func distinguishesFailuresFromEmpty() async throws {
        let fixture = try makeFixture()
        defer { try? FileManager.default.removeItem(at: fixture) }
        let hidden = try write(".private-fixture", in: fixture)
        let empty = try await LauncherFolderListingService.list(fixture)
        #expect(empty.totalCount == 0)
        #expect(empty.entries.isEmpty)

        await #expect(throws: LauncherFolderListingService.Failure.notFound) {
            try await LauncherFolderListingService.list(fixture.appendingPathComponent("does-not-exist"))
        }
        await #expect(throws: LauncherFolderListingService.Failure.notFolder) {
            try await LauncherFolderListingService.list(hidden)
        }

        let denied = try createDirectory("Denied", in: fixture)
        let manager = FileManager.default
        try manager.setAttributes([.posixPermissions: 0o000], ofItemAtPath: denied.path)
        defer { try? manager.setAttributes([.posixPermissions: 0o700], ofItemAtPath: denied.path) }
        if !manager.isReadableFile(atPath: denied.path) {
            await #expect(throws: LauncherFolderListingService.Failure.accessDenied) {
                try await LauncherFolderListingService.list(denied)
            }
        }
    }

    private func makeFixture() throws -> URL {
        try createDirectory(
            "finch-folder-listing-\(UUID().uuidString)", in: FileManager.default.temporaryDirectory.resolvingSymlinksInPath()
        )
    }

    private func createDirectory(_ name: String, in parent: URL) throws -> URL {
        let url = parent.appendingPathComponent(name, isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }

    private func write(_ name: String, in parent: URL) throws -> URL {
        let url = parent.appendingPathComponent(name)
        try Data("isolated Finch fixture".utf8).write(to: url)
        return url
    }
}
