import AppKit
import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

public enum ConvertibleTargetFormat: String, CaseIterable, Identifiable, Sendable {
    case png = "PNG"
    case jpg = "JPG"
    case webp = "WEBP"
    case heic = "HEIC"
    case pdf = "PDF"
    case mp4 = "MP4"
    case gif = "GIF"
    case mp3 = "MP3"
    case m4a = "M4A"

    public var id: String { rawValue }
    public var fileExtension: String { rawValue.lowercased() }
    public var pillTitle: String { self == .jpg ? "JPEG" : rawValue }

    public func matchesSourceExtension(_ ext: String) -> Bool {
        let lower = ext.lowercased()
        switch self {
        case .jpg:
            return lower == "jpg" || lower == "jpeg"
        case .heic:
            return lower == "heic" || lower == "heif"
        default:
            return lower == fileExtension
        }
    }
}

public enum FileConverterError: LocalizedError {
    case unsupportedConversion(String)
    case imageLoadFailed
    case writeFailed(String)
    case exportFailed(String)

    public var errorDescription: String? {
        let lang = L10n.currentLanguage
        switch self {
        case .unsupportedConversion(let msg): return msg
        case .imageLoadFailed: return L10n.errImageLoad(lang)
        case .writeFailed(let msg): return msg
        case .exportFailed(let msg): return msg
        }
    }
}

public enum FileConverterService {
    public enum DetectedDropCategory: String, Sendable {
        case image
        case media
        case document
        case generic
    }

    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "webp", "tiff", "tif", "heic", "heif", "bmp", "gif"]
    private static let textExtensions: Set<String> = ["md", "markdown", "txt", "json", "swift", "py", "js", "ts", "html", "css", "log", "csv"]
    private static let avNativeVideoExtensions: Set<String> = ["mov", "mp4", "m4v"]
    private static let videoExtensions: Set<String> = ["mov", "mp4", "m4v", "mkv", "webm", "avi"]
    private static let audioExtensions: Set<String> = ["mp3", "m4a", "wav", "aac", "flac", "aiff", "caf", "ogg"]

    public static var ffmpegExecutableURL: URL? {
        findExecutable(named: "ffmpeg", preferredPaths: [
            "/opt/homebrew/bin/ffmpeg",
            "/usr/local/bin/ffmpeg",
            "/usr/bin/ffmpeg"
        ])
    }

    public static var isFFmpegAvailable: Bool {
        ffmpegExecutableURL != nil
    }

    public static var isAVExportAvailable: Bool {
        !AVAssetExportSession.allExportPresets().isEmpty
    }

    private static var cwebpExecutableURL: URL? {
        findExecutable(named: "cwebp", preferredPaths: [
            "/opt/homebrew/bin/cwebp",
            "/usr/local/bin/cwebp"
        ])
    }

    private static func findExecutable(named name: String, preferredPaths: [String]) -> URL? {
        let fm = FileManager.default
        for path in preferredPaths where fm.isExecutableFile(atPath: path) {
            return URL(fileURLWithPath: path)
        }
        if let pathEnv = ProcessInfo.processInfo.environment["PATH"] {
            for dir in pathEnv.split(separator: ":") {
                let candidate = "\(dir)/\(name)"
                if fm.isExecutableFile(atPath: candidate) {
                    return URL(fileURLWithPath: candidate)
                }
            }
        }
        return nil
    }

    public static func detectCategory(for url: URL) -> DetectedDropCategory {
        let ext = url.pathExtension.lowercased()
        if imageExtensions.contains(ext) {
            return .image
        }
        if videoExtensions.contains(ext) || audioExtensions.contains(ext) {
            return .media
        }
        if textExtensions.contains(ext) {
            return .document
        }
        return .generic
    }

    public static func detectCategory(for urls: [URL]) -> DetectedDropCategory {
        guard let first = urls.first else { return .generic }
        return detectCategory(for: first)
    }

    public static func supportedTargets(for url: URL) -> [ConvertibleTargetFormat] {
        let ext = url.pathExtension.lowercased()
        if imageExtensions.contains(ext) {
            return [.png, .jpg, .webp, .heic, .pdf].filter { !$0.matchesSourceExtension(ext) }
        }
        if videoExtensions.contains(ext) {
            if isFFmpegAvailable {
                return [.mp4, .gif, .mp3, .m4a].filter { !$0.matchesSourceExtension(ext) }
            }
            if isAVExportAvailable && avNativeVideoExtensions.contains(ext) {
                return [.mp4, .m4a].filter { !$0.matchesSourceExtension(ext) }
            }
            return []
        }
        if audioExtensions.contains(ext) {
            if isFFmpegAvailable {
                return [.mp3, .m4a].filter { !$0.matchesSourceExtension(ext) }
            }
            if isAVExportAvailable {
                return [.m4a].filter { !$0.matchesSourceExtension(ext) }
            }
            return []
        }
        if textExtensions.contains(ext) {
            return [.pdf]
        }
        return [.pdf]
    }

    public static func supportedTargets(for urls: [URL]) -> [ConvertibleTargetFormat] {
        guard !urls.isEmpty else { return [.pdf] }
        if urls.count == 1 {
            return supportedTargets(for: urls[0])
        }
        var union = Set<ConvertibleTargetFormat>()
        for url in urls {
            for target in supportedTargets(for: url) {
                union.insert(target)
            }
        }
        let ordered = ConvertibleTargetFormat.allCases.filter { union.contains($0) }
        return ordered.isEmpty ? [.pdf] : ordered
    }

    public static func convert(sourceURL: URL, to target: ConvertibleTargetFormat, outputDirectory: URL? = nil) async throws -> URL {
        let ext = sourceURL.pathExtension.lowercased()
        let baseDir = outputDirectory ?? sourceURL.deletingLastPathComponent()
        let baseName = sourceURL.deletingPathExtension().lastPathComponent
        let outputURL = uniqueOutputURL(directory: baseDir, baseName: "\(baseName)_converted", ext: target.fileExtension)

        if imageExtensions.contains(ext) {
            switch target {
            case .png:
                try convertImage(sourceURL: sourceURL, to: outputURL, utType: UTType.png.identifier, jpegQuality: nil)
                return outputURL
            case .jpg:
                try convertImage(sourceURL: sourceURL, to: outputURL, utType: UTType.jpeg.identifier, jpegQuality: 0.90)
                return outputURL
            case .heic:
                do {
                    try convertImage(sourceURL: sourceURL, to: outputURL, utType: UTType.heic.identifier, jpegQuality: 0.88)
                    return outputURL
                } catch {
                    try await runCLI(
                        executable: URL(fileURLWithPath: "/usr/bin/sips"),
                        arguments: ["-s", "format", "heic", sourceURL.path, "--out", outputURL.path]
                    )
                    return outputURL
                }
            case .webp:
                do {
                    try convertImage(sourceURL: sourceURL, to: outputURL, utType: UTType.webP.identifier, jpegQuality: 0.88)
                    return outputURL
                } catch {
                    if let cwebp = cwebpExecutableURL {
                        try await runCLI(executable: cwebp, arguments: ["-q", "88", sourceURL.path, "-o", outputURL.path])
                        return outputURL
                    }
                    if let ffmpeg = ffmpegExecutableURL {
                        try await runCLI(executable: ffmpeg, arguments: ["-y", "-i", sourceURL.path, "-q:v", "85", outputURL.path])
                        return outputURL
                    }
                    throw FileConverterError.unsupportedConversion("WEBP encoding unavailable (install cwebp or ffmpeg)")
                }
            case .pdf:
                try convertImageToPDF(sourceURL: sourceURL, to: outputURL)
                return outputURL
            default:
                throw FileConverterError.unsupportedConversion("Image cannot convert to \(target.pillTitle)")
            }
        }

        if textExtensions.contains(ext) && target == .pdf {
            try convertTextToPDF(sourceURL: sourceURL, to: outputURL)
            return outputURL
        }

        if videoExtensions.contains(ext) || audioExtensions.contains(ext) {
            switch target {
            case .mp4:
                guard videoExtensions.contains(ext) else {
                    throw FileConverterError.unsupportedConversion("Audio cannot convert to MP4")
                }
                if avNativeVideoExtensions.contains(ext) {
                    do {
                        try await exportMedia(sourceURL: sourceURL, to: outputURL, target: .mp4)
                        return outputURL
                    } catch {
                        if let ffmpeg = ffmpegExecutableURL {
                            try await runCLI(
                                executable: ffmpeg,
                                arguments: ["-y", "-i", sourceURL.path, "-c:v", "libx264", "-preset", "fast", "-crf", "22", "-pix_fmt", "yuv420p", "-c:a", "aac", outputURL.path]
                            )
                            return outputURL
                        }
                        throw error
                    }
                }
                guard let ffmpeg = ffmpegExecutableURL else {
                    throw FileConverterError.unsupportedConversion("ffmpeg required for .\(ext) -> .mp4")
                }
                try await runCLI(
                    executable: ffmpeg,
                    arguments: ["-y", "-i", sourceURL.path, "-c:v", "libx264", "-preset", "fast", "-crf", "22", "-pix_fmt", "yuv420p", "-c:a", "aac", outputURL.path]
                )
                return outputURL
            case .m4a:
                do {
                    try await exportMedia(sourceURL: sourceURL, to: outputURL, target: .m4a)
                    return outputURL
                } catch {
                    if let ffmpeg = ffmpegExecutableURL {
                        try await runCLI(
                            executable: ffmpeg,
                            arguments: ["-y", "-i", sourceURL.path, "-vn", "-c:a", "aac", "-b:a", "192k", outputURL.path]
                        )
                        return outputURL
                    }
                    throw error
                }
            case .gif:
                guard let ffmpeg = ffmpegExecutableURL else {
                    throw FileConverterError.unsupportedConversion("ffmpeg required for GIF export")
                }
                try await runCLI(
                    executable: ffmpeg,
                    arguments: ["-y", "-i", sourceURL.path, "-vf", "fps=12,scale=560:-1:flags=lanczos", "-loop", "0", outputURL.path]
                )
                return outputURL
            case .mp3:
                guard let ffmpeg = ffmpegExecutableURL else {
                    throw FileConverterError.unsupportedConversion("ffmpeg required for MP3 export")
                }
                try await runCLI(
                    executable: ffmpeg,
                    arguments: ["-y", "-i", sourceURL.path, "-vn", "-c:a", "libmp3lame", "-q:a", "2", outputURL.path]
                )
                return outputURL
            default:
                throw FileConverterError.unsupportedConversion(".\(ext) cannot convert to .\(target.fileExtension)")
            }
        }

        throw FileConverterError.unsupportedConversion("Unsupported conversion: .\(ext) -> .\(target.fileExtension)")
    }

    private static func uniqueOutputURL(directory: URL, baseName: String, ext: String) -> URL {
        var candidate = directory.appendingPathComponent("\(baseName).\(ext)")
        var counter = 1
        let fm = FileManager.default
        while fm.fileExists(atPath: candidate.path) {
            candidate = directory.appendingPathComponent("\(baseName)_\(counter).\(ext)")
            counter += 1
        }
        return candidate
    }

    private static func convertImage(sourceURL: URL, to outputURL: URL, utType: String, jpegQuality: CGFloat?) throws {
        guard let image = NSImage(contentsOf: sourceURL),
              let tiff = image.tiffRepresentation,
              let cgSource = CGImageSourceCreateWithData(tiff as CFData, nil),
              let cgImage = CGImageSourceCreateImageAtIndex(cgSource, 0, nil) else {
            throw FileConverterError.imageLoadFailed
        }

        guard let destination = CGImageDestinationCreateWithURL(outputURL as CFURL, utType as CFString, 1, nil) else {
            throw FileConverterError.writeFailed(L10n.errImageEncoder(L10n.currentLanguage))
        }

        var options: [CFString: Any] = [:]
        if let q = jpegQuality {
            options[kCGImageDestinationLossyCompressionQuality] = q
        }
        CGImageDestinationAddImage(destination, cgImage, options as CFDictionary)
        guard CGImageDestinationFinalize(destination) else {
            throw FileConverterError.writeFailed(L10n.errImageEncode(L10n.currentLanguage))
        }
    }

    private static func convertImageToPDF(sourceURL: URL, to outputURL: URL) throws {
        guard let image = NSImage(contentsOf: sourceURL),
              let page = PDFPage(image: image) else {
            throw FileConverterError.imageLoadFailed
        }
        let doc = PDFDocument()
        doc.insert(page, at: 0)
        guard doc.write(to: outputURL) else {
            throw FileConverterError.writeFailed(L10n.errPDFSave(L10n.currentLanguage))
        }
    }

    private static func convertTextToPDF(sourceURL: URL, to outputURL: URL) throws {
        let content = try String(contentsOf: sourceURL, encoding: .utf8)
        let pageRect = CGRect(x: 0, y: 0, width: 595, height: 842) // A4
        let margin: CGFloat = 44
        let contentRect = pageRect.insetBy(dx: margin, dy: margin)

        guard let consumer = CGDataConsumer(url: outputURL as CFURL),
              let ctx = CGContext(consumer: consumer, mediaBox: nil, nil) else {
            throw FileConverterError.writeFailed(L10n.errPDFContext(L10n.currentLanguage))
        }

        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = 4
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedSystemFont(ofSize: 11, weight: .regular),
            .foregroundColor: NSColor.black,
            .paragraphStyle: paragraph
        ]
        let titleAttrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 16, weight: .semibold),
            .foregroundColor: NSColor.black
        ]

        let attrString = NSMutableAttributedString(string: "\(sourceURL.lastPathComponent)\n\n", attributes: titleAttrs)
        attrString.append(NSAttributedString(string: content.isEmpty ? " " : content, attributes: attrs))

        let framesetter = CTFramesetterCreateWithAttributedString(attrString as CFAttributedString)
        var textRange = CFRange(location: 0, length: 0)
        let totalLength = attrString.length
        let path = CGPath(rect: contentRect, transform: nil)

        repeat {
            var box = pageRect
            ctx.beginPage(mediaBox: &box)
            ctx.setFillColor(CGColor.white)
            ctx.fill(pageRect)
            let frame = CTFramesetterCreateFrame(framesetter, textRange, path, nil)
            CTFrameDraw(frame, ctx)
            let visible = CTFrameGetVisibleStringRange(frame)
            textRange.location += max(1, visible.length)
            ctx.endPage()
        } while textRange.location < totalLength

        ctx.closePDF()
    }

    private static func exportMedia(sourceURL: URL, to outputURL: URL, target: ConvertibleTargetFormat) async throws {
        let asset = AVURLAsset(url: sourceURL)
        let preset = target == .m4a ? AVAssetExportPresetAppleM4A : AVAssetExportPresetHighestQuality
        guard let session = AVAssetExportSession(asset: asset, presetName: preset) else {
            throw FileConverterError.exportFailed(L10n.errExportSession(L10n.currentLanguage))
        }
        let fileType: AVFileType = target == .m4a ? .m4a : .mp4
        try await session.export(to: outputURL, as: fileType)
    }

    private static func runCLI(executable: URL, arguments: [String]) async throws {
        try await Task.detached(priority: .userInitiated) {
            let process = Process()
            let errPipe = Pipe()
            process.executableURL = executable
            process.arguments = arguments
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = FileHandle.nullDevice
            process.standardError = errPipe

            do {
                try process.run()
            } catch {
                throw FileConverterError.exportFailed(error.localizedDescription)
            }

            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0 else {
                let msg = String(decoding: errData, as: UTF8.self)
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                throw FileConverterError.exportFailed(
                    msg.isEmpty ? "Process exited with code \(process.terminationStatus)" : String(msg.suffix(180))
                )
            }
        }.value
    }
}
