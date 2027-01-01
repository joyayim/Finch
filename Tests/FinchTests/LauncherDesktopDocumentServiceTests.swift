import CoreGraphics
import CoreText
import Darwin
import Foundation
import XCTest
@testable import FinchKit

final class LauncherDesktopDocumentServiceTests: XCTestCase {
    func testIntentRequiresAnExplicitDesktopDocument() {
        for (query, name) in [
            ("总结一下桌面上的 `会议纪要.md` 的主要内容。", "会议纪要.md"),
            ("請幫我總結我桌面上的《年度報告.PDF》", "年度報告.PDF"),
            ("Summarize \"Team Plan.txt\" on my desktop", "Team Plan.txt"),
            ("Please summarise my desktop file report.markdown.", "report.markdown"),
        ] {
            XCTAssertEqual(LauncherDesktopDocumentService.intent(for: query), name, query)
        }
        for query in [
            "Summarize report.txt", "Find report.txt on my desktop", "Summarize my desktop",
            "Summarize desktop plan.docx", "总结桌面上的 ../private.txt", "总结桌面上的 .hidden.txt",
            "Summarize Desktop notes.txt and files/other.txt",
        ] {
            XCTAssertNil(LauncherDesktopDocumentService.intent(for: query), query)
        }
    }

    func testReadsOnlyOneNamedRegularFile() async throws {
        let parent = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let desktop = parent.appendingPathComponent("Desktop", isDirectory: true)
        try FileManager.default.createDirectory(at: desktop, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: parent) }
        let outside = parent.appendingPathComponent("outside.txt")
        try Data("Outside the Desktop".utf8).write(to: outside)
        let namedFile = desktop.appendingPathComponent("Meeting Notes.md")
        try Data("\u{FEFF}# Agenda\n- Ship the new build 👩‍💻".utf8).write(to: namedFile)
        try FileManager.default.createSymbolicLink(at: desktop.appendingPathComponent("link.txt"), withDestinationURL: outside)
        try FileManager.default.createDirectory(at: desktop.appendingPathComponent("directory.txt"), withIntermediateDirectories: false)
        let hiddenFile = desktop.appendingPathComponent("finder-hidden.txt")
        try Data("Hidden".utf8).write(to: hiddenFile)
        XCTAssertEqual(chflags(hiddenFile.path, UInt32(UF_HIDDEN)), 0)
        try Data(" \n\t".utf8).write(to: desktop.appendingPathComponent("empty.txt"))
        try Data(String(repeating: "a", count: 12_001).utf8).write(to: desktop.appendingPathComponent("oversized.md"))
        try Data([0xFF, 0x80]).write(to: desktop.appendingPathComponent("binary.txt"))

        let text = try await LauncherDesktopDocumentService.read("Meeting Notes.md", desktop: desktop)
        XCTAssertEqual(text, "# Agenda\n- Ship the new build 👩‍💻")
        for (name, expected) in [
            ("../outside.txt", .invalidName), (".hidden.txt", .invalidName),
            ("missing.txt", .notFound), ("link.txt", .unsupported), ("directory.txt", .unsupported),
            ("finder-hidden.txt", .unsupported), ("empty.txt", .empty), ("oversized.md", .tooLarge),
            ("binary.txt", .unreadable), ("invalid.docx", .unsupported),
        ] as [(String, LauncherDesktopDocumentService.Failure)] {
            do {
                _ = try await LauncherDesktopDocumentService.read(name, desktop: desktop)
                XCTFail("Read unexpectedly succeeded for \(name)")
            } catch let error as LauncherDesktopDocumentService.Failure {
                XCTAssertEqual(error, expected, name)
            }
        }
    }

    func testExtractsPDFTextAndReportsMissingText() async throws {
        let desktop = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: desktop, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: desktop) }
        try makePDF(text: "Release checklist").write(to: desktop.appendingPathComponent("checklist.pdf"))
        try makePDF(text: nil).write(to: desktop.appendingPathComponent("blank.pdf"))

        let text = try await LauncherDesktopDocumentService.read("checklist.pdf", desktop: desktop)
        XCTAssertEqual(text, "Release checklist")
        do {
            _ = try await LauncherDesktopDocumentService.read("blank.pdf", desktop: desktop)
            XCTFail("A PDF without a text layer unexpectedly returned text")
        } catch let error as LauncherDesktopDocumentService.Failure {
            XCTAssertEqual(error, .empty)
        }
    }

    private func makePDF(text: String?) throws -> Data {
        let data = NSMutableData()
        var bounds = CGRect(x: 0, y: 0, width: 200, height: 100)
        let consumer = try XCTUnwrap(CGDataConsumer(data: data as CFMutableData))
        let context = try XCTUnwrap(CGContext(consumer: consumer, mediaBox: &bounds, nil))
        context.beginPDFPage(nil)
        if let text {
            let font = CTFontCreateWithName("Helvetica" as CFString, 12, nil)
            let attributed = NSAttributedString(string: text, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font])
            let line = CTLineCreateWithAttributedString(attributed)
            context.textPosition = CGPoint(x: 10, y: 50)
            CTLineDraw(line, context)
        }
        context.endPDFPage()
        context.closePDF()
        return data as Data
    }

}
