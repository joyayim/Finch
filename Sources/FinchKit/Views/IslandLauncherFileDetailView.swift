import AppKit
@preconcurrency import QuickLookUI
import SwiftUI
import UniformTypeIdentifiers

struct IslandLauncherFileFilterBar: View {
    let selectedFilter: LauncherFileFilter
    let language: ResolvedLanguage
    let accent: Color
    let onSelect: (LauncherFileFilter) -> Void

    var body: some View {
        HStack(spacing: 5) {
            ForEach(LauncherFileFilter.allCases) { filter in
                let isSelected = selectedFilter == filter
                Button {
                    onSelect(filter)
                } label: {
                    Label(label(for: filter), systemImage: symbol(for: filter))
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(isSelected ? accent : .white.opacity(0.68))
                        .padding(.horizontal, 8)
                        .frame(height: 22)
                        .background(
                            isSelected ? accent.opacity(0.14) : .white.opacity(0.045),
                            in: Capsule()
                        )
                        .overlay {
                            if isSelected {
                                Capsule()
                                    .strokeBorder(accent.opacity(0.3), lineWidth: 1)
                                    .allowsHitTesting(false)
                            }
                        }
                }
                .buttonStyle(.plain)
                .accessibilityIdentifier("launcher-file-filter-\(filter.rawValue)")
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
            Spacer(minLength: 6)
            Text(FileCopy.prefixHint(language))
                .font(.system(size: 9, weight: .medium, design: .monospaced))
                .foregroundStyle(.white.opacity(0.45))
                .lineLimit(1)
        }
        .padding(.horizontal, 1)
    }

    private func label(for filter: LauncherFileFilter) -> String {
        switch filter {
        case .all: FileCopy.filterAll(language)
        case .documents: FileCopy.filterDocuments(language)
        case .images: FileCopy.filterImages(language)
        case .code: FileCopy.filterCode(language)
        case .folders: FileCopy.filterFolders(language)
        }
    }

    private func symbol(for filter: LauncherFileFilter) -> String {
        switch filter {
        case .all: "square.grid.2x2"
        case .documents: "doc.text"
        case .images: "photo"
        case .code: "chevron.left.forwardslash.chevron.right"
        case .folders: "folder"
        }
    }
}

struct IslandLauncherFilesResultsSection<RowContent: View>: View {
    let results: [LauncherSearchResult]
    let selectedIndex: Int
    let scrollResetID: String
    let language: ResolvedLanguage
    let accent: Color
    let copiedResultID: String?
    @ViewBuilder let rowContent: (LauncherSearchResult, Int) -> RowContent
    let onOpen: (LauncherSearchResult) -> Void
    let onRevealInFinder: (LauncherSearchResult) -> Void
    let onCopyPath: (LauncherSearchResult) -> Void
    let onQuickLook: (LauncherSearchResult) -> Void

    @State private var containerWidth: CGFloat = 520

    private var selectedResult: LauncherSearchResult? {
        guard results.indices.contains(selectedIndex) else { return nil }
        return results[selectedIndex]
    }

    private var isSideBySide: Bool {
        containerWidth >= 460
    }

    var body: some View {
        Group {
            if let selected = selectedResult {
                if isSideBySide {
                    HStack(alignment: .top, spacing: 10) {
                        resultList
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        IslandLauncherFileDetailView(
                            result: selected,
                            language: language,
                            accent: accent,
                            compact: false,
                            isCopied: copiedResultID == selected.id,
                            onOpen: { onOpen(selected) },
                            onRevealInFinder: { onRevealInFinder(selected) },
                            onCopyPath: { onCopyPath(selected) },
                            onQuickLook: { onQuickLook(selected) }
                        )
                        .frame(width: 208)
                        .frame(maxHeight: .infinity, alignment: .top)
                    }
                } else {
                    VStack(spacing: 8) {
                        resultList
                            .frame(maxWidth: .infinity, maxHeight: .infinity)
                        IslandLauncherFileDetailView(
                            result: selected,
                            language: language,
                            accent: accent,
                            compact: true,
                            isCopied: copiedResultID == selected.id,
                            onOpen: { onOpen(selected) },
                            onRevealInFinder: { onRevealInFinder(selected) },
                            onCopyPath: { onCopyPath(selected) },
                            onQuickLook: { onQuickLook(selected) }
                        )
                    }
                }
            } else {
                resultList
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onGeometryChange(for: CGFloat.self, of: { $0.size.width }) { width in
            if width > 0, containerWidth != width { containerWidth = width }
        }
    }

    private var resultList: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(Array(results.enumerated()), id: \.element.id) { index, result in
                        rowContent(result, index)
                            .id(index)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onChange(of: selectedIndex) { _, index in
                proxy.scrollTo(index)
            }
            .onChange(of: scrollResetID) { _, _ in
                if !results.isEmpty { proxy.scrollTo(0, anchor: .top) }
            }
        }
    }
}

struct IslandLauncherFileDetailView: View {
    let result: LauncherSearchResult
    let language: ResolvedLanguage
    let accent: Color
    let compact: Bool
    let isCopied: Bool
    let onOpen: () -> Void
    let onRevealInFinder: () -> Void
    let onCopyPath: () -> Void
    let onQuickLook: () -> Void

    @State private var icon: NSImage?
    @State private var loadedSize: Int64?
    @State private var loadedModifiedAt: Date?
    @State private var loadedContentType: String?

    private var abbreviatedPath: String {
        guard let url = result.url else { return result.subtitle }
        return (url.standardizedFileURL.path as NSString).abbreviatingWithTildeInPath
    }

    private var sizeText: String {
        guard result.kind == .file, let size = result.fileSize ?? loadedSize else { return "—" }
        return ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    private var modifiedText: String {
        guard let date = result.modifiedAt ?? loadedModifiedAt else { return "—" }
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    private var typeText: String {
        if let identifier = result.contentType ?? loadedContentType,
           let description = UTType(identifier)?.localizedDescription,
           !description.isEmpty {
            return description
        }
        if result.kind == .folder { return FileCopy.folderType(language) }
        if let ext = result.url?.pathExtension, !ext.isEmpty {
            return ext.uppercased()
        }
        return FileCopy.fileType(language)
    }

    var body: some View {
        Group {
            if compact {
                compactBody
            } else {
                sidebarBody
            }
        }
        .padding(compact ? 9 : 11)
        .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.10), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .task(id: result.id) {
            loadedSize = nil
            loadedModifiedAt = nil
            loadedContentType = nil
            guard let url = result.url, url.isFileURL else {
                icon = nil
                return
            }
            icon = NSWorkspace.shared.icon(forFile: url.path)
            guard result.modifiedAt == nil && result.contentType == nil else { return }
            let values = try? url.resourceValues(
                forKeys: [.fileSizeKey, .contentModificationDateKey, .contentTypeKey]
            )
            loadedSize = result.kind == .file ? values?.fileSize.map(Int64.init) : nil
            loadedModifiedAt = values?.contentModificationDate
            loadedContentType = values?.contentType?.identifier
        }
    }

    private var sidebarBody: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 8) {
                iconView(size: 32)
                VStack(alignment: .leading, spacing: 2) {
                    Text(result.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                    Text(typeText)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.58))
                        .lineLimit(1)
                }
            }

            Divider().overlay(.white.opacity(0.08))

            VStack(alignment: .leading, spacing: 5) {
                metadataRow(FileCopy.pathLabel(language), value: abbreviatedPath, truncateMiddle: true)
                    .help(abbreviatedPath)
                if result.kind == .file {
                    metadataRow(FileCopy.sizeLabel(language), value: sizeText)
                }
                metadataRow(FileCopy.modifiedLabel(language), value: modifiedText)
            }

            Divider().overlay(.white.opacity(0.08))

            VStack(spacing: 4) {
                actionButton(
                    title: result.kind == .folder ? FileCopy.openFolder(language) : FileCopy.openFile(language),
                    symbol: result.kind == .folder ? "folder" : "arrow.up.forward.square",
                    shortcut: "↵",
                    highlighted: true,
                    action: onOpen
                )
                actionButton(
                    title: FileCopy.revealInFinder(language),
                    symbol: "magnifyingglass",
                    shortcut: "⌘↵",
                    action: onRevealInFinder
                )
                actionButton(
                    title: FileCopy.quickLook(language),
                    symbol: "eye",
                    shortcut: "⌘Y",
                    action: onQuickLook
                )
                actionButton(
                    title: isCopied ? FileCopy.copied(language) : FileCopy.copyPath(language),
                    symbol: isCopied ? "checkmark" : "doc.on.doc",
                    shortcut: "⌘⇧C",
                    highlighted: isCopied,
                    action: onCopyPath
                )
            }
        }
    }

    private var compactBody: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                iconView(size: 20)
                Text(abbreviatedPath)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.75))
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .help(abbreviatedPath)
                Spacer(minLength: 6)
                Text(result.kind == .file ? "\(typeText) · \(sizeText) · \(modifiedText)" : "\(typeText) · \(modifiedText)")
                    .font(.system(size: 9))
                    .foregroundStyle(.white.opacity(0.54))
                    .lineLimit(1)
            }

            HStack(spacing: 5) {
                compactActionChip(
                    result.kind == .folder ? FileCopy.openFolder(language) : FileCopy.openFile(language),
                    shortcut: "↵",
                    highlighted: true,
                    action: onOpen
                )
                compactActionChip(FileCopy.revealInFinder(language), shortcut: "⌘↵", action: onRevealInFinder)
                compactActionChip(FileCopy.quickLook(language), shortcut: "⌘Y", action: onQuickLook)
                compactActionChip(
                    isCopied ? FileCopy.copied(language) : FileCopy.copyPath(language),
                    shortcut: "⌘⇧C",
                    highlighted: isCopied,
                    action: onCopyPath
                )
            }
        }
    }

    private func iconView(size: CGFloat) -> some View {
        Group {
            if let icon {
                Image(nsImage: icon).resizable().scaledToFit()
            } else {
                Image(systemName: result.iconName)
                    .foregroundStyle(.white.opacity(0.62))
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    private func metadataRow(_ label: String, value: String, truncateMiddle: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundStyle(.white.opacity(0.48))
            Text(value)
                .font(.system(size: 10))
                .foregroundStyle(.white.opacity(0.84))
                .lineLimit(1)
                .truncationMode(truncateMiddle ? .middle : .tail)
        }
    }

    private func actionButton(
        title: String, symbol: String, shortcut: String, highlighted: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: symbol)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(highlighted ? accent : .white.opacity(0.72))
                    .frame(width: 14)
                Text(title)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(highlighted ? accent : .white.opacity(0.86))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Text(shortcut)
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.72))
                    .padding(.horizontal, 4)
                    .frame(minHeight: 14)
                    .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 3.5))
            }
            .padding(.horizontal, 7)
            .frame(height: 23)
            .contentShape(Rectangle())
            .background(
                highlighted ? accent.opacity(0.12) : .white.opacity(0.035),
                in: RoundedRectangle(cornerRadius: 7, style: .continuous)
            )
        }
        .buttonStyle(.plain)
    }

    private func compactActionChip(
        _ title: String, shortcut: String, highlighted: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Text(title)
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(highlighted ? accent : .white.opacity(0.82))
                    .lineLimit(1)
                Text(shortcut)
                    .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.68))
            }
            .padding(.horizontal, 7)
            .frame(height: 21)
            .background(
                highlighted ? accent.opacity(0.13) : .white.opacity(0.06),
                in: Capsule()
            )
        }
        .buttonStyle(.plain)
    }
}

struct LauncherFileShortcutBridge: NSViewRepresentable {
    let hasSelection: Bool
    let onRevealInFinder: () -> Void
    let onCopyPath: () -> Void
    let onQuickLook: () -> Void

    func makeNSView(context: Context) -> ShortcutView {
        let view = ShortcutView()
        view.configure(
            hasSelection: hasSelection,
            onRevealInFinder: onRevealInFinder,
            onCopyPath: onCopyPath,
            onQuickLook: onQuickLook
        )
        return view
    }

    func updateNSView(_ view: ShortcutView, context: Context) {
        view.configure(
            hasSelection: hasSelection,
            onRevealInFinder: onRevealInFinder,
            onCopyPath: onCopyPath,
            onQuickLook: onQuickLook
        )
    }

    final class ShortcutView: NSView {
        private var hasSelection = false
        private var onRevealInFinder: () -> Void = {}
        private var onCopyPath: () -> Void = {}
        private var onQuickLook: () -> Void = {}
        nonisolated(unsafe) private var keyMonitor: Any?

        func configure(
            hasSelection: Bool,
            onRevealInFinder: @escaping () -> Void,
            onCopyPath: @escaping () -> Void,
            onQuickLook: @escaping () -> Void
        ) {
            self.hasSelection = hasSelection
            self.onRevealInFinder = onRevealInFinder
            self.onCopyPath = onCopyPath
            self.onQuickLook = onQuickLook
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeMonitor()
            LauncherQuickLookController.shared.attach(to: window)
            guard window != nil else { return }
            keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
                guard let self else { return event }
                return self.handle(event)
            }
        }

        private func handle(_ event: NSEvent) -> NSEvent? {
            guard hasSelection, let window, event.window === window else { return event }
            if (window.firstResponder as? NSTextView)?.hasMarkedText() == true { return event }
            let flags = event.modifierFlags
                .intersection(.deviceIndependentFlagsMask)
                .subtracting([.numericPad, .function])
            if flags == .command, event.keyCode == 36 || event.keyCode == 76 {
                if !event.isARepeat { onRevealInFinder() }
                return nil
            }
            if flags == [.command, .shift], event.charactersIgnoringModifiers?.lowercased() == "c" {
                if !event.isARepeat { onCopyPath() }
                return nil
            }
            if flags == .command, event.charactersIgnoringModifiers?.lowercased() == "y" {
                if !event.isARepeat { onQuickLook() }
                return nil
            }
            if flags.isEmpty, event.keyCode == 49, !(window.firstResponder is NSTextView) {
                if !event.isARepeat { onQuickLook() }
                return nil
            }
            return event
        }

        private func removeMonitor() {
            if let keyMonitor {
                NSEvent.removeMonitor(keyMonitor)
                self.keyMonitor = nil
            }
        }

        deinit {
            if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        }
    }
}

@MainActor
final class LauncherQuickLookController: NSResponder, QLPreviewPanelDataSource, QLPreviewPanelDelegate {
    static let shared = LauncherQuickLookController()

    private var previewURL: URL?
    private weak var installedWindow: NSWindow?

    func attach(to window: NSWindow?) {
        if installedWindow === window { return }
        detach()
        guard let window else { return }
        installedWindow = window
        var cursor: NSResponder? = window
        while let current = cursor {
            if current === self { return }
            if current.nextResponder == nil { break }
            cursor = current.nextResponder
        }
        nextResponder = window.nextResponder
        window.nextResponder = self
    }

    private func detach() {
        guard let window = installedWindow else { return }
        if window.nextResponder === self {
            window.nextResponder = nextResponder
        } else {
            var cursor = window.nextResponder
            while let current = cursor {
                if current.nextResponder === self {
                    current.nextResponder = nextResponder
                    break
                }
                cursor = current.nextResponder
            }
        }
        nextResponder = nil
        installedWindow = nil
    }

    func toggle(for url: URL?) {
        guard let url, url.isFileURL else { return }
        let standardized = url.standardizedFileURL
        if installedWindow == nil { attach(to: NSApp.keyWindow) }
        let sharedPanel: QLPreviewPanel? = QLPreviewPanel.shared()
        guard let panel = sharedPanel else { return }
        if QLPreviewPanel.sharedPreviewPanelExists(), panel.isVisible {
            if previewURL == standardized {
                panel.orderOut(nil)
            } else {
                previewURL = standardized
                panel.dataSource = self
                panel.delegate = self
                panel.reloadData()
            }
            return
        }
        previewURL = standardized
        panel.updateController()
        panel.dataSource = self
        panel.delegate = self
        panel.reloadData()
        panel.orderFront(nil)
    }

    func updateIfVisible(for url: URL?) {
        let sharedPanel: QLPreviewPanel? = QLPreviewPanel.shared()
        guard QLPreviewPanel.sharedPreviewPanelExists(),
              let panel = sharedPanel,
              panel.isVisible else { return }
        if let url, url.isFileURL {
            previewURL = url.standardizedFileURL
            panel.dataSource = self
            panel.reloadData()
        } else {
            close()
        }
    }

    func close() {
        previewURL = nil
        let sharedPanel: QLPreviewPanel? = QLPreviewPanel.shared()
        if QLPreviewPanel.sharedPreviewPanelExists(),
           let panel = sharedPanel,
           panel.isVisible {
            panel.orderOut(nil)
        }
    }

    nonisolated override func acceptsPreviewPanelControl(_ panel: QLPreviewPanel!) -> Bool {
        MainActor.assumeIsolated {
            previewURL != nil
        }
    }

    nonisolated override func beginPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            panel?.dataSource = self
            panel?.delegate = self
        }
    }

    nonisolated override func endPreviewPanelControl(_ panel: QLPreviewPanel!) {
        MainActor.assumeIsolated {
            if (panel?.dataSource as AnyObject?) === self { panel?.dataSource = nil }
            if (panel?.delegate as AnyObject?) === self { panel?.delegate = nil }
        }
    }

    nonisolated func numberOfPreviewItems(in panel: QLPreviewPanel!) -> Int {
        MainActor.assumeIsolated {
            previewURL == nil ? 0 : 1
        }
    }

    nonisolated func previewPanel(_ panel: QLPreviewPanel!, previewItemAt index: Int) -> (any QLPreviewItem)! {
        MainActor.assumeIsolated {
            guard index == 0, let previewURL else { return nil }
            return previewURL as NSURL
        }
    }
}

private enum FileCopy {
    static let filterAll = LocalizedText("全部", "全部", "All", "すべて")
    static let filterDocuments = LocalizedText("文档", "文件", "Docs", "書類")
    static let filterImages = LocalizedText("图片", "圖片", "Images", "画像")
    static let filterCode = LocalizedText("代码", "代碼", "Code", "コード")
    static let filterFolders = LocalizedText("文件夹", "資料夾", "Folders", "フォルダ")
    static let prefixHint = LocalizedText("doc: / img: / code:", "doc: / img: / code:", "doc: / img: / code:", "doc: / img: / code:")
    static let pathLabel = LocalizedText("路径", "路徑", "Path", "パス")
    static let sizeLabel = LocalizedText("大小", "大小", "Size", "サイズ")
    static let modifiedLabel = LocalizedText("修改时间", "修改時間", "Modified", "更新日")
    static let folderType = LocalizedText("文件夹", "資料夾", "Folder", "フォルダ")
    static let fileType = LocalizedText("文件", "檔案", "File", "ファイル")
    static let openFile = LocalizedText("打开", "開啟", "Open", "開く")
    static let openFolder = LocalizedText("进入文件夹", "開啟資料夾", "Open folder", "フォルダを開く")
    static let revealInFinder = LocalizedText("在访达中显示", "在 Finder 中顯示", "Show in Finder", "Finder で表示")
    static let quickLook = LocalizedText("快速查看", "快速查看", "Quick Look", "クイックルック")
    static let copyPath = LocalizedText("复制路径", "複製路徑", "Copy path", "パスをコピー")
    static let copied = LocalizedText("已复制", "已複製", "Copied", "コピー済み")
}
