import AppKit
import SwiftUI
import UniformTypeIdentifiers

public struct IslandDropZonesView: View {
    public enum DropZoneKind: Equatable, Sendable {
        case pocket
        case airDrop
        case convert
    }

    @Bindable public var appState: AppState
    @State private var hoveredZone: DropZoneKind?
    @State private var draggedURLs: [URL] = []
    @State private var selectedFormat: ConvertibleTargetFormat?

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    private var availableFormats: [ConvertibleTargetFormat] {
        let targets = FileConverterService.supportedTargets(for: draggedURLs)
        return targets.isEmpty ? [.pdf] : targets
    }

    private var activeFormat: ConvertibleTargetFormat {
        if let selectedFormat, availableFormats.contains(selectedFormat) {
            return selectedFormat
        }
        return availableFormats[0]
    }

    private var selectedPocketName: String {
        let tray = appState.trayAndClipboard
        if let pocket = tray.pockets.first(where: { $0.id == tray.selectedPocketID }) {
            return pocket.localizedDisplayName(in: lang)
        }
        return resolveNookText(LocalizedText("默认口袋", "預設口袋", "Default", "デフォルト"), in: lang)
    }

    private var detectedBadgeText: String? {
        guard !draggedURLs.isEmpty else { return nil }
        if draggedURLs.count > 1 {
            return resolveNookText(
                LocalizedText("\(draggedURLs.count) 文件", "\(draggedURLs.count) 檔案", "\(draggedURLs.count) FILES", "\(draggedURLs.count) 件"),
                in: lang
            )
        }
        let ext = draggedURLs[0].pathExtension.uppercased()
        return ext.isEmpty ? "FILE" : String(ext.prefix(5))
    }

    private static let dropTypes: [UTType] = [.fileURL, .url, .utf8PlainText, .plainText, .item]

    public var body: some View {
        let shellRadius: CGFloat = 28.0
        let shellShape = RoundedRectangle(cornerRadius: shellRadius, style: .continuous)

        VStack(spacing: 6) {
            // Top 36pt Dynamic Island safe zone with flanking shoulder metadata
            ZStack {
                CameraCutoutMask(
                    size: CGSize(
                        width: appState.effectiveClearanceWidth,
                        height: CompactIslandView.compactPillHeight
                    )
                )

                HStack(spacing: 0) {
                    Text(resolveNookText(LocalizedText("拖放区", "拖放區", "Drop Zone", "ドロップ"), in: lang))
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.62))
                        .padding(.leading, 16)

                    Spacer(minLength: appState.effectiveClearanceWidth + 24)

                    if let badge = detectedBadgeText {
                        Text(badge)
                            .font(.system(size: 9.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(Color(hex: "#34D399"))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(Color(hex: "#34D399").opacity(0.16)))
                            .padding(.trailing, 14)
                    } else {
                        Spacer()
                            .frame(width: 56)
                    }
                }
            }
            .frame(height: CompactIslandView.compactPillHeight)

            // 3 side-by-side drop target zones strictly below the 36pt safe zone
            HStack(spacing: 8) {
                pocketDropCard
                    .onDrop(of: Self.dropTypes, delegate: makeDelegate(for: .pocket))

                airDropCard
                    .onDrop(of: Self.dropTypes, delegate: makeDelegate(for: .airDrop))

                convertDropCard
                    .onDrop(of: Self.dropTypes, delegate: makeDelegate(for: .convert))
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(width: 492, height: 142)
        .clipShape(shellShape)
        .background(
            IslandMaterialBackground(
                theme: appState.materialTheme,
                cornerRadius: shellRadius,
                centerCutoutGapWidth: 0
            )
        )
        .overlay(
            shellShape.strokeBorder(Color.white.opacity(0.14), lineWidth: 0.8)
        )
        .onAppear {
            refreshDraggedURLsFromPasteboard()
        }
        .animation(.spring(response: 0.24, dampingFraction: 0.82), value: hoveredZone)
        .animation(.spring(response: 0.24, dampingFraction: 0.82), value: selectedFormat)
    }

    private var pocketDropCard: some View {
        let isHovered = hoveredZone == .pocket
        let accent = Color(hex: "#38BDF8")

        return VStack(spacing: 5) {
            Image(systemName: "tray.and.arrow.down.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isHovered ? .white : accent)
            Text(resolveNookText(LocalizedText("文件仓", "檔案倉", "Files Tray", "ファイルトレイ"), in: lang))
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Text(selectedPocketName)
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.62))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(zoneBackground(accent: accent, isHovered: isHovered))
        .overlay(zoneBorder(accent: accent, isHovered: isHovered))
        .scaleEffect(isHovered ? 1.02 : 1.0)
    }

    private var airDropCard: some View {
        let isHovered = hoveredZone == .airDrop
        let accent = Color(hex: "#60A5FA")

        return VStack(spacing: 5) {
            Image(systemName: "paperplane.fill")
                .font(.system(size: 18, weight: .semibold))
                .foregroundStyle(isHovered ? .white : accent)
            Text(resolveNookText(LocalizedText("隔空投送", "AirDrop", "AirDrop", "AirDrop"), in: lang))
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)
            Text(resolveNookText(LocalizedText("松开即发送", "放開即傳送", "Drop to Send", "ドロップで送信"), in: lang))
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(.white.opacity(0.62))
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(zoneBackground(accent: accent, isHovered: isHovered))
        .overlay(zoneBorder(accent: accent, isHovered: isHovered))
        .scaleEffect(isHovered ? 1.02 : 1.0)
    }

    private var convertDropCard: some View {
        let isHovered = hoveredZone == .convert
        let accent = Color(hex: "#34D399")
        let formats = availableFormats
        let current = activeFormat

        return VStack(spacing: 4) {
            Image(systemName: "arrow.triangle.2.circlepath")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(isHovered ? .white : accent)
            Text(resolveNookText(LocalizedText("格式转换", "格式轉換", "Convert", "フォーマット変換"), in: lang))
                .font(.system(size: 11.5, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(1)

            // Compact format picker pill (supports click or drag-scrub across lower half)
            HStack(spacing: 2) {
                ForEach(formats.prefix(5)) { fmt in
                    let isSelected = fmt == current
                    Button {
                        selectedFormat = fmt
                    } label: {
                        Text(fmt.pillTitle)
                            .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(isSelected ? .black : .white.opacity(0.76))
                            .padding(.horizontal, formats.count >= 4 ? 3.5 : 5.5)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(isSelected ? accent : Color.clear))
                            .lineLimit(1)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(2)
            .background(Capsule().fill(Color.black.opacity(0.32)))
        }
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(zoneBackground(accent: accent, isHovered: isHovered))
        .overlay(zoneBorder(accent: accent, isHovered: isHovered))
        .scaleEffect(isHovered ? 1.02 : 1.0)
    }

    private func zoneBackground(accent: Color, isHovered: Bool) -> some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .fill(isHovered ? accent.opacity(0.26) : Color.white.opacity(0.065))
    }

    private func zoneBorder(accent: Color, isHovered: Bool) -> some View {
        RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(
                isHovered ? accent.opacity(0.92) : accent.opacity(0.34),
                style: StrokeStyle(lineWidth: isHovered ? 1.5 : 1.0, dash: isHovered ? [] : [4, 3])
            )
    }

    private func refreshDraggedURLsFromPasteboard() {
        let pb = NSPasteboard(name: .drag)
        guard let urls = pb.readObjects(
            forClasses: [NSURL.self],
            options: [.urlReadingFileURLsOnly: true]
        ) as? [URL], !urls.isEmpty else {
            return
        }
        if urls != draggedURLs {
            draggedURLs = urls
            let targets = FileConverterService.supportedTargets(for: urls)
            if let first = targets.first, (selectedFormat == nil || !targets.contains(selectedFormat!)) {
                selectedFormat = first
            }
        }
    }

    private func makeDelegate(for zone: DropZoneKind) -> IslandDropZoneDelegate {
        IslandDropZoneDelegate(
            zone: zone,
            onHoverChanged: { activeZone in
                if activeZone != nil {
                    refreshDraggedURLsFromPasteboard()
                }
                hoveredZone = activeZone
            },
            onConvertScrub: { location in
                guard zone == .convert, location.y >= 44 else { return }
                let formats = Array(availableFormats.prefix(5))
                guard formats.count > 1 else { return }
                let cardWidth: CGFloat = 152
                let clampedX = min(max(0, location.x), cardWidth)
                let idx = min(formats.count - 1, max(0, Int((clampedX / cardWidth) * CGFloat(formats.count))))
                selectedFormat = formats[idx]
            },
            onPerformDrop: { info in
                handleDrop(info: info, zone: zone)
            }
        )
    }

    private func handleDrop(info: DropInfo, zone: DropZoneKind) -> Bool {
        hoveredZone = nil
        refreshDraggedURLsFromPasteboard()

        let syncURLs: [URL] = {
            if let pbURLs = NSPasteboard(name: .drag).readObjects(
                forClasses: [NSURL.self],
                options: [.urlReadingFileURLsOnly: true]
            ) as? [URL], !pbURLs.isEmpty {
                return pbURLs
            }
            return draggedURLs
        }()

        let chosenFormat = activeFormat
        appState.isFileDragHovering = false

        if !syncURLs.isEmpty {
            dispatchDrop(urls: syncURLs, zone: zone, format: chosenFormat)
            return true
        }

        let providers = info.itemProviders(for: Self.dropTypes)
        guard !providers.isEmpty else { return false }

        for provider in providers {
            if provider.hasItemConformingToTypeIdentifier(UTType.fileURL.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.fileURL.identifier, options: nil) { item, _ in
                    let resolvedURL: URL?
                    if let url = item as? URL {
                        resolvedURL = url
                    } else if let data = item as? Data {
                        resolvedURL = URL(dataRepresentation: data, relativeTo: nil)
                    } else {
                        resolvedURL = nil
                    }
                    guard let resolvedURL else { return }
                    Task { @MainActor in
                        dispatchDrop(urls: [resolvedURL], zone: zone, format: chosenFormat)
                    }
                }
            } else if provider.hasItemConformingToTypeIdentifier(UTType.utf8PlainText.identifier) {
                provider.loadItem(forTypeIdentifier: UTType.utf8PlainText.identifier, options: nil) { item, _ in
                    let text: String?
                    if let str = item as? String {
                        text = str
                    } else if let data = item as? Data {
                        text = String(data: data, encoding: .utf8)
                    } else {
                        text = nil
                    }
                    guard let text else { return }
                    Task { @MainActor in
                        handleDroppedText(text, zone: zone, format: chosenFormat)
                    }
                }
            }
        }
        return true
    }

    private func dispatchDrop(urls: [URL], zone: DropZoneKind, format: ConvertibleTargetFormat) {
        switch zone {
        case .pocket:
            appState.trayAndClipboard.addFiles(urls)
        case .airDrop:
            appState.trayAndClipboard.shareURLsViaAirDrop(urls)
        case .convert:
            appState.trayAndClipboard.convertDroppedFiles(urls, to: format)
        }
    }

    private func handleDroppedText(_ text: String, zone: DropZoneKind, format: ConvertibleTargetFormat) {
        switch zone {
        case .pocket:
            appState.trayAndClipboard.addDroppedText(text)
        case .airDrop:
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("Finch_Snippet_\(Int(Date().timeIntervalSince1970)).txt")
            try? text.write(to: tempURL, atomically: true, encoding: .utf8)
            appState.trayAndClipboard.shareURLsViaAirDrop([tempURL])
        case .convert:
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("Finch_Snippet_\(Int(Date().timeIntervalSince1970)).txt")
            try? text.write(to: tempURL, atomically: true, encoding: .utf8)
            appState.trayAndClipboard.convertDroppedFiles([tempURL], to: format == .pdf ? .pdf : .pdf)
        }
    }
}

@MainActor
private struct IslandDropZoneDelegate: DropDelegate {
    let zone: IslandDropZonesView.DropZoneKind
    let onHoverChanged: (IslandDropZonesView.DropZoneKind?) -> Void
    let onConvertScrub: (CGPoint) -> Void
    let onPerformDrop: (DropInfo) -> Bool

    func validateDrop(info: DropInfo) -> Bool {
        true
    }

    func dropEntered(info: DropInfo) {
        onHoverChanged(zone)
        onConvertScrub(info.location)
    }

    func dropUpdated(info: DropInfo) -> DropProposal? {
        onHoverChanged(zone)
        onConvertScrub(info.location)
        return DropProposal(operation: .copy)
    }

    func dropExited(info: DropInfo) {
        onHoverChanged(nil)
    }

    func performDrop(info: DropInfo) -> Bool {
        onPerformDrop(info)
    }
}
