import Foundation
import Testing
@testable import FinchKit

@Suite("Launcher AI History")
@MainActor
struct LauncherAIHistoryTests {
    @Test("History persists complete replies and retains repeated questions")
    func persistsCompleteReplies() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("history.json")
        let history = LauncherAIHistory(fileURL: file)
        #expect(history.entries.isEmpty)
        #expect(!history.hasStorageError)
        let original = try #require(history.append(question: "苹果是什么？", answer: "一种水果。\n也可以指一家公司。"))
        let second = try #require(history.append(question: "苹果是什么？", answer: "常见的水果。"))
        let reopened = LauncherAIHistory(fileURL: file)
        #expect(reopened.entries == [second, original])
        #expect(!reopened.hasStorageError)
        let attributes = try FileManager.default.attributesOfItem(atPath: file.path)
        #expect(attributes[.posixPermissions] as? Int == 0o600)
    }

    @Test("Only the most recent successful questions are retained")
    func retainsNewestEntries() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("history.json")
        let history = LauncherAIHistory(fileURL: file)
        let capacity = LauncherAIHistory.maximumEntries
        for index in 0...capacity {
            history.append(question: "Question \(index)", answer: "Answer \(index)")
        }
        #expect(history.append(question: " ", answer: "Nonempty") == nil)
        #expect(history.append(question: "Nonempty", answer: " \n") == nil)
        #expect(LauncherAIHistory(fileURL: file).entries.map(\.question) ==
                (1...capacity).reversed().map { "Question \($0)" })
    }

    @Test("Clearing history also removes it from disk")
    func clearsPersistedHistory() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("history.json")
        let history = LauncherAIHistory(fileURL: file)
        history.append(question: "Question", answer: "Answer")
        try history.clear()
        try history.clear()
        #expect(history.entries.isEmpty)
        #expect(!FileManager.default.fileExists(atPath: file.path))
        let reopened = LauncherAIHistory(fileURL: file)
        #expect(reopened.entries.isEmpty)
        #expect(!reopened.hasStorageError)
    }

    @Test("A failed write preserves the current session’s history and reports the error")
    func keepsHistoryAfterFailedWrite() throws {
        let invalidDirectory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: invalidDirectory) }
        try Data().write(to: invalidDirectory)
        let file = invalidDirectory.appendingPathComponent("history.json")
        let history = LauncherAIHistory(fileURL: file)
        let entry = try #require(history.append(question: "Question", answer: "Answer"))
        #expect(history.entries == [entry])
        #expect(history.hasStorageError)
    }
}
