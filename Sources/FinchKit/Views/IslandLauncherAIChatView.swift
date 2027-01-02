import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class LauncherAIChatSession {
    enum Status: Equatable {
        case idle
        case streaming
        case interrupted(String)
        case setupRequired
        case keychainAccessRequired
        case failure(LauncherAIClient.Error)
    }

    private(set) var activeConversationID: UUID?
    private(set) var messages: [LauncherAIClient.ChatMessage] = []
    private(set) var streamingText = ""
    private(set) var status: Status = .idle
    var isShowingHistory = false
    var historySelectedIndex = 0
    var bodyHeight: CGFloat = 0

    private var streamTask: Task<Void, Never>?
    private var streamGeneration = UUID()

    var isStreaming: Bool { status == .streaming }

    var isInterrupted: Bool {
        if case .interrupted = status { return true }
        return false
    }

    var needsExpandedLayout: Bool {
        !isShowingHistory && (!messages.isEmpty || isStreaming)
    }

    var isWaitingForFirstToken: Bool {
        isStreaming && messages.count <= 1 && streamingText.isEmpty && bodyHeight == 0
    }

    var canRetry: Bool {
        !isStreaming && messages.contains(where: { $0.role == .user })
    }

    func startNewChat() {
        cancelStreaming()
        activeConversationID = nil
        messages = []
        streamingText = ""
        status = .idle
        isShowingHistory = false
        bodyHeight = 0
    }

    func toggleHistory() {
        isShowingHistory.toggle()
        historySelectedIndex = 0
    }

    func selectConversation(_ conversation: LauncherAIHistory.Conversation) {
        cancelStreaming()
        activeConversationID = conversation.id
        messages = conversation.messages
        streamingText = ""
        status = .idle
        isShowingHistory = false
        bodyHeight = 0
    }

    func send(_ rawPrompt: String, history: LauncherAIHistory) {
        let trimmed = rawPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isStreaming else { return }

        if case .interrupted(let partial) = status,
           !partial.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            messages.append(.init(role: .assistant, content: partial))
        }

        isShowingHistory = false
        messages.append(.init(role: .user, content: trimmed))
        startStream(history: history)
    }

    func retryLast(history: LauncherAIHistory) {
        guard canRetry else { return }
        if messages.last?.role == .assistant {
            messages.removeLast()
        }
        guard messages.last?.role == .user else { return }
        startStream(history: history)
    }

    func stopStreaming() {
        guard status == .streaming else { return }
        streamGeneration = UUID()
        streamTask?.cancel()
        streamTask = nil
        let partial = streamingText
        streamingText = ""
        status = .interrupted(partial)
    }

    func cancelStreaming() {
        streamGeneration = UUID()
        streamTask?.cancel()
        streamTask = nil
        if status == .streaming {
            let partial = streamingText
            streamingText = ""
            status = .interrupted(partial)
        }
    }

    func effectiveHistoryIndex(count: Int) -> Int? {
        guard count > 0 else { return nil }
        return min(max(historySelectedIndex, 0), count - 1)
    }

    func moveHistorySelection(by delta: Int, count: Int) {
        guard count > 0 else { return }
        let current = effectiveHistoryIndex(count: count) ?? 0
        historySelectedIndex = (current + delta + count) % count
    }

    func selectedHistoryConversation(in conversations: [LauncherAIHistory.Conversation]) -> LauncherAIHistory.Conversation? {
        guard let index = effectiveHistoryIndex(count: conversations.count) else { return nil }
        return conversations[index]
    }

    func handleDeletedConversation(id: UUID, history: LauncherAIHistory) {
        history.deleteConversation(id: id)
        if activeConversationID == id {
            activeConversationID = nil
            messages = []
            streamingText = ""
            status = .idle
            bodyHeight = 0
        }
        if history.conversations.isEmpty {
            historySelectedIndex = 0
        } else if historySelectedIndex >= history.conversations.count {
            historySelectedIndex = history.conversations.count - 1
        }
    }

    func handleClearedHistory() {
        historySelectedIndex = 0
        activeConversationID = nil
    }

    private func startStream(history: LauncherAIHistory) {
        streamTask?.cancel()
        let generation = UUID()
        streamGeneration = generation
        streamingText = ""

        let configuration: LauncherAIClient.Configuration
        do {
            configuration = try LauncherAIPreferences.configuration()
        } catch LauncherAIPreferences.Error.credentialAccessRequired {
            status = .keychainAccessRequired
            return
        } catch {
            status = .setupRequired
            return
        }

        let snapshotMessages = messages
        status = .streaming
        streamTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let answer = try await LauncherAIClient.streamChat(
                    messages: snapshotMessages,
                    configuration: configuration
                ) { [weak self] partial in
                    guard let self, self.streamGeneration == generation, self.status == .streaming else { return }
                    self.streamingText = partial
                }
                guard self.streamGeneration == generation, self.status == .streaming else { return }
                self.streamTask = nil
                self.messages.append(.init(role: .assistant, content: answer))
                self.streamingText = ""
                self.status = .idle
                if let id = self.activeConversationID,
                   history.updateMessages(self.messages, for: id) != nil {
                    self.activeConversationID = id
                } else {
                    let created = history.createConversation(messages: self.messages)
                    self.activeConversationID = created.id
                }
            } catch {
                guard self.streamGeneration == generation, self.status == .streaming else { return }
                self.streamTask = nil
                let partial = self.streamingText
                self.streamingText = ""
                if !partial.isEmpty {
                    self.status = .interrupted(partial)
                } else if error is CancellationError {
                    self.status = .interrupted("")
                } else {
                    self.status = .failure(error as? LauncherAIClient.Error ?? .network)
                }
            }
        }
    }
}

struct IslandLauncherAIChatView: View {
    let session: LauncherAIChatSession
    let history: LauncherAIHistory
    let pendingQuery: String
    let language: ResolvedLanguage
    let accent: Color
    let onSubmitPendingQuery: () -> Void
    let onOpenAISettings: () -> Void
    let onNewChat: () -> Void
    let onRequestFocus: () -> Void

    @State private var copiedMessageKey: String?
    @State private var copyFeedbackTask: Task<Void, Never>?

    private var activeTitle: String {
        if session.isShowingHistory { return Copy.history(language) }
        if let id = session.activeConversationID,
           let title = history.conversations.first(where: { $0.id == id })?.title,
           !title.isEmpty {
            return title
        }
        if let firstUser = session.messages.first(where: { $0.role == .user }) {
            let title = LauncherAIHistory.makeTitle(from: firstUser.content)
            if !title.isEmpty { return title }
        }
        return Copy.chatTitle(language)
    }

    private var canSendPending: Bool {
        !pendingQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !session.isStreaming
    }

    private var lastAssistantIndex: Int? {
        session.messages.lastIndex(where: { $0.role == .assistant })
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            toolbar
            content
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ChatCommandShortcutBridge(onNewChat: onNewChat)
                .frame(width: 0, height: 0)
        }
        .onDisappear {
            copyFeedbackTask?.cancel()
        }
    }

    private var toolbar: some View {
        HStack(spacing: 6) {
            Label {
                Text(verbatim: activeTitle)
                    .lineLimit(1)
            } icon: {
                Image(systemName: session.isShowingHistory ? "clock.arrow.circlepath" : "sparkles")
            }
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(accent)
            .accessibilityAddTraits(.isHeader)

            Spacer(minLength: 6)

            if canSendPending, !session.isShowingHistory {
                toolbarButton(Copy.send(language), symbol: "arrow.up.circle.fill", active: true) {
                    onSubmitPendingQuery()
                }
            }

            Button(action: onNewChat) {
                HStack(spacing: 4) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 10, weight: .semibold))
                    Text(Copy.newChat(language))
                        .font(.system(size: 10, weight: .medium))
                    Text("⌘N")
                        .font(.system(size: 9, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.58))
                }
                .foregroundStyle(.white.opacity(0.84))
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(.white.opacity(0.065), in: Capsule())
            }
            .buttonStyle(.plain)
            .help(Copy.newChat(language))
            .accessibilityLabel(Copy.newChat(language))
            .accessibilityIdentifier("launcher-ai-new-chat")

            toolbarButton(
                historyToggleTitle,
                symbol: "clock.arrow.circlepath",
                active: session.isShowingHistory
            ) {
                session.toggleHistory()
                onRequestFocus()
            }
            .accessibilityIdentifier("launcher-ai-history-toggle")
        }
        .padding(.horizontal, 4)
    }

    private var historyToggleTitle: String {
        let count = history.conversations.count
        return count > 0 ? "\(Copy.history(language)) (\(count))" : Copy.history(language)
    }

    private func toolbarButton(
        _ title: String,
        symbol: String,
        active: Bool = false,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(active ? accent : .white.opacity(0.76))
                .padding(.horizontal, 8)
                .frame(height: 22)
                .background(active ? accent.opacity(0.14) : Color.white.opacity(0.065), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var content: some View {
        if session.isShowingHistory {
            IslandLauncherHistoryView(
                conversations: history.conversations,
                language: language,
                accent: accent,
                selectedIndex: pendingQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    ? session.effectiveHistoryIndex(count: history.conversations.count)
                    : nil,
                onSelect: { conversation in
                    session.selectConversation(conversation)
                    onRequestFocus()
                },
                onDelete: { id in
                    session.handleDeletedConversation(id: id, history: history)
                },
                onClear: {
                    try history.clear()
                    session.handleClearedHistory()
                }
            )
        } else if session.messages.isEmpty {
            VStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 21, weight: .light))
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text(Copy.emptyPrompt(language))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                if canSendPending {
                    Button(action: onSubmitPendingQuery) {
                        Label(Copy.askAI(language), systemImage: "sparkles")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(accent)
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .background(accent.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            messageList
        }
    }

    private var messageList: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(session.messages.enumerated()), id: \.offset) { index, message in
                        messageBubble(
                            message,
                            key: "msg-\(index)",
                            showsRetry: message.role == .assistant
                                && index == lastAssistantIndex
                                && session.canRetry
                        )
                    }
                    statusTail
                    Color.clear.frame(height: 1).id("chat-bottom").accessibilityHidden(true)
                }
                .padding(.horizontal, 4)
                .padding(.bottom, 4)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height in
                    let bounded = min(height + 36, 280)
                    if session.bodyHeight != bounded { session.bodyHeight = bounded }
                }
            }
            .scrollIndicators(.hidden)
            .onAppear {
                scroll.scrollTo("chat-bottom", anchor: .bottom)
            }
            .onChange(of: session.messages.count) { _, _ in
                scroll.scrollTo("chat-bottom", anchor: .bottom)
            }
            .onChange(of: session.streamingText) { _, _ in
                scroll.scrollTo("chat-bottom", anchor: .bottom)
            }
            .onChange(of: session.status) { _, _ in
                scroll.scrollTo("chat-bottom", anchor: .bottom)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityIdentifier("launcher-ai-chat-messages")
    }

    @ViewBuilder
    private func messageBubble(_ message: LauncherAIClient.ChatMessage, key: String, showsRetry: Bool) -> some View {
        if message.role == .user {
            HStack(alignment: .top) {
                Spacer(minLength: 42)
                VStack(alignment: .trailing, spacing: 4) {
                    Text(verbatim: message.content)
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(.white.opacity(0.95))
                        .lineSpacing(3)
                        .textSelection(.enabled)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(accent.opacity(0.18), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(accent.opacity(0.28), lineWidth: 1)
                                .allowsHitTesting(false)
                        }
                    copyButton(text: message.content, key: key)
                }
            }
        } else {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(verbatim: message.content)
                        .font(.system(size: 13.5))
                        .foregroundStyle(.white.opacity(0.93))
                        .lineSpacing(3.5)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 11)
                        .padding(.vertical, 8)
                        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                    HStack(spacing: 8) {
                        copyButton(text: message.content, key: key)
                        if showsRetry {
                            actionIconButton("arrow.clockwise", label: Copy.retry(language)) {
                                session.retryLast(history: history)
                                onRequestFocus()
                            }
                        }
                    }
                    .padding(.leading, 4)
                }
                Spacer(minLength: 28)
            }
        }
    }

    @ViewBuilder
    private var statusTail: some View {
        switch session.status {
        case .idle:
            EmptyView()
        case .streaming:
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 7) {
                        ProgressView()
                            .controlSize(.mini)
                            .accessibilityHidden(true)
                        Text(session.streamingText.isEmpty ? Copy.working(language) : Copy.streaming(language))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.75))
                        Spacer(minLength: 4)
                        actionIconButton("stop.fill", label: Copy.stop(language)) {
                            session.stopStreaming()
                            onRequestFocus()
                        }
                    }
                    if !session.streamingText.isEmpty {
                        Text(verbatim: session.streamingText)
                            .font(.system(size: 13.5))
                            .foregroundStyle(.white.opacity(0.93))
                            .lineSpacing(3.5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer(minLength: 28)
            }
            .accessibilityIdentifier("launcher-live-answer")
        case .interrupted(let partial):
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    if !partial.isEmpty {
                        Text(verbatim: partial)
                            .font(.system(size: 13.5))
                            .foregroundStyle(.white.opacity(0.88))
                            .lineSpacing(3.5)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 8) {
                        Label(Copy.stopped(language), systemImage: "stop.circle")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.60))
                        Spacer(minLength: 4)
                        if !partial.isEmpty {
                            copyButton(text: partial, key: "interrupted")
                        }
                        actionIconButton("arrow.clockwise", label: Copy.retry(language)) {
                            session.retryLast(history: history)
                            onRequestFocus()
                        }
                    }
                }
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
                Spacer(minLength: 28)
            }
        case .setupRequired, .keychainAccessRequired:
            let message = session.status == .keychainAccessRequired
                ? Copy.reconnectKeychain(language)
                : Copy.setupRequired(language)
            errorCard(message, showsSettings: true, showsRetry: false)
        case .failure(let error):
            errorCard(
                Copy.errorMessage(error, language),
                showsSettings: needsSettings(error),
                showsRetry: error != .invalidQuestion
            )
        }
    }

    private func errorCard(_ message: String, showsSettings: Bool, showsRetry: Bool) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.system(size: 11))
                .foregroundStyle(.orange)
            Text(verbatim: message)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.85))
                .frame(maxWidth: .infinity, alignment: .leading)
            if showsSettings {
                Button(action: onOpenAISettings) {
                    Label(Copy.openSettings(language), systemImage: "gearshape")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(accent.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)
            }
            if showsRetry {
                actionIconButton("arrow.clockwise", label: Copy.retry(language)) {
                    session.retryLast(history: history)
                    onRequestFocus()
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.orange.opacity(0.25), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private func copyButton(text: String, key: String) -> some View {
        let isCopied = copiedMessageKey == key
        return Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            copiedMessageKey = key
            copyFeedbackTask?.cancel()
            copyFeedbackTask = Task { @MainActor in
                do { try await Task.sleep(for: .milliseconds(1400)) } catch { return }
                if copiedMessageKey == key { copiedMessageKey = nil }
            }
        } label: {
            Image(systemName: isCopied ? "checkmark" : "doc.on.doc")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(isCopied ? accent : .white.opacity(0.54))
                .frame(width: 22, height: 22)
                .background(.white.opacity(0.05), in: Circle())
        }
        .buttonStyle(.plain)
        .help(Copy.copy(language))
        .accessibilityLabel(Copy.copy(language))
    }

    private func actionIconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.76))
                .frame(width: 22, height: 22)
                .background(.white.opacity(0.07), in: Circle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    private func needsSettings(_ error: LauncherAIClient.Error) -> Bool {
        switch error {
        case .invalidModel, .invalidAPIKey, .missingAPIKey, .invalidResponse, .emptyAnswer: true
        case .httpStatus(let status):
            (300...399).contains(status) || [400, 401, 402, 403, 404, 405, 415, 422].contains(status)
        default: false
        }
    }

    private enum Copy {
        static let chatTitle = LocalizedText("AI 对话", "AI 對話", "AI Chat", "AI チャット")
        static let newChat = LocalizedText("新建对话", "新增對話", "New chat", "新規チャット")
        static let history = LocalizedText("历史会话", "歷史對話", "History", "履歴")
        static let send = LocalizedText("发送", "傳送", "Send", "送信")
        static let askAI = LocalizedText("问 AI", "問 AI", "Ask AI", "AI に聞く")
        static let emptyPrompt = LocalizedText(
            "提问开始多轮对话，或试试「帮我打开 Finch 工作台」",
            "提問開始多輪對話，或試試「幫我開啟 Finch 工作台」",
            "Ask a question to start a chat, or try “Open the Finch workspace”",
            "質問して会話を始めるか「Open the Finch workspace」と入力"
        )
        static let working = LocalizedText("正在等待 AI 回答…", "正在等待 AI 回答…", "Waiting for an AI answer…", "AI の回答を待っています…")
        static let streaming = LocalizedText("正在回答", "正在回答", "Answering", "回答中")
        static let stop = LocalizedText("停止生成", "停止產生", "Stop generating", "生成を停止")
        static let stopped = LocalizedText("已停止生成", "已停止產生", "Generation stopped", "生成を停止しました")
        static let copy = LocalizedText("复制", "複製", "Copy", "コピー")
        static let retry = LocalizedText("重试", "重試", "Retry", "再試行")
        static let openSettings = LocalizedText("打开 AI 设置", "開啟 AI 設定", "Open AI settings", "AI 設定を開く")
        static let setupRequired = LocalizedText(
            "请先在 Finch 设置里配置 AI 服务",
            "請先在 Finch 設定中設定 AI 服務",
            "Set up an AI provider in Finch settings first",
            "先に Finch の設定で AI サービスを設定してください"
        )
        static let reconnectKeychain = LocalizedText(
            "请在 Finch 设置里重新连接钥匙串。",
            "請在 Finch 設定中重新連接鑰匙圈。",
            "Reconnect Keychain in Finch settings.",
            "Finch の設定でキーチェーンに再接続してください。"
        )
        static let questionTooLong = LocalizedText("问题太长，请缩短后重试", "問題太長，請縮短後重試", "This question is too long. Shorten it and try again.", "質問が長すぎます。短くして再試行してください。")
        static let checkKey = LocalizedText("API Key 未通过验证，请在设置中检查或更新", "API Key 未通過驗證，請在設定中檢查或更新", "Check or update the API key in settings.", "設定で API キーを確認または更新してください。")
        static let checkAddress = LocalizedText("聊天接口或所选模型不可用，请检查 API 地址并刷新模型列表", "聊天端點或所選模型無法使用，請檢查 API 網址並重新整理模型清單", "The chat endpoint or selected model is unavailable. Check the API URL and refresh the model list.", "チャット用の URL または選択したモデルを利用できません。API URL を確認してモデル一覧を更新してください。")
        static let checkAccess = LocalizedText("服务商拒绝访问，请确认 API Key 有权使用所选模型", "服務商拒絕存取，請確認 API Key 有權使用所選模型", "The provider denied access. Check that your API key can use the selected model.", "アクセスが拒否されました。API キーで選択したモデルを利用できるか確認してください。")
        static let checkBalance = LocalizedText("服务商要求付款，请检查账户余额或订阅", "服務商要求付款，請檢查帳戶餘額或訂閱", "The provider requires payment. Check the account balance or subscription.", "サービスの支払いが必要です。残高または契約を確認してください。")
        static let modelRejected = LocalizedText("服务商拒绝了聊天请求。请刷新模型列表，选择支持聊天的模型", "服務商拒絕了聊天請求。請重新整理模型清單，選擇支援聊天的模型", "The provider rejected the chat request. Refresh the list and select a model that supports chat.", "チャット要求が拒否されました。モデル一覧を更新し、チャット対応モデルを選んでください。")
        static let unreadableAnswer = LocalizedText("服务商返回的格式无法读取，请检查是否使用了兼容的聊天接口", "無法讀取服務商回傳的格式，請確認聊天端點是否相容", "The reply format was unreadable. Check that the provider supports chat completions.", "応答の形式を読み取れません。サービスがチャット補完に対応しているか確認してください。")
        static let emptyAnswer = LocalizedText("模型未返回可显示的文字，请尝试其他聊天模型", "模型未回傳可顯示的文字，請嘗試其他聊天模型", "The model returned no text. Try another chat model.", "モデルがテキストを返しませんでした。別のチャットモデルを試してください。")
        static let connectionFailed = LocalizedText("无法连接到 AI 服务，请检查网络和 API 地址后重试", "無法連線到 AI 服務，請檢查網路和 API 網址後重試", "Couldn’t connect to the AI provider. Check your network and API URL, then retry.", "AI サービスに接続できません。接続と API URL を確認して再試行してください。")
        static let rateLimit = LocalizedText("请求过多或已达用量上限，请检查额度或稍后重试", "請求過多或已達用量上限，請檢查額度或稍後重試", "The provider limited the request. Check your quota or try again shortly.", "リクエスト数または利用枠の制限に達しました。利用枠を確認するか、少し待って再試行してください。")
        static let providerUnavailable = LocalizedText("AI 服务暂时不可用，请稍后重试", "AI 服務暫時無法使用，請稍後重試", "The AI provider is temporarily unavailable. Try again shortly.", "AI サービスは一時的に利用できません。少し待って再試行してください。")
        static let requestFailed = LocalizedText("AI 服务未能完成请求，请重试", "AI 服務未能完成請求，請重試", "The AI provider couldn’t complete the request. Try again.", "AI サービスが要求を完了できませんでした。再試行してください。")

        static func errorMessage(_ error: LauncherAIClient.Error, _ language: ResolvedLanguage) -> String {
            switch error {
            case .invalidQuestion: questionTooLong(language)
            case .invalidModel: modelRejected(language)
            case .invalidAPIKey, .missingAPIKey: checkKey(language)
            case .invalidResponse: unreadableAnswer(language)
            case .emptyAnswer: emptyAnswer(language)
            case .network: connectionFailed(language)
            case .httpStatus(let status):
                "\(statusMessage(status, language)) (HTTP \(status))"
            }
        }

        private static func statusMessage(_ status: Int, _ language: ResolvedLanguage) -> String {
            switch status {
            case 300...399, 404, 405: checkAddress(language)
            case 400, 415, 422: modelRejected(language)
            case 401: checkKey(language)
            case 402: checkBalance(language)
            case 403: checkAccess(language)
            case 429: rateLimit(language)
            case 500...599: providerUnavailable(language)
            default: requestFailed(language)
            }
        }
    }
}

private struct ChatCommandShortcutBridge: NSViewRepresentable {
    let onNewChat: () -> Void

    func makeNSView(context: Context) -> ShortcutView {
        let view = ShortcutView()
        view.onNewChat = onNewChat
        return view
    }

    func updateNSView(_ view: ShortcutView, context: Context) {
        view.onNewChat = onNewChat
    }

    final class ShortcutView: NSView {
        var onNewChat: (() -> Void)?

        override func performKeyEquivalent(with event: NSEvent) -> Bool {
            let modifiers = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            if modifiers == .command, event.charactersIgnoringModifiers?.lowercased() == "n" {
                onNewChat?()
                return true
            }
            return super.performKeyEquivalent(with: event)
        }
    }
}
