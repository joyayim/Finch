import AppKit
import SwiftUI

public struct TrayAndClipboardView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    public var body: some View {
        VStack(spacing: 9) {
            // Top segmented switcher (kept cleanly clear of the center Dynamic Island safe column)
            HStack {
                HStack(spacing: 3) {
                    subModeButton(index: 0, title: L10n.settingsFilePockets(lang), icon: "tray.full.fill")
                    subModeButton(index: 1, title: L10n.settingsClipboardHistory(lang), icon: "doc.on.clipboard.fill")
                }
                .padding(3)
                .background(Capsule().fill(Color.white.opacity(0.08)))

                Spacer(minLength: max(16, appState.effectiveClearanceWidth * 0.5))

                if appState.traySubMode == 0 {
                    Button {
                        appState.trayAndClipboard.shareViaAirDrop()
                    } label: {
                        Label(L10n.trayAirDropAll(lang), systemImage: "paperplane.fill")
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .frame(height: 28)
                            .background(Capsule().fill(Color(hex: "#38BDF8")))
                    }
                    .buttonStyle(.plain)
                } else {
                    Button {
                        appState.trayAndClipboard.clearUnpinnedClipboard()
                    } label: {
                        Label(L10n.trayClearHistory(lang), systemImage: "trash")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.82))
                            .padding(.horizontal, 11)
                            .frame(height: 28)
                            .background(Capsule().fill(Color.white.opacity(0.10)))
                    }
                    .buttonStyle(.plain)
                }
            }

            if appState.traySubMode == 0 {
                pocketShelfPanel
            } else {
                clipboardPanel
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func subModeButton(index: Int, title: String, icon: String) -> some View {
        let selected = appState.traySubMode == index
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                appState.traySubMode = index
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 10.5))
                Text(title).font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(selected ? .black : .white.opacity(0.76))
            .padding(.horizontal, 12)
            .frame(height: 24)
            .background(Capsule().fill(selected ? Color.white : Color.clear))
        }
        .buttonStyle(.plain)
    }

    private var pocketShelfPanel: some View {
        VStack(alignment: .leading, spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 6) {
                    ForEach(appState.trayAndClipboard.pockets) { pocket in
                        let selected = appState.trayAndClipboard.selectedPocketID == pocket.id
                        Button {
                            appState.trayAndClipboard.selectedPocketID = pocket.id
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: pocket.iconName).font(.system(size: 10))
                                Text(pocket.localizedDisplayName(in: lang)).font(.system(size: 11, weight: .semibold))
                            }
                            .foregroundStyle(selected ? .white : .white.opacity(0.68))
                            .padding(.horizontal, 10)
                            .frame(height: 26)
                            .background(Capsule().fill(selected ? Color.white.opacity(0.18) : Color.white.opacity(0.07)))
                        }
                        .buttonStyle(.plain)
                    }
                    Button { appState.showNewPocketSheet.toggle() } label: {
                        Image(systemName: "plus")
                            .font(.system(size: 10.5, weight: .bold))
                            .foregroundStyle(.white.opacity(0.8))
                            .frame(width: 26, height: 26)
                            .background(Circle().fill(Color.white.opacity(0.08)))
                    }
                    .buttonStyle(.plain)
                }
            }

            if appState.showNewPocketSheet {
                HStack(spacing: 6) {
                    TextField(L10n.trayNewPocketPlaceholder(lang), text: $appState.newPocketName)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white)
                    Button(L10n.trayCreate(lang)) {
                        appState.trayAndClipboard.addPocket(name: appState.newPocketName)
                        appState.newPocketName = ""
                        appState.showNewPocketSheet = false
                    }
                    .buttonStyle(.plain)
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(Color(hex: "#38BDF8"))
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .islandCard(cornerRadius: 8, tintOpacity: 0.10)
            }

            if appState.trayAndClipboard.currentPocketItems.isEmpty {
                HStack(spacing: 14) {
                    Image(systemName: "arrow.down.doc.fill")
                        .font(.system(size: 28))
                        .foregroundStyle(Color(hex: "#38BDF8").opacity(0.9))
                    VStack(alignment: .leading, spacing: 3) {
                        Text(L10n.trayEmptyDropTitle(lang))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(.white)
                        Text(L10n.trayEmptyDropSubtitle(lang))
                            .font(.system(size: 11))
                            .foregroundStyle(.white.opacity(0.58))
                    }
                    Spacer()
                    Button {
                        appState.trayAndClipboard.pickFilesFromPanel()
                    } label: {
                        Text(L10n.trayPickFiles(lang))
                            .font(.system(size: 11, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 12)
                            .frame(height: 30)
                            .background(Capsule().fill(Color(hex: "#38BDF8")))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.16), style: StrokeStyle(lineWidth: 1, dash: [5, 4]))
                )
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 6) {
                        ForEach(appState.trayAndClipboard.currentPocketItems) { item in
                            trayItemRow(item)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func trayItemRow(_ item: TrayItem) -> some View {
        let targets = FileConverterService.supportedTargets(for: item.url)
        return HStack(spacing: 8) {
            Image(nsImage: NSWorkspace.shared.icon(forFile: item.url.path))
                .resizable()
                .frame(width: 26, height: 26)
            VStack(alignment: .leading, spacing: 1) {
                Text(item.displayName)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                Text(item.fileSizeText)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.white.opacity(0.52))
            }
            Spacer(minLength: 4)
            ForEach(targets.prefix(2)) { fmt in
                Button {
                    appState.trayAndClipboard.convertItem(item, to: fmt)
                } label: {
                    Text(L10n.convertTo(fmt.rawValue, lang: lang))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(Color(hex: "#34D399"))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(Color(hex: "#34D399").opacity(0.15)))
                }
                .buttonStyle(.plain)
            }
            Button { appState.trayAndClipboard.shareViaAirDrop([item]) } label: {
                Image(systemName: "paperplane.fill")
                    .font(.system(size: 11))
                    .foregroundStyle(Color(hex: "#38BDF8"))
                    .frame(width: 26, height: 26)
            }
            .buttonStyle(.plain)
            Button { appState.trayAndClipboard.removeItem(item) } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.45))
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .islandCard(cornerRadius: 11, tintOpacity: 0.065)
        .onDrag {
            NSItemProvider(contentsOf: item.url) ?? NSItemProvider(object: item.url as NSURL)
        }
    }

    private var clipboardPanel: some View {
        @Bindable var tray = appState.trayAndClipboard
        let pasteService = ClipboardDirectPasteService.shared

        return VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    Image(systemName: "magnifyingglass").font(.system(size: 11)).foregroundStyle(.white.opacity(0.5))
                    TextField(L10n.traySearchPlaceholder(lang), text: $tray.clipboardSearch)
                        .textFieldStyle(.plain)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white)
                        .onSubmit {
                            if let first = tray.filteredClipboard.first {
                                handleClipboardItemActivation(first)
                            }
                        }
                    if !tray.clipboardSearch.isEmpty {
                        Button {
                            tray.clipboardSearch = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(.white.opacity(0.45))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .islandCard(cornerRadius: 9, tintOpacity: 0.08)

                HStack(spacing: 4) {
                    ForEach(ClipboardCategory.allCases) { cat in
                        let selected = tray.selectedClipboardCategory == cat
                        Button { tray.selectedClipboardCategory = cat } label: {
                            Text(cat.localizedTitle(in: lang))
                                .font(.system(size: 10, weight: .semibold))
                                .foregroundStyle(selected ? .black : .white.opacity(0.75))
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(selected ? Color.white : Color.white.opacity(0.08)))
                        }
                        .buttonStyle(.plain)
                    }

                    Button {
                        tray.showPinnedClipboardOnly.toggle()
                    } label: {
                        Image(systemName: tray.showPinnedClipboardOnly ? "pin.fill" : "pin")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(tray.showPinnedClipboardOnly ? .black : Color(hex: "#FBBF24"))
                            .frame(width: 24, height: 22)
                            .background(
                                Capsule().fill(
                                    tray.showPinnedClipboardOnly
                                        ? Color(hex: "#FBBF24")
                                        : Color.white.opacity(0.08)
                                )
                            )
                    }
                    .buttonStyle(.plain)
                    .help(resolveNookText(LocalizedText("仅显示已置顶", "僅顯示已置頂", "Pinned only", "ピン留めのみ"), in: lang))
                }
            }

            if pasteService.showAccessibilityHint && !pasteService.isAccessibilityTrusted {
                HStack(spacing: 7) {
                    Image(systemName: "hand.raised.fill")
                        .font(.system(size: 10.5))
                        .foregroundStyle(Color(hex: "#F59E0B"))
                    Text(
                        resolveNookText(
                            LocalizedText(
                                "开启辅助功能以直接粘贴 (⌘V)；当前已复制",
                                "開啟輔助使用以直接貼上 (⌘V)；目前已複製",
                                "Enable Accessibility for direct ⌘V paste (copied to clipboard)",
                                "アクセシビリティ許可で直接 ⌘V ペースト（コピー済み）"
                            ),
                            in: lang
                        )
                    )
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.86))
                    .lineLimit(1)
                    Spacer()
                    Button {
                        pasteService.promptForAccessibilityPermission()
                    } label: {
                        Text(resolveNookText(LocalizedText("授权", "授權", "Allow", "許可"), in: lang))
                            .font(.system(size: 9.5, weight: .bold))
                            .foregroundStyle(.black)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2.5)
                            .background(Capsule().fill(Color(hex: "#F59E0B")))
                    }
                    .buttonStyle(.plain)
                    Button {
                        pasteService.showAccessibilityHint = false
                    } label: {
                        Image(systemName: "xmark")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.45))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 5)
                .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Color(hex: "#F59E0B").opacity(0.12)))
                .overlay(RoundedRectangle(cornerRadius: 9, style: .continuous).strokeBorder(Color(hex: "#F59E0B").opacity(0.32), lineWidth: 0.7))
            }

            if tray.filteredClipboard.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "doc.on.clipboard")
                        .font(.system(size: 22))
                        .foregroundStyle(.white.opacity(0.38))
                    Text(L10n.trayEmptyClipboard(lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.55))
                        .multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .islandCard(cornerRadius: 12, tintOpacity: 0.04)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: 5) {
                        ForEach(tray.filteredClipboard.prefix(40)) { entry in
                            clipboardRow(entry)
                        }
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func clipboardRow(_ entry: ClipboardEntry) -> some View {
        let tray = appState.trayAndClipboard
        return HStack(spacing: 8) {
            Button {
                handleClipboardItemActivation(entry)
            } label: {
                HStack(spacing: 8) {
                    Text(entry.content)
                        .font(.system(size: 11, design: entry.category == .code ? .monospaced : .default))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineLimit(1)
                    Spacer(minLength: 4)
                    Text("⌘V")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.36))
                    Text(entry.relativeTime)
                        .font(.system(size: 9.5))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button {
                tray.togglePin(entry)
            } label: {
                Image(systemName: entry.isPinned ? "pin.fill" : "pin")
                    .font(.system(size: 10))
                    .foregroundStyle(entry.isPinned ? Color(hex: "#FBBF24") : .white.opacity(0.35))
                    .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6.5)
        .islandCard(cornerRadius: 10, tintOpacity: 0.06)
        .help(
            resolveNookText(
                LocalizedText(
                    "点击直接粘贴 · ⌥-点击仅复制",
                    "點擊直接貼上 · ⌥-點擊僅複製",
                    "Click to paste · ⌥-Click to copy",
                    "クリックでペースト · ⌥クリックでコピーのみ"
                ),
                in: lang
            )
        )
        .contextMenu {
            Button {
                handleDirectPaste(entry)
            } label: {
                Label(
                    resolveNookText(LocalizedText("直接粘贴 (⌘V)", "直接貼上 (⌘V)", "Paste (⌘V)", "ペースト (⌘V)"), in: lang),
                    systemImage: "doc.on.clipboard"
                )
            }
            Button {
                tray.copyClipboardEntry(entry)
            } label: {
                Label(
                    resolveNookText(LocalizedText("仅复制 (⌥-点击)", "僅複製 (⌥-點擊)", "Copy Only (⌥-Click)", "コピーのみ (⌥クリック)"), in: lang),
                    systemImage: "doc.on.doc"
                )
            }
            Divider()
            Button {
                tray.togglePin(entry)
            } label: {
                Label(
                    entry.isPinned
                        ? resolveNookText(LocalizedText("取消置顶", "取消置頂", "Unpin", "ピン解除"), in: lang)
                        : resolveNookText(LocalizedText("置顶", "置頂", "Pin", "ピン留め"), in: lang),
                    systemImage: entry.isPinned ? "pin.slash" : "pin"
                )
            }
            Button(role: .destructive) {
                tray.deleteClipboardEntry(entry)
            } label: {
                Label(
                    resolveNookText(LocalizedText("删除", "刪除", "Delete", "削除"), in: lang),
                    systemImage: "trash"
                )
            }
        }
    }

    private func handleClipboardItemActivation(_ entry: ClipboardEntry) {
        if NSEvent.modifierFlags.contains(.option) {
            appState.trayAndClipboard.copyClipboardEntry(entry)
        } else {
            handleDirectPaste(entry)
        }
    }

    private func handleDirectPaste(_ entry: ClipboardEntry) {
        appState.trayAndClipboard.directPasteClipboardEntry(entry, lang: lang) {
            if !appState.isLockedOpen {
                appState.isPinnedByTouchOrClick = false
                appState.expansionMode = .compact
            }
        }
    }
}
