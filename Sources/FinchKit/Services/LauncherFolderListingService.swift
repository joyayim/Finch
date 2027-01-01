import Darwin
import Foundation

enum LauncherFolderListingService {
    struct Snapshot: Sendable {
        let folder: LauncherSearchResult
        let entries: [Entry]
        let totalCount: Int
    }

    struct Entry: Identifiable, Sendable {
        let result: LauncherSearchResult
        /// Selection must still verify the destination against the launcher’s
        /// opening policy. A symbolic link can only be shown in Finder.
        let canOpen: Bool

        var id: LauncherSearchResult.ID { result.id }
    }

    enum Failure: Error, Equatable, Sendable {
        case notFound
        case notFolder
        case accessDenied
        case unavailable
    }

    static func list(_ folderURL: URL) async throws -> Snapshot {
        let worker = Task.detached(priority: .userInitiated) { try inspect(folderURL) }
        return try await withTaskCancellationHandler {
            let snapshot = try await worker.value
            try Task.checkCancellation()
            return snapshot
        } onCancel: {
            worker.cancel()
        }
    }

    private struct Candidate {
        let url: URL
        let name: String
        let isDirectory: Bool
        let mayOpen: Bool
        let modified: Date

        static func newerFirst(_ a: Candidate, _ b: Candidate) -> Bool {
            if a.modified != b.modified { return a.modified > b.modified }
            let nameOrder = a.name.localizedStandardCompare(b.name)
            if nameOrder != .orderedSame { return nameOrder == .orderedAscending }
            return a.name.utf8.lexicographicallyPrecedes(b.name.utf8)
        }

        var entry: Entry {
            let kind: LauncherSearchResult.Kind
            if isDirectory && url.pathExtension.lowercased() == "app" {
                kind = .application
            } else if isDirectory && !isPackage(url) {
                kind = .folder
            } else {
                kind = .file
            }
            return Entry(result: .init(url: url, title: name, kind: kind), canOpen: mayOpen)
        }
    }

    private static let previewLimit = 30
    private static let resourceKeys: Set<URLResourceKey> = [
        .isDirectoryKey, .isSymbolicLinkKey, .contentModificationDateKey
    ]
    private static let packageExtensions: Set<String> = [
        "app", "bundle", "framework", "kext", "pkg", "playground", "plugin", "rtfd", "workflow", "xcodeproj", "xcworkspace"
    ]

    private static func isPackage(_ url: URL) -> Bool {
        packageExtensions.contains(url.pathExtension.lowercased()) ||
            (try? url.resourceValues(forKeys: [.isPackageKey]))?.isPackage == true
    }

    private static func inspect(_ folderURL: URL) throws -> Snapshot {
        try Task.checkCancellation()
        guard folderURL.isFileURL else { throw Failure.notFolder }
        let folderURL = folderURL.standardizedFileURL
        let rootKeys: URLResourceValues
        do {
            rootKeys = try folderURL.resourceValues(forKeys: [.isDirectoryKey])
        } catch {
            throw classify(error)
        }
        guard rootKeys.isDirectory == true, !isPackage(folderURL) else { throw Failure.notFolder }

        let fileManager = FileManager()
        var enumerationFailure: Failure?
        guard let enumerator = fileManager.enumerator(
            at: folderURL,
            includingPropertiesForKeys: Array(resourceKeys),
            options: [.skipsSubdirectoryDescendants, .skipsPackageDescendants, .skipsHiddenFiles],
            errorHandler: { _, error in
                enumerationFailure = classify(error)
                return false
            }
        ) else { throw enumerationFailure ?? Failure.unavailable }

        var totalCount = 0
        var latest: [Candidate] = []
        latest.reserveCapacity(previewLimit)
        for case let item as URL in enumerator {
            try Task.checkCancellation()
            totalCount += 1
            let values = try? item.resourceValues(forKeys: resourceKeys)
            let candidate = Candidate(
                url: item,
                name: item.lastPathComponent,
                isDirectory: values?.isDirectory == true && values?.isSymbolicLink == false,
                mayOpen: values?.isSymbolicLink == false,
                modified: values?.contentModificationDate ?? .distantPast
            )
            if latest.count == previewLimit,
               let last = latest.last,
               !Candidate.newerFirst(candidate, last) { continue }
            let index = latest.firstIndex { Candidate.newerFirst(candidate, $0) } ?? latest.endIndex
            latest.insert(candidate, at: index)
            if latest.count > previewLimit { latest.removeLast() }
        }
        try Task.checkCancellation()
        if let enumerationFailure { throw enumerationFailure }
        let folder = LauncherSearchResult(url: folderURL, title: fileManager.displayName(atPath: folderURL.path), kind: .folder)
        return Snapshot(folder: folder, entries: latest.map(\.entry), totalCount: totalCount)
    }

    private static func classify(_ error: Error) -> Failure {
        let failure = error as NSError
        if failure.domain == NSCocoaErrorDomain {
            switch CocoaError.Code(rawValue: failure.code) {
            case .fileReadNoPermission: return .accessDenied
            case .fileNoSuchFile, .fileReadNoSuchFile: return .notFound
            default: break
            }
        } else if failure.domain == NSPOSIXErrorDomain {
            switch failure.code {
            case Int(EPERM), Int(EACCES): return .accessDenied
            case Int(ENOENT): return .notFound
            case Int(ENOTDIR): return .notFolder
            default: break
            }
        }
        if let underlying = failure.userInfo[NSUnderlyingErrorKey] as? NSError,
           underlying !== failure {
            return classify(underlying)
        }
        return .unavailable
    }
}
