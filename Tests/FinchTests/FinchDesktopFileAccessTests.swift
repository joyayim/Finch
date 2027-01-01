import CoreGraphics
import CoreText
import Darwin
import Foundation
import XCTest
@testable import FinchKit

final class FinchDesktopFileAccessTests: XCTestCase {
    func testDiscoveryUsesNamesAndStaysWithinVisibleDesktopFiles() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try fixture.write("Projects/Q4/Résumé.md", text: "Release checklist only in the body")
        try fixture.write("Projects/metrics.csv", text: "team,total\nFinch,27")
        try fixture.write("Résumé.md", text: "A second match")
        try fixture.write(".private/ignored.md", text: "Hidden folder")
        try fixture.write("Tools.app/package.md", text: "Application payload")
        try fixture.write("finder-hidden.md", text: "UF_HIDDEN")
        XCTAssertEqual(chflags(fixture.url("finder-hidden.md").path, UInt32(UF_HIDDEN)), 0)
        let outside = fixture.parent.appendingPathComponent("outside.txt")
        try Data("Outside".utf8).write(to: outside)
        try FileManager.default.linkItem(at: outside, to: fixture.url("hardlink.txt"))
        try FileManager.default.createSymbolicLink(at: fixture.url("link.txt"), withDestinationURL: outside)
        try FileManager.default.createSymbolicLink(at: fixture.url("shortcut"), withDestinationURL: fixture.parent)
        XCTAssertEqual(mkfifo(fixture.url("pipe.txt").path, S_IRUSR | S_IWUSR), 0)

        let listing = try await FinchDesktopFileAccess.discover(desktop: fixture.desktop)
        XCTAssertEqual(Set(listing.files.map(\.relativePath)), [
            "Projects/Q4/Résumé.md", "Projects/metrics.csv", "Résumé.md"
        ])
        XCTAssertEqual(listing.folders, ["Projects", "Projects/Q4"])
        XCTAssertFalse(listing.isLimited)
        let search = try await FinchDesktopFileAccess.discover(
            desktop: fixture.desktop, folder: "Projects", matching: "resume"
        )
        XCTAssertEqual(search.files.map(\.relativePath), ["Projects/Q4/Résumé.md"])
        let contentSearch = try await FinchDesktopFileAccess.discover(desktop: fixture.desktop, matching: "checklist")
        XCTAssertTrue(contentSearch.files.isEmpty)

        for path in ["../outside.txt", "Projects//metrics.csv", "/Projects/metrics.csv", ".private/ignored.md"] {
            await expect(.invalidPath) { try await FinchDesktopFileAccess.locate(path, desktop: fixture.desktop) }
        }
        for path in ["shortcut/outside.txt", "link.txt", "hardlink.txt", "pipe.txt", "finder-hidden.md", "Tools.app/package.md"] {
            await expect(.unsupported) { try await FinchDesktopFileAccess.locate(path, desktop: fixture.desktop) }
        }
    }

    func testExactLocateReadsOnlyReviewedFileAndRejectsStaleMetadata() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        try fixture.write("Reports/notes.md", text: "alpha\nbetagamma\n")
        let candidate = try await FinchDesktopFileAccess.locate("Reports/notes.md", desktop: fixture.desktop)
        let source = try await FinchDesktopFileAccess.read(candidate, desktop: fixture.desktop, maxCharacters: 9)
        XCTAssertEqual(source.sections, [.init(location: "L1–L2", text: "alpha\nbet")])
        XCTAssertTrue(source.isTruncated)
        XCTAssertEqual(source.candidate, candidate)

        // Replace the approved file even though the new file is the same length.
        try Data("other\ndifferent\n".utf8).write(to: fixture.url("Reports/notes.md"), options: .atomic)
        try FileManager.default.setAttributes([.modificationDate: candidate.modifiedAt], ofItemAtPath: fixture.url("Reports/notes.md").path)
        await expect(.changed) { try await FinchDesktopFileAccess.read(candidate, desktop: fixture.desktop) }
        let replacement = try await FinchDesktopFileAccess.locate("Reports/notes.md", desktop: fixture.desktop)
        let reread = try await FinchDesktopFileAccess.read(replacement, desktop: fixture.desktop)
        XCTAssertEqual(reread.sections.first?.text, "other\ndifferent")
    }

    func testExtractsUTF16TabularTextAndCitesPDFPages() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        var tsv = Data([0xFF, 0xFE])
        tsv.append(try XCTUnwrap("\r\nteam\ttotal\r\n\r\nFinch\t27".data(using: .utf16LittleEndian)))
        try tsv.write(to: fixture.url("metrics.tsv"))
        try makePDF(["Release checklist", "Review due Monday"]).write(to: fixture.url("guide.pdf"))

        let table = try await FinchDesktopFileAccess.locate("metrics.tsv", desktop: fixture.desktop)
        XCTAssertEqual(table.format, .tsv)
        let tableSource = try await FinchDesktopFileAccess.read(table, desktop: fixture.desktop)
        XCTAssertEqual(tableSource.sections, [.init(location: "L2–L4", text: "team\ttotal\n\nFinch\t27")])
        XCTAssertFalse(tableSource.isTruncated)

        let pdf = try await FinchDesktopFileAccess.locate("guide.pdf", desktop: fixture.desktop)
        let pdfSource = try await FinchDesktopFileAccess.read(pdf, desktop: fixture.desktop)
        XCTAssertEqual(pdfSource.sections, [
            .init(location: "p. 1", text: "Release checklist"), .init(location: "p. 2", text: "Review due Monday")
        ])
        XCTAssertFalse(pdfSource.isTruncated)
    }

    func testReportsDiscoveryAndReadLimits() async throws {
        let fixture = try Fixture()
        defer { fixture.remove() }
        let deepest = "one/two/three/four/five/six/seven/last.txt"
        try fixture.write(deepest, text: "Narrow the search")
        try Data(repeating: 0x61, count: 600_000).write(to: fixture.url("large.txt"))
        try Data([0, 0x80, 0xff]).write(to: fixture.url("invalid.json"))
        let listing = try await FinchDesktopFileAccess.discover(desktop: fixture.desktop)
        XCTAssertTrue(listing.isLimited)
        XCTAssertEqual(Set(listing.files.map(\.name)), ["large.txt", "invalid.json"])
        let narrowed = try await FinchDesktopFileAccess.discover(desktop: fixture.desktop, folder: "one/two")
        XCTAssertEqual(narrowed.files.map(\.relativePath), [deepest])
        let exact = try await FinchDesktopFileAccess.locate(deepest, desktop: fixture.desktop)
        XCTAssertEqual(exact.relativePath, deepest)
        let large = try await FinchDesktopFileAccess.locate("large.txt", desktop: fixture.desktop)
        await expect(.tooLarge) { try await FinchDesktopFileAccess.read(large, desktop: fixture.desktop) }
        let invalid = try await FinchDesktopFileAccess.locate("invalid.json", desktop: fixture.desktop)
        await expect(.unreadable) { try await FinchDesktopFileAccess.read(invalid, desktop: fixture.desktop) }
    }

    private func expect<T>(
        _ expected: FinchDesktopFileAccess.Failure,
        file: StaticString = #filePath, line: UInt = #line,
        _ action: () async throws -> T
    ) async {
        do {
            _ = try await action()
            XCTFail("Expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? FinchDesktopFileAccess.Failure, expected, file: file, line: line)
        }
    }

    private struct Fixture {
        let parent = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        var desktop: URL { parent.appendingPathComponent("Desktop", isDirectory: true) }

        init() throws { try FileManager.default.createDirectory(at: desktop, withIntermediateDirectories: true) }

        func url(_ path: String) -> URL { desktop.appendingPathComponent(path) }

        func write(_ path: String, text: String) throws {
            let file = url(path)
            try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try Data(text.utf8).write(to: file)
        }

        func remove() { try? FileManager.default.removeItem(at: parent) }
    }

    private func makePDF(_ pages: [String]) throws -> Data {
        let data = NSMutableData()
        let consumer = try XCTUnwrap(CGDataConsumer(data: data as CFMutableData))
        var bounds = CGRect(x: 0, y: 0, width: 200, height: 100)
        let context = try XCTUnwrap(CGContext(consumer: consumer, mediaBox: &bounds, nil))
        let font = CTFontCreateWithName("Helvetica" as CFString, 12, nil)
        for text in pages {
            context.beginPDFPage(nil)
            let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            context.textPosition = CGPoint(x: 10, y: 50)
            CTLineDraw(CTLineCreateWithAttributedString(attributed), context)
            context.endPDFPage()
        }
        context.closePDF()
        return data as Data
    }
}
