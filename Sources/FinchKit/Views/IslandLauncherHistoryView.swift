import SwiftUI

struct IslandLauncherHistoryView: View {
    let entries: [LauncherAIHistory.Entry]
    let language: ResolvedLanguage
    let accent: Color
    let selectedIndex: Int?
    let onSelect: (LauncherAIHistory.Entry) -> Void
    let onClear: () throws -> Void

    @State private var confirmingClear = false
    @State private var clearFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            header
            if clearFailed {
                Label(Copy.clearFailed(language), systemImage: "exclamationmark.circle")
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
            }
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(Array(entries.enumerated()), id: \.element.id) { index, entry in
                            row(entry, selected: selectedIndex == index)
                                .id(entry.id)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: selectedIndex) { _, index in
                    guard let index, entries.indices.contains(index) else { return }
                    proxy.scrollTo(entries[index].id)
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            if confirmingClear {
                Text(Copy.clearPrompt(language))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.82))
                Spacer(minLength: 3)
                headerButton(Copy.cancel(language)) { confirmingClear = false }
                headerButton(Copy.clearConfirm(language), destructive: true, action: clearHistory)
                    .accessibilityIdentifier("launcher-ai-history-confirm-clear")
            } else {
                Label(Copy.recent(language), systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 3)
                headerButton(Copy.clearHistory(language)) {
                    clearFailed = false
                    confirmingClear = true
                }
                .accessibilityIdentifier("launcher-ai-history-clear")
            }
        }
        .frame(minHeight: 22)
        .padding(.horizontal, 8)
    }

    private func headerButton(_ title: String, destructive: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(destructive ? Color.orange : .white.opacity(0.72))
                .padding(.horizontal, 7)
                .frame(minHeight: 22)
                .background(.white.opacity(0.06), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private func row(_ entry: LauncherAIHistory.Entry, selected: Bool) -> some View {
        let timestamp = entry.date.formatted(.dateTime.month(.abbreviated).day().hour().minute().locale(language.locale))
        return Button {
            onSelect(entry)
        } label: {
            HStack(spacing: 9) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: entry.question)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(verbatim: entry.answer)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.63))
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                Text(timestamp)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.56))
                    .lineLimit(1)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(selected ? accent : .white.opacity(0.46))
            }
            .padding(.horizontal, 10)
            .frame(height: 41)
            .contentShape(Rectangle())
            .background(
                selected ? accent.opacity(0.12) : Color.white.opacity(0.035),
                in: RoundedRectangle(cornerRadius: 10)
            )
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(accent.opacity(0.24), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(verbatim: entry.question))
        .accessibilityValue(Text(verbatim: timestamp))
        .accessibilityHint(Copy.openHint(language))
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("launcher-ai-history-entry-\(entry.id.uuidString)")
    }

    private func clearHistory() {
        confirmingClear = false
        do {
            try onClear()
        } catch {
            clearFailed = true
        }
    }

    private enum Copy {
        static let recent = LocalizedText("最近问答", "最近問答", "Recent questions", "最近の質問")
        static let clearHistory = LocalizedText("清空历史", "清除記錄", "Clear history", "履歴を消去")
        static let clearPrompt = LocalizedText(
            "清空已保存的所有问答？", "清除所有已儲存的問答？", "Clear all saved questions and answers?", "保存した質問と回答をすべて消去しますか？"
        )
        static let clearConfirm = LocalizedText("清空", "清除", "Clear", "消去")
        static let cancel = LocalizedText("取消", "取消", "Cancel", "キャンセル")
        static let clearFailed = LocalizedText(
            "无法清空历史，请重试", "無法清除記錄，請重試", "Couldn’t clear history. Try again.", "履歴を消去できませんでした。再試行してください。"
        )
        static let openHint = LocalizedText("查看已保存的回复", "查看已儲存的回覆", "View the saved answer", "保存した回答を表示")
    }
}
