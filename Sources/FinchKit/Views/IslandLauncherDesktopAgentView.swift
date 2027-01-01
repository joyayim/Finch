import AppKit
import SwiftUI

/// A launcher session only: discovery, excerpts, and answers live in this view's state.
struct IslandLauncherDesktopAgentView: View {
    enum Activity: Equatable { case reading, answering }
    private enum Stage: Equatable { case discovery, selection, extraction, review, answering, result }

    let request: FinchDesktopAgent.Request
    let desktop: URL
    let language: ResolvedLanguage
    let accent: Color
    let onOpenSettings: () -> Void
    let onActivity: (Activity?) -> Void

    @State private var stage: Stage = .discovery
    @State private var discovery: FinchDesktopAgent.Discovery?
    @State private var review: FinchDesktopAgent.Review?
    @State private var selected: Set<String> = []
    @State private var filename = ""
    @State private var folder: String?
    @State private var question = ""
    @State private var answer = ""
    @State private var notice: String?
    @State private var partial = false
    @State private var needsSettings = false
    @State private var operation: Task<Void, Never>?

    private typealias Copy = DesktopAgentCopy
    private var trimmedQuestion: String { question.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var isValidQuestion: Bool {
        !trimmedQuestion.isEmpty && trimmedQuestion.utf8.count <= LauncherAIClient.maximumQuestionBytes
    }

    var body: some View {
        Group {
            switch stage {
            case .discovery: progress(Copy.finding(language))
            case .extraction: progress(Copy.reading(language))
            case .selection: selectionPanel
            case .review: reviewPanel
            case .answering, .result: answerPanel
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .foregroundStyle(.white)
        .onAppear {
            question = request.mode == .analyze ? request.question : ""
            filename = request.matching ?? ""
            folder = request.folder
            discover(request)
        }
        .onDisappear { operation?.cancel() }
        .accessibilityIdentifier("desktop-agent-workspace")
    }

    private var selectionPanel: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack {
                heading(Copy.choose(language), icon: "checklist")
                Spacer()
                if let discovery {
                    Text("\(selected.count) / \(FinchDesktopAgent.maximumSelectedSources)")
                        .monospacedDigit().font(.caption2).foregroundStyle(.white.opacity(0.67))
                        .accessibilityLabel(Copy.selected(language) + " \(selected.count)")
                    if !discovery.folders.isEmpty || folder != nil { folderMenu(discovery) }
                }
            }
            HStack {
                TextField(Copy.filename(language), text: $filename)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(refine)
                    .accessibilityIdentifier("desktop-agent-filename")
                button(Copy.filter(language), "line.3.horizontal.decrease", action: refine)
            }
            if let notice { status(notice) }
            if let discovery {
                if !discovery.missingPaths.isEmpty {
                    status(Copy.missing(language) + " " + discovery.missingPaths.joined(separator: " · "))
                }
                if discovery.isPartial { status(Copy.limited(language)) }
                if discovery.sources.isEmpty {
                    Text(Copy.noFiles(language)).font(.caption).foregroundStyle(.white.opacity(0.7))
                    Spacer(minLength: 0)
                } else {
                    ScrollView {
                        LazyVStack(spacing: 3) {
                            ForEach(discovery.sources) { source in sourceRow(source) }
                        }
                    }
                    .scrollIndicators(.hidden)
                    HStack {
                        Text(Copy.namesOnly(language)).font(.caption2).foregroundStyle(.white.opacity(0.65))
                        Spacer(minLength: 6)
                        button(Copy.preview(language), "doc.text.magnifyingglass", action: prepare)
                            .disabled(selected.isEmpty)
                            .accessibilityIdentifier("desktop-agent-preview")
                    }
                }
            } else {
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 4)
    }

    private func folderMenu(_ discovery: FinchDesktopAgent.Discovery) -> some View {
        Menu {
            Button(Copy.allFolders(language)) {
                folder = nil
                refine()
            }
            ForEach(discovery.folders, id: \.self) { path in
                Button { folder = path; refine() } label: { Text(verbatim: path) }
            }
        } label: {
            Label(folder ?? Copy.allFolders(language), systemImage: "folder")
                .lineLimit(1).truncationMode(.head)
                .frame(maxWidth: 195, alignment: .trailing)
        }
        .menuStyle(.borderlessButton)
        .fixedSize(horizontal: true, vertical: false)
        .accessibilityLabel(Copy.folder(language))
    }

    private func sourceRow(_ source: FinchDesktopAgent.Source) -> some View {
        let checked = selected.contains(source.id)
        return Button {
            if checked { selected.remove(source.id) }
            else if selected.count < FinchDesktopAgent.maximumSelectedSources { selected.insert(source.id) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: checked ? "checkmark.square.fill" : "square")
                    .foregroundStyle(checked ? accent : .white.opacity(0.5))
                Text(verbatim: source.relativePath)
                    .lineLimit(1).truncationMode(.middle)
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Text(ByteCountFormatter.string(fromByteCount: source.size, countStyle: .file))
                    .foregroundStyle(.white.opacity(0.55)).font(.caption2)
            }
            .padding(.horizontal, 8).padding(.vertical, 5)
            .background(.white.opacity(checked ? 0.095 : 0.035), in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(checked ? .isSelected : [])
        .disabled(!checked && selected.count >= FinchDesktopAgent.maximumSelectedSources)
        .help(source.relativePath)
    }

    private var reviewPanel: some View {
        let destination = LauncherAIPreferences.providerDestination()
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                heading(Copy.review(language), icon: "doc.text.magnifyingglass")
                Spacer()
                button(Copy.back(language), "chevron.left", action: backToFiles)
            }
            if let notice { status(notice) }
            if let review {
                if review.isPartial { status(Copy.excerptsPartial(language)) }
                ScrollView {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(review.unavailable, id: \.source.id) { item in
                            status(item.source.relativePath + ": " + failure(item.failure))
                        }
                        ForEach(review.excerpts) { excerpt in excerptPreview(excerpt) }
                    }
                }
                .scrollIndicators(.hidden)
                if !review.excerpts.isEmpty {
                    TextField(Copy.question(language), text: $question)
                        .textFieldStyle(.roundedBorder)
                        .accessibilityIdentifier("desktop-agent-question")
                    HStack(spacing: 8) {
                        if let destination {
                            let endpoint = destination.endpoint.baseURL.absoluteString
                            VStack(alignment: .leading, spacing: 1) {
                                Text(destination.endpoint.isLocal ? Copy.localModel(language) : Copy.remoteModel(language))
                                    .foregroundStyle(.white.opacity(0.83))
                                Text(verbatim: "\(endpoint) · \(destination.model)")
                                    .lineLimit(1).truncationMode(.middle)
                                    .foregroundStyle(.white.opacity(0.57))
                                    .help("\(endpoint) · \(destination.model)")
                            }
                            .font(.caption2)
                            Spacer(minLength: 6)
                            if needsSettings {
                                button(Copy.settings(language), "gearshape", action: onOpenSettings)
                            } else {
                                button(Copy.send(language), "paperplane") {
                                    send(review, endpoint: destination.endpoint, model: destination.model)
                                }
                                .disabled(!isValidQuestion)
                                .accessibilityIdentifier("desktop-agent-confirm-send")
                            }
                        } else {
                            Text(Copy.needsProvider(language)).font(.caption2).foregroundStyle(.white.opacity(0.7))
                            Spacer(minLength: 6)
                            button(Copy.settings(language), "gearshape", action: onOpenSettings)
                        }
                    }
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func excerptPreview(_ excerpt: FinchDesktopAgent.Excerpt) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(verbatim: "[\(excerpt.id)] \(excerpt.source.relativePath)")
                .font(.system(size: 11, weight: .semibold)).foregroundStyle(accent)
                .fixedSize(horizontal: false, vertical: true)
            ForEach(Array(excerpt.sections.enumerated()), id: \.offset) { _, section in
                Text(verbatim: section.location).font(.caption2).foregroundStyle(.white.opacity(0.65))
                Text(verbatim: section.text)
                    .font(.system(size: 11)).foregroundStyle(.white.opacity(0.88))
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if excerpt.isTruncated {
                Text(Copy.truncated(language)).font(.caption2).foregroundStyle(.orange)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(7)
        .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 7))
    }

    private var answerPanel: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                heading(stage == .answering ? Copy.answering(language) :
                    (partial ? Copy.partialAnswer(language) : Copy.answer(language)), icon: "sparkles")
                Spacer()
                if stage == .answering {
                    button(Copy.stop(language), "stop.fill", action: stopAnswer)
                } else {
                    button(Copy.review(language), "doc.text") { stage = .review }
                    if !answer.isEmpty {
                        button(Copy.copy(language), "doc.on.doc") {
                            NSPasteboard.general.clearContents()
                            NSPasteboard.general.setString(answer, forType: .string)
                        }
                    }
                }
            }
            if let review {
                Text(verbatim: review.excerpts.map { "[\($0.id)] \($0.source.relativePath)" }.joined(separator: " · "))
                    .font(.caption2).foregroundStyle(.white.opacity(0.65))
                    .lineLimit(2).truncationMode(.tail)
            }
            if let notice { status(notice) }
            ScrollViewReader { proxy in
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        Text(verbatim: answer)
                            .font(.system(size: 14)).lineSpacing(3)
                            .textSelection(.enabled)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        Color.clear.frame(height: 1).id("desktop-answer-end").accessibilityHidden(true)
                    }
                }
                .onChange(of: answer) { _, _ in
                    if stage == .answering { proxy.scrollTo("desktop-answer-end", anchor: .bottom) }
                }
            }
        }
        .padding(.horizontal, 4)
    }

    private func heading(_ title: String, icon: String) -> some View {
        Label(title, systemImage: icon)
            .font(.system(size: 11, weight: .semibold))
            .foregroundStyle(accent)
            .accessibilityAddTraits(.isHeader)
    }

    private func status(_ text: String) -> some View {
        Text(verbatim: text).font(.caption2).foregroundStyle(.orange)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progress(_ text: String) -> some View {
        VStack(spacing: 7) {
            ProgressView().controlSize(.small)
            Text(text).font(.caption)
        }
        .foregroundStyle(.white.opacity(0.8))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func button(_ title: String, _ icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) { Label(title, systemImage: icon).font(.system(size: 11, weight: .semibold)) }
            .buttonStyle(.bordered)
            .tint(accent)
            .controlSize(.small)
    }

    private func refine() {
        discover(request.refined(folder: folder, matching: filename))
    }

    private func discover(_ requested: FinchDesktopAgent.Request) {
        operation?.cancel()
        stage = .discovery
        notice = nil
        discovery = nil
        review = nil
        selected.removeAll()
        onActivity(.reading)
        operation = Task { @MainActor in
            do {
                let result = try await FinchDesktopAgent.discover(requested, desktop: desktop)
                guard !Task.isCancelled else { return }
                discovery = result
            } catch {
                guard !Task.isCancelled else { return }
                notice = failure(error as? FinchDesktopFileAccess.Failure)
            }
            stage = .selection
            onActivity(nil)
        }
    }

    private func prepare() {
        guard stage == .selection, let discovery, !selected.isEmpty else { return }
        let files = discovery.sources.filter { selected.contains($0.id) }
        stage = .extraction
        notice = nil
        needsSettings = false
        onActivity(.reading)
        operation = Task { @MainActor in
            do {
                let result = try await FinchDesktopAgent.prepare(files, from: discovery, desktop: desktop)
                guard !Task.isCancelled else { return }
                review = result
                stage = .review
            } catch {
                guard !Task.isCancelled else { return }
                notice = failure(error as? FinchDesktopFileAccess.Failure)
                stage = .selection
            }
            onActivity(nil)
        }
    }

    private func backToFiles() {
        review = nil
        notice = nil
        answer = ""
        stage = .selection
    }

    private func send(
        _ review: FinchDesktopAgent.Review, endpoint: LauncherAIClient.Endpoint, model: String
    ) {
        guard stage == .review, !review.excerpts.isEmpty, isValidQuestion else { return }
        let configuration: LauncherAIClient.Configuration
        do {
            configuration = try LauncherAIPreferences.configuration()
        } catch {
            notice = Copy.needsProvider(language)
            needsSettings = true
            return
        }
        guard configuration.endpoint == endpoint, configuration.model == model else {
            // A click only approves the destination that was shown in the review.
            notice = Copy.providerChanged(language)
            return
        }
        let question = trimmedQuestion
        let sources = review.excerpts.map { excerpt in
            LauncherAIClient.DesktopSource(
                id: excerpt.id, path: excerpt.source.relativePath,
                sections: excerpt.sections.map { .init(location: $0.location, text: $0.text) },
                isTruncated: excerpt.isTruncated
            )
        }
        stage = .answering
        answer = ""
        notice = nil
        partial = false
        onActivity(.answering)
        operation = Task { @MainActor in
            do {
                let response = try await LauncherAIClient.streamAnswer(
                    question, configuration: configuration, localContext: .desktopWorkspace(sources: sources)
                ) { text in
                    guard !Task.isCancelled, stage == .answering else { return }
                    answer = text
                }
                guard !Task.isCancelled, stage == .answering else { return }
                answer = response
            } catch {
                guard !Task.isCancelled, stage == .answering else { return }
                partial = !answer.isEmpty
                if !partial { notice = Copy.modelFailed(language) }
            }
            stage = .result
            onActivity(nil)
        }
    }

    private func stopAnswer() {
        operation?.cancel()
        partial = !answer.isEmpty
        stage = partial ? .result : .review
        onActivity(nil)
    }

    private func failure(_ failure: FinchDesktopFileAccess.Failure?) -> String {
        switch failure {
        case .accessDenied: Copy.permission(language)
        case .changed: Copy.changed(language)
        case .tooLarge: Copy.tooLarge(language)
        case .empty: Copy.empty(language)
        default: Copy.unreadable(language)
        }
    }
}

enum DesktopAgentCopy {
    static let title = LocalizedText("桌面 Agent", "桌面 Agent", "Desktop Agent", "デスクトップ Agent")
    static let tab = LocalizedText("桌面", "桌面", "Desktop", "デスクトップ")
    static let placeholder = LocalizedText("问桌面资料，或留空浏览", "詢問桌面資料，或留空瀏覽",
        "Ask about Desktop files, or leave blank to browse", "デスクトップの資料について質問、または空欄で一覧表示")
    static let intro = LocalizedText("在这台 Mac 上查找桌面文件。选好资料后，可先预览摘录再交给 AI。",
        "在這部 Mac 上尋找桌面檔案。選好資料後，可先預覽摘錄再交給 AI。",
        "Find Desktop documents on this Mac. Choose sources and review the excerpts before sharing them with AI.",
        "この Mac のデスクトップで資料を探し、AI に渡す前に抜粋を確認できます。")
    static let scopedHelp = LocalizedText("用桌面 Agent 浏览或分析桌面资料。", "用桌面 Agent 瀏覽或分析桌面資料。",
        "Use Desktop Agent to browse or analyze Desktop documents.", "デスクトップ Agent で資料を閲覧・分析できます。")
    static let find = LocalizedText("查找桌面资料", "尋找桌面資料", "Find Desktop files", "デスクトップの資料を探す")
    static let finding = LocalizedText("正在本机查找文件…", "正在裝置上尋找檔案…", "Finding files on this Mac…", "この Mac で資料を検索中…")
    static let reading = LocalizedText("正在本机提取选中的资料…", "正在裝置上擷取選取的資料…",
        "Extracting selected excerpts on this Mac…", "この Mac で選択した資料を抽出中…")
    static let choose = LocalizedText("选择资料", "選擇資料", "Choose sources", "資料を選択")
    static let selected = LocalizedText("已选择", "已選取", "Selected", "選択済み")
    static let filename = LocalizedText("按文件名或相对路径筛选", "按檔名或相對路徑篩選", "Filter by name or relative path", "名前や相対パスで絞り込む")
    static let filter = LocalizedText("筛选", "篩選", "Filter", "絞り込む")
    static let allFolders = LocalizedText("整个桌面", "整個桌面", "All Desktop folders", "デスクトップ全体")
    static let folder = LocalizedText("选择搜索文件夹", "選擇搜尋資料夾", "Choose search folder", "検索するフォルダを選択")
    static let noFiles = LocalizedText("没有找到支持的文档。试试缩短文件名筛选，或选择其他文件夹。",
        "沒有找到支援的文件。試試縮短檔名篩選，或選擇其他資料夾。",
        "No supported documents found. Try a shorter name filter or another folder.",
        "対応する資料が見つかりません。絞り込みを短くするか、別のフォルダを選んでください。")
    static let missing = LocalizedText("未找到指定资料：", "找不到指定資料：", "Requested sources not found:", "指定の資料が見つかりません：")
    static let limited = LocalizedText("只显示部分结果。可按名称或文件夹缩小范围。",
        "只顯示部分結果。可按名稱或資料夾縮小範圍。",
        "Showing partial results. Narrow the search by name or folder.", "一部のみ表示しています。名前やフォルダで絞り込んでください。")
    static let namesOnly = LocalizedText("此步只读取文件列表", "此步只讀取檔案清單", "Only file listings have been read", "ファイル一覧のみ読み込み済み")
    static let preview = LocalizedText("预览摘录", "預覽摘錄", "Preview excerpts", "抜粋を確認")
    static let review = LocalizedText("核对来源与摘录", "核對來源與摘錄", "Review sources", "出典と抜粋を確認")
    static let back = LocalizedText("回到文件", "回到檔案", "Back to files", "ファイルへ戻る")
    static let excerptsPartial = LocalizedText("部分资料无法读取，或摘录不完整。", "部分資料無法讀取，或摘錄不完整。",
        "Some sources could not be read or have incomplete excerpts.", "一部の資料が読めないか、抜粋が不完全です。")
    static let truncated = LocalizedText("此处只显示部分原文", "此處只顯示部分原文", "Excerpt was shortened", "抜粋は一部のみです")
    static let question = LocalizedText("想问这些资料什么？", "想問這些資料什麼？", "What would you like to ask about these sources?", "資料について何を質問しますか？")
    static let localModel = LocalizedText("问题和上方摘录将交给本机模型", "問題和上方摘錄將交給本機模型",
        "Your question and the excerpts above go to the local model", "質問と上の抜粋はローカルモデルへ渡されます")
    static let remoteModel = LocalizedText("问题和上方摘录将发送给此服务", "問題和上方摘錄將傳送給此服務",
        "Your question and the excerpts above go to this provider", "質問と上の抜粋はこのサービスに送信されます")
    static let send = LocalizedText("确认并分析", "確認並分析", "Confirm & analyze", "確認して分析")
    static let needsProvider = LocalizedText("请检查启动器 AI 的服务、模型和凭据。", "請檢查啟動器 AI 的服務、模型和憑證。",
        "Check the provider, model, and credentials in Search & Launch AI settings.", "起動検索 AI のサービス、モデル、認証情報を確認してください。")
    static let providerChanged = LocalizedText("服务或模型已变更。请核对当前目标后再确认。",
        "服務或模型已變更。請核對目前目標後再確認。",
        "The provider or model changed. Review the current destination before confirming.", "サービスまたはモデルが変わりました。送信先をもう一度確認してください。")
    static let settings = LocalizedText("AI 设置", "AI 設定", "AI settings", "AI 設定")
    static let answering = LocalizedText("正在根据资料回答…", "正在根據資料回答…", "Answering from your sources…", "資料に基づいて回答中…")
    static let answer = LocalizedText("资料分析", "資料分析", "Source-based answer", "資料に基づく回答")
    static let partialAnswer = LocalizedText("部分回答", "部分回答", "Partial answer", "途中の回答")
    static let stop = LocalizedText("停止", "停止", "Stop", "停止")
    static let copy = LocalizedText("复制", "複製", "Copy", "コピー")
    static let modelFailed = LocalizedText("模型没有返回回答。可以返回核对来源后重试。", "模型沒有傳回答案。可返回核對來源後重試。",
        "The model didn’t return an answer. Review the sources to try again.", "モデルから回答がありませんでした。出典を確認して再試行できます。")
    static let privateSession = LocalizedText("桌面任务不写入历史", "桌面任務不寫入歷史", "Desktop tasks aren’t saved to history", "デスクトップのタスクは履歴に保存されません")
    static let permission = LocalizedText("无法访问桌面。请检查 macOS「隐私与安全性 → 文件与文件夹」。",
        "無法存取桌面。請檢查 macOS「隱私權與安全性 → 檔案和檔案夾」。",
        "Desktop access was denied. Check macOS Privacy & Security → Files and Folders.",
        "デスクトップへのアクセスが拒否されました。macOS の「プライバシーとセキュリティ → ファイルとフォルダ」を確認してください。")
    static let changed = LocalizedText("文件已变化，请重新查找。", "檔案已變更，請重新搜尋。",
        "The file changed. Search again.", "ファイルが変更されました。再検索してください。")
    static let tooLarge = LocalizedText("文件超过读取限制。", "檔案超過讀取限制。", "The file exceeds the read limit.", "ファイルが読み込み上限を超えています。")
    static let empty = LocalizedText("没有可提取的文字。", "沒有可擷取的文字。", "No extractable text was found.", "抽出できるテキストがありません。")
    static let unreadable = LocalizedText("无法读取。请确认路径和文件格式。", "無法讀取。請確認路徑和檔案格式。",
        "Couldn’t read this item. Check its path and format.", "読み取れません。パスとファイル形式を確認してください。")
}
