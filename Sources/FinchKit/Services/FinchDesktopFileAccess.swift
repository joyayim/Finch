import Darwin
import Foundation
import PDFKit
import UniformTypeIdentifiers

/// The Desktop agent's read-only boundary. Discovery returns metadata; bytes are opened only
/// when a caller explicitly reads a candidate and it still matches its reviewed metadata.
enum FinchDesktopFileAccess {
    enum Failure: Error, Equatable, Sendable {
        case invalidPath, notFound, accessDenied, unsupported, tooLarge, unreadable, empty, changed
    }

    enum Format: String, Sendable {
        case text, markdown, pdf, csv, tsv, json, log, configuration

        fileprivate static func forPath(_ path: String) -> Self? {
            switch (path as NSString).pathExtension.lowercased() {
            case "txt", "text": .text
            case "md", "markdown": .markdown
            case "pdf": .pdf
            case "csv": .csv
            case "tsv": .tsv
            case "json", "jsonl", "ndjson": .json
            case "log": .log
            case "ini", "cfg", "conf", "toml", "yaml", "yml": .configuration
            default: nil
            }
        }
    }

    struct Candidate: Identifiable, Equatable, Sendable {
        let relativePath: String
        let format: Format
        fileprivate let fingerprint: Fingerprint

        var id: String { relativePath }
        var name: String { String(relativePath.split(separator: "/").last ?? "") }
        var size: Int64 { fingerprint.size }
        var modifiedAt: Date {
            Date(timeIntervalSince1970: Double(fingerprint.modifiedSeconds) +
                 Double(fingerprint.modifiedNanoseconds) / 1_000_000_000)
        }
    }

    struct Discovery: Equatable, Sendable {
        let files: [Candidate]
        let folders: [String]
        let isLimited: Bool
    }

    struct Section: Equatable, Sendable {
        let location: String
        let text: String
    }

    struct Source: Equatable, Sendable {
        let candidate: Candidate
        let sections: [Section]
        let isTruncated: Bool
    }

    fileprivate struct Fingerprint: Equatable, Sendable {
        let device: Int32
        let inode: UInt64
        let size: Int64
        let modifiedSeconds: Int
        let modifiedNanoseconds: Int
        let changedSeconds: Int
        let changedNanoseconds: Int

        init(_ info: stat) {
            device = info.st_dev
            inode = info.st_ino
            size = info.st_size
            modifiedSeconds = info.st_mtimespec.tv_sec
            modifiedNanoseconds = info.st_mtimespec.tv_nsec
            changedSeconds = info.st_ctimespec.tv_sec
            changedNanoseconds = info.st_ctimespec.tv_nsec
        }
    }

    private static let maximumDepth = 5
    private static let maximumEntries = 3_000
    private static let maximumDirectories = 256
    private static let maximumResults = 150
    private static let maximumPDFBytes = 8 * 1024 * 1024
    private static let maximumPDFPages = 60
    private static let maximumTextBytes = 512 * 1024
    private static let maximumTextScalars = 24_000
    private static let inaccessibleFlags = UInt32(UF_HIDDEN) | UInt32(SF_DATALESS)

    static func supports(relativePath: String) -> Bool {
        (try? components(of: relativePath)) != nil && Format.forPath(relativePath) != nil
    }

    static func discover(desktop: URL, folder: String? = nil, matching: String? = nil) async throws -> Discovery {
        let start = try folder.map(components(of:)) ?? []
        guard (matching?.utf8.count ?? 0) <= 1_024 else { throw Failure.invalidPath }
        let phrase = folded(matching ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let terms = phrase.split(whereSeparator: \.isWhitespace)
        return try await perform {
            try withRoot(desktop) { root, device in
                try discover(in: root, device: device, from: start, phrase: phrase, terms: terms)
            }
        }
    }

    static func locate(_ relativePath: String, desktop: URL) async throws -> Candidate {
        let parts = try components(of: relativePath)
        guard let format = Format.forPath(relativePath), let name = parts.last else { throw Failure.unsupported }
        return try await perform {
            try withRoot(desktop) { root, device in
                let directory = try openDirectory(Array(parts.dropLast()), root: root, device: device)
                defer { close(directory) }
                let info = try inspect(name, in: directory, device: device)
                guard isRegular(info), info.st_nlink == 1 else { throw Failure.unsupported }
                return Candidate(relativePath: relativePath, format: format, fingerprint: Fingerprint(info))
            }
        }
    }

    static func read(_ candidate: Candidate, desktop: URL, maxCharacters: Int = 12_000) async throws -> Source {
        let parts = try components(of: candidate.relativePath)
        guard maxCharacters > 0, let name = parts.last else { throw Failure.invalidPath }
        let budget = min(maxCharacters, maximumTextScalars)
        return try await perform {
            let bytes = try withRoot(desktop) { root, device in
                let directory = try openDirectory(Array(parts.dropLast()), root: root, device: device)
                defer { close(directory) }
                return try readData(name, in: directory, device: device, candidate: candidate)
            }
            let result = try candidate.format == .pdf
                ? extractPDF(bytes, budget: budget)
                : extractText(bytes, budget: budget)
            try Task.checkCancellation()
            guard !result.sections.isEmpty else { throw Failure.empty }
            return Source(candidate: candidate, sections: result.sections, isTruncated: result.isTruncated)
        }
    }

    private static func perform<T: Sendable>(_ work: @escaping @Sendable () throws -> T) async throws -> T {
        try Task.checkCancellation()
        let worker = Task.detached(priority: .userInitiated) {
            try Task.checkCancellation()
            // No suspension inside this block. Prevent File Provider/iCloud hydration even
            // if an entry becomes dataless between the metadata check and opening it.
            let policy = IOPOL_TYPE_VFS_MATERIALIZE_DATALESS_FILES
            let scope = IOPOL_SCOPE_THREAD
            let previous = getiopolicy_np(policy, scope)
            guard previous >= 0, setiopolicy_np(policy, scope, IOPOL_MATERIALIZE_DATALESS_FILES_OFF) == 0 else {
                throw Failure.accessDenied
            }
            defer { _ = setiopolicy_np(policy, scope, previous & IOPOL_MATERIALIZE_DATALESS_FILES_BASIC_MASK) }
            return try work()
        }
        let result = try await withTaskCancellationHandler {
            try await worker.value
        } onCancel: {
            worker.cancel()
        }
        try Task.checkCancellation()
        return result
    }

    private static func discover(
        in root: Int32, device: Int32, from start: [String], phrase: String, terms: [Substring]
    ) throws -> Discovery {
        var directories = [start]
        var cursor = 0
        var remaining = maximumEntries
        var isLimited = false
        var matches: [Candidate] = []
        var folders: [String] = []
        while cursor < directories.count {
            try Task.checkCancellation()
            guard remaining > 0 else {
                isLimited = true
                break
            }
            let current = directories[cursor]
            cursor += 1
            let descriptor: Int32
            do {
                descriptor = try openDirectory(current, root: root, device: device)
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                if current == start { throw error }
                isLimited = true
                continue
            }
            guard let stream = fdopendir(descriptor) else {
                let code = errno
                close(descriptor)
                if current == start { throw fileFailure(code) }
                isLimited = true
                continue
            }
            defer { closedir(stream) }
            while remaining > 0 {
                try Task.checkCancellation()
                errno = 0
                guard let entry = readdir(stream) else {
                    if errno != 0 {
                        if current == start { throw fileFailure(errno) }
                        isLimited = true
                    }
                    break
                }
                remaining -= 1
                let nameLength = Int(entry.pointee.d_namlen)
                guard let name = withUnsafeBytes(of: &entry.pointee.d_name, {
                    String(bytes: $0.prefix(nameLength), encoding: .utf8)
                }), isComponent(name), entry.pointee.d_type != DT_REG || Format.forPath(name) != nil else { continue }
                let info: stat
                do {
                    info = try inspect(name, in: descriptor, device: device)
                } catch Failure.accessDenied {
                    isLimited = true
                    continue
                } catch {
                    continue
                }
                let pathParts = current + [name]
                let path = pathParts.joined(separator: "/")
                let normalized = folded(path)
                if isDirectory(info) {
                    guard !isPackage(name) else { continue }
                    if terms.allSatisfy({ normalized.contains($0) }) { folders.append(path) }
                    if current.count - start.count < maximumDepth, directories.count < maximumDirectories {
                        directories.append(pathParts)
                    } else {
                        isLimited = true
                    }
                } else if isRegular(info), info.st_nlink == 1, let format = Format.forPath(name),
                          terms.allSatisfy({ normalized.contains($0) }) {
                    matches.append(Candidate(relativePath: path, format: format, fingerprint: Fingerprint(info)))
                }
            }
            if remaining == 0 { isLimited = true }
        }
        matches.sort { first, second in
            if !phrase.isEmpty {
                let firstRank = matchRank(first, phrase: phrase)
                let secondRank = matchRank(second, phrase: phrase)
                if firstRank != secondRank { return firstRank < secondRank }
            }
            if first.modifiedAt != second.modifiedAt { return first.modifiedAt > second.modifiedAt }
            return first.relativePath.localizedStandardCompare(second.relativePath) == .orderedAscending
        }
        folders.sort { $0.localizedStandardCompare($1) == .orderedAscending }
        return Discovery(
            files: Array(matches.prefix(maximumResults)), folders: Array(folders.prefix(maximumResults)),
            isLimited: isLimited || matches.count > maximumResults || folders.count > maximumResults
        )
    }

    private static func matchRank(_ candidate: Candidate, phrase: String) -> Int {
        let name = folded(candidate.name)
        if name == phrase || (name as NSString).deletingPathExtension == phrase { return 0 }
        if name.contains(phrase) { return 1 }
        return 2
    }

    private static func withRoot<T>(_ desktop: URL, _ work: (Int32, Int32) throws -> T) throws -> T {
        guard desktop.isFileURL else { throw Failure.invalidPath }
        let root = desktop.withUnsafeFileSystemRepresentation { path in
            path.map { open($0, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC) } ?? -1
        }
        guard root >= 0 else { throw fileFailure(errno) }
        defer { close(root) }
        var info = stat()
        guard fstat(root, &info) == 0 else { throw fileFailure(errno) }
        guard isDirectory(info), info.st_flags & inaccessibleFlags == 0 else { throw Failure.unsupported }
        return try work(root, info.st_dev)
    }

    private static func openDirectory(_ parts: [String], root: Int32, device: Int32) throws -> Int32 {
        var current = openat(root, ".", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
        guard current >= 0 else { throw fileFailure(errno) }
        do {
            for part in parts {
                try Task.checkCancellation()
                let info = try inspect(part, in: current, device: device)
                guard isDirectory(info), !isPackage(part) else { throw Failure.unsupported }
                let next = part.withCString {
                    openat(current, $0, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC)
                }
                guard next >= 0 else { throw fileFailure(errno) }
                close(current)
                current = next
                var opened = stat()
                guard fstat(current, &opened) == 0 else { throw fileFailure(errno) }
                guard opened.st_dev == device, opened.st_ino == info.st_ino,
                      isDirectory(opened), opened.st_flags & inaccessibleFlags == 0,
                      try finderAllowsAccess(current, directory: true) else { throw Failure.changed }
            }
            return current
        } catch {
            close(current)
            throw error
        }
    }

    private static func inspect(_ name: String, in directory: Int32, device: Int32) throws -> stat {
        var info = stat()
        guard name.withCString({ fstatat(directory, $0, &info, AT_SYMLINK_NOFOLLOW) }) == 0 else {
            throw fileFailure(errno)
        }
        let directoryEntry = isDirectory(info)
        guard info.st_dev == device, isRegular(info) || directoryEntry,
              info.st_flags & inaccessibleFlags == 0 else { throw Failure.unsupported }
        // An event-only descriptor can check Finder's legacy visibility metadata without
        // reading document contents. Verify that it refers to the entry just inspected.
        let metadata = name.withCString { openat(directory, $0, O_EVTONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC) }
        guard metadata >= 0 else { throw fileFailure(errno) }
        defer { close(metadata) }
        var opened = stat()
        guard fstat(metadata, &opened) == 0 else { throw fileFailure(errno) }
        guard Fingerprint(opened) == Fingerprint(info), opened.st_flags & inaccessibleFlags == 0 else {
            throw Failure.changed
        }
        guard try finderAllowsAccess(metadata, directory: directoryEntry) else { throw Failure.unsupported }
        return info
    }

    private static func finderAllowsAccess(_ descriptor: Int32, directory: Bool) throws -> Bool {
        var info = [UInt8](repeating: 0, count: 32)
        let count = info.withUnsafeMutableBytes {
            fgetxattr(descriptor, "com.apple.FinderInfo", $0.baseAddress, $0.count, 0, 0)
        }
        if count < 0 {
            let code = errno
            if code == ENOATTR || code == ENOTSUP { return true }
            throw fileFailure(code)
        }
        guard count == info.count else { return false }
        let flags = (UInt16(info[8]) << 8) | UInt16(info[9])
        // Finder flags are stored in big-endian order. kHasBundle applies to folders only.
        return flags & 0x4000 == 0 && (!directory || flags & 0x2000 == 0)
    }

    private static func readData(
        _ name: String, in directory: Int32, device: Int32, candidate: Candidate
    ) throws -> Data {
        let info = try inspect(name, in: directory, device: device)
        guard isRegular(info), info.st_nlink == 1 else { throw Failure.unsupported }
        guard Fingerprint(info) == candidate.fingerprint else { throw Failure.changed }
        let limit = candidate.format == .pdf ? maximumPDFBytes : maximumTextBytes
        guard candidate.size >= 0, candidate.size <= limit else { throw Failure.tooLarge }
        let file = name.withCString { openat(directory, $0, O_RDONLY | O_NOFOLLOW | O_NONBLOCK | O_CLOEXEC) }
        guard file >= 0 else { throw fileFailure(errno) }
        defer { close(file) }
        func checkFile() throws {
            var opened = stat()
            guard fstat(file, &opened) == 0 else { throw fileFailure(errno) }
            guard isRegular(opened), opened.st_nlink == 1, opened.st_flags & inaccessibleFlags == 0,
                  Fingerprint(opened) == candidate.fingerprint,
                  try finderAllowsAccess(file, directory: false) else { throw Failure.changed }
        }
        try checkFile()
        var data = Data(capacity: Int(candidate.size))
        var buffer = [UInt8](repeating: 0, count: 16_384)
        while data.count <= limit {
            try Task.checkCancellation()
            let count = buffer.withUnsafeMutableBytes {
                Darwin.read(file, $0.baseAddress, min($0.count, limit + 1 - data.count))
            }
            if count < 0 {
                if errno == EINTR { continue }
                throw fileFailure(errno)
            }
            if count == 0 {
                try checkFile()
                guard data.count == candidate.size else { throw Failure.changed }
                return data
            }
            data.append(contentsOf: buffer.prefix(count))
        }
        throw Failure.tooLarge
    }

    private struct Extraction {
        let sections: [Section]
        let isTruncated: Bool
    }

    private static func extractText(_ bytes: Data, budget: Int) throws -> Extraction {
        let encoding: String.Encoding
        let bomSize: Int
        if bytes.starts(with: [0xFF, 0xFE, 0x00, 0x00]) || bytes.starts(with: [0x00, 0x00, 0xFE, 0xFF]) {
            throw Failure.unreadable
        } else if bytes.starts(with: [0xFF, 0xFE]) {
            (encoding, bomSize) = (.utf16LittleEndian, 2)
        } else if bytes.starts(with: [0xFE, 0xFF]) {
            (encoding, bomSize) = (.utf16BigEndian, 2)
        } else {
            (encoding, bomSize) = (.utf8, bytes.starts(with: [0xEF, 0xBB, 0xBF]) ? 3 : 0)
        }
        guard let text = String(data: bytes.dropFirst(bomSize), encoding: encoding), isText(text) else {
            throw Failure.unreadable
        }
        let normalized = text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        let lines = normalized.split(separator: "\n", omittingEmptySubsequences: false)
        var remaining = budget
        var sections: [Section] = []
        var lineBlock = ""
        var firstLine = 1
        var lastLine = 1
        func flush() {
            guard !lineBlock.isEmpty else { return }
            let location = firstLine == lastLine ? "L\(firstLine)" : "L\(firstLine)–L\(lastLine)"
            sections.append(Section(location: location, text: lineBlock))
            lineBlock = ""
        }
        for (index, line) in lines.enumerated() {
            try Task.checkCancellation()
            guard !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { continue }
            let number = index + 1
            let lineLength = line.unicodeScalars.count
            if lineBlock.unicodeScalars.count + lineLength > 1_800 || number - firstLine >= 25 { flush() }
            let breakCount = lineBlock.isEmpty ? 0 : number - lastLine
            if !lineBlock.isEmpty, remaining <= breakCount { flush() }
            if lineBlock.isEmpty {
                firstLine = number
            } else if breakCount > 0 {
                lineBlock += String(repeating: "\n", count: breakCount)
                remaining -= breakCount
            }
            guard remaining > 0, sections.count < 100 else {
                flush()
                return Extraction(sections: sections, isTruncated: true)
            }
            lastLine = number
            if lineLength > remaining {
                lineBlock += String(line.unicodeScalars.prefix(remaining))
                flush()
                return Extraction(sections: sections, isTruncated: true)
            }
            lineBlock += line
            remaining -= lineLength
        }
        flush()
        return Extraction(sections: sections, isTruncated: false)
    }

    private static func extractPDF(_ bytes: Data, budget: Int) throws -> Extraction {
        guard let document = PDFDocument(data: bytes), !document.isLocked else { throw Failure.unreadable }
        var sections: [Section] = []
        var remaining = budget
        let pages = min(document.pageCount, maximumPDFPages)
        for index in 0..<pages {
            try Task.checkCancellation()
            guard let page = document.page(at: index) else { throw Failure.unreadable }
            guard let text = page.string?.trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty else { continue }
            guard isText(text) else { throw Failure.unreadable }
            let length = text.unicodeScalars.count
            if remaining > 0 {
                sections.append(Section(
                    location: "p. \(index + 1)",
                    text: length > remaining ? String(text.unicodeScalars.prefix(remaining)) : text
                ))
            }
            if length > remaining { return Extraction(sections: sections, isTruncated: true) }
            remaining -= length
        }
        return Extraction(sections: sections, isTruncated: pages < document.pageCount)
    }

    private static func components(of path: String) throws -> [String] {
        guard path.utf8.count <= 2_048 else { throw Failure.invalidPath }
        let parts = path.split(separator: "/", omittingEmptySubsequences: false).map(String.init)
        guard !parts.isEmpty, parts.count <= 24, parts.allSatisfy(isComponent) else { throw Failure.invalidPath }
        return parts
    }

    private static func isComponent(_ name: String) -> Bool {
        !name.isEmpty && !name.hasPrefix(".") && !name.hasPrefix("~") && name.utf8.count <= 255
            && !name.unicodeScalars.contains(where: {
                CharacterSet.controlCharacters.contains($0) || "/\\:".unicodeScalars.contains($0)
            })
    }

    private static func isPackage(_ name: String) -> Bool {
        let suffix = (name as NSString).pathExtension.lowercased()
        guard !suffix.isEmpty else { return false }
        if knownPackages.contains(suffix) { return true }
        let type = UTType(filenameExtension: suffix)
        return type?.conforms(to: .package) == true || type?.conforms(to: .bundle) == true
    }

    private static let knownPackages: Set<String> = [
        "app", "appex", "bundle", "framework", "plugin", "kext", "xpc", "pkg", "mpkg", "rtfd",
        "pages", "numbers", "key", "playground", "swiftpm", "xcodeproj", "xcworkspace", "photoslibrary",
        "photolibrary", "fcpbundle", "imovielibrary", "sparsebundle", "logicx", "band"
    ]

    private static func isRegular(_ info: stat) -> Bool { info.st_mode & S_IFMT == S_IFREG }
    private static func isDirectory(_ info: stat) -> Bool { info.st_mode & S_IFMT == S_IFDIR }

    private static func isText(_ value: String) -> Bool {
        !value.unicodeScalars.contains {
            ($0.value < 32 || (127...159).contains($0.value)) && ![9, 10, 12, 13].contains($0.value)
        }
    }

    private static func folded(_ value: String) -> String {
        value.folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: nil)
    }

    private static func fileFailure(_ code: Int32) -> Failure {
        switch code {
        case ENOENT, ENOTDIR: .notFound
        case EACCES, EPERM: .accessDenied
        case ELOOP, EISDIR, EDEADLK: .unsupported
        default: .unreadable
        }
    }
}
