import AppKit
import Foundation
import Observation

public struct TrayPocket: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var iconName: String

    public init(id: UUID = UUID(), name: String, iconName: String) {
        self.id = id
        self.name = name
        self.iconName = iconName
    }

    public func localizedDisplayName(in lang: ResolvedLanguage) -> String {
        switch name {
        case "默认口袋": return L10n.trayDefaultPocket(lang)
        case "设计素材": return L10n.trayDesignPocket(lang)
        case "待发文件": return L10n.traySharePocket(lang)
        default: return name
        }
    }
}

public struct TrayItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let pocketID: UUID
    public let url: URL
    public let displayName: String
    public let fileSizeText: String
    public let addedAt: Date

    public init(
        id: UUID = UUID(),
        pocketID: UUID,
        url: URL,
        displayName: String? = nil,
        fileSizeText: String? = nil,
        addedAt: Date = Date()
    ) {
        self.id = id
        self.pocketID = pocketID
        self.url = url
        self.displayName = displayName ?? url.lastPathComponent
        self.fileSizeText = fileSizeText ?? Self.measureSize(of: url)
        self.addedAt = addedAt
    }

    private static func measureSize(of url: URL) -> String {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: url.path),
              let bytes = attrs[.size] as? Int64 else {
            return L10n.trayFileFallback(L10n.currentLanguage)
        }
        return ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file)
    }
}

public enum ClipboardCategory: String, CaseIterable, Codable, Identifiable, Sendable {
    case all = "全部"
    case text = "文本"
    case link = "链接"
    case code = "代码"
    case file = "文件"

    public var id: String { rawValue }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .all: L10n.clipAll(lang)
        case .text: L10n.clipText(lang)
        case .link: L10n.clipLink(lang)
        case .code: L10n.clipCode(lang)
        case .file: L10n.clipFile(lang)
        }
    }
}

public struct ClipboardEntry: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let content: String
    public let category: ClipboardCategory
    public let copiedAt: Date
    public var isPinned: Bool

    public init(
        id: UUID = UUID(),
        content: String,
        category: ClipboardCategory,
        copiedAt: Date = Date(),
        isPinned: Bool = false
    ) {
        self.id = id
        self.content = content
        self.category = category
        self.copiedAt = copiedAt
        self.isPinned = isPinned
    }

    public static func classify(_ text: String) -> ClipboardCategory {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("http://") || trimmed.hasPrefix("https://") {
            return .link
        }
        let codeHints = ["func ", "struct ", "const ", "import ", "curl ", "let ", "{", "=>", "def ", "return "]
        if codeHints.contains(where: { trimmed.contains($0) }) || trimmed.hasPrefix("/") {
            return trimmed.hasPrefix("/") ? .file : .code
        }
        return .text
    }

    public var relativeTime: String {
        let lang = L10n.currentLanguage
        let diff = Int(Date().timeIntervalSince(copiedAt))
        if diff < 60 { return L10n.timeJustNow(lang) }
        if diff < 3600 { return L10n.minutesAgo(diff / 60, lang: lang) }
        return L10n.hoursAgo(diff / 3600, lang: lang)
    }
}

private struct PersistedTrayClipboardState: Codable {
    var pockets: [TrayPocket]
    var selectedPocketID: UUID
    var items: [TrayItem]
    var clipboardHistory: [ClipboardEntry]
}

@MainActor
@Observable
public final class TrayAndClipboardService {
    public var pockets: [TrayPocket] {
        didSet { saveState() }
    }
    public var selectedPocketID: UUID {
        didSet { saveState() }
    }
    public var items: [TrayItem] = [] {
        didSet { saveState() }
    }
    public var clipboardHistory: [ClipboardEntry] = [] {
        didSet { saveState() }
    }
    public var clipboardSearch: String = ""
    public var selectedClipboardCategory: ClipboardCategory = .all
    public var showPinnedClipboardOnly: Bool = false
    public var isConverting: Bool = false
    public var monitoringEnabled: Bool = true
    public var demoModeEnabled: Bool = false
    public var onToast: ((IslandToast) -> Void)?

    private var pollTimer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    private let stateFileURL: URL
    private var isLoadingState = false

    private static let legacyDemoClipboardContents: Set<String> = [
        "curl -s http://127.0.0.1:27182/api/health",
        "https://github.com/joyayim/Finch",
        "PROLED XDR · 59pt 动态岛切口 + 40pt 菜单栏居中悬浮",
        "glassEffect(.regular.tint(.black.opacity(0.42)).interactive(), in: RoundedRectangle(cornerRadius: 36, style: .continuous))"
    ]

    public init(storageDirectory: URL? = nil) {
        let baseDir: URL
        if let storageDirectory {
            baseDir = storageDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            baseDir = appSupport.appendingPathComponent("Finch", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.stateFileURL = baseDir.appendingPathComponent("tray_clipboard_state.json")

        let defaultPocket = TrayPocket(name: "默认口袋", iconName: "tray.fill")
        let designPocket = TrayPocket(name: "设计素材", iconName: "photo.on.rectangle.angled")
        let sharePocket = TrayPocket(name: "待发文件", iconName: "paperplane.fill")
        self.pockets = [defaultPocket, designPocket, sharePocket]
        self.selectedPocketID = defaultPocket.id

        loadState()
        _ = ClipboardDirectPasteService.shared
    }

    public var currentPocketItems: [TrayItem] {
        items.filter { $0.pocketID == selectedPocketID }
    }

    public var filteredClipboard: [ClipboardEntry] {
        clipboardHistory
            .filter { entry in
                if showPinnedClipboardOnly && !entry.isPinned {
                    return false
                }
                if selectedClipboardCategory != .all && entry.category != selectedClipboardCategory {
                    return false
                }
                let q = clipboardSearch.trimmingCharacters(in: .whitespacesAndNewlines)
                if !q.isEmpty {
                    return entry.content.localizedCaseInsensitiveContains(q)
                }
                return true
            }
            .sorted { lhs, rhs in
                if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
                return lhs.copiedAt > rhs.copiedAt
            }
    }

    public func setDemoMode(_ enabled: Bool) {
        demoModeEnabled = enabled
        if enabled && clipboardHistory.isEmpty {
            seedDemoClipboardIfNeeded()
        } else if !enabled {
            let before = clipboardHistory.count
            clipboardHistory.removeAll { Self.legacyDemoClipboardContents.contains($0.content) }
            if clipboardHistory.count != before {
                saveState()
            }
        }
    }

    public func start() {
        _ = ClipboardDirectPasteService.shared
        captureCurrentPasteboardIfNeeded()
        lastChangeCount = NSPasteboard.general.changeCount
        pollTimer?.invalidate()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 0.6, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.checkPasteboard() }
        }
    }

    public func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
    }

    public func pickFilesFromPanel() {
        let panel = NSOpenPanel()
        panel.title = L10n.trayPickFiles(L10n.currentLanguage)
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = true
        panel.level = .floating
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, !panel.urls.isEmpty {
            addFiles(panel.urls)
        }
    }

    public func addPocket(name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let pocket = TrayPocket(name: trimmed, iconName: "folder.fill")
        pockets.append(pocket)
        selectedPocketID = pocket.id
    }

    public func addFiles(_ urls: [URL], to pocketID: UUID? = nil) {
        let targetID = pocketID ?? selectedPocketID
        var addedCount = 0
        for url in urls where url.isFileURL {
            if !items.contains(where: { $0.pocketID == targetID && $0.url == url }) {
                items.insert(TrayItem(pocketID: targetID, url: url), at: 0)
                addedCount += 1
            }
        }
        if addedCount > 0 {
            let lang = L10n.currentLanguage
            onToast?(IslandToast(
                title: L10n.addedFilesCount(addedCount, lang: lang),
                subtitle: pockets.first(where: { $0.id == targetID })?.localizedDisplayName(in: lang),
                iconName: "tray.and.arrow.down.fill",
                accentHex: "#38BDF8",
                duration: 2.2
            ))
        }
    }

    public func addDroppedText(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        insertClipboard(trimmed, category: ClipboardEntry.classify(trimmed))
        onToast?(IslandToast(
            title: L10n.toastSnippetSaved(L10n.currentLanguage),
            subtitle: String(trimmed.prefix(32)),
            iconName: "doc.on.clipboard.fill",
            accentHex: "#A78BFA",
            duration: 2.2
        ))
    }

    public func removeItem(_ item: TrayItem) {
        items.removeAll { $0.id == item.id }
    }

    public func clearCurrentPocket() {
        items.removeAll { $0.pocketID == selectedPocketID }
    }

    public func openItem(_ item: TrayItem) {
        NSWorkspace.shared.open(item.url)
    }

    public func revealInFinder(_ item: TrayItem) {
        NSWorkspace.shared.activateFileViewerSelecting([item.url])
    }

    public func shareViaAirDrop(_ targetItems: [TrayItem]? = nil) {
        let urls = (targetItems ?? currentPocketItems).map(\.url)
        shareURLsViaAirDrop(urls)
    }

    public func shareURLsViaAirDrop(_ urls: [URL]) {
        let lang = L10n.currentLanguage
        let fileURLs = urls.filter(\.isFileURL)
        let shareURLs = fileURLs.isEmpty ? urls : fileURLs
        guard !shareURLs.isEmpty else {
            onToast?(IslandToast(
                title: L10n.toastAirDropEmptyTitle(lang),
                subtitle: L10n.toastAirDropEmptySub(lang),
                iconName: "airplayaudio",
                accentHex: "#F59E0B",
                duration: 2.4
            ))
            return
        }
        if let service = NSSharingService(named: .sendViaAirDrop), service.canPerform(withItems: shareURLs) {
            service.perform(withItems: shareURLs)
            onToast?(IslandToast(
                title: L10n.toastAirDropOpening(lang),
                subtitle: L10n.airDropCount(shareURLs.count, lang: lang),
                iconName: "paperplane.fill",
                accentHex: "#38BDF8",
                duration: 2.5
            ))
        } else {
            onToast?(IslandToast(
                title: L10n.toastAirDropUnavailable(lang),
                subtitle: L10n.toastAirDropCopiedFallback(lang),
                iconName: "exclamationmark.triangle.fill",
                accentHex: "#F59E0B",
                duration: 2.8
            ))
            let pb = NSPasteboard.general
            pb.clearContents()
            pb.writeObjects(shareURLs as [NSURL])
        }
    }

    public func convertDroppedFiles(_ urls: [URL], to target: ConvertibleTargetFormat) {
        let fileURLs = urls.filter(\.isFileURL)
        guard !fileURLs.isEmpty, !isConverting else { return }
        isConverting = true
        let pocketID = selectedPocketID

        Task {
            var convertedURLs: [URL] = []
            var lastError: Error?
            for url in fileURLs {
                do {
                    let outputURL = try await FileConverterService.convert(sourceURL: url, to: target)
                    convertedURLs.append(outputURL)
                } catch {
                    lastError = error
                }
            }
            self.isConverting = false
            for outURL in convertedURLs.reversed() {
                self.items.insert(TrayItem(pocketID: pocketID, url: outURL), at: 0)
            }
            let lang = L10n.currentLanguage
            if !convertedURLs.isEmpty {
                let subtitle = convertedURLs.count == 1
                    ? convertedURLs[0].lastPathComponent
                    : resolveNookText(
                        LocalizedText("已转换 \(convertedURLs.count) 个文件", "已轉換 \(convertedURLs.count) 個檔案", "\(convertedURLs.count) files converted", "\(convertedURLs.count) 件変換済み"),
                        in: lang
                    )
                self.onToast?(IslandToast(
                    title: L10n.convertedToFormat(target.pillTitle, lang: lang),
                    subtitle: subtitle,
                    iconName: "arrow.triangle.2.circlepath.circle.fill",
                    accentHex: "#34D399",
                    duration: 2.8
                ))
            } else if let lastError {
                self.onToast?(IslandToast(
                    title: L10n.toastConvertFailed(lang),
                    subtitle: lastError.localizedDescription,
                    iconName: "xmark.octagon.fill",
                    accentHex: "#FB7185",
                    duration: 3.2
                ))
            }
        }
    }

    public func convertItem(_ item: TrayItem, to target: ConvertibleTargetFormat) {
        guard !isConverting else { return }
        isConverting = true
        let pocketID = item.pocketID
        let sourceURL = item.url

        Task {
            do {
                let outputURL = try await FileConverterService.convert(sourceURL: sourceURL, to: target)
                self.isConverting = false
                self.items.insert(TrayItem(pocketID: pocketID, url: outputURL), at: 0)
                self.onToast?(IslandToast(
                    title: L10n.convertedToFormat(target.rawValue, lang: L10n.currentLanguage),
                    subtitle: outputURL.lastPathComponent,
                    iconName: "arrow.triangle.2.circlepath.circle.fill",
                    accentHex: "#34D399",
                    duration: 2.8
                ))
            } catch {
                self.isConverting = false
                self.onToast?(IslandToast(
                    title: L10n.toastConvertFailed(L10n.currentLanguage),
                    subtitle: error.localizedDescription,
                    iconName: "xmark.octagon.fill",
                    accentHex: "#FB7185",
                    duration: 3.2
                ))
            }
        }
    }

    public func writeEntryToPasteboard(_ entry: ClipboardEntry) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(entry.content, forType: .string)
        lastChangeCount = pb.changeCount
    }

    public func copyClipboardEntry(_ entry: ClipboardEntry) {
        writeEntryToPasteboard(entry)
        onToast?(IslandToast(
            title: L10n.toastClipboardCopied(L10n.currentLanguage),
            subtitle: String(entry.content.prefix(34)),
            iconName: "checkmark.circle.fill",
            accentHex: "#34D399",
            duration: 1.8
        ))
    }

    public func directPasteClipboardEntry(
        _ entry: ClipboardEntry,
        lang: ResolvedLanguage,
        preparePanelForFocusReturn: @escaping () -> Void
    ) {
        writeEntryToPasteboard(entry)
        Task { @MainActor in
            let outcome = await ClipboardDirectPasteService.shared.pasteIntoPreviousApp(
                preparePanelForFocusReturn: preparePanelForFocusReturn
            )
            switch outcome {
            case .pasted(let appName):
                self.onToast?(IslandToast(
                    title: resolveNookText(LocalizedText("已粘贴", "已貼上", "Pasted", "ペースト完了"), in: lang),
                    subtitle: appName ?? String(entry.content.prefix(34)),
                    iconName: "doc.on.clipboard.fill",
                    accentHex: "#34D399",
                    duration: 1.6
                ))
            case .copiedNeedsAccessibility:
                self.onToast?(IslandToast(
                    title: L10n.toastClipboardCopied(lang),
                    subtitle: resolveNookText(
                        LocalizedText(
                            "开启辅助功能可直接粘贴 ⌘V",
                            "開啟輔助使用可直接貼上 ⌘V",
                            "Enable Accessibility for direct ⌘V paste",
                            "アクセシビリティ許可で直接 ⌘V ペースト"
                        ),
                        in: lang
                    ),
                    iconName: "hand.raised.circle.fill",
                    accentHex: "#F59E0B",
                    duration: 2.8
                ))
            case .copiedNoTargetApp:
                self.onToast?(IslandToast(
                    title: L10n.toastClipboardCopied(lang),
                    subtitle: String(entry.content.prefix(34)),
                    iconName: "checkmark.circle.fill",
                    accentHex: "#34D399",
                    duration: 1.8
                ))
            }
        }
    }

    public func togglePin(_ entry: ClipboardEntry) {
        guard let idx = clipboardHistory.firstIndex(where: { $0.id == entry.id }) else { return }
        clipboardHistory[idx].isPinned.toggle()
    }

    public func deleteClipboardEntry(_ entry: ClipboardEntry) {
        clipboardHistory.removeAll { $0.id == entry.id }
    }

    public func clearUnpinnedClipboard() {
        let lang = L10n.currentLanguage
        clipboardHistory.removeAll { !$0.isPinned }
        onToast?(IslandToast(
            title: L10n.toastClipboardCleared(lang),
            subtitle: L10n.toastClipboardKeptPinned(lang),
            iconName: "trash.fill",
            accentHex: "#94A3B8",
            duration: 2.0
        ))
    }

    public func seedDemoSampleFile() {
        let tempDir = FileManager.default.temporaryDirectory
        let sampleURL = tempDir.appendingPathComponent("Finch_DynamicIsland_Brief.md")
        let content = """
        # Finch · 触屏版 MacBook Pro 灵动岛 brief

        - 物理切口宽度: 59 pt
        - 悬浮上边距: 6 pt
        - 支持 Liquid Glass / 通透玻璃 / PROLED 纯黑
        - 一键将本文件转换为 PDF 或通过 AirDrop 发送
        """
        try? content.write(to: sampleURL, atomically: true, encoding: .utf8)
        addFiles([sampleURL])
    }

    private func captureCurrentPasteboardIfNeeded() {
        let pb = NSPasteboard.general
        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           let first = urls.first {
            insertClipboard(first.path, category: .file)
            return
        }
        if let str = pb.string(forType: .string) {
            let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, trimmed.count <= 8000 else { return }
            insertClipboard(trimmed, category: ClipboardEntry.classify(trimmed))
        }
    }

    private func checkPasteboard() {
        guard monitoringEnabled else { return }
        let pb = NSPasteboard.general
        guard pb.changeCount != lastChangeCount else { return }
        lastChangeCount = pb.changeCount
        captureCurrentPasteboardIfNeeded()
    }

    private func insertClipboard(_ text: String, category: ClipboardCategory) {
        if clipboardHistory.first?.content == text { return }
        clipboardHistory.removeAll { $0.content == text && !$0.isPinned }
        clipboardHistory.insert(ClipboardEntry(content: text, category: category), at: 0)
        if clipboardHistory.count > 60 {
            if let idx = clipboardHistory.lastIndex(where: { !$0.isPinned }) {
                clipboardHistory.remove(at: idx)
            }
        }
    }

    private func seedDemoClipboardIfNeeded() {
        guard demoModeEnabled else { return }
        let now = Date()
        clipboardHistory = [
            ClipboardEntry(
                content: "curl -s http://127.0.0.1:27182/api/health",
                category: .code,
                copiedAt: now.addingTimeInterval(-120),
                isPinned: true
            ),
            ClipboardEntry(
                content: "https://github.com/joyayim/Finch",
                category: .link,
                copiedAt: now.addingTimeInterval(-420)
            )
        ]
    }

    private func loadState() {
        guard let data = try? Data(contentsOf: stateFileURL),
              let decoded = try? JSONDecoder().decode(PersistedTrayClipboardState.self, from: data) else {
            return
        }
        isLoadingState = true
        if !decoded.pockets.isEmpty {
            pockets = decoded.pockets
            if pockets.contains(where: { $0.id == decoded.selectedPocketID }) {
                selectedPocketID = decoded.selectedPocketID
            } else {
                selectedPocketID = pockets[0].id
            }
        }
        items = decoded.items.filter { FileManager.default.fileExists(atPath: $0.url.path) }
        var cleanedClipboard = decoded.clipboardHistory
        if !demoModeEnabled {
            cleanedClipboard.removeAll { Self.legacyDemoClipboardContents.contains($0.content) }
        }
        clipboardHistory = cleanedClipboard
        isLoadingState = false
    }

    private func saveState() {
        guard !isLoadingState else { return }
        let payload = PersistedTrayClipboardState(
            pockets: pockets,
            selectedPocketID: selectedPocketID,
            items: items,
            clipboardHistory: clipboardHistory
        )
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: stateFileURL, options: .atomic)
        }
    }
}
