import SwiftUI

struct IslandLauncherFolderView: View {
    let snapshot: LauncherFolderListingService.Snapshot
    let title: String
    let language: ResolvedLanguage
    let accent: Color
    let selectedIndex: Int?
    let onSelect: (LauncherFolderListingService.Entry) -> Void
    let onSelectFolder: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            header
            if snapshot.entries.isEmpty {
                emptyState
            } else {
                results
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("launcher-folder-result")
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image(systemName: "folder")
                .font(.system(size: 15, weight: .medium))
                .foregroundStyle(accent)
                .frame(width: 33, height: 33)
                .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 9))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 3) {
                Text(verbatim: Copy.inspected(title, in: language))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .help(title)
                    .accessibilityAddTraits(.isHeader)

                Text(verbatim: countSummary)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.66))
                    .lineLimit(1)
            }
            .layoutPriority(1)

            Spacer(minLength: 2)
            folderButton
        }
        .padding(.horizontal, 8)
        .padding(.bottom, 2)
    }

    private var folderButton: some View {
        let selected = selectedIndex == nil
        return Button(action: onSelectFolder) {
            HStack(spacing: 6) {
                Image(systemName: "arrow.up.right")
                    .accessibilityHidden(true)
                Text(Copy.openFolder(language))
                if selected { returnKey }
            }
            .font(.system(size: 10, weight: .semibold))
            .foregroundStyle(selected ? accent : .white.opacity(0.79))
            .padding(.horizontal, 8)
            .frame(minHeight: 27)
            .background(
                selected ? accent.opacity(0.17) : .white.opacity(0.065),
                in: RoundedRectangle(cornerRadius: 8)
            )
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(accent.opacity(0.29), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityHint(Copy.openHint(language))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("launcher-folder-choose")
    }

    private var emptyState: some View {
        VStack(spacing: 5) {
            Image(systemName: "tray")
                .font(.system(size: 19, weight: .light))
                .foregroundStyle(accent.opacity(0.83))
                .accessibilityHidden(true)
            Text(Copy.empty(language))
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.78))
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("launcher-folder-empty")
    }

    private var results: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(Array(snapshot.entries.enumerated()), id: \.element.id) { index, entry in
                        row(entry, at: index)
                            .id(entry.id)
                    }
                }
            }
            .scrollIndicators(.hidden)
            .onChange(of: selectedIndex, initial: true) { _, index in
                guard let index, snapshot.entries.indices.contains(index) else { return }
                proxy.scrollTo(snapshot.entries[index].id)
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func row(_ entry: LauncherFolderListingService.Entry, at index: Int) -> some View {
        let result = entry.result
        let selected = selectedIndex == index
        let type = itemType(result)
        return Button {
            onSelect(entry)
        } label: {
            HStack(spacing: 9) {
                Image(systemName: result.iconName)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(result.kind == .folder ? accent : .white.opacity(0.75))
                    .frame(width: 23, height: 23)
                    .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 6))
                    .accessibilityHidden(true)

                Text(verbatim: result.title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .truncationMode(.middle)

                Spacer(minLength: 6)
                Text(verbatim: entry.canOpen ? type : Copy.reveal(language))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.61))
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityHidden(true)

                if selected {
                    returnKey
                } else {
                    Image(systemName: "chevron.right")
                        .font(.system(size: 8, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.43))
                        .frame(minWidth: 17)
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 8)
            .frame(height: 32)
            .contentShape(Rectangle())
            .background(
                selected ? accent.opacity(0.12) : .white.opacity(0.035),
                in: RoundedRectangle(cornerRadius: 9)
            )
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 9)
                        .strokeBorder(accent.opacity(0.24), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
        }
        .buttonStyle(.plain)
        .help(result.title)
        .accessibilityLabel(Text(verbatim: result.title))
        .accessibilityValue(Text(verbatim: type))
        .accessibilityHint(entry.canOpen ? Copy.openHint(language) : Copy.revealHint(language))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("launcher-folder-entry-\(index)")
    }

    private var returnKey: some View {
        Text("↵")
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .foregroundStyle(accent)
            .frame(minWidth: 17, minHeight: 16)
            .background(accent.opacity(0.12), in: RoundedRectangle(cornerRadius: 4))
            .accessibilityHidden(true)
    }

    private var countSummary: String {
        let total = snapshot.totalCount.formatted(.number.locale(language.locale))
        let count = Copy.items(total, singular: snapshot.totalCount == 1, in: language)
        guard snapshot.entries.count < snapshot.totalCount else { return count }
        let shown = snapshot.entries.count.formatted(.number.locale(language.locale))
        return "\(count) · \(Copy.shown(shown, in: language))"
    }

    private func itemType(_ result: LauncherSearchResult) -> String {
        switch result.kind {
        case .folder:
            Copy.folder(language)
        case .application:
            Copy.application(language)
        case .file, .command:
            if let ext = result.url?.pathExtension, !ext.isEmpty, ext.count <= 8,
               ext.unicodeScalars.allSatisfy(CharacterSet.alphanumerics.contains) {
                ext.uppercased()
            } else {
                Copy.file(language)
            }
        }
    }

    private enum Copy {
        static let openFolder = LocalizedText("打开文件夹", "開啟資料夾", "Open folder", "フォルダを開く")
        static let openHint = LocalizedText("查看打开确认", "查看開啟確認", "Review before opening", "開く前に確認")
        static let reveal = LocalizedText("在访达中显示", "在 Finder 中顯示", "Show in Finder", "Finder に表示")
        static let revealHint = LocalizedText(
            "查看在访达中显示的确认", "查看在 Finder 中顯示的確認",
            "Review before showing in Finder", "Finder に表示する前に確認"
        )
        static let empty = LocalizedText("这个文件夹没有可见项目", "這個資料夾沒有可見項目", "No visible items in this folder", "このフォルダに表示できる項目がありません")
        static let folder = LocalizedText("文件夹", "資料夾", "Folder", "フォルダ")
        static let file = LocalizedText("文件", "檔案", "File", "ファイル")
        static let application = LocalizedText("应用", "App", "App", "アプリ")

        static func inspected(_ title: String, in language: ResolvedLanguage) -> String {
            LocalizedText("已查看「\(title)」", "已查看「\(title)」", "Checked “\(title)”", "「\(title)」を確認しました")(language)
        }

        static func items(_ count: String, singular: Bool, in language: ResolvedLanguage) -> String {
            LocalizedText(
                "\(count) 个项目 · 本机读取", "\(count) 個項目 · 本機讀取",
                "\(count) \(singular ? "item" : "items") · Read on this Mac", "\(count) 項目 · この Mac で取得"
            )(language)
        }

        static func shown(_ count: String, in language: ResolvedLanguage) -> String {
            LocalizedText("显示 \(count) 个", "顯示 \(count) 個", "Showing \(count)", "\(count) 件を表示")(language)
        }
    }
}
