import SwiftUI

struct AgentLiveActivityView: View {
    let bridge: AIAgentBridgeService
    let observability: AgentObservabilityService
    let language: ResolvedLanguage

    var body: some View {
        if bridge.liveSessions.isEmpty {
            ContentUnavailableView(
                bridge.lastLocalScanAt == nil
                    ? LocalizedText("正在检测 Agent", "正在偵測 Agent", "Checking for Agents", "Agent を検出中")(language)
                    : LocalizedText("未检测到近期活动", "未偵測到近期活動", "No recent activity", "最近の活動はありません")(language),
                systemImage: "waveform.path",
                description: Text(LocalizedText(
                    "在本机启动 Agent 或发起任务后，这里会显示 Finch 能读到的活动。",
                    "在本機啟動 Agent 或發起任務後，這裡會顯示 Finch 能讀到的活動。",
                    "Start an Agent or run a task on this Mac to see activity Finch can read.",
                    "この Mac で Agent を起動するかタスクを実行すると、Finch が読み取れる活動がここに表示されます。"
                )(language))
            )
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(bridge.liveSessions) { session in
                        activityCard(session)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
                .frame(maxWidth: 1_040)
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func activityCard(_ session: AgentSession) -> some View {
        GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    assistantAvatar(for: session)
                    Text(session.agent)
                        .font(.headline)
                        .lineLimit(1)
                    Text(sourceLabel(session.source))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer()
                    Label(session.statusLabel(in: language), systemImage: session.isWorking ? "circle.fill" : "circle")
                        .foregroundStyle(session.isWorking ? Color.green : Color.secondary)
                        .lineLimit(1)
                }
                .font(.caption)

                let summary = session.task ?? (session.source != .localSession ? session.detail.nilIfBlank : nil)
                if let summary {
                    Text(summary)
                        .font(.callout.weight(.medium))
                        .lineLimit(3)
                        .textSelection(.enabled)
                }
                if let step = session.currentStep, step != summary {
                    Label(step, systemImage: "arrow.turn.down.right")
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }
                HStack(spacing: 12) {
                    if let project = session.project { Label(project, systemImage: "folder") }
                    if let model = session.model { Label(model, systemImage: "cpu") }
                    if session.tokensUsed > 0 {
                        Label {
                            Text("\(session.tokensUsed.formatted(.number.locale(language.locale))) tokens")
                        } icon: {
                            Image(systemName: "number")
                        }
                    }
                    Spacer(minLength: 0)
                    if session.source != .process {
                        Text(session.updatedAt, style: .relative)
                            .help(session.updatedAt.formatted(.dateTime.locale(language.locale)))
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            }
            .padding(4)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func assistantAvatar(for session: AgentSession) -> some View {
        let presentation = observability.assistantPresentation(for: session)
        let expression = presentation.expression
        let name = LocalizedText("Finch 助手", "Finch 助手", "Finch Assistant", "Finch アシスタント")(language)
        let description = switch presentation.feedback {
        case .agree: AgentJudgeCopy.agreed(language)
        case .override: LocalizedText(
            "已人工修正评审分数。", "已人工修正評審分數。",
            "A person corrected the review score.", "評価スコアは手動で修正済みです。"
        )(language)
        case nil: expression.meaning(language)
        }
        return ZStack {
            Circle().fill(expression.tint.opacity(0.13))
            Image(systemName: session.isWorking ? "bolt.horizontal.circle.fill" : "terminal")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(expression.tint)
        }
        .frame(width: 34, height: 34)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(description)
        .help(description)
    }

    private func sourceLabel(_ source: AgentSession.Source) -> String {
        switch source {
        case .localSession:
            LocalizedText("本机会话", "本機工作階段", "Local session", "ローカルセッション")(language)
        case .process:
            LocalizedText("仅进程", "僅處理程序", "Process only", "プロセスのみ")(language)
        case .hook:
            LocalizedText("本机集成", "本機整合", "Local integration", "ローカル連携")(language)
        case .demo:
            LocalizedText("示例", "範例", "Example", "サンプル")(language)
        }
    }
}
