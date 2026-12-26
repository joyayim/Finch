import AppKit
import AVFoundation
import CoreGraphics
import Foundation
import ImageIO
import PDFKit
import UniformTypeIdentifiers

public enum ConvertibleTargetFormat: String, CaseIterable, Identifiable, Sendable {
    case pdf = "PDF"
    case png = "PNG"
    case jpg = "JPG"
    case m4a = "M4A"
    case mp4 = "MP4"

    public var id: String { rawValue }
    public var fileExtension: String { rawValue.lowercased() }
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
    private static let imageExtensions: Set<String> = ["png", "jpg", "jpeg", "webp", "tiff", "tif", "heic", "bmp", "gif"]
    private static let textExtensions: Set<String> = ["txt", "md", "markdown", "json", "swift", "py", "js", "ts", "html", "css", "log", "csv"]
    private static let videoExtensions: Set<String> = ["mov", "mp4", "m4v"]

    public static func supportedTargets(for url: URL) -> [ConvertibleTargetFormat] {
        let ext = url.pathExtension.lowercased()
        if imageExtensions.contains(ext) {
            return [.png, .jpg, .pdf].filter { $0.fileExtension != ext }
        }
        if textExtensions.contains(ext) {
            return [.pdf]
        }
        if videoExtensions.contains(ext) {
            return [.m4a, .mp4].filter { $0.fileExtension != ext }
        }
        return [.pdf]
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
            case .pdf:
                try convertImageToPDF(sourceURL: sourceURL, to: outputURL)
                return outputURL
            default:
                throw FileConverterError.unsupportedConversion("图像不支持转换为 \(target.rawValue)")
            }
        }

        if textExtensions.contains(ext) && target == .pdf {
            try convertTextToPDF(sourceURL: sourceURL, to: outputURL)
            return outputURL
        }

        if videoExtensions.contains(ext) && (target == .m4a || target == .mp4) {
            try await exportMedia(sourceURL: sourceURL, to: outputURL, target: target)
            return outputURL
        }

        throw FileConverterError.unsupportedConversion("暂不支持将 .\(ext) 转换为 .\(target.fileExtension)")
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
}
