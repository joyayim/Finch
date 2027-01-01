import AppKit
import SwiftUI

public struct AIAgentsView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    @State private var page: Page = .activity

    private enum Page {
        case activity, connection
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }
    private var workbenchTitle: String {
        LocalizedText("打开 Agent 工作台", "開啟 Agent 工作台", "Open Agent Workbench", "Agent ワークベンチを開く")(lang)
    }
    private var detailsTitle: String {
        LocalizedText("连接与用量", "連線與用量", "Connection & Usage", "接続と使用量")(lang)
    }
    private var bridgeCheckTitle: String {
        LocalizedText("复制连接检查", "複製連線檢查", "Copy Connection Check", "接続確認をコピー")(lang)
    }
    private var sessions: [AgentSession] {
        let live = appState.aiAgents.liveSessions
        return live.isEmpty && appState.demoModeEnabled ? appState.aiAgents.activeSessions : live
    }

    public var body: some View {
        let live = sessions
        let session = FinchAssistantPresentation.latestSession(live)
        let pending = appState.aiAgents.pendingApprovals.first
        let assistant = appState.agentObservability.assistantPresentation(for: session, pendingApproval: pending != nil)
        VStack(alignment: .leading, spacing: 8) {
            header
            if let pending {
                pendingApprovalBanner(pending)
            }
            switch page {
            case .connection:
                connectionDetails(session)
            case .activity:
                if let session {
                    primarySession(session, assistant: assistant, compact: pending != nil)
                    if live.count > 1 {
                        moreSessions(count: live.count - 1)
                    }
                } else {
                    emptyActivity(assistant: assistant, compact: pending != nil)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var header: some View {
        HStack(spacing: 6) {
            if page != .activity {
                toolbarButton(
                    symbol: "chevron.backward",
                    title: LocalizedText("返回代理活动", "返回代理活動", "Back to Agent Activity", "Agent の活動に戻る")(lang)
                ) { page = .activity }
            }
            Text(page == .connection ? detailsTitle : L10n.tabAgents(lang))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white.opacity(0.72))
                .accessibilityAddTraits(.isHeader)
            Spacer()
            if page == .activity, let flag = appState.agentObservability.latestUnreviewedJudgeFlag() {
                toolbarButton(
                    symbol: "exclamationmark.bubble",
                    title: AgentObservabilityCopy.reviewFlag(lang),
                    tone: Color(hex: "#FBBF24")
                ) {
                    appState.collapse()
                    AgentObservabilityWindowController.shared.show(
                        appState: appState, focus: AgentWorkbenchFocus(traceID: flag.traceID, observationID: flag.observationID)
                    )
                }
            }
            toolbarButton(
                symbol: "folder.badge.magnifyingglass",
                title: DesktopAgentCopy.title(lang),
                action: appState.openDesktopAgent
            )
            toolbarButton(symbol: "wrench.and.screwdriver", title: workbenchTitle, action: openWorkbench)
            if page == .activity {
                toolbarButton(symbol: "ellipsis", title: detailsTitle) { page = .connection }
            }
        }
    }

    private func toolbarButton(
        symbol: String, title: String, tone: Color = .white.opacity(0.82), action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tone)
                .frame(width: 28, height: 26)
                .background(.white.opacity(0.07), in: RoundedRectangle(cornerRadius: 8))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .help(title)
    }

    private func primarySession(_ session: AgentSession, assistant: FinchAssistantPresentation, compact: Bool) -> some View {
        let task = session.task?.nilIfBlank
            ?? (session.source != .process && session.source != .localSession ? session.detail.nilIfBlank : nil)
        let step = session.currentStep?.nilIfBlank
        return VStack(alignment: .leading, spacing: compact ? 3 : 4) {
            HStack(spacing: 6) {
                Text([session.agent, session.project?.nilIfBlank].compactMap(\.self).joined(separator: " · "))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.72))
                    .lineLimit(1)
                Spacer(minLength: 8)
                statusLabel(session)
            }

            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: 7) {
                    Text(task ?? step ?? LocalizedText(
                        "暂无任务详情", "暫無任務詳情", "No task details available", "タスクの詳細はありません"
                    )(lang))
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(.white.opacity(task != nil || step != nil ? 0.96 : 0.68))
                    .lineLimit(2)
                    .layoutPriority(1)

                    if let task, let step, task != step {
                        Label(step, systemImage: "arrow.turn.down.right")
                            .font(.system(size: 12))
                            .foregroundStyle(.white.opacity(0.68))
                            .lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                assistantStatus(assistant, compact: compact)
            }
        }
        .padding(.horizontal, 15)
        .padding(.vertical, compact ? 8 : 10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.white.opacity(0.052), in: RoundedRectangle(cornerRadius: 14))
    }

    private func statusLabel(_ session: AgentSession) -> some View {
        let tone: Color = if session.source == .demo {
            .white.opacity(0.65)
        } else {
            switch session.runPhase {
            case .failed: Color(hex: "#FDA4AF")
            case .waiting: Color(hex: "#FBBF24")
            case .working: Color(hex: "#6EE7B7")
            case .completed, .idle: .white.opacity(0.65)
            }
        }
        let status: String = if session.source == .demo {
            LocalizedText("示例", "範例", "Example", "サンプル")(lang)
        } else {
            session.statusLabel(in: lang)
        }
        return HStack(spacing: 6) {
            Circle()
                .fill(tone)
                .frame(width: 5, height: 5)
                .accessibilityHidden(true)
            Text(status)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(tone)
                .lineLimit(1)
        }
    }

    private func moreSessions(count: Int) -> some View {
        let amount = count.formatted(.number.locale(lang.locale))
        let text = LocalizedText(
            "另有 \(amount) 个会话", "另有 \(amount) 個工作階段",
            count == 1 ? "1 more session" : "\(amount) more sessions", "ほか \(amount) 件のセッション"
        )(lang)
        return Button(action: openWorkbench) {
            HStack(spacing: 6) {
                Text(text)
                Image(systemName: "chevron.forward").font(.system(size: 8, weight: .semibold))
            }
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white.opacity(0.68))
            .padding(.horizontal, 5)
            .frame(minHeight: 20)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(workbenchTitle)
    }

    private func emptyActivity(assistant: FinchAssistantPresentation, compact: Bool) -> some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text(LocalizedText("暂无 Agent 活动", "暫無 Agent 活動", "No Agent activity", "Agent の活動はありません")(lang))
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.9))
                Text(LocalizedText(
                    "在这台 Mac 上启动 Agent 后，任务会显示在这里。",
                    "在這部 Mac 上啟動 Agent 後，任務會顯示在這裡。",
                    "Start an Agent on this Mac to see its activity here.",
                    "この Mac で Agent を起動すると活動がここに表示されます。"
                )(lang))
                .font(.system(size: 12))
                .foregroundStyle(.white.opacity(0.66))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            assistantStatus(assistant, compact: compact)
        }
        .padding(.horizontal, 15)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .background(.white.opacity(0.052), in: RoundedRectangle(cornerRadius: 14))
    }

    private func assistantStatus(_ assistant: FinchAssistantPresentation, compact: Bool) -> some View {
        let title = "Finch Assistant"
        let status = assistant.status(lang)
        let feedback = assistant.feedback.map {
            $0 == .override
                ? LocalizedText("已人工改分", "已人工改分", "Score revised", "スコア修正済み")(lang)
                : AgentJudgeCopy.agreed(lang)
        }
        return VStack(spacing: compact ? 1 : 3) {
            AgentDDAvatar(expression: assistant.expression, size: compact ? 40 : 73, glowing: true)
                .overlay(alignment: .bottomTrailing) {
                    if let verdict = assistant.feedback {
                        AgentDDAvatar(expression: .feedback(verdict), size: 19)
                            .background(.black.opacity(0.55), in: Circle())
                            .offset(x: 7, y: 1)
                    }
                }
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.white.opacity(0.75))
                .lineLimit(1)
            Text(status)
                .font(.system(size: 9, weight: .medium))
                .monospacedDigit()
                .foregroundStyle(assistant.expression.tint)
                .lineLimit(1)
        }
        .frame(width: compact ? 84 : 96)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue([status, feedback].compactMap { $0 }.joined(separator: " · "))
        .help([status, assistant.expression.meaning(lang), feedback].compactMap { $0 }.joined(separator: "\n"))
    }

    private func connectionDetails(_ session: AgentSession?) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 11) {
                HStack(spacing: 7) {
                    Image(systemName: appState.aiAgents.isServerRunning ? "checkmark.circle" : "exclamationmark.circle")
                    Text(L10n.localBridgePort(appState.aiAgents.listeningPort, lang: lang))
                        .fontDesign(.monospaced)
                    Spacer()
                    detailButton(L10n.settingsRefreshNow(lang)) { appState.aiAgents.refreshLocalAIProcesses() }
                    detailButton(bridgeCheckTitle, action: copyBridgeCheck)
                }
                if let session, session.source != .demo {
                    Divider().overlay(.white.opacity(0.10))
                    Text(session.agent)
                        .font(.system(size: 12, weight: .semibold))
                    let details = [session.project, session.model, session.processInfo
                        ?? L10n.sessionLabel(String(session.session.prefix(12)), lang: lang)].compactMap(\.self)
                    Text(details.joined(separator: " · "))
                        .foregroundStyle(.white.opacity(0.68))
                        .lineLimit(2)
                    if session.tokensUsed > 0 {
                        Text("\(session.tokensUsed.formatted(.number.locale(lang.locale))) tokens")
                            .foregroundStyle(.white.opacity(0.68))
                    }
                }
                if !appState.aiAgents.usageProviders.isEmpty {
                    Divider().overlay(.white.opacity(0.10))
                    ForEach(appState.aiAgents.usageProviders) { provider in
                        HStack {
                            Text(provider.name)
                            Spacer()
                            Text(provider.sessionPercent.formatted(.percent.precision(.fractionLength(0)).locale(lang.locale)))
                            Text(L10n.weeklyPercent(
                                Int(provider.weeklyPercent * 100), resetLabel: provider.resetLabel, lang: lang
                            ))
                            .foregroundStyle(.white.opacity(0.66))
                        }
                    }
                }
            }
            .font(.system(size: 11))
            .foregroundStyle(.white.opacity(0.85))
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(.white.opacity(0.052), in: RoundedRectangle(cornerRadius: 14))
    }

    private func detailButton(_ title: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background(.white.opacity(0.09), in: RoundedRectangle(cornerRadius: 6))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func openWorkbench() {
        appState.collapse()
        AgentObservabilityWindowController.shared.show(appState: appState)
    }

    private func copyBridgeCheck() {
        let cmd = "curl -fsS http://127.0.0.1:\(appState.aiAgents.listeningPort)/api/health"
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(cmd, forType: .string)
        appState.copiedHook = true
        appState.presentToast(IslandToast(
            title: L10n.agentsBridgeCopiedTitle(lang),
            subtitle: "127.0.0.1:\(appState.aiAgents.listeningPort)",
            iconName: "doc.on.clipboard.fill",
            accentHex: "#34D399",
            duration: 2.0
        ))
    }

    private func pendingApprovalBanner(_ req: AgentApprovalRequest) -> some View {
        HStack(spacing: 10) {
            Image(systemName: "shield.lefthalf.filled.badge.checkmark")
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(Color(hex: "#FBBF24"))
            VStack(alignment: .leading, spacing: 1) {
                Text(L10n.agentRequestTool(req.agent, tool: req.tool, lang: lang))
                    .font(.system(size: 11.5, weight: .bold))
                    .foregroundStyle(.white)
                Text(req.command)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(Color(hex: "#FDE68A"))
                    .lineLimit(1)
            }
            Spacer()
            Button {
                appState.aiAgents.decideApproval(id: req.id, approved: false)
            } label: {
                Text(L10n.peekReject(lang))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(Color(hex: "#FDA4AF"))
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color(hex: "#FB7185").opacity(0.2)))
            }
            .buttonStyle(.plain)
            Button {
                appState.aiAgents.decideApproval(id: req.id, approved: true)
            } label: {
                Text(L10n.agentsApproveShort(lang))
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(.black)
                    .padding(.horizontal, 12)
                    .frame(height: 30)
                    .background(RoundedRectangle(cornerRadius: 9).fill(Color(hex: "#34D399")))
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 11)
        .padding(.vertical, 8)
        .islandCard(cornerRadius: 13, tintOpacity: 0.12)
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(Color(hex: "#FBBF24").opacity(0.5), lineWidth: 1)
        )
    }
}
