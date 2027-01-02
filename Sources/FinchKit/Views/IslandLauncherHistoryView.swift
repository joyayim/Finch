import SwiftUI

struct IslandLauncherHistoryView: View {
    let conversations: [LauncherAIHistory.Conversation]
    let language: ResolvedLanguage
    let accent: Color
    let selectedIndex: Int?
    let onSelect: (LauncherAIHistory.Conversation) -> Void
    var onDelete: ((UUID) -> Void)? = nil
    let onClear: () throws -> Void

    @State private var confirmingClear = false
    @State private var clearFailed = false

    init(
        conversations: [LauncherAIHistory.Conversation],
        language: ResolvedLanguage,
        accent: Color,
        selectedIndex: Int?,
        onSelect: @escaping (LauncherAIHistory.Conversation) -> Void,
        onDelete: ((UUID) -> Void)? = nil,
        onClear: @escaping () throws -> Void
    ) {
        self.conversations = conversations
        self.language = language
        self.accent = accent
        self.selectedIndex = selectedIndex
        self.onSelect = onSelect
        self.onDelete = onDelete
        self.onClear = onClear
    }

    init(
        entries: [LauncherAIHistory.Entry],
        language: ResolvedLanguage,
        accent: Color,
        selectedIndex: Int?,
        onSelect: @escaping (LauncherAIHistory.Entry) -> Void,
        onClear: @escaping () throws -> Void
    ) {
        self.conversations = entries.map { entry in
            LauncherAIHistory.Conversation(
                id: entry.id,
                title: LauncherAIHistory.makeTitle(from: entry.question),
                messages: [
                    .init(role: .user, content: entry.question),
                    .init(role: .assistant, content: entry.answer),
                ],
                updatedAt: entry.date
            )
        }
        self.language = language
        self.accent = accent
        self.selectedIndex = selectedIndex
        self.onSelect = { conversation in
            guard let entry = entries.first(where: { $0.id == conversation.id }) else { return }
            onSelect(entry)
        }
        self.onDelete = nil
        self.onClear = onClear
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            header
            if clearFailed {
                Label(Copy.clearFailed(language), systemImage: "exclamationmark.circle")
                    .font(.system(size: 10))
                    .foregroundStyle(.orange)
                    .padding(.horizontal, 8)
            }
            if conversations.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "clock.arrow.circlepath")
                        .font(.system(size: 19, weight: .light))
                        .foregroundStyle(.white.opacity(0.45))
                        .accessibilityHidden(true)
                    Text(Copy.empty(language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.white.opacity(0.62))
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 3) {
                            ForEach(Array(conversations.enumerated()), id: \.element.id) { index, conversation in
                                row(conversation, selected: selectedIndex == index)
                                    .id(conversation.id)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .onChange(of: selectedIndex) { _, index in
                        guard let index, conversations.indices.contains(index) else { return }
                        proxy.scrollTo(conversations[index].id)
                    }
                }
                .frame(maxHeight: .infinity)
            }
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
                if !conversations.isEmpty {
                    headerButton(Copy.clearHistory(language)) {
                        clearFailed = false
                        confirmingClear = true
                    }
                    .accessibilityIdentifier("launcher-ai-history-clear")
                }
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

    private func row(_ conversation: LauncherAIHistory.Conversation, selected: Bool) -> some View {
        let title = conversation.title.isEmpty
            ? (conversation.messages.first?.content ?? "")
            : conversation.title
        let preview = conversation.messages.last?.content ?? ""
        let timestamp = conversation.updatedAt.formatted(
            .dateTime.month(.abbreviated).day().hour().minute().locale(language.locale)
        )
        return HStack(spacing: 4) {
            Button {
                onSelect(conversation)
            } label: {
                HStack(spacing: 9) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 5) {
                            Text(verbatim: title)
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(.white)
                                .lineLimit(1)
                            if conversation.messages.count > 2 {
                                Text("\(conversation.messages.count)")
                                    .font(.system(size: 9, weight: .semibold, design: .rounded))
                                    .foregroundStyle(accent.opacity(0.9))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(accent.opacity(0.14), in: Capsule())
                            }
                        }
                        Text(verbatim: preview)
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
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityValue(Text(verbatim: timestamp))
            .accessibilityHint(Copy.openHint(language))
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("launcher-ai-history-entry-\(conversation.id.uuidString)")

            if let onDelete {
                Button {
                    onDelete(conversation.id)
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.white.opacity(0.52))
                        .frame(width: 24, height: 24)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(Copy.deleteConversation(language))
                .accessibilityLabel(Copy.deleteConversation(language))
                .accessibilityIdentifier("launcher-ai-history-delete-\(conversation.id.uuidString)")
            }
        }
        .padding(.leading, 10)
        .padding(.trailing, onDelete == nil ? 10 : 6)
        .frame(height: 41)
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

    private func clearHistory() {
        confirmingClear = false
        do {
            try onClear()
        } catch {
            clearFailed = true
        }
    }

    private enum Copy {
        static let recent = LocalizedText("历史会话", "歷史對話", "Conversations", "会話履歴")
        static let empty = LocalizedText("暂无历史会话", "暫無歷史對話", "No saved conversations", "保存された会話はありません")
        static let clearHistory = LocalizedText("清空历史", "清除記錄", "Clear history", "履歴を消去")
        static let clearPrompt = LocalizedText(
            "清空已保存的所有会话？", "清除所有已儲存的對話？", "Clear all saved conversations?", "保存した会話をすべて消去しますか？"
        )
        static let clearConfirm = LocalizedText("清空", "清除", "Clear", "消去")
        static let cancel = LocalizedText("取消", "取消", "Cancel", "キャンセル")
        static let clearFailed = LocalizedText(
            "无法清空历史，请重试", "無法清除記錄，請重試", "Couldn’t clear history. Try again.", "履歴を消去できませんでした。再試行してください。"
        )
        static let openHint = LocalizedText("继续此会话", "繼續此對話", "Open this conversation", "この会話を開く")
        static let deleteConversation = LocalizedText("删除会话", "刪除對話", "Delete conversation", "会話を削除")
    }
}
