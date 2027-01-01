import Darwin
import Foundation
import PDFKit

/// One explicit, read-only tool for a named file directly on the user's Desktop.
enum LauncherDesktopDocumentService {
    enum Failure: Error, Equatable, Sendable {
        case invalidName, notFound, accessDenied, unsupported, tooLarge, unreadable, empty
    }

    private static let maximumTextScalars = 12_000
    private static let maximumTextBytes = maximumTextScalars * 4 + 3
    private static let maximumPDFBytes = 4 * 1024 * 1024
    private static let maximumPDFPages = 40
    private static let supportedExtensions: Set<String> = ["txt", "md", "markdown", "pdf"]

    static func intent(for query: String) -> String? {
        let input = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !input.isEmpty, input.utf8.count <= 1_024,
              !input.unicodeScalars.contains(where: CharacterSet.controlCharacters.contains) else { return nil }
        let range = NSRange(input.startIndex..., in: input)
        for expression in patterns {
            guard let match = expression.firstMatch(in: input, range: range),
                  let captured = Range(match.range(at: 1), in: input) else { continue }
            let name = unquote(String(input[captured]))
            if isFileName(name), supportedExtensions.contains(fileExtension(name)) { return name }
        }
        return nil
    }

    static func read(_ name: String, desktop: URL) async throws -> String {
        guard isFileName(name), desktop.isFileURL else { throw Failure.invalidName }
        let ext = fileExtension(name)
        guard supportedExtensions.contains(ext) else { throw Failure.unsupported }
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            let isPDF = ext == "pdf"
            let bytes = try readData(name, desktop: desktop, limit: isPDF ? maximumPDFBytes : maximumTextBytes)
            let text: String
            if isPDF {
                text = try pdfText(bytes)
            } else if let decoded = String(data: bytes, encoding: .utf8) {
                // Some valid UTF-8 text editors prepend a BOM.
                text = decoded.hasPrefix("\u{FEFF}") ? String(decoded.dropFirst()) : decoded
            } else {
                throw Failure.unreadable
            }
            try Task.checkCancellation()
            guard text.unicodeScalars.count <= maximumTextScalars else { throw Failure.tooLarge }
            guard !text.unicodeScalars.contains(where: {
                ($0.value < 32 || (127...159).contains($0.value)) && ![9, 10, 12, 13].contains($0.value)
            }) else { throw Failure.unreadable }
            let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty else { throw Failure.empty }
            return trimmed
        }
        return try await withTaskCancellationHandler {
            try await worker.value
        } onCancel: {
            worker.cancel()
        }
    }

    private static func readData(_ name: String, desktop: URL, limit: Int) throws -> Data {
        // Use a directory descriptor as the scope. Check the opened descriptor itself so a
        // file changed between validation and reading cannot redirect the read through a link.
        let directory = desktop.withUnsafeFileSystemRepresentation { path in
            path.map { open($0, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) } ?? -1
        }
        guard directory >= 0 else { throw fileFailure(errno) }
        defer { close(directory) }

        let file = name.withCString { openat(directory, $0, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC) }
        guard file >= 0 else { throw fileFailure(errno) }
        defer { close(file) }
        var info = stat()
        guard fstat(file, &info) == 0 else { throw fileFailure(errno) }
        guard (info.st_mode & S_IFMT) == S_IFREG, (info.st_flags & UInt32(UF_HIDDEN)) == 0 else {
            throw Failure.unsupported
        }
        guard info.st_size <= limit else { throw Failure.tooLarge }

        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 16_384)
        while data.count <= limit {
            try Task.checkCancellation()
            let count = buffer.withUnsafeMutableBytes {
                Darwin.read(file, $0.baseAddress, min($0.count, limit + 1 - data.count))
            }
            if count == 0 { return data }
            if count < 0 {
                if errno == EINTR { continue }
                throw fileFailure(errno)
            }
            data.append(contentsOf: buffer.prefix(count))
        }
        throw Failure.tooLarge
    }

    private static func pdfText(_ data: Data) throws -> String {
        guard let document = PDFDocument(data: data), !document.isLocked else { throw Failure.unreadable }
        guard document.pageCount <= maximumPDFPages else { throw Failure.tooLarge }
        var text = ""
        var length = 0
        for index in 0..<document.pageCount {
            try Task.checkCancellation()
            guard let page = document.page(at: index) else { throw Failure.unreadable }
            guard let content = page.string, !content.isEmpty else { continue }
            length += content.unicodeScalars.count + (text.isEmpty ? 0 : 1)
            guard length <= maximumTextScalars else { throw Failure.tooLarge }
            if !text.isEmpty { text += "\n" }
            text += content
        }
        return text
    }

    private static func fileFailure(_ code: Int32) -> Failure {
        switch code {
        case ENOENT, ENOTDIR: .notFound
        case EACCES, EPERM: .accessDenied
        case ELOOP, EISDIR: .unsupported
        default: .unreadable
        }
    }

    private static func isFileName(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.hasPrefix("~") && name.utf8.count <= 255
            && !name.unicodeScalars.contains(where: {
                CharacterSet.controlCharacters.contains($0) || "/\\:".unicodeScalars.contains($0)
            })
    }

    private static func fileExtension(_ name: String) -> String {
        ((name as NSString).pathExtension).lowercased()
    }

    private static func unquote(_ input: String) -> String {
        let pairs: [Character: Character] = ["\"": "\"", "'": "'", "`": "`", "“": "”", "‘": "’", "「": "」", "『": "』", "《": "》"]
        if let first = input.first, let close = pairs[first], input.last == close, input.count >= 2 {
            return String(input.dropFirst().dropLast())
        }
        return input
    }

    private static let patterns: [NSRegularExpression] = {
        let englishVerb = #"(?:please\s+)?(?:summari[sz]e|give me a summary of)\s+"#
        let chineseVerb = #"(?:请|請)?(?:帮我|幫我)?(?:总结|總結|概括|摘要)(?:一下)?\s*"#
        let filename = ##"(.+?\.(?:markdown|txt|md|pdf)["'`”’」』》]?)"##
        let englishDesktop = #"(?:my\s+|the\s+)?desktop"#
        let chineseDesktop = #"(?:我(?:的)?|电脑|電腦)?(?:桌面|桌面上)(?:的|上的)?\s*"#
        let endings = #"\s*[.?!。？！]*\z"#
        return [
            englishVerb + englishDesktop + #"(?:\s+(?:file|document))?\s+"# + filename,
            englishVerb + filename + #"\s+(?:on|from)\s+"# + englishDesktop,
            chineseVerb + chineseDesktop + filename + #"\s*(?:的(?:主要)?(?:内容|內容))?"#,
        ].map { try! NSRegularExpression(pattern: #"\A"# + $0 + endings, options: .caseInsensitive) }
    }()
}
