import AppKit
import SwiftUI

struct IslandLauncherView: View {
    let language: ResolvedLanguage
    let searchService: LauncherSearchService
    let onClose: () -> Void
    let onCommand: (LauncherCommand) -> Void
    let onOpenAISettings: () -> Void
    var initialScope: LauncherSearchScope = .all
    var readNowPlaying: () async -> NowPlayingService.PlayerRead = { .noPlayer }
    var onLocalReadActivityChanged: (Bool) -> Void = { _ in }
    var onAgentProcessingChanged: (Bool) -> Void = { _ in }
    var onResponseLayoutChanged: (LauncherAIResponseLayout?) -> Void = { _ in }
    var history: LauncherAIHistory = .shared
    var aiAgents: AIAgentBridgeService? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var streamedText = ""
    @State private var answerBodyHeight: CGFloat = 0

    @State private var query = ""
    @State private var scope: LauncherSearchScope = .all
    @State private var fileFilter: LauncherFileFilter = .all
    @State private var copiedFileID: String?
    @State private var copyFeedbackTask: Task<Void, Never>?
    @State private var results: [LauncherSearchResult] = []
    @State private var selectedIndex = 0
    @State private var focusRequest = 0
    @State private var completedRequest: SearchRequest?
    @State private var openTask: Task<Void, Never>?
    @State private var failedToOpen = false
    @State private var aiAttempt: AIAttempt?
    @State private var aiReply: AIReply?
    @State private var historyEntryID: LauncherAIHistory.Entry.ID?
    @State private var historyIndex = 0
    @State private var automaticConversationID: UUID?
    @State private var chatSession = LauncherAIChatSession()
    @State private var presentedActionID: UUID?

    private let accent = Color(hex: "#8BD8B5")

    private struct SearchRequest: Equatable {
        let input: String
        let scope: LauncherSearchScope
        let fileFilter: LauncherFileFilter

        var query: String { input.trimmingCharacters(in: .whitespacesAndNewlines) }

        let localRead: LocalRead?

        init(input: String, scope: LauncherSearchScope, fileFilter: LauncherFileFilter = .all) {
            self.input = input
            self.scope = scope
            self.fileFilter = scope == .files ? fileFilter : .all
            if scope == .all || scope == .ai {
                switch LauncherNowPlayingQueryRouting.intent(for: input) {
                case .explain: localRead = .trackBackground
                case .identify: localRead = .nowPlaying
                case nil:
                    localRead = LauncherDesktopDocumentService.intent(for: input).map(LocalRead.desktopDocument)
                        ?? LauncherFolderQueryRouting.intent(for: input).map(LocalRead.folder)
                }
            } else {
                localRead = nil
            }
        }

        var allowsAutomaticAI: Bool {
            scope == .all && localRead == nil && LauncherAIQueryRouting.allowsAutomaticAnswer(for: query)
        }
    }

    private enum LocalRead: Equatable {
        case folder(LauncherFolderQueryRouting.Folder)
        case nowPlaying
        case trackBackground
        case desktopDocument(String)

        var usesProvider: Bool {
            switch self {
            case .trackBackground, .desktopDocument: true
            case .folder, .nowPlaying: false
            }
        }
    }

    private enum LocalRequest: Equatable {
        case open(LauncherAIActionRouting.Intent)
        case read(LocalRead)
    }

    private struct AIAttempt: Equatable {
        let id = UUID()
        let request: SearchRequest
        let automatic: Bool
        let localRequest: LocalRequest?
    }

    private enum AIReply {
        case setupRequired
        case keychainAccessRequired
        case answer(String)
        case composing
        case interrupted(String)
        case failure(LauncherAIClient.Error)
        case action(PendingOpen)
        case actionChoices([LauncherSearchResult])
        case actionNotice(String)
        case folder(FolderResult)
        case nowPlaying(NowPlayingService.PlayerTrack?)
    }

    private struct FolderResult {
        let id = UUID()
        let title: String
        let snapshot: LauncherFolderListingService.Snapshot
    }

    private struct PendingOpen {
        enum ReturnTarget {
            case folder(FolderResult)
            case nowPlaying(NowPlayingService.PlayerTrack)
        }

        let id = UUID()
        let result: LauncherSearchResult
        var returnTarget: ReturnTarget? = nil
        var revealsInFinder = false
    }

    private var request: SearchRequest {
        SearchRequest(input: query, scope: scope, fileFilter: fileFilter)
    }

    private var effectiveFileFilter: LauncherFileFilter {
        LauncherFileFilter.extractPrefix(from: request.query).filter ?? fileFilter
    }

    private var selectedFileResult: LauncherSearchResult? {
        guard activeAIAttempt == nil, historyEntry == nil, !showsHistoryList,
              visibleResults.indices.contains(selectedIndex) else { return nil }
        let item = visibleResults[selectedIndex]
        guard (item.kind == .file || item.kind == .folder), item.url?.isFileURL == true else { return nil }
        return item
    }

    private var visibleResults: [LauncherSearchResult] {
        if completedRequest == request {
            return results
        }
        return searchService.instantPriorityResults(for: request.query, scope: request.scope)
    }

    private var isSearching: Bool {
        scope != .ai && request.localRead == nil && completedRequest != request
    }

    private var activeAIAttempt: AIAttempt? {
        aiAttempt?.request == request ? aiAttempt : nil
    }

    private var isLocalRequest: Bool {
        activeAIAttempt?.localRequest != nil
    }

    private var loadingLocalRead: LocalRead? {
        guard aiReply == nil, case .read(let read) = activeAIAttempt?.localRequest else { return nil }
        return read
    }

    private var historyEntry: LauncherAIHistory.Entry? {
        guard scope == .ai, let historyEntryID else { return nil }
        return history.entries.first { $0.id == historyEntryID }
    }

    private var showsHistoryList: Bool {
        false
    }

    private var isAIChatWorkspaceActive: Bool {
        scope == .ai && activeAIAttempt == nil
    }

    private var selectedHistoryIndex: Int? {
        guard isAIChatWorkspaceActive, request.query.isEmpty,
              chatSession.messages.isEmpty, chatSession.isSidebarVisible else { return nil }
        return chatSession.effectiveHistoryIndex(count: history.conversations.count)
    }

    private var canSubmit: Bool {
        guard !request.query.isEmpty else { return false }
        if scope == .ai || request.localRead != nil { return true }
        return request.allowsAutomaticAI && !isSearching && visibleResults.isEmpty
    }

    private var willAskAutomatically: Bool {
        scope == .all && request.localRead == nil && canSubmit && LauncherAIPreferences.isAutomaticEnabled
    }

    private var isAnswerStreaming: Bool {
        guard activeAIAttempt != nil, case .composing = aiReply else { return false }
        return true
    }

    private var isAgentProcessing: Bool {
        if scope == .ai && activeAIAttempt == nil && chatSession.isStreaming { return true }
        if isAnswerStreaming { return true }
        guard isLocalRequest else { return false }
        if aiReply == nil { return true }
        return openTask != nil
    }

    private var isAnswerStopped: Bool {
        if case .interrupted = aiReply { return true }
        return false
    }

    private var responseLayout: LauncherAIResponseLayout? {
        if isAIChatWorkspaceActive {
            return .init(isWaiting: false, bodyHeight: 280)
        }
        guard activeAIAttempt != nil else { return nil }
        switch aiReply {
        case .composing:
            return .init(isWaiting: streamedText.isEmpty, bodyHeight: answerBodyHeight)
        case .answer, .interrupted:
            return .init(isWaiting: false, bodyHeight: answerBodyHeight)
        default:
            return nil
        }
    }

    private var hasMarkedSearchText: Bool {
        (NSApp.keyWindow?.firstResponder as? NSTextView)?.hasMarkedText() == true
    }

    var body: some View {
        let activeRequest = request
        let runningAttempt = isAnswerStopped ? nil : activeAIAttempt
        let layout = responseLayout
        return VStack(alignment: .leading, spacing: 10) {
            if !isAIChatWorkspaceActive {
                searchField
            }
            scopeBar
            if scope == .files {
                IslandLauncherFileFilterBar(
                    selectedFilter: effectiveFileFilter,
                    language: language,
                    accent: accent,
                    onSelect: selectFileFilter
                )
            }
            resultsPanel
            footer
        }
        .padding(.horizontal, 17)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background {
            LauncherFileShortcutBridge(
                hasSelection: selectedFileResult != nil,
                onRevealInFinder: { if let selectedFileResult { revealFileResult(selectedFileResult) } },
                onCopyPath: { if let selectedFileResult { copyFilePath(selectedFileResult) } },
                onQuickLook: { LauncherQuickLookController.shared.toggle(for: selectedFileResult?.url) }
            )
            .frame(width: 0, height: 0)
        }
        .onChange(of: isAgentProcessing, initial: true) { _, value in onAgentProcessingChanged(value) }
        .onChange(of: initialScope, initial: true) { _, newScope in
            if scope != newScope { scope = newScope }
        }
        .onChange(of: layout, initial: true) { _, value in onResponseLayoutChanged(value) }
        .onChange(of: selectedFileResult?.url) { _, newURL in
            LauncherQuickLookController.shared.updateIfVisible(for: newURL)
        }
        .task(id: activeRequest) { await load(activeRequest) }
        .task(id: runningAttempt) {
            if let runningAttempt { await answer(runningAttempt) }
        }
        .onChange(of: activeRequest) { _, newRequest in
            if aiAttempt?.request != newRequest { clearAIAttempt() }
            historyEntryID = nil
            historyIndex = 0
        }
        .onExitCommand(perform: cancelOrClose)
        .onChange(of: loadingLocalRead != nil) { _, reading in onLocalReadActivityChanged(reading) }
        .onDisappear {
            chatSession.cancelStreaming()
            openTask?.cancel()
            copyFeedbackTask?.cancel()
            LauncherQuickLookController.shared.close()
            onLocalReadActivityChanged(false)
            onAgentProcessingChanged(false)
            onResponseLayoutChanged(nil)
        }
    }

    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 18, weight: .medium))
                .foregroundStyle(accent)
                .accessibilityHidden(true)

            LauncherTextField(
                text: $query,
                placeholder: scope == .ai ? Copy.aiPlaceholder(language) : Copy.placeholder(language),
                focusRequest: focusRequest,
                onMove: move,
                onSubmit: openSelection,
                onCancel: cancelOrClose
            )
            .frame(height: 27)
            .layoutPriority(1)

            if !query.isEmpty {
                iconButton("xmark.circle.fill", label: Copy.clear(language)) {
                    query = ""
                    focusRequest += 1
                }
            }

            iconButton("chevron.up", label: Copy.close(language), action: onClose)
        }
        .padding(.horizontal, 12)
        .frame(height: 46)
        .background(.white.opacity(0.065), in: RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 1)
                .allowsHitTesting(false)
        }
    }

    private func iconButton(_ symbol: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.68))
                .frame(width: 27, height: 27)
                .background(.white.opacity(0.07), in: Circle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }

    private var scopeBar: some View {
        HStack(spacing: 5) {
            scopeButton(.all, title: Copy.all(language), symbol: "square.grid.2x2")
            scopeButton(.applications, title: Copy.apps(language), symbol: "app")
            scopeButton(.files, title: Copy.files(language), symbol: "folder")
            scopeButton(.ai, title: "AI", symbol: "sparkles")
            Spacer(minLength: 8)
            if isAIChatWorkspaceActive {
                iconButton("chevron.up", label: Copy.close(language), action: onClose)
            } else if scope == .ai, activeAIAttempt != nil, !history.conversations.isEmpty {
                aiButton(Copy.aiHistory(language), symbol: "clock", action: showAIHistory)
            } else if isSearching {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel(Copy.searching(language))
            } else if !visibleResults.isEmpty {
                Text(request.query.isEmpty ? Copy.suggestions(language) : Copy.results(language))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.60))
            }
        }
        .padding(.horizontal, 1)
    }

    private func scopeButton(_ value: LauncherSearchScope, title: String, symbol: String) -> some View {
        Button {
            scope = value
            focusRequest += 1
        } label: {
            Label(title, systemImage: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(scope == value ? accent : .white.opacity(0.72))
                .padding(.horizontal, 9)
                .frame(height: 23)
                .background(scope == value ? accent.opacity(0.12) : .clear, in: Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("launcher-scope-\(value.rawValue)")
        .accessibilityAddTraits(scope == value ? .isSelected : [])
    }

    @ViewBuilder
    private var resultsPanel: some View {
        if activeAIAttempt != nil {
            aiPanel
        } else if scope == .ai {
            IslandLauncherAIChatView(
                query: $query,
                focusRequest: focusRequest,
                session: chatSession,
                history: history,
                localReadHint: chatLocalReadHint,
                language: language,
                accent: accent,
                onMove: move,
                onSubmit: openSelection,
                onCancel: cancelOrClose,
                onQuickPrompt: submitQuickPrompt,
                onOpenAISettings: onOpenAISettings,
                onNewChat: {
                    clearAIAttempt()
                    query = ""
                    chatSession.startNewChat()
                    focusRequest += 1
                },
                onRequestFocus: { focusRequest += 1 },
                aiAgents: aiAgents,
                onOpenAgents: { onCommand(.tab(.agents)) }
            )
        } else if let read = request.localRead {
            switch read {
            case .folder(let folder):
                aiNotice(String(format: Copy.folderPrompt(language), folderTitle(folder)), icon: "folder") {
                    aiButton(Copy.folderRead(language), symbol: "list.bullet") { submitAI(request) }
                        .accessibilityIdentifier("launcher-folder-read")
                }
            case .nowPlaying:
                aiNotice(Copy.playbackPrompt(language), icon: "waveform") {
                    aiButton(Copy.playbackRead(language), symbol: "music.note") { submitAI(request) }
                        .accessibilityIdentifier("launcher-now-playing-read")
                }
            case .trackBackground:
                aiNotice(localContextPrompt(.trackBackground), icon: "waveform") {
                    aiButton(Copy.askAI(language), symbol: "sparkles") { submitAI(request) }
                        .accessibilityIdentifier("launcher-track-background")
                }
            case .desktopDocument(let name):
                aiNotice(localContextPrompt(.desktopDocument(name)), icon: "doc.text") {
                    aiButton(Copy.askAI(language), symbol: "sparkles") { submitAI(request) }
                        .accessibilityIdentifier("launcher-desktop-document-summary")
                }
            }
        } else if canSubmit {
            VStack(spacing: 8) {
                Image(systemName: "sparkles")
                    .font(.system(size: 21, weight: .light))
                    .foregroundStyle(accent)
                    .accessibilityHidden(true)
                Text(willAskAutomatically ? Copy.aiFallback(language) : Copy.noMatches(language))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
                if canSubmit {
                    aiButton(Copy.askAI(language), symbol: "sparkles") { submitAI(request) }
                }
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if visibleResults.isEmpty {
            VStack(spacing: 6) {
                Image(systemName: isSearching ? "magnifyingglass" : "sparkle.magnifyingglass")
                    .font(.system(size: 21, weight: .light))
                    .foregroundStyle(accent.opacity(0.73))
                    .accessibilityHidden(true)
                Text(emptyMessage)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.white.opacity(0.75))
            }
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else if scope == .files {
            IslandLauncherFilesResultsSection(
                results: visibleResults,
                selectedIndex: selectedIndex,
                scrollResetID: "\(completedRequest?.scope.rawValue ?? "")|\(completedRequest?.fileFilter.rawValue ?? "")|\(completedRequest?.input ?? "")",
                language: language,
                accent: accent,
                copiedResultID: copiedFileID,
                rowContent: { result, index in
                    resultRow(result, at: index)
                },
                onOpen: { result in
                    if let index = visibleResults.firstIndex(where: { $0.id == result.id }) {
                        selectedIndex = index
                    }
                    openResult(result)
                },
                onRevealInFinder: revealFileResult,
                onCopyPath: copyFilePath,
                onQuickLook: { result in
                    LauncherQuickLookController.shared.toggle(for: result.url)
                }
            )
        } else {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(Array(visibleResults.enumerated()), id: \.element.id) { index, result in
                            resultRow(result, at: index)
                                .id(index)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: selectedIndex) { _, index in
                    proxy.scrollTo(index)
                }
                .onChange(of: completedRequest) { _, _ in
                    if !visibleResults.isEmpty { proxy.scrollTo(0, anchor: .top) }
                }
            }
            .frame(maxHeight: .infinity)
        }
    }

    @ViewBuilder
    private var aiPanel: some View {
        switch aiReply {
        case nil:
            VStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityHidden(true)
                Text(workingMessage)
                    .font(.system(size: 12, weight: .medium))
            }
            .foregroundStyle(.white.opacity(0.75))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        case .setupRequired, .keychainAccessRequired:
            let message: String = if case .keychainAccessRequired = aiReply {
                Copy.aiReconnectKeychain(language)
            } else {
                Copy.aiSetup(language)
            }
            aiNotice(message) {
                aiButton(Copy.aiOpenSettings(language), symbol: "gearshape", action: onOpenAISettings)
            }
        case .failure(let error):
            aiNotice(aiErrorMessage(error)) {
                if error == .invalidQuestion {
                    EmptyView()
                } else if aiFailureNeedsSettings(error) {
                    aiButton(Copy.aiOpenSettings(language), symbol: "gearshape", action: onOpenAISettings)
                } else {
                    aiButton(Copy.aiRetry(language), symbol: "arrow.clockwise") { submitAI(request) }
                }
            }
        case .composing:
            liveAnswer(streamedText, isLive: true)
        case .answer(let text):
            liveAnswer(text)
        case .interrupted(let text):
            liveAnswer(text, interrupted: true)
        case .action(let action):
            IslandLauncherActionView(
                title: action.result.title,
                subtitle: actionDestination(action.result),
                icon: action.revealsInFinder ? "magnifyingglass" :
                    (action.result.url?.isFileURL == false ? "globe" : action.result.iconName),
                language: language,
                accent: accent,
                isOpening: openTask != nil,
                errorMessage: failedToOpen ? Copy.openFailed(language) : nil,
                revealsInFinder: action.revealsInFinder,
                backTitle: actionBackTitle(action),
                onConfirm: { confirmAction(action) },
                onCancel: { cancelAction(onlyIfShowing: action.id) }
            )
            .id(action.id)
            .onAppear { presentedActionID = action.id }
        case .actionChoices(let candidates):
            actionChoices(candidates)
        case .actionNotice(let message):
            aiNotice(message) {
                aiButton(Copy.aiRetry(language), symbol: "arrow.clockwise") { submitAI(request) }
            }
        case .folder(let result):
            IslandLauncherFolderView(
                snapshot: result.snapshot, title: result.title, language: language, accent: accent,
                selectedIndex: selectedIndex == 0 ? nil : selectedIndex - 1,
                onSelect: { entry in stageFolderItem(entry: entry, in: result) },
                onSelectFolder: { stageFolderItem(entry: nil, in: result) }
            )
        case .nowPlaying(let track):
            IslandLauncherNowPlayingView(
                track: track, language: language, accent: accent,
                onRefresh: { submitAI(request) },
                onChooseLyrics: { if let track { stageLyrics(for: track) } }
            )
        }
    }

    private var workingMessage: String {
        switch loadingLocalRead {
        case .folder: Copy.folderReading(language)
        case .nowPlaying: Copy.playbackReading(language)
        case .trackBackground, .desktopDocument: Copy.aiWorking(language)
        case nil: isLocalRequest ? Copy.actionFinding(language) : Copy.aiWorking(language)
        }
    }

    private func actionBackTitle(_ action: PendingOpen) -> String? {
        switch action.returnTarget {
        case .folder: Copy.backToList(language)
        case .nowPlaying: Copy.backToPlayback(language)
        case nil: nil
        }
    }

    private func actionDestination(_ result: LauncherSearchResult) -> String {
        guard let url = result.url else { return result.subtitle }
        if !url.isFileURL { return url.absoluteString }
        return (url.path as NSString).abbreviatingWithTildeInPath
    }

    private func actionChoices(_ candidates: [LauncherSearchResult]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(Copy.actionChoose(language), systemImage: "list.bullet")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
                .accessibilityAddTraits(.isHeader)
                .padding(.horizontal, 9)
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 3) {
                        ForEach(Array(candidates.enumerated()), id: \.element.id) { index, result in
                            resultRow(result, at: index) { stageAction(result) }
                                .id(index)
                        }
                    }
                }
                .scrollIndicators(.hidden)
                .onChange(of: selectedIndex) { _, index in proxy.scrollTo(index) }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private func historyDetail(_ entry: LauncherAIHistory.Entry) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Button(action: showAIHistory) {
                Label(Copy.aiBackToHistory(language), systemImage: "chevron.left")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            aiAnswer(entry.answer, question: entry.question)
        }
    }

    private func liveAnswer(_ text: String, isLive: Bool = false, interrupted: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack(spacing: 9) {
                Image(systemName: "sparkle")
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(accent)
                    .frame(width: 27, height: 27)
                    .background(.white.opacity(0.075), in: Circle())
                    .accessibilityHidden(true)
                Text(isLive ? (text.isEmpty ? Copy.aiWorking(language) : Copy.aiStreaming(language)) : Copy.aiAnswer(language))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.84))
                    .accessibilityAddTraits(.isHeader)
                    .contentTransition(.opacity)
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: text.isEmpty)
                Spacer(minLength: 6)
                if isLive {
                    iconButton("stop.fill", label: Copy.aiStop(language), action: stopAnswer)
                } else {
                    if interrupted {
                        iconButton("arrow.clockwise", label: Copy.aiRetry(language)) { submitAI(request) }
                    }
                    aiButton(Copy.aiContinueChat(language), symbol: "bubble.left.and.bubble.right") {
                        promoteAutomaticAnswerToChat(text)
                    }
                    iconButton("doc.on.doc", label: Copy.aiCopy(language)) {
                        NSPasteboard.general.clearContents()
                        NSPasteboard.general.setString(text, forType: .string)
                    }
                }
            }
            if !text.isEmpty {
                liveAnswerText(text, isLive: isLive)
            }
        }
        .padding(.horizontal, 9)
        .padding(.top, 1)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("launcher-live-answer")
    }

    private func liveAnswerText(_ text: String, isLive: Bool) -> some View {
        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    let body = Text(verbatim: text)
                        .font(.system(size: 15))
                        .foregroundStyle(.white.opacity(0.94))
                        .lineSpacing(4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                    if isLive { body } else { body.textSelection(.enabled) }
                    Color.clear.frame(height: 1).id("answer-tail").accessibilityHidden(true)
                }
                .padding(.bottom, 2)
                .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { height in
                    let bounded = min(height, 280)
                    if answerBodyHeight != bounded { answerBodyHeight = bounded }
                }
            }
            .onChange(of: text) { _, _ in
                if isLive { scroll.scrollTo("answer-tail", anchor: .bottom) }
            }
        }
    }

    private func stopAnswer() {
        guard case .composing = aiReply else { return }
        if streamedText.isEmpty {
            clearAIAttempt()
        } else {
            // Cancel the task through its existing attempt identity; keep the partial text visible.
            let partial = streamedText
            aiReply = .interrupted(partial)
        }
        focusRequest += 1
    }

    private func aiAnswer(_ text: String, question: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Label(Copy.aiAnswer(language), systemImage: "sparkles")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(accent)
                    .accessibilityAddTraits(.isHeader)
                Spacer()
                iconButton("doc.on.doc", label: Copy.aiCopy(language)) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(text, forType: .string)
                }
            }
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if let question {
                        Text(question)
                            .font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(.white)
                            .accessibilityAddTraits(.isHeader)
                    }
                    Text(text)
                        .font(.system(size: 13))
                        .foregroundStyle(.white.opacity(0.92))
                        .lineSpacing(3)
                }
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxHeight: .infinity)
    }

    private func aiNotice<Actions: View>(
        _ title: String, icon: String = "sparkles", @ViewBuilder actions: () -> Actions
    ) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 21, weight: .light))
                .foregroundStyle(accent)
                .accessibilityHidden(true)
            Text(title)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(.white.opacity(0.75))
                .multilineTextAlignment(.center)
                .padding(.horizontal, 12)
            actions()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func aiButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Label(title, systemImage: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(accent)
                .padding(.horizontal, 11)
                .padding(.vertical, 6)
                .background(accent.opacity(0.14), in: Capsule())
        }
        .buttonStyle(.plain)
    }

    private var emptyMessage: String {
        if isSearching { return Copy.searching(language) }
        if request.query.isEmpty { return Copy.empty(language) }
        return Copy.noMatches(language)
    }

    private func resultRow(
        _ result: LauncherSearchResult, at index: Int, onSelect: (() -> Void)? = nil
    ) -> some View {
        let selected = selectedIndex == index
        return Button {
            selectedIndex = index
            if let onSelect { onSelect() } else { openSelection() }
        } label: {
            HStack(spacing: 10) {
                LauncherResultIcon(url: result.url, fallbackSymbol: result.iconName)
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(result.title)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                    Text(result.subtitle)
                        .font(.system(size: 10))
                        .foregroundStyle(.white.opacity(0.63))
                        .lineLimit(1)
                        .truncationMode(.head)
                }
                Spacer(minLength: 8)
                if selected {
                    keyCap("↵")
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 9)
            .frame(height: 40)
            .contentShape(Rectangle())
            .background(selected ? accent.opacity(0.12) : Color.white.opacity(0.025), in: RoundedRectangle(cornerRadius: 11))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: 11)
                        .strokeBorder(accent.opacity(0.24), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var footer: some View {
        HStack(spacing: 12) {
            if isAnswerStopped && activeAIAttempt != nil {
                Label(Copy.aiPartial(language), systemImage: "stop.circle")
                    .foregroundStyle(.white.opacity(0.62))
            } else if request.localRead?.usesProvider == true {
                Label(Copy.aiProvider(language), systemImage: "network")
                    .foregroundStyle(.white.opacity(0.62))
            } else if isLocalRequest || request.localRead != nil {
                Label(Copy.actionOnDevice(language), systemImage: "internaldrive")
                    .foregroundStyle(.white.opacity(0.62))
            } else if failedToOpen {
                Label(Copy.openFailed(language), systemImage: "exclamationmark.circle")
                    .foregroundStyle(.orange)
            } else if history.hasStorageError, scope == .ai || activeAIAttempt != nil {
                Label(Copy.aiHistoryStorageFailed(language), systemImage: "exclamationmark.circle")
                    .foregroundStyle(.orange)
            } else if historyEntry != nil || showsHistoryList {
                Label(Copy.aiHistoryOnDevice(language), systemImage: "internaldrive")
                    .foregroundStyle(.white.opacity(0.62))
            } else if scope == .ai || willAskAutomatically || activeAIAttempt != nil {
                Label(Copy.aiProvider(language), systemImage: "network")
                    .foregroundStyle(.white.opacity(0.62))
            } else {
                Label(Copy.onDevice(language), systemImage: "internaldrive")
                    .foregroundStyle(.white.opacity(0.62))
            }
            Spacer(minLength: 8)
            if isAIChatWorkspaceActive {
                if selectedHistoryIndex != nil {
                    shortcutHint("↑↓", Copy.move(language))
                    shortcutHint("↵", Copy.open(language))
                } else if !chatSession.isStreaming {
                    shortcutHint("↵", Copy.aiSend(language))
                }
                shortcutHint("⌘N", Copy.aiNewChat(language))
            } else if responseLayout != nil {
                // Answer controls are in the result area; search result shortcuts don't apply.
            } else if isLocalRequest, case .actionChoices = aiReply {
                shortcutHint("↑↓", Copy.move(language))
                shortcutHint("↵", Copy.move(language))
            } else if isLocalRequest, case .folder = aiReply {
                shortcutHint("↑↓", Copy.move(language))
                shortcutHint("↵", Copy.move(language))
            } else if isLocalRequest, case .nowPlaying(let track) = aiReply {
                shortcutHint("↵", track == nil ? Copy.aiRetry(language) : Copy.playbackOpenLyrics(language))
            } else if selectedHistoryIndex != nil || !visibleResults.isEmpty {
                shortcutHint("↑↓", Copy.move(language))
                shortcutHint("↵", Copy.open(language))
                if scope == .files, selectedFileResult != nil {
                    shortcutHint("⌘↵", Copy.revealInFinder(language))
                    shortcutHint("⌘Y", Copy.quickLook(language))
                }
            } else if canSubmit, activeAIAttempt == nil, historyEntry == nil {
                switch request.localRead {
                case .folder: shortcutHint("↵", Copy.folderRead(language))
                case .nowPlaying: shortcutHint("↵", Copy.playbackRead(language))
                case .trackBackground, .desktopDocument, nil: shortcutHint("↵", Copy.askAI(language))
                }
            }
            shortcutHint("esc", (isAnswerStreaming || (scope == .ai && activeAIAttempt == nil && chatSession.isStreaming)) ? Copy.aiStop(language) :
                (isLocalRequest && openTask == nil ? Copy.cancel(language) : Copy.close(language)))
        }
        .font(.system(size: 10, weight: .medium))
        .lineLimit(1)
        .padding(.top, 7)
        .overlay(alignment: .top) {
            Rectangle().fill(.white.opacity(0.10)).frame(height: 1)
        }
    }

    private func shortcutHint(_ key: String, _ title: String) -> some View {
        HStack(spacing: 4) {
            keyCap(key)
            Text(title)
                .foregroundStyle(.white.opacity(0.67))
        }
        .accessibilityHidden(true)
    }

    private func keyCap(_ label: String) -> some View {
        Text(label)
            .font(.system(size: 9, weight: .semibold, design: .monospaced))
            .foregroundStyle(.white.opacity(0.83))
            .padding(.horizontal, 5)
            .frame(minWidth: 17, minHeight: 16)
            .background(.white.opacity(0.10), in: RoundedRectangle(cornerRadius: 4))
    }

    private func load(_ request: SearchRequest) async {
        failedToOpen = false
        guard request.scope != .ai, request.localRead == nil else { return }
        if !request.query.isEmpty {
            do { try await Task.sleep(for: .milliseconds(100)) } catch { return }
        }
        let matches = await searchService.search(request.query, scope: request.scope, filter: request.fileFilter)
        guard !Task.isCancelled, request == self.request else { return }
        results = matches
        selectedIndex = 0
        completedRequest = request

        guard matches.isEmpty, request.allowsAutomaticAI, LauncherAIPreferences.isAutomaticEnabled else { return }
        do { try await Task.sleep(for: .seconds(1)) } catch { return }
        guard !Task.isCancelled, request == self.request, activeAIAttempt == nil else { return }
        submitAI(request, automatic: true)
    }

    private var chatLocalReadHint: (icon: String, text: String)? {
        guard let read = request.localRead else { return nil }
        switch read {
        case .trackBackground:
            return ("waveform", Copy.trackBackgroundPrompt(language))
        case .desktopDocument(let name):
            return ("doc.text", String(format: Copy.desktopDocumentPrompt(language), name))
        default:
            return nil
        }
    }

    private func submitQuickPrompt(_ prompt: String) {
        query = prompt
        dispatchAI(request: SearchRequest(input: prompt, scope: .ai), automatic: false)
    }

    private func promoteAutomaticAnswerToChat(_ answer: String) {
        let question = request.query
        let savedID = automaticConversationID
        clearAIAttempt()
        chatSession.adoptConversation(id: savedID, question: question, answer: answer)
        query = ""
        scope = .ai
        focusRequest += 1
    }

    private func submitAI(_ request: SearchRequest, automatic: Bool = false) {
        guard request == self.request, !automatic || request.localRead == nil,
              canSubmit, !hasMarkedSearchText, openTask == nil,
              activeAIAttempt == nil || aiReply != nil else { return }
        dispatchAI(request: request, automatic: automatic)
    }

    private func dispatchAI(request: SearchRequest, automatic: Bool) {
        historyEntryID = nil
        presentedActionID = nil
        failedToOpen = false
        streamedText = ""
        answerBodyHeight = 0
        aiReply = nil
        let localRequest: LocalRequest?
        if let read = request.localRead {
            localRequest = .read(read)
        } else if request.scope == .ai, let intent = LauncherAIActionRouting.intent(for: request.query) {
            localRequest = .open(intent)
        } else {
            localRequest = nil
        }

        if !automatic {
            switch localRequest {
            case nil:
                guard !chatSession.isStreaming else { return }
                let prompt = request.query
                let enteringFromOtherScope = scope != .ai
                clearAIAttempt()
                if enteringFromOtherScope {
                    chatSession.startNewChat()
                    scope = .ai
                }
                query = ""
                chatSession.send(prompt, history: history)
                focusRequest += 1
                return
            case .read(.trackBackground):
                guard !chatSession.isStreaming else { return }
                let prompt = request.query
                let enteringFromOtherScope = scope != .ai
                clearAIAttempt()
                if enteringFromOtherScope {
                    chatSession.startNewChat()
                    scope = .ai
                }
                query = ""
                chatSession.sendTrackBackground(
                    prompt,
                    workingText: Copy.playbackReading(language),
                    emptyTrackText: Copy.noPlayingTrackNotice(language),
                    permissionText: Copy.playbackPermission(language),
                    unavailableText: Copy.playbackUnavailable(language),
                    readNowPlaying: readNowPlaying,
                    history: history
                )
                focusRequest += 1
                return
            case .read(.desktopDocument(let name)):
                guard !chatSession.isStreaming else { return }
                let prompt = request.query
                let enteringFromOtherScope = scope != .ai
                clearAIAttempt()
                if enteringFromOtherScope {
                    chatSession.startNewChat()
                    scope = .ai
                }
                query = ""
                chatSession.sendDesktopDocument(
                    prompt,
                    documentName: name,
                    desktopURL: searchService.folderLocation(.desktop),
                    workingText: Copy.aiWorking(language),
                    failureMessage: { Copy.desktopDocumentFailure($0, language) },
                    history: history
                )
                focusRequest += 1
                return
            case .read(.folder), .read(.nowPlaying), .open:
                break
            }
        }
        aiAttempt = AIAttempt(request: request, automatic: automatic, localRequest: localRequest)
    }

    private func answer(_ attempt: AIAttempt) async {
        guard !Task.isCancelled, activeAIAttempt == attempt else { return }
        switch attempt.localRequest {
        case .read(.folder(let folder)):
            await readFolder(folder, attempt: attempt)
            return
        case .read(.nowPlaying):
            let result = await readNowPlaying()
            guard !Task.isCancelled, activeAIAttempt == attempt else { return }
            switch result {
            case .track(let track): aiReply = .nowPlaying(track)
            case .idle, .noPlayer: aiReply = .nowPlaying(nil)
            case .permissionDenied: aiReply = .actionNotice(Copy.playbackPermission(language))
            case .unavailable: aiReply = .actionNotice(Copy.playbackUnavailable(language))
            }
            focusRequest += 1
            return
        case .read(.trackBackground):
            let result = await readNowPlaying()
            guard !Task.isCancelled, activeAIAttempt == attempt else { return }
            switch result {
            case .track(let track) where track.isPlaying:
                await answerWithProvider(attempt, context: .currentTrack(
                    title: track.title, artist: track.artist, album: track.album, player: track.source.name
                ))
            case .track, .idle, .noPlayer: aiReply = .nowPlaying(nil)
            case .permissionDenied: aiReply = .actionNotice(Copy.playbackPermission(language))
            case .unavailable: aiReply = .actionNotice(Copy.playbackUnavailable(language))
            }
            focusRequest += 1
            return
        case .read(.desktopDocument(let name)):
            await readDesktopDocument(name, attempt: attempt)
            return
        case .open(let intent):
            let resolution = await LauncherAIActionResolver.resolve(
                intent, searchService: searchService, language: language
            )
            guard !Task.isCancelled, activeAIAttempt == attempt else { return }
            switch resolution {
            case .ready(let result):
                aiReply = .action(PendingOpen(result: result))
            case .ambiguous(let candidates):
                selectedIndex = 0
                aiReply = .actionChoices(candidates)
            case .notFound:
                aiReply = .actionNotice(Copy.actionNotFound(language))
            case .notAvailableInWorkbench:
                aiReply = .actionNotice(Copy.actionOutsideWorkbench(language))
            }
            return
        case nil:
            break
        }
        if attempt.automatic && (!LauncherAIPreferences.isAutomaticEnabled || hasMarkedSearchText) {
            aiAttempt = nil
            return
        }
        await answerWithProvider(attempt)
    }

    private func answerWithProvider(
        _ attempt: AIAttempt,
        context: LauncherAIClient.LocalContext? = nil,
        saveToHistory: Bool = true
    ) async {
        guard !Task.isCancelled, activeAIAttempt == attempt else { return }
        let configuration: LauncherAIClient.Configuration
        do {
            configuration = try LauncherAIPreferences.configuration()
        } catch LauncherAIPreferences.Error.credentialAccessRequired {
            aiReply = .keychainAccessRequired
            return
        } catch {
            aiReply = .setupRequired
            return
        }
        aiReply = .composing
        do {
            let text = try await LauncherAIClient.streamAnswer(
                attempt.request.query, configuration: configuration, localContext: context
            ) { partial in
                guard !Task.isCancelled, activeAIAttempt == attempt, case .composing = aiReply else { return }
                streamedText = partial
            }
            guard !Task.isCancelled, activeAIAttempt == attempt, case .composing = aiReply else { return }
            if saveToHistory {
                automaticConversationID = history.append(question: attempt.request.query, answer: text)?.id
            } else {
                automaticConversationID = nil
            }
            aiReply = .answer(text)
        } catch {
            guard !Task.isCancelled, activeAIAttempt == attempt, case .composing = aiReply else { return }
            if streamedText.isEmpty {
                aiReply = .failure(error as? LauncherAIClient.Error ?? .network)
            } else {
                aiReply = .interrupted(streamedText)
            }
        }
    }

    private func readDesktopDocument(_ name: String, attempt: AIAttempt) async {
        do {
            let contents = try await LauncherDesktopDocumentService.read(name, desktop: searchService.folderLocation(.desktop))
            await answerWithProvider(attempt, context: .desktopDocument(name: name, text: contents), saveToHistory: false)
        } catch {
            guard !Task.isCancelled, activeAIAttempt == attempt else { return }
            let failure = error as? LauncherDesktopDocumentService.Failure
            aiReply = .actionNotice(Copy.desktopDocumentFailure(failure, language))
        }
        focusRequest += 1
    }

    private func localContextPrompt(_ read: LocalRead) -> String {
        switch read {
        case .desktopDocument(let name):
            return String(format: Copy.desktopDocumentPrompt(language), name)
        case .trackBackground:
            return Copy.trackBackgroundPrompt(language)
        default:
            return Copy.askAI(language)
        }
    }

    private func readFolder(_ folder: LauncherFolderQueryRouting.Folder, attempt: AIAttempt) async {
        do {
            let snapshot = try await LauncherFolderListingService.list(searchService.folderLocation(folder))
            guard !Task.isCancelled, activeAIAttempt == attempt else { return }
            selectedIndex = 0
            aiReply = .folder(FolderResult(title: folderTitle(folder), snapshot: snapshot))
            focusRequest += 1
        } catch {
            guard !Task.isCancelled, activeAIAttempt == attempt else { return }
            let failure = error as? LauncherFolderListingService.Failure
            let message: String
            switch failure {
            case .accessDenied: message = Copy.folderPermission(language)
            case .notFound: message = Copy.folderMissing(language)
            case .notFolder: message = Copy.folderNotDirectory(language)
            case .unavailable, nil: message = Copy.folderUnavailable(language)
            }
            aiReply = .actionNotice(message)
            focusRequest += 1
        }
    }

    private func folderTitle(_ folder: LauncherFolderQueryRouting.Folder) -> String {
        switch folder {
        case .downloads: Copy.folderDownloads(language)
        case .desktop: Copy.folderDesktop(language)
        case .documents: Copy.folderDocuments(language)
        case .path: searchService.folderLocation(folder).lastPathComponent
        }
    }

    private func aiErrorMessage(_ error: LauncherAIClient.Error) -> String {
        switch error {
        case .invalidQuestion: Copy.aiQuestionTooLong(language)
        case .invalidModel: Copy.aiModelRejected(language)
        case .invalidAPIKey, .missingAPIKey: Copy.aiCheckKey(language)
        case .invalidResponse: Copy.aiUnreadableAnswer(language)
        case .emptyAnswer: Copy.aiEmptyAnswer(language)
        case .network: Copy.aiConnectionFailed(language)
        case .httpStatus(let status):
            "\(aiStatusMessage(status)) (HTTP \(status))"
        }
    }

    private func aiStatusMessage(_ status: Int) -> String {
        switch status {
        case 300...399, 404, 405: Copy.aiCheckAddress(language)
        case 400, 415, 422: Copy.aiModelRejected(language)
        case 401: Copy.aiCheckKey(language)
        case 402: Copy.aiCheckBalance(language)
        case 403: Copy.aiCheckAccess(language)
        case 429: Copy.aiRateLimit(language)
        case 500...599: Copy.aiProviderUnavailable(language)
        default: Copy.aiRequestFailed(language)
        }
    }

    private func aiFailureNeedsSettings(_ error: LauncherAIClient.Error) -> Bool {
        switch error {
        case .invalidModel, .invalidAPIKey, .missingAPIKey, .invalidResponse, .emptyAnswer: true
        case .httpStatus(let status):
            (300...399).contains(status) || [400, 401, 402, 403, 404, 405, 415, 422].contains(status)
        default: false
        }
    }

    private func move(_ delta: Int) {
        if let _ = selectedHistoryIndex, !history.conversations.isEmpty {
            chatSession.moveHistorySelection(by: delta, count: history.conversations.count)
            return
        }
        let count: Int
        if isLocalRequest, case .actionChoices(let candidates) = aiReply {
            count = candidates.count
        } else if isLocalRequest, case .folder(let result) = aiReply {
            count = result.snapshot.entries.count + 1
        } else {
            count = visibleResults.count
        }
        guard count > 0 else { return }
        selectedIndex = (selectedIndex + delta + count) % count
    }

    private func openSelection() {
        guard openTask == nil, historyEntry == nil else { return }
        if isLocalRequest {
            switch aiReply {
            case .action(let action):
                confirmAction(action)
            case .actionChoices(let candidates) where candidates.indices.contains(selectedIndex):
                stageAction(candidates[selectedIndex])
            case .folder(let result):
                if selectedIndex == 0 {
                    stageFolderItem(entry: nil, in: result)
                } else if result.snapshot.entries.indices.contains(selectedIndex - 1) {
                    stageFolderItem(entry: result.snapshot.entries[selectedIndex - 1], in: result)
                }
            case .nowPlaying(let track):
                if let track { stageLyrics(for: track) } else { submitAI(request) }
            default:
                break
            }
            return
        }
        if selectedHistoryIndex != nil,
           let conversation = chatSession.selectedHistoryConversation(in: history.conversations) {
            chatSession.selectConversation(conversation)
            focusRequest += 1
            return
        }
        if canSubmit, activeAIAttempt == nil {
            submitAI(request)
            return
        }
        let matches = visibleResults
        guard matches.indices.contains(selectedIndex) else { return }
        openResult(matches[selectedIndex])
    }

    private func stageAction(_ result: LauncherSearchResult) {
        guard isLocalRequest, case .actionChoices(let candidates) = aiReply,
              candidates.contains(result) else { return }
        aiReply = .action(PendingOpen(result: result))
        focusRequest += 1
    }

    private func stageFolderItem(entry: LauncherFolderListingService.Entry?, in folder: FolderResult) {
        guard isLocalRequest, case .folder(let current) = aiReply, current.id == folder.id else { return }
        let result = entry?.result ?? folder.snapshot.folder
        if let entry, let index = folder.snapshot.entries.firstIndex(where: { $0.id == entry.id }) {
            selectedIndex = index + 1
        } else {
            selectedIndex = 0
        }
        let revealsInFinder = entry.map {
            !$0.canOpen || !LauncherAIActionResolver.canPropose(result, allowSymlinks: false)
        } ?? false
        aiReply = .action(PendingOpen(result: result, returnTarget: .folder(folder), revealsInFinder: revealsInFinder))
        focusRequest += 1
    }

    private func stageLyrics(for track: NowPlayingService.PlayerTrack) {
        guard isLocalRequest, case .nowPlaying(let current) = aiReply, current == track else { return }
        let tab = IslandTab.lyrics
        let result = LauncherSearchResult(command: .tab(tab), title: tab.localizedTitle(in: language), iconName: tab.iconName)
        aiReply = .action(PendingOpen(result: result, returnTarget: .nowPlaying(track)))
        focusRequest += 1
    }

    private func confirmAction(_ action: PendingOpen) {
        guard isLocalRequest, openTask == nil, !hasMarkedSearchText,
              case .action(let current) = aiReply, current.id == action.id,
              presentedActionID == action.id else { return }
        failedToOpen = false
        if action.revealsInFinder {
            if searchService.revealInFinder(action.result) {
                presentedActionID = nil
                onClose()
            } else {
                failedToOpen = true
            }
            return
        }
        if case .folder = action.returnTarget,
           !LauncherAIActionResolver.canPropose(action.result, allowSymlinks: false) {
            failedToOpen = true
            return
        }
        if case .command = action.result.destination { presentedActionID = nil }
        openResult(action.result, actionID: action.id)
    }

    private func selectFileFilter(_ filter: LauncherFileFilter) {
        if let stripped = LauncherFileFilter.removingPrefix(from: query) {
            query = stripped
        }
        fileFilter = filter
        focusRequest += 1
    }

    private func revealFileResult(_ result: LauncherSearchResult) {
        LauncherQuickLookController.shared.close()
        if searchService.revealInFinder(result) {
            onClose()
        } else {
            failedToOpen = true
        }
    }

    private func copyFilePath(_ result: LauncherSearchResult) {
        guard let url = result.url, url.isFileURL else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(url.standardizedFileURL.path, forType: .string)
        copiedFileID = result.id
        copyFeedbackTask?.cancel()
        copyFeedbackTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(1500)) } catch { return }
            if copiedFileID == result.id { copiedFileID = nil }
        }
    }

    private func openResult(_ result: LauncherSearchResult, actionID: UUID? = nil) {
        LauncherQuickLookController.shared.close()
        if let raycastAction = result.raycastAction {
            if !searchService.executeRaycastAction(raycastAction, onClose: onClose) {
                failedToOpen = true
            }
            return
        }
        switch result.destination {
        case .command(let command):
            onCommand(command)
        case .url:
            openTask = Task { @MainActor in
                let opened = await searchService.open(result)
                guard !Task.isCancelled else { return }
                openTask = nil
                if opened {
                    onClose()
                } else if let actionID {
                    if isLocalRequest, case .action(let action) = aiReply, action.id == actionID {
                        failedToOpen = true
                    }
                } else {
                    failedToOpen = true
                }
            }
        }
    }

    private func cancelOrClose() {
        if scope == .ai, activeAIAttempt == nil, chatSession.isStreaming {
            chatSession.stopStreaming()
            focusRequest += 1
        } else if case .composing = aiReply {
            stopAnswer()
        } else if isLocalRequest, openTask == nil {
            cancelAction()
        } else {
            onClose()
        }
    }

    private func cancelAction(onlyIfShowing actionID: UUID? = nil) {
        guard isLocalRequest, openTask == nil else { return }
        if let actionID {
            guard case .action(let action) = aiReply, action.id == actionID else { return }
        }
        if case .action(let action) = aiReply, let target = action.returnTarget {
            switch target {
            case .folder(let folder): aiReply = .folder(folder)
            case .nowPlaying(let track): aiReply = .nowPlaying(track)
            }
            presentedActionID = nil
            failedToOpen = false
        } else {
            clearAIAttempt()
        }
        focusRequest += 1
    }

    private func clearAIAttempt() {
        aiAttempt = nil
        aiReply = nil
        streamedText = ""
        answerBodyHeight = 0
        presentedActionID = nil
        failedToOpen = false
    }

    private func openHistoryEntry(_ entry: LauncherAIHistory.Entry) {
        if let index = history.entries.firstIndex(where: { $0.id == entry.id }) {
            historyIndex = index
        }
        historyEntryID = entry.id
    }

    private func showAIHistory() {
        historyEntryID = nil
        clearAIAttempt()
        chatSession.isSidebarVisible = true
        chatSession.historySelectedIndex = 0
        focusRequest += 1
    }
}

// Use the native field editor so Chinese and Japanese input methods can handle
// composition before arrow, Return and Escape commands reach the launcher.
struct LauncherTextField: NSViewRepresentable {
    @Binding var text: String
    let placeholder: String
    let focusRequest: Int
    let onMove: (Int) -> Void
    let onSubmit: () -> Void
    let onCancel: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> SearchField {
        let field = SearchField(string: text)
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = .systemFont(ofSize: 16, weight: .medium)
        field.textColor = .white
        field.cell?.usesSingleLineMode = true
        field.cell?.isScrollable = true
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setAccessibilityIdentifier("launcher-query")
        field.delegate = context.coordinator
        return field
    }

    func updateNSView(_ field: SearchField, context: Context) {
        context.coordinator.parent = self
        if field.placeholderAttributedString?.string != placeholder {
            field.placeholderAttributedString = NSAttributedString(
                string: placeholder,
                attributes: [.foregroundColor: NSColor.white.withAlphaComponent(0.55)]
            )
            field.setAccessibilityLabel(placeholder)
        }
        let editor = field.currentEditor() as? NSTextView
        if let editor {
            if !editor.hasMarkedText(), editor.string != text { editor.string = text }
        } else if field.stringValue != text {
            field.stringValue = text
        }
        guard context.coordinator.lastFocusRequest != focusRequest else { return }
        context.coordinator.lastFocusRequest = focusRequest
        field.requestFocus()
    }

    final class SearchField: NSTextField {
        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if window != nil { requestFocus() }
        }

        func requestFocus() {
            // SwiftUI may attach the representable after the panel has become key.
            DispatchQueue.main.async { [weak self] in
                guard let self, let window, self.currentEditor() == nil else { return }
                window.makeFirstResponder(self)
            }
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: LauncherTextField
        var lastFocusRequest: Int?

        init(_ parent: LauncherTextField) { self.parent = parent }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            if let editor = field.currentEditor() as? NSTextView {
                guard !editor.hasMarkedText() else { return }
                parent.text = editor.string
            } else {
                parent.text = field.stringValue
            }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            guard !textView.hasMarkedText() else { return false }
            switch selector {
            case #selector(NSResponder.moveUp(_:)): parent.onMove(-1)
            case #selector(NSResponder.moveDown(_:)): parent.onMove(1)
            case #selector(NSResponder.insertNewline(_:)):
                if let event = NSApp.currentEvent, event.type == .keyDown, event.isARepeat { return true }
                parent.onSubmit()
            case #selector(NSResponder.cancelOperation(_:)): parent.onCancel()
            default: return false
            }
            return true
        }
    }
}

private struct LauncherResultIcon: View {
    let url: URL?
    let fallbackSymbol: String
    @State private var icon: NSImage?

    var body: some View {
        Group {
            if let icon {
                Image(nsImage: icon).resizable().scaledToFit()
            } else {
                Image(systemName: fallbackSymbol)
                    .foregroundStyle(.white.opacity(0.62))
            }
        }
        .frame(width: 25, height: 25)
        .task(id: url) { icon = url.map { NSWorkspace.shared.icon(forFile: $0.path) } }
    }
}

private enum Copy {
    static func aiStreaming(_ language: ResolvedLanguage) -> String {
        switch language {
        case .zhHans: "正在回答"
        case .zhHant: "正在回答"
        case .ja: "回答中"
        default: "Answering"
        }
    }

    static func aiStop(_ language: ResolvedLanguage) -> String {
        switch language {
        case .zhHans: "停止回答"
        case .zhHant: "停止回答"
        case .ja: "回答を停止"
        default: "Stop answering"
        }
    }

    static func aiPartial(_ language: ResolvedLanguage) -> String {
        switch language {
        case .zhHans: "回答已停止 · 仅显示已收到的内容"
        case .zhHant: "回答已停止 · 僅顯示已收到的內容"
        case .ja: "回答が停止しました · 受信済みの内容を表示"
        default: "Answer stopped · Showing the text received so far"
        }
    }

    static func trackBackgroundPrompt(_ language: ResolvedLanguage) -> String {
        switch language {
        case .zhHans: "Finch 会读取正在播放的歌曲信息，并交给你配置的 AI 服务回答。"
        case .zhHant: "Finch 會讀取正在播放的歌曲資訊，並交給你設定的 AI 服務回答。"
        case .ja: "Finch は再生中の曲の情報を読み取り、設定された AI サービスに送ります。"
        default: "Finch will read the current track details and send them to your configured AI service."
        }
    }

    static func desktopDocumentFailure(
        _ failure: LauncherDesktopDocumentService.Failure?, _ language: ResolvedLanguage
    ) -> String {
        if failure == .accessDenied { return folderPermission(language) }
        let text: (english: String, simplified: String, traditional: String, japanese: String)
        switch failure {
        case .notFound:
            text = ("That file wasn’t found directly on your Desktop. Check its full name and extension.",
                    "桌面上没找到这个文件，请检查完整文件名和扩展名。",
                    "桌面上找不到這個檔案，請檢查完整檔名和副檔名。",
                    "デスクトップにファイルが見つかりません。拡張子を含む名前を確認してください。")
        case .tooLarge:
            text = ("This file is too large to summarize. Try a shorter excerpt.", "文件太大，请试试较短的摘录。",
                    "檔案太大，請試試較短的摘錄。", "ファイルが大きすぎます。短い抜粋をお試しください。")
        case .empty:
            text = ("This file has no readable text. Scanned PDFs need a text layer.", "文件中没有可读文字。扫描版 PDF 需要先识别文字。",
                    "檔案中沒有可讀文字。掃描版 PDF 需要先辨識文字。", "読み取れるテキストがありません。スキャンした PDF にはテキスト層が必要です。")
        default:
            text = ("Finch couldn’t read this file. Choose a regular TXT, Markdown, or text PDF on your Desktop.",
                    "Finch 无法读取这个文件。请选择桌面上的 TXT、Markdown 或含文字的 PDF。",
                    "Finch 無法讀取這個檔案。請選擇桌面上的 TXT、Markdown 或含文字的 PDF。",
                    "ファイルを読み取れませんでした。デスクトップの TXT、Markdown、またはテキスト付き PDF を選んでください。")
        }
        return switch language {
        case .zhHans: text.simplified
        case .zhHant: text.traditional
        case .ja: text.japanese
        default: text.english
        }
    }

    static func desktopDocumentPrompt(_ language: ResolvedLanguage) -> String {
        switch language {
        case .zhHans: "Finch 会读取桌面上的「%@」，并将提取的文字发送给你配置的 AI 服务进行摘要。"
        case .zhHant: "Finch 會讀取桌面上的「%@」，並將擷取的文字傳送給你設定的 AI 服務進行摘要。"
        case .ja: "Finch はデスクトップ上の「%@」を読み取り、抽出したテキストを設定済みの AI サービスに送ります。"
        default: "Finch will read “%@” on your desktop and send its extracted text to your configured AI service for a summary."
        }
    }

    static let placeholder = LocalizedText("搜索应用、文件或 Finch 命令…", "搜尋 App、檔案或 Finch 指令…", "Search apps, files, or Finch commands…", "アプリ、ファイル、Finch コマンドを検索…")
    static let aiPlaceholder = LocalizedText("提问或请 Finch 打开项目…", "提問或請 Finch 開啟項目…", "Ask a question or ask Finch to open something…", "質問や、Finch で開く項目を入力…")
    static let aiPrompt = LocalizedText("提问，或试试「帮我打开 Finch 工作台」", "提問，或試試「幫我開啟 Finch 工作台」", "Ask a question, or try “Open the Finch workspace”", "質問するか「Open the Finch workspace」と入力")
    static let aiFallback = LocalizedText("没有本机结果，即将问 AI", "沒有本機結果，即將詢問 AI", "No local results. Asking AI shortly…", "ローカルの結果がないため AI に質問します…")
    static let askAI = LocalizedText("问 AI", "問 AI", "Ask AI", "AI に聞く")
    static let aiWorking = LocalizedText("正在等待 AI 回答…", "正在等待 AI 回答…", "Waiting for an AI answer…", "AI の回答を待っています…")
    static let actionFinding = LocalizedText("正在查找要打开的目标…", "正在尋找要開啟的目標…", "Finding what to open…", "開く項目を探しています…")
    static let actionChoose = LocalizedText("找到多个匹配项，请选择目标", "找到多個相符項目，請選擇目標", "Multiple matches. Choose what to open.", "複数の候補があります。開く項目を選択してください")
    static let actionNotFound = LocalizedText("没找到这个目标。试试输入完整名称或路径。", "找不到這個目標。請試試輸入完整名稱或路徑。", "No matching item. Try the full name or path.", "項目が見つかりません。正式な名前かパスを入力してください")
    static let actionOutsideWorkbench = LocalizedText("Finch 工作台内只能打开 Finch 功能。要打开外部项目，请去掉「在 Finch 内」后再试。", "Finch 工作台內只能開啟 Finch 功能。若要開啟外部項目，請移除「在 Finch 內」後重試。", "The workspace can open Finch features. To open an external item, remove “in Finch” and try again.", "ワークスペース内では Finch の機能を開けます。外部の項目を開くには「in Finch」を外してください")
    static let actionOnDevice = LocalizedText("由 Finch 在本机处理", "由 Finch 在本機處理", "Handled by Finch on this Mac", "この Mac 上の Finch が処理します")
    static let playbackPrompt = LocalizedText("读取本机播放器里的当前曲目", "讀取本機播放器中的目前曲目", "Check what’s playing on this Mac", "この Mac で再生中の曲を確認")
    static let playbackRead = LocalizedText("查看当前曲目", "查看目前曲目", "Check current track", "現在の曲を確認")
    static let playbackOpenLyrics = LocalizedText("打开歌词", "開啟歌詞", "Open lyrics", "歌詞を開く")
    static let playbackReading = LocalizedText("正在读取当前曲目…", "正在讀取目前曲目…", "Reading playback from this Mac…", "この Mac の再生情報を取得しています…")
    static let playbackPermission = LocalizedText(
        "macOS 未允许 Finch 读取播放器。请在「系统设置 → 隐私与安全性 → 自动化」允许 Finch 访问 Spotify 或 Apple Music 后重试。",
        "macOS 未允許 Finch 讀取播放器。請在「系統設定 → 隱私權與安全性 → 自動化」允許 Finch 存取 Spotify 或 Apple Music 後重試。",
        "macOS blocked access to the player. Allow Finch to access Spotify or Apple Music in System Settings → Privacy & Security → Automation, then retry.",
        "macOS がプレーヤーへのアクセスを拒否しました。「システム設定 → プライバシーとセキュリティ → オートメーション」で Finch を許可してから再試行してください。"
    )
    static let playbackUnavailable = LocalizedText("暂时读不到播放器的曲目信息，请重试。", "暫時讀不到播放器的曲目資訊，請再試一次。", "The player couldn’t report the current track. Try again.", "現在の曲を取得できませんでした。再試行してください。")
    static let backToPlayback = LocalizedText("返回曲目信息", "返回曲目資訊", "Back to track", "曲の情報に戻る")
    static let backToList = LocalizedText("返回列表", "返回列表", "Back to list", "一覧に戻る")
    static let folderDownloads = LocalizedText("下载", "下載項目", "Downloads", "ダウンロード")
    static let folderDesktop = LocalizedText("桌面", "桌面", "Desktop", "デスクトップ")
    static let folderDocuments = LocalizedText("文稿", "文件", "Documents", "書類")
    static let folderPrompt = LocalizedText("在这里查看「%@」里的项目", "在這裡查看「%@」中的項目", "See what’s in “%@” here", "「%@」の項目をここで確認")
    static let folderRead = LocalizedText("查看文件夹", "查看資料夾", "Check folder", "フォルダを確認")
    static let folderReading = LocalizedText("正在查看本机文件夹…", "正在查看本機資料夾…", "Checking the folder on this Mac…", "この Mac のフォルダを確認しています…")
    static let folderPermission = LocalizedText(
        "macOS 未允许 Finch 查看这个文件夹。可以在「系统设置 → 隐私与安全性 → 文件与文件夹」里允许访问后重试。",
        "macOS 未允許 Finch 查看這個資料夾。可在「系統設定 → 隱私權與安全性 → 檔案與檔案夾」允許取用後再試。",
        "macOS didn’t allow access to this folder. Allow Finch in System Settings → Privacy & Security → Files and Folders, then try again.",
        "macOS がこのフォルダへのアクセスを許可しませんでした。「システム設定 → プライバシーとセキュリティ → ファイルとフォルダ」で許可してから再試行してください。"
    )
    static let folderMissing = LocalizedText("没找到这个文件夹。请检查路径。", "找不到這個資料夾。請檢查路徑。", "This folder could not be found. Check the path.", "フォルダが見つかりません。パスを確認してください。")
    static let folderNotDirectory = LocalizedText("这个位置不是可查看的文件夹。", "這個位置不是可查看的資料夾。", "That location is not a browsable folder.", "ここは閲覧できるフォルダではありません。")
    static let folderUnavailable = LocalizedText("暂时无法查看这个文件夹。", "暫時無法查看這個資料夾。", "Finch couldn’t list this folder right now.", "現在このフォルダを確認できません。")
    static let aiAnswer = LocalizedText("AI 回答", "AI 回答", "AI answer", "AI の回答")
    static let aiContinueChat = LocalizedText("继续追问", "繼續追問", "Follow up", "続けて質問")
    static let aiSend = LocalizedText("发送", "傳送", "Send", "送信")
    static let aiNewChat = LocalizedText("新对话", "新對話", "New chat", "新規")
    static let noPlayingTrackNotice = LocalizedText(
        "当前没有正在播放的曲目，请先播放音乐后再试。",
        "目前沒有正在播放的曲目，請先播放音樂後再試。",
        "Nothing is currently playing. Start a track and try again.",
        "現在再生中の曲はありません。再生してから再試行してください。"
    )
    static let aiHistory = LocalizedText("历史", "歷史", "History", "履歴")
    static let aiBackToHistory = LocalizedText("返回历史", "返回歷史", "Back to history", "履歴に戻る")
    static let aiHistoryOnDevice = LocalizedText("问答历史保存在本机", "問答歷史保存在本機", "History is saved on this Mac", "履歴はこの Mac に保存されます")
    static let aiHistoryStorageFailed = LocalizedText("无法读写本机问答历史", "無法讀寫本機問答歷史", "Couldn’t access saved AI history", "保存した AI の履歴にアクセスできません")
    static let aiCopy = LocalizedText("复制回答", "複製回答", "Copy answer", "回答をコピー")
    static let aiReconnectKeychain = LocalizedText(
        "请在 Finch 设置里重新连接钥匙串。",
        "請在 Finch 設定中重新連接鑰匙圈。",
        "Reconnect Keychain in Finch settings.",
        "Finch の設定でキーチェーンに再接続してください。"
    )
    static let aiSetup = LocalizedText("请先在 Finch 设置里配置 AI 服务", "請先在 Finch 設定中設定 AI 服務", "Set up an AI provider in Finch settings first", "先に Finch の設定で AI サービスを設定してください")
    static let aiOpenSettings = LocalizedText("打开 AI 设置", "開啟 AI 設定", "Open AI settings", "AI 設定を開く")
    static let aiProvider = LocalizedText("由你配置的 AI 服务回答", "由你設定的 AI 服務回答", "Uses your configured AI provider", "設定した AI サービスを使用")
    static let aiQuestionTooLong = LocalizedText("问题太长，请缩短后重试", "問題太長，請縮短後重試", "This question is too long. Shorten it and try again.", "質問が長すぎます。短くして再試行してください。")
    static let aiCheckKey = LocalizedText("API Key 未通过验证，请在设置中检查或更新", "API Key 未通過驗證，請在設定中檢查或更新", "Check or update the API key in settings.", "設定で API キーを確認または更新してください。")
    static let aiCheckAddress = LocalizedText("聊天接口或所选模型不可用，请检查 API 地址并刷新模型列表", "聊天端點或所選模型無法使用，請檢查 API 網址並重新整理模型清單", "The chat endpoint or selected model is unavailable. Check the API URL and refresh the model list.", "チャット用の URL または選択したモデルを利用できません。API URL を確認してモデル一覧を更新してください。")
    static let aiCheckAccess = LocalizedText("服务商拒绝访问，请确认 API Key 有权使用所选模型", "服務商拒絕存取，請確認 API Key 有權使用所選模型", "The provider denied access. Check that your API key can use the selected model.", "アクセスが拒否されました。API キーで選択したモデルを利用できるか確認してください。")
    static let aiCheckBalance = LocalizedText("服务商要求付款，请检查账户余额或订阅", "服務商要求付款，請檢查帳戶餘額或訂閱", "The provider requires payment. Check the account balance or subscription.", "サービスの支払いが必要です。残高または契約を確認してください。")
    static let aiModelRejected = LocalizedText("服务商拒绝了聊天请求。请刷新模型列表，选择支持聊天的模型", "服務商拒絕了聊天請求。請重新整理模型清單，選擇支援聊天的模型", "The provider rejected the chat request. Refresh the list and select a model that supports chat.", "チャット要求が拒否されました。モデル一覧を更新し、チャット対応モデルを選んでください。")
    static let aiUnreadableAnswer = LocalizedText("服务商返回的格式无法读取，请检查是否使用了兼容的聊天接口", "無法讀取服務商回傳的格式，請確認聊天端點是否相容", "The reply format was unreadable. Check that the provider supports chat completions.", "応答の形式を読み取れません。サービスがチャット補完に対応しているか確認してください。")
    static let aiEmptyAnswer = LocalizedText("模型未返回可显示的文字，请尝试其他聊天模型", "模型未回傳可顯示的文字，請嘗試其他聊天模型", "The model returned no text. Try another chat model.", "モデルがテキストを返しませんでした。別のチャットモデルを試してください。")
    static let aiConnectionFailed = LocalizedText("无法连接到 AI 服务，请检查网络和 API 地址后重试", "無法連線到 AI 服務，請檢查網路和 API 網址後重試", "Couldn’t connect to the AI provider. Check your network and API URL, then retry.", "AI サービスに接続できません。接続と API URL を確認して再試行してください。")
    static let aiRateLimit = LocalizedText("请求过多或已达用量上限，请检查额度或稍后重试", "請求過多或已達用量上限，請檢查額度或稍後重試", "The provider limited the request. Check your quota or try again shortly.", "リクエスト数または利用枠の制限に達しました。利用枠を確認するか、少し待って再試行してください。")
    static let aiProviderUnavailable = LocalizedText("AI 服务暂时不可用，请稍后重试", "AI 服務暫時無法使用，請稍後重試", "The AI provider is temporarily unavailable. Try again shortly.", "AI サービスは一時的に利用できません。少し待って再試行してください。")
    static let aiRequestFailed = LocalizedText("AI 服务未能完成请求，请重试", "AI 服務未能完成請求，請重試", "The AI provider couldn’t complete the request. Try again.", "AI サービスが要求を完了できませんでした。再試行してください。")
    static let aiRetry = LocalizedText("重试", "重試", "Retry", "再試行")
    static let clear = LocalizedText("清空搜索", "清除搜尋", "Clear search", "検索を消去")
    static let close = LocalizedText("关闭", "關閉", "Close", "閉じる")
    static let cancel = LocalizedText("取消", "取消", "Cancel", "キャンセル")
    static let all = LocalizedText("全部", "全部", "All", "すべて")
    static let apps = LocalizedText("应用", "App", "Apps", "アプリ")
    static let files = LocalizedText("文件", "檔案", "Files", "ファイル")
    static let searching = LocalizedText("正在搜索…", "正在搜尋…", "Searching…", "検索中…")
    static let suggestions = LocalizedText("建议", "建議", "Suggested", "候補")
    static let results = LocalizedText("搜索结果", "搜尋結果", "Results", "検索結果")
    static let empty = LocalizedText("输入名称开始搜索", "輸入名稱開始搜尋", "Type a name to search", "名前を入力して検索")
    static let noMatches = LocalizedText("没有找到匹配结果", "找不到相符的結果", "No matching results", "一致する項目がありません")
    static let openFailed = LocalizedText("无法打开此项目", "無法開啟此項目", "Couldn’t open this item", "この項目を開けませんでした")
    static let onDevice = LocalizedText("本机搜索", "本機搜尋", "On-device search", "デバイス内検索")
    static let move = LocalizedText("选择", "選取", "Select", "選択")
    static let open = LocalizedText("打开", "開啟", "Open", "開く")
    static let revealInFinder = LocalizedText("访达", "Finder", "Finder", "Finder")
    static let quickLook = LocalizedText("预览", "預覽", "Preview", "プレビュー")
}
