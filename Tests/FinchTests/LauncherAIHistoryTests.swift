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

    @Test("Multi-turn conversations support creation, appending, updating, deleting, and reload")
    func managesMultiTurnConversations() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("history.json")
        let history = LauncherAIHistory(fileURL: file)

        let first = history.createConversation(messages: [
            .init(role: .user, content: "First line\nSecond line"),
            .init(role: .assistant, content: "Initial reply"),
        ])
        #expect(first.title == "First line")

        let second = history.createConversation(messages: [
            .init(role: .user, content: "Another topic"),
        ])
        #expect(history.conversations.map(\.id) == [second.id, first.id])

        #expect(history.appendMessage(.init(role: .user, content: "   "), to: first.id) == nil)
        let extended = try #require(history.appendMessage(.init(role: .user, content: "Follow up"), to: first.id))
        #expect(extended.messages.count == 3)
        #expect(history.conversations.first?.id == first.id)

        let retried = try #require(history.updateMessages([
            .init(role: .user, content: "First line\nSecond line"),
            .init(role: .assistant, content: "Initial reply"),
            .init(role: .user, content: "Follow up"),
            .init(role: .assistant, content: "Retried reply"),
        ], for: first.id))
        #expect(retried.messages.last == .init(role: .assistant, content: "Retried reply"))

        let reopened = LauncherAIHistory(fileURL: file)
        #expect(reopened.conversations.map(\.id) == [first.id, second.id])
        #expect(reopened.conversations.first?.messages == retried.messages)
        #expect(!reopened.hasStorageError)

        reopened.deleteConversation(id: first.id)
        let afterDelete = LauncherAIHistory(fileURL: file)
        #expect(afterDelete.conversations.map(\.id) == [second.id])
    }

    @Test("Legacy single-turn history migrates automatically to conversations")
    func migratesLegacyEntries() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appendingPathComponent("history.json")

        let legacyDate = Date(timeIntervalSince1970: 1_700_000_000)
        let legacyEntry = LauncherAIHistory.Entry(
            id: UUID(),
            question: "Legacy question",
            answer: "Legacy answer",
            date: legacyDate
        )
        let legacyData = try JSONEncoder().encode([legacyEntry])
        try legacyData.write(to: file)

        let history = LauncherAIHistory(fileURL: file)
        #expect(!history.hasStorageError)
        #expect(history.conversations.count == 1)
        let migrated = try #require(history.conversations.first)
        #expect(migrated.id == legacyEntry.id)
        #expect(migrated.title == "Legacy question")
        #expect(migrated.messages == [
            .init(role: .user, content: "Legacy question"),
            .init(role: .assistant, content: "Legacy answer"),
        ])
        #expect(migrated.updatedAt == legacyDate)

        history.appendMessage(.init(role: .user, content: "Continue here"), to: migrated.id)
        let reloaded = LauncherAIHistory(fileURL: file)
        #expect(reloaded.conversations.first?.messages.count == 3)
        #expect(reloaded.conversations.first?.messages.last == .init(role: .user, content: "Continue here"))
        #expect(!reloaded.hasStorageError)
    }
}
