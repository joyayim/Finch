import AppKit
import SwiftUI
import UniformTypeIdentifiers

// Text shared by the Agent entry point and the observability window.
enum AgentObservabilityCopy {
    static let workbenchTitle = LocalizedText("Agent 工作台", "Agent 工作台", "Agent Workbench", "Agent ワークベンチ")
    static let traces = LocalizedText("追踪", "追蹤", "Traces", "トレース")
    static let active = LocalizedText("订阅有效", "訂閱有效", "Subscription active", "サブスクリプション有効")
    static let development = LocalizedText("本机开发授权", "本機開發授權", "Development access", "開発用アクセス")
    static let subscriptionRequired = LocalizedText("需要有效订阅", "需要有效訂閱", "Active subscription required", "有効なサブスクリプションが必要です")
    static let subscription = LocalizedText("订阅与隐私", "訂閱與隱私", "Subscription & Privacy", "サブスクリプションとプライバシー")
    static let judgeStep = LocalizedText("步骤诊断", "步驟診斷", "Step Diagnosis", "ステップ診断")
    static let reviewFlag = LocalizedText("复核低分步骤", "複核低分步驟", "Review Flagged Step", "低スコアのステップを確認")
}

private enum ObservabilityPage: String, CaseIterable, Identifiable {
    case live, overview, traces, scores, sessions, prompts, datasets, evaluations, access

    var id: Self { self }
    var requiresSubscription: Bool { self != .live && self != .access }

    var icon: String {
        switch self {
        case .live: "waveform.path"
        case .overview: "chart.bar.xaxis"
        case .traces: "point.3.connected.trianglepath.dotted"
        case .scores: "star.bubble"
        case .sessions: "rectangle.stack"
        case .prompts: "text.quote"
        case .datasets: "tablecells"
        case .evaluations: "checkmark.seal"
        case .access: "lock.shield"
        }
    }

    func title(_ lang: ResolvedLanguage) -> String {
        switch self {
        case .live: LocalizedText("本机活动", "本機活動", "Local Activity", "ローカル活動")(lang)
        case .overview: LocalizedText("概览", "概覽", "Overview", "概要")(lang)
        case .traces: AgentObservabilityCopy.traces(lang)
        case .scores: LocalizedText("评分", "評分", "Scores", "スコア")(lang)
        case .sessions: LocalizedText("会话", "工作階段", "Sessions", "セッション")(lang)
        case .prompts: LocalizedText("提示词", "提示詞", "Prompts", "プロンプト")(lang)
        case .datasets: LocalizedText("数据集", "資料集", "Datasets", "データセット")(lang)
        case .evaluations: LocalizedText("评估", "評估", "Evaluations", "評価")(lang)
        case .access: AgentObservabilityCopy.subscription(lang)
        }
    }

    func toolbarTitle(_ lang: ResolvedLanguage) -> String {
        switch self {
        case .live: LocalizedText("实时", "即時", "Live", "ライブ")(lang)
        case .access: LocalizedText("订阅", "訂閱", "Access", "利用権限")(lang)
        default: title(lang)
        }
    }

    func summary(_ lang: ResolvedLanguage) -> String {
        switch self {
        case .live:
            LocalizedText("查看这台 Mac 上 Agent 的当前任务和近期活动。", "查看這部 Mac 上 Agent 的目前任務與近期活動。", "See current tasks and recent Agent activity on this Mac.", "この Mac の Agent の現在のタスクと最近の活動を確認します。")(lang)
        case .overview:
            LocalizedText("查看追踪活动、延迟和用量。", "檢視追蹤活動、延遲與用量。", "See trace activity, latency, and usage.", "トレースの活動、遅延、使用量を確認します。")(lang)
        case .traces:
            LocalizedText("检查 Agent 运行、模型调用和工具步骤。", "檢查 Agent 執行、模型呼叫與工具步驟。", "Inspect agent runs, model calls, and tool steps.", "Agent 実行、モデル呼び出し、ツールの手順を調べます。")(lang)
        case .scores:
            LocalizedText("查看运行评分，诊断步骤并记录人工反馈。", "檢視執行評分、診斷步驟並記錄人工回饋。", "Review run scores, diagnose steps, and record human feedback.", "実行スコアを確認し、ステップを診断してフィードバックを記録します。")(lang)
        case .sessions:
            LocalizedText("按 Agent 会话回顾多次运行。", "依 Agent 工作階段回顧多次執行。", "Review runs grouped by agent session.", "実行を Agent セッションごとに確認します。")(lang)
        case .prompts:
            LocalizedText("管理提示词模板与版本。", "管理提示詞範本與版本。", "Keep a history of prompt templates and versions.", "プロンプトのテンプレートとバージョンを管理します。")(lang)
        case .datasets:
            LocalizedText("收集可重复使用的输入与预期输出。", "收集可重複使用的輸入與預期輸出。", "Collect reusable inputs and expected outputs.", "再利用できる入力と期待出力を集めます。")(lang)
        case .evaluations:
            LocalizedText("审阅数据集运行结果并记录评分。", "檢閱資料集執行結果並記錄評分。", "Review dataset runs and record scores.", "データセットの実行結果を確認して採点します。")(lang)
        case .access:
            LocalizedText("查看此 Mac 的访问权限和数据采集设置。", "檢視此 Mac 的存取權限與資料收集設定。", "Manage access and data capture on this Mac.", "この Mac のアクセスとデータ収集を管理します。")(lang)
        }
    }
}

struct AgentObservabilityView: View {
    @Bindable var appState: AppState
    let navigation: AgentWorkbenchNavigation
    var titlebarInset: CGFloat = 30
    @State private var page: ObservabilityPage = .scores
    @State private var hoveredPage: ObservabilityPage?
    @State private var focusTraceID: UUID?
    @State private var focusObservationID: UUID?
    @State private var navigationID: UUID?

    private var lang: ResolvedLanguage { appState.resolvedLanguage }
    private var service: AgentObservabilityService { appState.agentObservability }
    private var hasAccess: Bool { appState.agentSubscription.hasAgentObservability }
    private var visiblePage: ObservabilityPage { !page.requiresSubscription || hasAccess ? page : .live }

    var body: some View {
        VStack(spacing: 0) {
            preferencesToolbar
            if visiblePage != .access { pageHeader }
            if visiblePage.requiresSubscription {
                if let warning = service.storageWarning {
                    storageWarningBanner(warning)
                    Divider()
                }
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background(Color(nsColor: .windowBackgroundColor))
        .ignoresSafeArea(edges: titlebarInset > 0 ? .top : [])
        .onChange(of: hasAccess) {
            if !hasAccess, page.requiresSubscription { page = .live }
            hoveredPage = nil
            focusTraceID = nil
            focusObservationID = nil
        }
        .onChange(of: navigation.focus, initial: true) { _, focus in
            guard let focus, hasAccess else { return }
            navigationID = focus.id
            focusTraceID = focus.traceID
            focusObservationID = focus.observationID
            page = .traces
        }
    }

    private var preferencesToolbar: some View {
        VStack(spacing: 0) {
            Color.clear.frame(height: titlebarInset)
            HStack(spacing: 4) {
                ForEach(ObservabilityPage.allCases) { item in
                    toolbarButton(item)
                }
            }
            .padding(.horizontal, 14)
            .padding(.top, 2)
            .padding(.bottom, 10)
            .frame(maxWidth: .infinity)
        }
        .background(
            Color(nsColor: .controlBackgroundColor).opacity(0.65)
                .background(.ultraThinMaterial)
        )
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color(nsColor: .separatorColor))
                .frame(height: 1)
        }
    }

    private func toolbarButton(_ item: ObservabilityPage) -> some View {
        let selected = visiblePage == item
        let requiresAccess = item.requiresSubscription && !hasAccess
        let tile = RoundedRectangle(cornerRadius: 8, style: .continuous)
        return Button {
            if item == .traces {
                focusTraceID = nil
                focusObservationID = nil
            }
            page = requiresAccess ? .access : item
        } label: {
            VStack(spacing: 4) {
                Image(systemName: item.icon)
                    .font(.system(size: 19, weight: selected ? .semibold : .regular))
                    .symbolRenderingMode(.hierarchical)
                    .frame(height: 22)
                Text(item.toolbarTitle(lang))
                    .font(.system(size: 11, weight: selected ? .medium : .regular))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            .foregroundStyle(selected ? Color.accentColor : Color.secondary)
            .frame(width: 61, height: 50)
            .background {
                tile
                    .fill(
                        selected ? Color(nsColor: .controlBackgroundColor)
                            : (hoveredPage == item ? Color.primary.opacity(0.05) : Color.clear)
                    )
                    .shadow(color: selected ? .black.opacity(0.08) : .clear, radius: 2, x: 0, y: 1)
            }
            .overlay {
                tile.strokeBorder(
                    selected ? Color(nsColor: .separatorColor).opacity(0.85) : Color.clear,
                    lineWidth: 0.75
                )
            }
            .contentShape(tile)
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            hoveredPage = hovering ? item : (hoveredPage == item ? nil : hoveredPage)
        }
        .help(requiresAccess ? "\(item.title(lang)) · \(AgentObservabilityCopy.subscriptionRequired(lang))" : item.title(lang))
        .accessibilityLabel(item.title(lang))
        .accessibilityHint(requiresAccess ? AgentObservabilityCopy.subscriptionRequired(lang) : "")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private var pageHeader: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(visiblePage.title(lang))
                        .font(.headline)
                        .accessibilityAddTraits(.isHeader)
                    Text(visiblePage.summary(lang))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                if visiblePage == .live {
                    Button {
                        appState.aiAgents.refreshLocalAIProcesses()
                    } label: {
                        Label(L10n.settingsRefreshNow(lang), systemImage: "arrow.clockwise")
                    }
                } else if hasAccess {
                    Button {
                        page = .access
                    } label: {
                        Label(
                            appState.agentSubscription.isDevelopmentAccess
                                ? AgentObservabilityCopy.development(lang) : AgentObservabilityCopy.active(lang),
                            systemImage: "checkmark.circle.fill"
                        )
                            .font(.caption.weight(.medium))
                            .foregroundStyle(Color.green)
                    }
                    .buttonStyle(.plain)
                    .help(AgentObservabilityCopy.subscription(lang))
                }
            }
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
            Divider()
        }
    }

    private func storageWarningBanner(_ warning: AgentObservabilityStorageWarning) -> some View {
        let text: LocalizedText
        switch warning {
        case .unreadableSnapshot:
            text = LocalizedText(
                "Finch 无法读取本机的追踪存储。原有文件已保留，新记录不会保存。",
                "Finch 無法讀取本機的追蹤儲存。原有檔案已保留，新記錄不會儲存。",
                "Finch couldn't read its local trace store. The existing file is intact; new records won't be saved.",
                "Finch のローカルトレースファイルを読み込めませんでした。既存のファイルは保持されますが、新しい記録は保存されません。"
            )
        case .writeFailed:
            text = LocalizedText(
                "Finch 无法保存最近的更改。关闭 Finch 后，尚未保存的记录可能会丢失。",
                "Finch 無法儲存最近的變更。結束 Finch 後，尚未儲存的記錄可能會遺失。",
                "Finch couldn't save recent changes. Unsaved records may be lost when Finch closes.",
                "Finch は最近の変更を保存できませんでした。終了時に未保存の記録が失われる可能性があります。"
            )
        }
        return Label(text(lang), systemImage: "exclamationmark.triangle.fill")
            .font(.caption)
            .foregroundStyle(.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 7)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.orange.opacity(0.12))
    }

    @ViewBuilder
    private var content: some View {
        switch visiblePage {
        case .live:
            AgentLiveActivityView(bridge: appState.aiAgents, observability: appState.agentObservability, language: lang)
        case .overview:
            AgentObservabilityOverviewView(traces: service.traces, language: lang, open: openTrace)
        case .traces:
            AgentObservabilityTracesView(
                service: service,
                language: lang,
                focusTraceID: focusTraceID,
                hookPort: appState.aiAgents.listeningPort,
                focusObservationID: focusObservationID
            )
            .id(navigationID)
        case .scores:
            AgentObservabilityScoresView(service: service, language: lang, open: openTrace, openStep: openStep)
        case .sessions:
            AgentObservabilitySessionsView(traces: service.traces, language: lang, open: openTrace)
        case .prompts:
            AgentObservabilityStudioView(service: service, language: lang, section: .prompts)
        case .datasets:
            AgentObservabilityStudioView(service: service, language: lang, section: .datasets)
        case .evaluations:
            AgentObservabilityStudioView(service: service, language: lang, section: .evaluations)
        case .access:
            AgentObservabilityAccessView(appState: appState)
        }
    }

    private func openTrace(_ trace: AgentTrace) {
        focusTraceID = trace.id
        focusObservationID = nil
        page = .traces
    }

    private func openStep(_ trace: AgentTrace, _ observation: AgentObservation) {
        focusTraceID = trace.id
        focusObservationID = observation.id
        page = .traces
    }
}

private struct AgentObservabilityAccessView: View {
    @Bindable var appState: AppState
    @State private var showingRemoval = false
    @State private var errorMessage: String?
    @State private var copiedInstallationID = false

    private var lang: ResolvedLanguage { appState.resolvedLanguage }
    private var subscription: AgentSubscriptionService { appState.agentSubscription }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 18) {
                    if subscription.hasAgentObservability {
                        header
                    } else {
                        lockedSummary
                    }
                    if subscription.status != .unavailable {
                        receiptActions
                    }
                    if subscription.hasAgentObservability {
                        captureSettings
                    }
                }
                .frame(maxWidth: 580)
                .padding(.horizontal, 28)
                .padding(.top, 24)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity)
            }
            socialLinks
                .padding(.horizontal, 20)
                .padding(.top, 12)
                .padding(.bottom, 20)
        }
        .alert(
            LocalizedText("无法管理订阅", "無法管理訂閱", "Couldn't manage the subscription", "サブスクリプションを管理できませんでした")(lang),
            isPresented: Binding(get: { errorMessage != nil }, set: { if !$0 { errorMessage = nil } })
        ) {
            Button(LocalizedText("好", "好", "OK", "OK")(lang), role: .cancel) {}
        } message: {
            Text(errorMessage ?? "")
        }
        .confirmationDialog(
            LocalizedText("移除此 Mac 的订阅凭证？", "移除此 Mac 的訂閱憑證？", "Remove this Mac's subscription receipt?", "この Mac のサブスクリプション証明書を削除しますか？")(lang),
            isPresented: $showingRemoval,
            titleVisibility: .visible
        ) {
            Button(LocalizedText("移除凭证", "移除憑證", "Remove Receipt", "証明書を削除")(lang), role: .destructive) {
                do { try subscription.removeReceipt() } catch { show(error) }
            }
        }
    }

    private var lockedSummary: some View {
        VStack(alignment: .leading, spacing: 15) {
            header
            Divider()
            HStack(alignment: .top, spacing: 12) {
                lockedFeature(
                    icon: "point.3.connected.trianglepath.dotted",
                    title: LocalizedText("追踪与调试", "追蹤與除錯", "Trace & debug", "トレースとデバッグ")(lang)
                )
                lockedFeature(
                    icon: "chart.bar.xaxis",
                    title: LocalizedText("延迟与用量", "延遲與用量", "Latency & usage", "遅延と使用量")(lang)
                )
                lockedFeature(
                    icon: "checkmark.seal",
                    title: LocalizedText("提示词与评估", "提示詞與評估", "Prompts & evaluations", "プロンプトと評価")(lang)
                )
            }
        }
        .padding(19)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10).strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.75)
                .allowsHitTesting(false)
        }
    }

    private func lockedFeature(icon: String, title: String) -> some View {
        VStack(spacing: 7) {
            Image(systemName: icon)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text(title).font(.caption.weight(.semibold))
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var header: some View {
        VStack(spacing: 9) {
            Image(systemName: subscription.hasAgentObservability ? "checkmark.shield.fill" : "lock.shield.fill")
                .font(.system(size: 32, weight: .medium))
                .foregroundStyle(Color.accentColor)
                .accessibilityHidden(true)
            Text(subscriptionHeading)
                .font(.system(size: 20, weight: .semibold))
                .accessibilityAddTraits(.isHeader)
            Text(subscriptionDescription)
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .frame(maxWidth: 480)
                .fixedSize(horizontal: false, vertical: true)
            if let expiry = subscription.accessExpiresAt {
                HStack(spacing: 6) {
                    Image(systemName: "calendar")
                    Text(LocalizedText("有效期至", "有效期限至", "Valid until", "有効期限")(lang))
                    Text(expiry, format: .dateTime.year().month(.twoDigits).day(.twoDigits).hour().minute().locale(lang.locale))
                        .monospacedDigit()
                }
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Color.primary.opacity(0.045), in: Capsule())
            }
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }

    private var subscriptionHeading: String {
        switch subscription.status {
        case .active:
            subscription.isDevelopmentAccess ? AgentObservabilityCopy.development(lang) : AgentObservabilityCopy.active(lang)
        case .expired: LocalizedText("订阅凭证已到期", "訂閱憑證已到期", "Subscription receipt expired", "サブスクリプション証明書の期限切れ")(lang)
        case .inactive, .unavailable: AgentObservabilityCopy.workbenchTitle(lang)
        }
    }

    private var subscriptionDescription: String {
        switch subscription.status {
        case .active:
            subscription.isDevelopmentAccess
                ? LocalizedText("此 Mac 已获开发测试授权，可使用追踪、调试和评估。", "此 Mac 已獲開發測試授權，可使用追蹤、除錯與評估。", "This Mac has development access to tracing, debugging, and evaluations.", "この Mac では開発テスト用にトレース、デバッグ、評価を使用できます。")(lang)
                : LocalizedText("此 Mac 已开通追踪、调试和评估。", "此 Mac 已開通追蹤、除錯與評估。", "This Mac has access to tracing, debugging, and evaluations.", "この Mac でトレース、デバッグ、評価を使用できます。")(lang)
        case .expired:
            LocalizedText("导入新凭证以恢复追踪和历史记录访问。", "匯入新憑證以恢復追蹤和歷史記錄存取。", "Import a new receipt to resume tracing and regain access to your history.", "新しい証明書を読み込むと、トレースを再開して履歴を閲覧できます。")(lang)
        case .inactive:
            LocalizedText("追踪、调试和评估需要有效订阅。已有订阅时，导入为此 Mac 签发的凭证。", "追蹤、除錯與評估需要有效訂閱。已有訂閱時，匯入為此 Mac 簽發的憑證。", "Tracing, debugging, and evaluations require an active subscription. If you already subscribe, import the receipt issued for this Mac.", "トレース、デバッグ、評価には有効なサブスクリプションが必要です。この Mac 用の証明書を読み込んでください。")(lang)
        case .unavailable:
            LocalizedText("此版本尚未配置 Agent 订阅。订阅开通后即可使用追踪、调试和评估。", "此版本尚未設定 Agent 訂閱。訂閱開通後即可使用追蹤、除錯與評估。", "Agent subscriptions aren't configured in this build. Tracing, debugging, and evaluations require an active subscription.", "このビルドでは Agent サブスクリプションが設定されていません。トレース、デバッグ、評価には有効なサブスクリプションが必要です。")(lang)
        }
    }

    private var receiptActions: some View {
        VStack(spacing: 10) {
            Text(LocalizedText("安装 ID", "安裝 ID", "Installation ID", "インストール ID")(lang))
                .font(.subheadline.weight(.semibold))
            Text(subscription.installationID)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .textSelection(.enabled)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 9) { receiptButtons }
                VStack(spacing: 9) { receiptButtons }
            }
            .controlSize(.small)
        }
        .frame(maxWidth: .infinity)
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    @ViewBuilder
    private var receiptButtons: some View {
        Button(LocalizedText("导入凭证…", "匯入憑證…", "Import Receipt…", "証明書を読み込む…")(lang), action: importReceipt)
        Button {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(subscription.installationID, forType: .string)
            copiedInstallationID = true
        } label: {
            Text(copiedInstallationID
                ? LocalizedText("已复制", "已複製", "Copied", "コピー済み")(lang)
                : LocalizedText("复制安装 ID", "複製安裝 ID", "Copy Installation ID", "インストール ID をコピー")(lang))
        }
        if subscription.accessExpiresAt != nil {
            Button(LocalizedText("移除凭证…", "移除憑證…", "Remove Receipt…", "証明書を削除…")(lang), role: .destructive) {
                showingRemoval = true
            }
        }
    }

    private var captureSettings: some View {
        VStack(alignment: .leading, spacing: 7) {
            Toggle(isOn: $appState.agentTracePayloadCaptureEnabled) {
                Text(LocalizedText("保留追踪输入与输出", "保留追蹤輸入與輸出", "Keep trace inputs and outputs", "トレースの入出力を保存")(lang))
                    .font(.subheadline.weight(.semibold))
            }
            Text(LocalizedText(
                "默认只保留结构化追踪信息。启用后，Agent 提供的输入、输出或错误正文可能含有敏感信息，将保存在此 Mac。关闭只影响后续追踪。",
                "預設只保留結構化追蹤資訊。啟用後，Agent 提供的輸入、輸出或錯誤內文可能含有敏感資訊，將儲存在此 Mac。關閉只影響後續追蹤。",
                "Finch keeps structured trace details by default. When enabled, input, output, or error text from agents may contain sensitive data and will be stored on this Mac. Turning this off applies to new observations.",
                "既定では構造化されたトレース情報のみ保存します。有効にすると、機密情報を含む可能性のある Agent の入出力やエラー本文をこの Mac に保存します。無効化は新規観測に反映されます。"
            )(lang))
            .font(.caption)
            .foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 12))
    }

    private var socialLinks: some View {
        HStack(spacing: 10) {
            followBadge(
                mark: "𝕏",
                account: "@imjoyayim",
                destination: "https://x.com/imjoyayim",
                foreground: Color(hex: "#16181C"),
                background: Color(hex: "#F4F4F5")
            )
            followBadge(
                mark: "小红书",
                account: "@Joya乔亚言",
                destination: "https://xhslink.com/o/7MCxjIFIQDg",
                foreground: .white,
                background: Color(hex: "#D3133F")
            )
        }
        .frame(maxWidth: .infinity)
    }

    private func followBadge(
        mark: String,
        account: String,
        destination: String,
        foreground: Color,
        background: Color
    ) -> some View {
        let title = "\(LocalizedText("关注", "關注", "Follow", "フォロー")(lang)) \(account)"
        return Button {
            if let url = URL(string: destination) {
                NSWorkspace.shared.open(url)
            }
        } label: {
            HStack(spacing: 6) {
                Text(mark)
                    .font(.system(size: mark == "𝕏" ? 15 : 10, weight: .bold))
                    .accessibilityHidden(true)
                Text(title)
                    .font(.system(size: 11, weight: .semibold))
            }
            .foregroundStyle(foreground)
            .padding(.horizontal, 9)
            .frame(height: 25)
            .background(background, in: RoundedRectangle(cornerRadius: 4))
            .overlay {
                RoundedRectangle(cornerRadius: 4)
                    .strokeBorder(Color.black.opacity(0.07), lineWidth: 0.5)
            }
            .contentShape(RoundedRectangle(cornerRadius: 4))
        }
        .buttonStyle(.plain)
        .help("\(mark) · \(title)")
        .accessibilityLabel("\(mark) · \(title)")
    }

    private func importReceipt() {
        Task { @MainActor in
            let panel = NSOpenPanel()
            panel.allowedContentTypes = [.json]
            panel.canChooseDirectories = false
            panel.allowsMultipleSelection = false
            guard await panel.begin() == .OK, let url = panel.url else { return }
            do {
                let sizes = try url.resourceValues(forKeys: [.fileSizeKey, .isRegularFileKey])
                guard sizes.isRegularFile == true,
                      let count = sizes.fileSize, count <= AgentSubscriptionService.maximumReceiptSize else {
                    throw AgentSubscriptionError.invalidReceipt
                }
                let file = try FileHandle(forReadingFrom: url)
                defer { try? file.close() }
                let data = try file.read(upToCount: AgentSubscriptionService.maximumReceiptSize + 1) ?? Data()
                try subscription.importReceipt(data)
            } catch { show(error) }
        }
    }

    private func show(_ error: Error) {
        switch error as? AgentSubscriptionError {
        case .issuerUnavailable?:
            errorMessage = LocalizedText("此版本未配置订阅签发方。", "此版本未設定訂閱簽發方。", "The subscription issuer isn't configured in this build.", "このビルドではサブスクリプションの発行元が設定されていません。")(lang)
        case .expiredReceipt?:
            errorMessage = LocalizedText("此凭证已到期，请导入新凭证。", "此憑證已到期，請匯入新憑證。", "This receipt has expired. Import a new receipt.", "証明書の期限が切れています。新しい証明書を読み込んでください。")(lang)
        case .receiptStorageUnavailable?:
            errorMessage = LocalizedText("无法在此 Mac 上更新凭证。", "無法在此 Mac 上更新憑證。", "Finch couldn't update the receipt on this Mac.", "この Mac の証明書を更新できませんでした。")(lang)
        case .invalidReceipt?, nil:
            errorMessage = LocalizedText("无法验证此 Mac 的订阅凭证。", "無法驗證此 Mac 的訂閱憑證。", "Finch couldn't verify the receipt for this Mac.", "この Mac の証明書を確認できませんでした。")(lang)
        }
    }
}
