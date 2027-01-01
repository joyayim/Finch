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

    static let maximumEntries = 30
    static let shared = LauncherAIHistory(
        fileURL: FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first?
            .appendingPathComponent("Finch", isDirectory: true)
            .appendingPathComponent("launcher_ai_history.json", isDirectory: false)
    )

    private let fileURL: URL?
    private(set) var entries: [Entry] = []
    private(set) var hasStorageError = false

    init(fileURL: URL?) {
        self.fileURL = fileURL
        guard let fileURL else { return }
        do {
            let data = try Data(contentsOf: fileURL)
            let savedEntries = try JSONDecoder().decode([Entry].self, from: data)
            entries = Array(savedEntries.prefix(Self.maximumEntries))
        } catch where isMissingFile(error) {
            return
        } catch {
            hasStorageError = true
        }
    }

    @discardableResult
    func append(question: String, answer: String) -> Entry? {
        guard !question.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
              !answer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        let entry = Entry(id: UUID(), question: question, answer: answer, date: .now)
        var updated = [entry]
        updated.append(contentsOf: entries.prefix(Self.maximumEntries - 1))
        entries = updated
        do {
            try persist()
            hasStorageError = false
        } catch {
            // Keep the current session usable if its history cannot be written to disk.
            hasStorageError = true
        }
        return entry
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
        entries = []
        hasStorageError = false
    }

    private func persist() throws {
        guard let fileURL else { return }
        let fileManager = FileManager.default
        let directory = fileURL.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try JSONEncoder().encode(entries)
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
