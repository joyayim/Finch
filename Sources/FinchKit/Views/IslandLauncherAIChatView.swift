import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class LauncherAIChatSession {
    struct ContextBadge: Equatable {
        let icon: String
        let text: String
    }

    enum Status: Equatable {
        case idle
        case loadingContext(String)
        case streaming
        case interrupted(String)
        case localNotice(String)
        case setupRequired
        case keychainAccessRequired
        case failure(LauncherAIClient.Error)
    }

    private(set) var activeConversationID: UUID?
    private(set) var messages: [LauncherAIClient.ChatMessage] = []
    private(set) var messageBadges: [Int: ContextBadge] = [:]
    private(set) var activeLocalContext: LauncherAIClient.LocalContext?
    private(set) var persistsToDisk = true
    private(set) var streamingText = ""
    private(set) var status: Status = .idle
    var isSidebarVisible = true
    var historySelectedIndex = 0

    private var streamTask: Task<Void, Never>?
    private var streamGeneration = UUID()
    private var pendingContextRetry: (() -> Void)?

    var isBusy: Bool {
        if case .loadingContext = status { return true }
        return status == .streaming
    }

    var isStreaming: Bool { isBusy }

    var isInterrupted: Bool {
        if case .interrupted = status { return true }
        return false
    }

    var userTurnCount: Int {
        messages.filter { $0.role == .user }.count
    }

    var canRetry: Bool {
        !isBusy && messages.contains(where: { $0.role == .user })
    }

    func startNewChat() {
        cancelStreaming()
        activeConversationID = nil
        messages = []
        messageBadges = [:]
        activeLocalContext = nil
        persistsToDisk = true
        pendingContextRetry = nil
        streamingText = ""
        status = .idle
    }

    func toggleSidebar() {
        isSidebarVisible.toggle()
    }

    func selectConversation(_ conversation: LauncherAIHistory.Conversation) {
        cancelStreaming()
        activeConversationID = conversation.id
        messages = conversation.messages
        messageBadges = [:]
        activeLocalContext = nil
        persistsToDisk = true
        pendingContextRetry = nil
        streamingText = ""
        status = .idle
    }

    func adoptConversation(id: UUID?, question: String, answer: String) {
        cancelStreaming()
        activeConversationID = id
        messages = [
            .init(role: .user, content: question),
            .init(role: .assistant, content: answer),
        ]
        messageBadges = [:]
        activeLocalContext = nil
        persistsToDisk = true
        pendingContextRetry = nil
        streamingText = ""
        status = .idle
    }

    func send(_ rawPrompt: String, history: LauncherAIHistory) {
        let trimmed = rawPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isBusy else { return }

        prepareForNextTurn()
        pendingContextRetry = nil
        messages.append(.init(role: .user, content: trimmed))
        startStream(history: history)
    }

    func sendTrackBackground(
        _ rawPrompt: String,
        workingText: String,
        emptyTrackText: String,
        permissionText: String,
        unavailableText: String,
        readNowPlaying: @escaping () async -> NowPlayingService.PlayerRead,
        history: LauncherAIHistory
    ) {
        let trimmed = rawPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isBusy else { return }

        prepareForNextTurn()
        let userIndex = messages.count
        messages.append(.init(role: .user, content: trimmed))
        pendingContextRetry = { [weak self] in
            self?.sendTrackBackground(
                trimmed,
                workingText: workingText,
                emptyTrackText: emptyTrackText,
                permissionText: permissionText,
                unavailableText: unavailableText,
                readNowPlaying: readNowPlaying,
                history: history
            )
        }

        streamTask?.cancel()
        let generation = UUID()
        streamGeneration = generation
        streamingText = ""
        status = .loadingContext(workingText)

        streamTask = Task { @MainActor [weak self] in
            guard let self else { return }
            let result = await readNowPlaying()
            guard !Task.isCancelled, self.streamGeneration == generation else { return }
            switch result {
            case .track(let track) where track.isPlaying:
                self.activeLocalContext = .currentTrack(
                    title: track.title,
                    artist: track.artist,
                    album: track.album,
                    player: track.source.name
                )
                let label = track.artist.isEmpty ? track.title : "\(track.title) · \(track.artist)"
                self.messageBadges[userIndex] = ContextBadge(icon: "music.note", text: label)
                self.pendingContextRetry = nil
                self.startStream(history: history)
            case .track, .idle, .noPlayer:
                self.streamTask = nil
                self.status = .localNotice(emptyTrackText)
            case .permissionDenied:
                self.streamTask = nil
                self.status = .localNotice(permissionText)
            case .unavailable:
                self.streamTask = nil
                self.status = .localNotice(unavailableText)
            }
        }
    }

    func sendDesktopDocument(
        _ rawPrompt: String,
        documentName: String,
        desktopURL: URL,
        workingText: String,
        failureMessage: @escaping (LauncherDesktopDocumentService.Failure?) -> String,
        history: LauncherAIHistory
    ) {
        let trimmed = rawPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isBusy else { return }

        prepareForNextTurn()
        persistsToDisk = false
        let userIndex = messages.count
        messages.append(.init(role: .user, content: trimmed))
        messageBadges[userIndex] = ContextBadge(icon: "doc.text", text: documentName)
        pendingContextRetry = { [weak self] in
            self?.sendDesktopDocument(
                trimmed,
                documentName: documentName,
                desktopURL: desktopURL,
                workingText: workingText,
                failureMessage: failureMessage,
                history: history
            )
        }

        streamTask?.cancel()
        let generation = UUID()
        streamGeneration = generation
        streamingText = ""
        status = .loadingContext(workingText)

        streamTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let contents = try await LauncherDesktopDocumentService.read(documentName, desktop: desktopURL)
                guard !Task.isCancelled, self.streamGeneration == generation else { return }
                self.activeLocalContext = .desktopDocument(name: documentName, text: contents)
                self.pendingContextRetry = nil
                self.startStream(history: history)
            } catch {
                guard !Task.isCancelled, self.streamGeneration == generation else { return }
                self.streamTask = nil
                let failure = error as? LauncherDesktopDocumentService.Failure
                self.status = .localNotice(failureMessage(failure))
            }
        }
    }

    func retryLast(history: LauncherAIHistory) {
        guard canRetry else { return }
        if let retryContext = pendingContextRetry {
            if messages.last?.role == .user {
                let removedIndex = messages.count - 1
                messages.removeLast()
                messageBadges.removeValue(forKey: removedIndex)
            }
            pendingContextRetry = nil
            retryContext()
            return
        }
        if messages.last?.role == .assistant {
            messages.removeLast()
        }
        guard messages.last?.role == .user else { return }
        startStream(history: history)
    }

    func stopStreaming() {
        guard isBusy else { return }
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
        if isBusy {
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
            messageBadges = [:]
            activeLocalContext = nil
            persistsToDisk = true
            pendingContextRetry = nil
            streamingText = ""
            status = .idle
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

    private func prepareForNextTurn() {
        if case .interrupted(let partial) = status,
           !partial.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            messages.append(.init(role: .assistant, content: partial))
        } else if case .localNotice = status, messages.last?.role == .user {
            let removedIndex = messages.count - 1
            messages.removeLast()
            messageBadges.removeValue(forKey: removedIndex)
        }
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
        let snapshotContext = activeLocalContext
        let shouldPersist = persistsToDisk
        status = .streaming
        streamTask = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                let answer = try await LauncherAIClient.streamChat(
                    messages: snapshotMessages,
                    configuration: configuration,
                    localContext: snapshotContext
                ) { [weak self] partial in
                    guard let self, self.streamGeneration == generation, self.status == .streaming else { return }
                    self.streamingText = partial
                }
                guard self.streamGeneration == generation, self.status == .streaming else { return }
                self.streamTask = nil
                self.messages.append(.init(role: .assistant, content: answer))
                self.streamingText = ""
                self.status = .idle
                if shouldPersist {
                    if let id = self.activeConversationID,
                       history.updateMessages(self.messages, for: id) != nil {
                        self.activeConversationID = id
                    } else {
                        let created = history.createConversation(messages: self.messages)
                        self.activeConversationID = created.id
                    }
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
    @Binding var query: String
    let focusRequest: Int
    let session: LauncherAIChatSession
    let history: LauncherAIHistory
    let localReadHint: (icon: String, text: String)?
    let language: ResolvedLanguage
    let accent: Color
    let onMove: (Int) -> Void
    let onSubmit: () -> Void
    let onCancel: () -> Void
    let onQuickPrompt: (String) -> Void
    let onOpenAISettings: () -> Void
    let onNewChat: () -> Void
    let onRequestFocus: () -> Void
    var aiAgents: AIAgentBridgeService? = nil
    var onOpenAgents: () -> Void = {}
    var externalDispatchUIState: CodingToolDispatchUIState? = nil

    @State private var copiedMessageKey: String?
    @State private var copyFeedbackTask: Task<Void, Never>?
    @State private var confirmingClear = false
    @State private var clearFailed = false
    @State private var dispatchUIState = CodingToolDispatchUIState()

    private var activeDispatchUIState: CodingToolDispatchUIState {
        externalDispatchUIState ?? dispatchUIState
    }

    private var activeTitle: String {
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

    private var canSend: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !session.isBusy
    }

    private var lastAssistantIndex: Int? {
        session.messages.lastIndex(where: { $0.role == .assistant })
    }

    var body: some View {
        HStack(spacing: 10) {
            if session.isSidebarVisible {
                historySidebar
                    .frame(width: 174)
            }
            chatColumn
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            ChatCommandShortcutBridge(onNewChat: onNewChat)
                .frame(width: 0, height: 0)
        }
        .onDisappear {
            copyFeedbackTask?.cancel()
        }
        .task {
            if aiAgents != nil, externalDispatchUIState == nil {
                await dispatchUIState.refreshTools()
            }
        }
    }

    // MARK: - Left History Sidebar

    private var historySidebar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Label(Copy.history(language), systemImage: "clock.arrow.circlepath")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                    .lineLimit(1)
                Spacer(minLength: 2)
                Button(action: onNewChat) {
                    Image(systemName: "plus.bubble")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.76))
                        .frame(width: 22, height: 22)
                        .background(.white.opacity(0.065), in: Circle())
                }
                .buttonStyle(.plain)
                .help(Copy.newChat(language))
                .accessibilityLabel(Copy.newChat(language))
            }
            .padding(.horizontal, 4)

            if history.conversations.isEmpty {
                VStack(spacing: 6) {
                    Image(systemName: "bubble.left.and.bubble.right")
                        .font(.system(size: 18, weight: .light))
                        .foregroundStyle(.white.opacity(0.32))
                        .accessibilityHidden(true)
                    Text(Copy.emptyHistory(language))
                        .font(.system(size: 10.5))
                        .foregroundStyle(.white.opacity(0.50))
                        .multilineTextAlignment(.center)
                        .lineSpacing(2)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 6)
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 3) {
                            ForEach(Array(history.conversations.enumerated()), id: \.element.id) { index, conversation in
                                sidebarRow(
                                    conversation,
                                    isActive: conversation.id == session.activeConversationID,
                                    isKeyboardSelected: session.messages.isEmpty
                                        && query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                                        && session.effectiveHistoryIndex(count: history.conversations.count) == index
                                )
                                .id(conversation.id)
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                    .onChange(of: session.historySelectedIndex) { _, _ in
                        guard let selected = session.selectedHistoryConversation(in: history.conversations) else { return }
                        proxy.scrollTo(selected.id)
                    }
                }
                .frame(maxHeight: .infinity)

                sidebarFooter
            }
        }
        .padding(8)
        .background(.white.opacity(0.035), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.075), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .accessibilityIdentifier("launcher-ai-history-sidebar")
    }

    private func sidebarRow(
        _ conversation: LauncherAIHistory.Conversation,
        isActive: Bool,
        isKeyboardSelected: Bool
    ) -> some View {
        let title = conversation.title.isEmpty
            ? (conversation.messages.first?.content ?? "")
            : conversation.title
        let turns = max(1, conversation.messages.filter { $0.role == .user }.count)
        let timestamp = conversation.updatedAt.formatted(
            .dateTime.month(.abbreviated).day().hour().minute().locale(language.locale)
        )
        let highlighted = isActive || isKeyboardSelected
        return HStack(spacing: 3) {
            Button {
                session.selectConversation(conversation)
                onRequestFocus()
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: title)
                        .font(.system(size: 11.5, weight: isActive ? .semibold : .medium))
                        .foregroundStyle(isActive ? .white : .white.opacity(0.84))
                        .lineLimit(1)
                    HStack(spacing: 5) {
                        Text(Copy.turnsBadge(turns, language))
                            .font(.system(size: 9, weight: .semibold, design: .rounded))
                            .foregroundStyle(isActive ? accent : .white.opacity(0.56))
                            .padding(.horizontal, 4)
                            .padding(.vertical, 0.5)
                            .background(
                                isActive ? accent.opacity(0.16) : Color.white.opacity(0.06),
                                in: Capsule()
                            )
                        Text(verbatim: timestamp)
                            .font(.system(size: 9.5))
                            .foregroundStyle(.white.opacity(0.45))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(Text(verbatim: title))
            .accessibilityValue(Text(verbatim: timestamp))
            .accessibilityAddTraits(isActive ? .isSelected : [])
            .accessibilityIdentifier("launcher-ai-history-entry-\(conversation.id.uuidString)")

            Button {
                session.handleDeletedConversation(id: conversation.id, history: history)
                onRequestFocus()
            } label: {
                Image(systemName: "trash")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.38))
                    .frame(width: 20, height: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help(Copy.deleteConversation(language))
            .accessibilityLabel(Copy.deleteConversation(language))
            .accessibilityIdentifier("launcher-ai-history-delete-\(conversation.id.uuidString)")
        }
        .padding(.leading, 8)
        .padding(.trailing, 4)
        .padding(.vertical, 6)
        .background(
            highlighted ? accent.opacity(isActive ? 0.16 : 0.09) : Color.white.opacity(0.02),
            in: RoundedRectangle(cornerRadius: 8, style: .continuous)
        )
        .overlay {
            if highlighted {
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .strokeBorder(accent.opacity(isActive ? 0.34 : 0.18), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 4) {
            if clearFailed {
                Text(Copy.clearFailed(language))
                    .font(.system(size: 9.5))
                    .foregroundStyle(.orange)
                    .lineLimit(1)
            }
            HStack(spacing: 4) {
                if confirmingClear {
                    Button {
                        confirmingClear = false
                    } label: {
                        Text(Copy.cancel(language))
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.70))
                            .padding(.horizontal, 7)
                            .frame(height: 20)
                            .background(.white.opacity(0.06), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    Spacer(minLength: 2)
                    Button(action: clearHistory) {
                        Text(Copy.clearConfirm(language))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.orange)
                            .padding(.horizontal, 7)
                            .frame(height: 20)
                            .background(Color.orange.opacity(0.14), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("launcher-ai-history-confirm-clear")
                } else {
                    Button {
                        clearFailed = false
                        confirmingClear = true
                    } label: {
                        Label(Copy.clearHistory(language), systemImage: "trash")
                            .font(.system(size: 10, weight: .medium))
                            .foregroundStyle(.white.opacity(0.55))
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: 20)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("launcher-ai-history-clear")
                }
            }
        }
        .padding(.top, 4)
        .padding(.horizontal, 2)
        .overlay(alignment: .top) {
            Rectangle().fill(.white.opacity(0.07)).frame(height: 1)
        }
    }

    // MARK: - Right Chat Column

    private var chatColumn: some View {
        VStack(alignment: .leading, spacing: 7) {
            chatHeader
            chatBody
            if let localReadHint, !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Label {
                    Text(verbatim: localReadHint.text)
                        .lineLimit(1)
                } icon: {
                    Image(systemName: localReadHint.icon)
                }
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(accent.opacity(0.9))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(accent.opacity(0.10), in: Capsule())
            }
            if let aiAgents {
                CodingToolDispatchFeedbackBar(
                    state: activeDispatchUIState,
                    aiAgents: aiAgents,
                    language: language,
                    accent: accent,
                    onOpenAgents: onOpenAgents
                )
                CodingToolPendingConfirmBar(
                    state: activeDispatchUIState,
                    aiAgents: aiAgents,
                    language: language,
                    accent: accent
                )
                CodingToolQuickDispatchStrip(
                    query: $query,
                    state: activeDispatchUIState,
                    aiAgents: aiAgents,
                    language: language,
                    accent: accent,
                    onDispatched: onRequestFocus
                )
            }
            composerBar
        }
    }

    private var chatHeader: some View {
        HStack(spacing: 6) {
            Button {
                session.toggleSidebar()
                onRequestFocus()
            } label: {
                HStack(spacing: 4) {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 10.5, weight: .semibold))
                    if !session.isSidebarVisible {
                        Text("\(Copy.history(language)) (\(history.conversations.count))")
                            .font(.system(size: 10, weight: .medium))
                    }
                }
                .foregroundStyle(session.isSidebarVisible ? .white.opacity(0.76) : accent)
                .padding(.horizontal, session.isSidebarVisible ? 6 : 8)
                .frame(height: 22)
                .background(
                    session.isSidebarVisible ? Color.white.opacity(0.06) : accent.opacity(0.14),
                    in: Capsule()
                )
            }
            .buttonStyle(.plain)
            .help(Copy.toggleSidebar(language))
            .accessibilityLabel(Copy.toggleSidebar(language))
            .accessibilityIdentifier("launcher-ai-history-toggle")

            Text(verbatim: activeTitle)
                .font(.system(size: 11.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.88))
                .lineLimit(1)
                .accessibilityAddTraits(.isHeader)

            if session.userTurnCount > 0 {
                Text(Copy.currentTurnBadge(session.userTurnCount, language))
                    .font(.system(size: 9.5, weight: .semibold, design: .rounded))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1.5)
                    .background(accent.opacity(0.14), in: Capsule())
            }

            Spacer(minLength: 4)

            Button(action: onNewChat) {
                HStack(spacing: 4) {
                    Image(systemName: "square.and.pencil")
                        .font(.system(size: 10, weight: .semibold))
                    Text(Copy.newChat(language))
                        .font(.system(size: 10, weight: .medium))
                    Text("⌘N")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(.white.opacity(0.55))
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
        }
        .padding(.horizontal, 2)
    }

    @ViewBuilder
    private var chatBody: some View {
        if session.messages.isEmpty && !session.isBusy {
            VStack(spacing: 10) {
                Image(systemName: "sparkles")
                    .font(.system(size: 22, weight: .light))
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                VStack(spacing: 3) {
                    Text(Copy.emptyTitle(language))
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.90))
                    Text(Copy.emptySubtitle(language))
                        .font(.system(size: 11))
                        .foregroundStyle(.white.opacity(0.58))
                }
                .multilineTextAlignment(.center)
                VStack(spacing: 5) {
                    quickPromptChip(Copy.sampleTrackPrompt(language), icon: "waveform")
                    quickPromptChip(Copy.sampleConceptPrompt(language), icon: "sparkles")
                }
                .padding(.top, 2)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .padding(.horizontal, 10)
        } else {
            messageList
        }
    }

    private func quickPromptChip(_ text: String, icon: String) -> some View {
        Button {
            onQuickPrompt(text)
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(accent)
                Text(verbatim: text)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.white.opacity(0.84))
                    .lineLimit(1)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(.white.opacity(0.055), in: Capsule())
            .overlay {
                Capsule()
                    .strokeBorder(.white.opacity(0.10), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
        .buttonStyle(.plain)
    }

    private var messageList: some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(session.messages.enumerated()), id: \.offset) { index, message in
                        messageBubble(
                            message,
                            key: "msg-\(index)",
                            badge: session.messageBadges[index],
                            showsRetry: message.role == .assistant
                                && index == lastAssistantIndex
                                && session.canRetry
                        )
                    }
                    statusTail
                    Color.clear.frame(height: 1).id("chat-bottom").accessibilityHidden(true)
                }
                .padding(.horizontal, 2)
                .padding(.vertical, 2)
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
    private func messageBubble(
        _ message: LauncherAIClient.ChatMessage,
        key: String,
        badge: LauncherAIChatSession.ContextBadge?,
        showsRetry: Bool
    ) -> some View {
        if message.role == .user {
            HStack(alignment: .top) {
                Spacer(minLength: 36)
                VStack(alignment: .trailing, spacing: 3) {
                    if let badge {
                        Label {
                            Text(verbatim: badge.text).lineLimit(1)
                        } icon: {
                            Image(systemName: badge.icon)
                        }
                        .font(.system(size: 9.5, weight: .medium))
                        .foregroundStyle(accent.opacity(0.92))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(accent.opacity(0.11), in: Capsule())
                    }
                    Text(verbatim: message.content)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(.white.opacity(0.96))
                        .lineSpacing(2.5)
                        .textSelection(.enabled)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 7)
                        .background(accent.opacity(0.19), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                        .overlay {
                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                .strokeBorder(accent.opacity(0.30), lineWidth: 1)
                                .allowsHitTesting(false)
                        }
                    HStack(spacing: 5) {
                        Text(Copy.you(language))
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.white.opacity(0.42))
                        copyButton(text: message.content, key: key)
                        if aiAgents != nil {
                            CodingToolSendMenuButton(
                                taskText: message.content,
                                state: activeDispatchUIState,
                                language: language,
                                accent: accent
                            )
                        }
                    }
                }
            }
        } else {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 5) {
                        Image(systemName: "sparkle")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(accent)
                        Text(Copy.assistantName(language))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.68))
                        Spacer(minLength: 4)
                        if aiAgents != nil {
                            CodingToolSendMenuButton(
                                taskText: message.content,
                                state: activeDispatchUIState,
                                language: language,
                                accent: accent
                            )
                        }
                        copyButton(text: message.content, key: key)
                        if showsRetry {
                            actionIconButton("arrow.clockwise", label: Copy.retry(language)) {
                                session.retryLast(history: history)
                                onRequestFocus()
                            }
                        }
                    }
                    .padding(.horizontal, 2)
                    Text(verbatim: message.content)
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.93))
                        .lineSpacing(3.5)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                }
                Spacer(minLength: 16)
            }
        }
    }

    @ViewBuilder
    private var statusTail: some View {
        switch session.status {
        case .idle:
            EmptyView()
        case .loadingContext(let message):
            HStack(alignment: .top) {
                HStack(spacing: 7) {
                    ProgressView()
                        .controlSize(.mini)
                        .accessibilityHidden(true)
                    Text(verbatim: message)
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.white.opacity(0.76))
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                Spacer(minLength: 20)
            }
        case .streaming:
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack(spacing: 6) {
                        ProgressView()
                            .controlSize(.mini)
                            .accessibilityHidden(true)
                        Text(session.streamingText.isEmpty ? Copy.working(language) : Copy.streaming(language))
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.74))
                        Spacer(minLength: 4)
                        actionIconButton("stop.fill", label: Copy.stop(language)) {
                            session.stopStreaming()
                            onRequestFocus()
                        }
                    }
                    if !session.streamingText.isEmpty {
                        Text(verbatim: session.streamingText)
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.93))
                            .lineSpacing(3.5)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 8)
                .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                Spacer(minLength: 16)
            }
            .accessibilityIdentifier("launcher-live-answer")
        case .interrupted(let partial):
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 5) {
                    if !partial.isEmpty {
                        Text(verbatim: partial)
                            .font(.system(size: 13))
                            .foregroundStyle(.white.opacity(0.88))
                            .lineSpacing(3.5)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    HStack(spacing: 7) {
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
                .padding(.horizontal, 10)
                .padding(.vertical, 7)
                .background(.white.opacity(0.045), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
                Spacer(minLength: 16)
            }
        case .localNotice(let message):
            errorCard(message, showsSettings: false, showsRetry: true)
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

    private var composerBar: some View {
        HStack(spacing: 8) {
            Image(systemName: session.messages.isEmpty ? "sparkles" : "bubble.left.and.bubble.right.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            LauncherTextField(
                text: $query,
                placeholder: session.messages.isEmpty
                    ? Copy.initialPlaceholder(language)
                    : Copy.followUpPlaceholder(language),
                focusRequest: focusRequest,
                onMove: onMove,
                onSubmit: onSubmit,
                onCancel: onCancel
            )
            .frame(height: 24)
            .layoutPriority(1)

            if !query.isEmpty {
                Button {
                    query = ""
                    onRequestFocus()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(.white.opacity(0.45))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.clearInput(language))
            }

            if session.isBusy {
                Button {
                    session.stopStreaming()
                    onRequestFocus()
                } label: {
                    Image(systemName: "stop.fill")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black.opacity(0.85))
                        .frame(width: 26, height: 26)
                        .background(accent, in: Circle())
                }
                .buttonStyle(.plain)
                .help(Copy.stop(language))
                .accessibilityLabel(Copy.stop(language))
            } else {
                Button(action: onSubmit) {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 12, weight: .bold))
                        .foregroundStyle(canSend ? .black.opacity(0.88) : .white.opacity(0.42))
                        .frame(width: 26, height: 26)
                        .background(canSend ? accent : Color.white.opacity(0.09), in: Circle())
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .help(Copy.send(language))
                .accessibilityLabel(Copy.send(language))
                .accessibilityIdentifier("launcher-ai-send")
            }
        }
        .padding(.leading, 11)
        .padding(.trailing, 7)
        .frame(height: 38)
        .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(accent.opacity(0.28), lineWidth: 1)
                .allowsHitTesting(false)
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
                .font(.system(size: 9.5, weight: .medium))
                .foregroundStyle(isCopied ? accent : .white.opacity(0.48))
                .frame(width: 20, height: 20)
                .background(.white.opacity(0.05), in: Circle())
        }
        .buttonStyle(.plain)
        .help(Copy.copy(language))
        .accessibilityLabel(Copy.copy(language))
    }

    private func actionIconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(.white.opacity(0.76))
                .frame(width: 20, height: 20)
                .background(.white.opacity(0.07), in: Circle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    private func clearHistory() {
        confirmingClear = false
        do {
            try history.clear()
            session.handleClearedHistory()
        } catch {
            clearFailed = true
        }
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
        static let history = LocalizedText("对话历史", "對話歷史", "History", "会話履歴")
        static let toggleSidebar = LocalizedText("显示/隐藏对话历史", "顯示/隱藏對話歷史", "Toggle history sidebar", "履歴サイドバーを切り替え")
        static let emptyHistory = LocalizedText("暂无历史对话\n提问后自动保存", "暫無歷史對話\n提問後自動儲存", "No conversations yet\nSaved automatically", "履歴はまだありません\n質問後に自動保存")
        static let emptyTitle = LocalizedText("开启多轮 AI 对话", "開啟多輪 AI 對話", "Start a multi-turn AI chat", "マルチターン AI チャット")
        static let emptySubtitle = LocalizedText("支持连续追问上下文，历史对话自动保存在左侧", "支援連續追問上下文，歷史對話自動儲存在左側", "Ask follow-ups with full context. Past chats appear on the left.", "文脈を保って続けて質問でき、履歴は左側に保存されます")
        static let sampleTrackPrompt = LocalizedText("我现在听的歌的创作背景是什么", "我現在聽的歌的創作背景是什麼", "What’s the story behind the song I’m playing?", "今聴いている曲の制作背景は？")
        static let sampleConceptPrompt = LocalizedText("用通俗的话解释什么是量子计算", "用通俗的話解釋什麼是量子計算", "Explain quantum computing in simple terms", "量子コンピュータをわかりやすく説明して")
        static let initialPlaceholder = LocalizedText("输入问题，开始多轮对话…", "輸入問題，開始多輪對話…", "Ask a question to start chatting…", "質問を入力して会話を開始…")
        static let followUpPlaceholder = LocalizedText("继续追问（会自动带上上下文）…", "繼續追問（會自動帶上上下文）…", "Ask a follow-up with context…", "続けて質問（文脈を引き継ぎます）…")
        static let you = LocalizedText("你", "你", "You", "あなた")
        static let assistantName = LocalizedText("Finch AI", "Finch AI", "Finch AI", "Finch AI")
        static let send = LocalizedText("发送", "傳送", "Send", "送信")
        static let clearInput = LocalizedText("清空输入", "清除輸入", "Clear input", "入力を消去")
        static let clearHistory = LocalizedText("清空历史", "清除記錄", "Clear history", "履歴を消去")
        static let clearConfirm = LocalizedText("确认清空", "確認清除", "Clear all", "すべて消去")
        static let cancel = LocalizedText("取消", "取消", "Cancel", "キャンセル")
        static let clearFailed = LocalizedText("清空失败，请重试", "清除失敗，請重試", "Couldn’t clear history", "消去に失敗しました")
        static let deleteConversation = LocalizedText("删除会话", "刪除對話", "Delete conversation", "会話を削除")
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

        static func turnsBadge(_ count: Int, _ language: ResolvedLanguage) -> String {
            switch language {
            case .zhHans: "\(count) 轮"
            case .zhHant: "\(count) 輪"
            case .ja: "\(count) 往復"
            default: "\(count)t"
            }
        }

        static func currentTurnBadge(_ count: Int, _ language: ResolvedLanguage) -> String {
            switch language {
            case .zhHans: "第 \(count) 轮"
            case .zhHant: "第 \(count) 輪"
            case .ja: "\(count) ターン"
            default: "Turn \(count)"
            }
        }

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
