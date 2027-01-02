import Darwin
import Foundation
import Observation

@MainActor
@Observable
final class LauncherAIHistory {
    struct Entry: Identifiable, Codable, Equatable {
        let id: UUID
        let question: String
        let answer: String
        let date: Date
    }

    struct Conversation: Identifiable, Codable, Equatable {
        let id: UUID
        var title: String
        var messages: [LauncherAIClient.ChatMessage]
        var updatedAt: Date
    }

    static let maximumEntries = 30
    static let maximumConversations = 30
    static let shared = LauncherAIHistory(
        fileURL: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Finch", isDirectory: true)
            .appendingPathComponent("launcher_ai_history.json", isDirectory: false)
    )

    private let fileURL: URL?
    private(set) var conversations: [Conversation] = []
    private(set) var hasStorageError = false

    var entries: [Entry] {
        conversations.compactMap { conversation in
            guard let firstUser = conversation.messages.first(where: { $0.role == .user }),
                  let lastAssistant = conversation.messages.last(where: { $0.role == .assistant }) else {
                return nil
            }
            return Entry(
                id: conversation.id,
                question: firstUser.content,
                answer: lastAssistant.content,
                date: conversation.updatedAt
            )
        }
    }

    init(fileURL: URL?) {
        self.fileURL = fileURL
        guard let fileURL else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            if let savedConversations = try? decoder.decode([Conversation].self, from: data) {
                conversations = Array(savedConversations.prefix(Self.maximumConversations))
            } else {
                let savedEntries = try decoder.decode([Entry].self, from: data)
                conversations = savedEntries.prefix(Self.maximumConversations).map { entry in
                    Conversation(
                        id: entry.id,
                        title: Self.makeTitle(from: entry.question),
                        messages: [
                            .init(role: .user, content: entry.question),
                            .init(role: .assistant, content: entry.answer),
                        ],
                        updatedAt: entry.date
                    )
                }
            }
        } catch where isMissingFile(error) {
            return
        } catch {
            hasStorageError = true
        }
    }

    static func makeTitle(from text: String) -> String {
        let firstLine = text
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first(where: { !$0.isEmpty }) ?? ""
        if firstLine.count > 60 {
            return String(firstLine.prefix(60)) + "…"
        }
        return firstLine
    }

    @discardableResult
    func createConversation(
        title: String = "",
        messages: [LauncherAIClient.ChatMessage] = []
    ) -> Conversation {
        let nonBlankMessages = messages.filter {
            !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        let resolvedTitle: String
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedTitle.isEmpty {
            resolvedTitle = Self.makeTitle(from: trimmedTitle)
        } else if let firstUser = nonBlankMessages.first(where: { $0.role == .user }) {
            resolvedTitle = Self.makeTitle(from: firstUser.content)
        } else {
            resolvedTitle = ""
        }
        let conversation = Conversation(
            id: UUID(),
            title: resolvedTitle,
            messages: nonBlankMessages,
            updatedAt: .now
        )
        var updated = [conversation]
        updated.append(contentsOf: conversations.prefix(Self.maximumConversations - 1))
        conversations = updated
        persistSave()
        return conversation
    }

    @discardableResult
    func appendMessage(
        _ message: LauncherAIClient.ChatMessage,
        to conversationID: UUID
    ) -> Conversation? {
        guard !message.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              let index = conversations.firstIndex(where: { $0.id == conversationID }) else {
            return nil
        }
        var conversation = conversations.remove(at: index)
        conversation.messages.append(message)
        if conversation.title.isEmpty, message.role == .user {
            conversation.title = Self.makeTitle(from: message.content)
        }
        conversation.updatedAt = .now
        conversations.insert(conversation, at: 0)
        if conversations.count > Self.maximumConversations {
            conversations = Array(conversations.prefix(Self.maximumConversations))
        }
        persistSave()
        return conversation
    }

    @discardableResult
    func updateMessages(
        _ messages: [LauncherAIClient.ChatMessage],
        for conversationID: UUID
    ) -> Conversation? {
        let nonBlankMessages = messages.filter {
            !$0.content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
        guard !nonBlankMessages.isEmpty,
              let index = conversations.firstIndex(where: { $0.id == conversationID }) else {
            return nil
        }
        var conversation = conversations.remove(at: index)
        conversation.messages = nonBlankMessages
        if conversation.title.isEmpty,
           let firstUser = nonBlankMessages.first(where: { $0.role == .user }) {
            conversation.title = Self.makeTitle(from: firstUser.content)
        }
        conversation.updatedAt = .now
        conversations.insert(conversation, at: 0)
        if conversations.count > Self.maximumConversations {
            conversations = Array(conversations.prefix(Self.maximumConversations))
        }
        persistSave()
        return conversation
    }

    func deleteConversation(id: UUID) {
        let originalCount = conversations.count
        conversations.removeAll { $0.id == id }
        guard conversations.count != originalCount else { return }
        persistSave()
    }

    @discardableResult
    func append(question: String, answer: String) -> Entry? {
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let now = Date.now
        let conversation = Conversation(
            id: UUID(),
            title: Self.makeTitle(from: question),
            messages: [
                .init(role: .user, content: question),
                .init(role: .assistant, content: answer),
            ],
            updatedAt: now
        )
        var updated = [conversation]
        updated.append(contentsOf: conversations.prefix(Self.maximumConversations - 1))
        conversations = updated
        persistSave()
        return Entry(id: conversation.id, question: question, answer: answer, date: now)
    }

    func clear() throws {
        if let fileURL {
            do {
                try FileManager.default.removeItem(at: fileURL)
            } catch where isMissingFile(error) {
                // A new or previously deleted history is already clear on disk.
            } catch {
                hasStorageError = true
                throw error
            }
        }
        conversations = []
        hasStorageError = false
    }

    private func persistSave() {
        do {
            try persist()
            hasStorageError = false
        } catch {
            // Keep the current session usable if its history cannot be written to disk.
            hasStorageError = true
        }
    }

    private func persist() throws {
        guard let fileURL else { return }
        let fileManager = FileManager.default
        let directory = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(conversations)
        let temporaryURL = directory.appendingPathComponent(".launcher-ai-history-\(UUID().uuidString).tmp")
        defer { try? fileManager.removeItem(at: temporaryURL) }
        guard fileManager.createFile(atPath: temporaryURL.path, contents: data, attributes: [.posixPermissions: 0o600]),
              Darwin.rename(temporaryURL.path, fileURL.path) == 0 else {
            throw CocoaError(.fileWriteUnknown)
        }
    }

    private func isMissingFile(_ error: any Error) -> Bool {
        let code = (error as? CocoaError)?.code
        return code == .fileNoSuchFile || code == .fileReadNoSuchFile
    }
}
