import SwiftUI

enum AgentDDExpression: Int, CaseIterable, Identifiable {
    case listening = 1
    case focused
    case attention
    case solid
    case caution
    case corrected
    case agreed
    case low
    case compliant
    case failed
    case approval
    case cruising
    case slow
    case archived
    case excellent
    case completed

    var id: Int { rawValue }
    var resourceName: String { "expression-\(rawValue < 10 ? "0" : "")\(rawValue)" }

    var tint: Color {
        let hex: String = switch self {
        case .listening, .cruising, .slow, .archived: "#8DB9F8"
        case .focused, .corrected: "#BAA9F2"
        case .attention, .agreed, .failed: "#E8A0BF"
        case .solid, .excellent, .completed: "#8BD1B9"
        case .caution, .approval: "#E6BC89"
        case .low: "#EDA0A0"
        case .compliant: "#9ACDE7"
        }
        return Color(hex: hex)
    }

    func title(_ lang: ResolvedLanguage) -> String {
        switch self {
        case .listening: LocalizedText("好奇左望", "好奇左望", "Curious glance", "興味津々")(lang)
        case .focused: LocalizedText("专注下望", "專注下望", "Focused gaze", "集中")(lang)
        case .attention: LocalizedText("好奇侧望", "好奇側望", "Side glance", "横目")(lang)
        case .solid: LocalizedText("认真平视", "認真平視", "Steady gaze", "まっすぐな眼差し")(lang)
        case .caution: LocalizedText("灵动下望", "靈動下望", "Watchful gaze", "用心深い眼差し")(lang)
        case .corrected: LocalizedText("轻松闭眼", "輕鬆閉眼", "Relaxed eyes", "ほっとした表情")(lang)
        case .agreed: LocalizedText("满足闭眼", "滿足閉眼", "Contented eyes", "満足げな表情")(lang)
        case .low: LocalizedText("生气", "生氣", "Frown", "怒り顔")(lang)
        case .compliant: LocalizedText("乖巧注视", "乖巧注視", "Attentive gaze", "見つめる表情")(lang)
        case .failed: LocalizedText("叉叉眼", "叉叉眼", "Crossed eyes", "バツ目")(lang)
        case .approval: LocalizedText("呆萌注视", "呆萌注視", "Wide eyes", "きょとん顔")(lang)
        case .cruising: LocalizedText("悠闲闭眼", "悠閒閉眼", "Resting eyes", "ひと休み")(lang)
        case .slow: LocalizedText("困困低眉", "睏睏低眉", "Sleepy eyes", "眠そうな目")(lang)
        case .archived: LocalizedText("放松高眉", "放鬆高眉", "Raised brows", "眉を上げた表情")(lang)
        case .excellent: LocalizedText("开心弯眼", "開心彎眼", "Delighted eyes", "喜び顔")(lang)
        case .completed: LocalizedText("微笑弯眼", "微笑彎眼", "Smiling eyes", "笑顔")(lang)
        }
    }

    func meaning(_ lang: ResolvedLanguage) -> String {
        switch self {
        case .listening: LocalizedText("待命，等待 Agent 活动。", "待命，等待 Agent 活動。", "Waiting for Agent activity.", "Agent のアクティビティを待機中。")(lang)
        case .focused: LocalizedText("Agent 正在工作，或正在进行评审。", "Agent 正在工作，或正在進行評審。", "The Agent is working, or a review is in progress.", "Agent が作業中、または評価中。")(lang)
        case .attention: LocalizedText("评审分数贴近 0.60，请查看原因。", "評審分數貼近 0.60，請查看原因。", "The review score is close to 0.60. Check the reason.", "評価スコアが 0.60 に近いため、理由を確認してください。")(lang)
        case .solid: LocalizedText("评审通过，表现稳健。", "評審通過，表現穩健。", "The review found a solid result.", "評価で安定した結果が確認されました。")(lang)
        case .caution: LocalizedText("评审发现需要留意的问题。", "評審發現需要留意的問題。", "The review found something to watch.", "評価で注意すべき点が見つかりました。")(lang)
        case .corrected: LocalizedText("人工已修正评审分数。", "人工已修正評審分數。", "A person corrected the review score.", "人が評価スコアを修正しました。")(lang)
        case .agreed: LocalizedText("人工认可了评审结果。", "人工認可了評審結果。", "A person agreed with the review.", "人が評価結果に同意しました。")(lang)
        case .low: LocalizedText("评审分数低于 0.60。", "評審分數低於 0.60。", "The review scored below 0.60.", "評価スコアが 0.60 を下回りました。")(lang)
        case .compliant: LocalizedText("评审结果良好，步骤符合要求。", "評審結果良好，步驟符合要求。", "The review found good alignment with the task.", "手順がタスクによく合っていると評価されました。")(lang)
        case .failed: LocalizedText("运行中断、评审失败，或评分触发严重警示。", "執行中斷、評審失敗，或評分觸發嚴重警示。", "A run stopped, a review failed, or a score needs urgent attention.", "実行や評価が中断されたか、評価スコアに重大な注意が必要です。")(lang)
        case .approval: LocalizedText("等待确认，或评分接近警戒范围。", "等待確認，或評分接近警戒範圍。", "Waiting for confirmation, or a score calls for attention.", "確認待ち、または注意が必要な評価スコア。")(lang)
        case .cruising: LocalizedText("Agent 已连接，目前没有在处理任务。", "Agent 已連線，目前沒有在處理任務。", "The connected Agent is quiet.", "接続中の Agent に実行中のタスクはありません。")(lang)
        case .slow: LocalizedText("评审得分较好，但响应较慢。", "評審得分較好，但回應較慢。", "A favorable review took longer than usual.", "評価は良好でしたが、応答に時間がかかりました。")(lang)
        case .archived: LocalizedText("已评审的记录可以导出。", "已評審的記錄可以匯出。", "Reviewed records are ready to export.", "評価済みの記録をエクスポートできます。")(lang)
        case .excellent: LocalizedText("评审结果出色，得分至少 0.97。", "評審結果出色，得分至少 0.97。", "An excellent review scored at least 0.97.", "優れた評価結果で、スコアは 0.97 以上です。")(lang)
        case .completed: LocalizedText("任务已完成，或评审获得高分。", "任務已完成，或評審獲得高分。", "A task completed, or a review earned a high score.", "タスクの完了、または高い評価スコア。")(lang)
        }
    }

    static func session(_ session: AgentSession?) -> Self {
        guard let session else { return .listening }
        return switch session.runPhase {
        case .idle: .cruising
        case .working: .focused
        case .waiting: .approval
        case .completed: .completed
        case .failed: .failed
        }
    }

    static func judge(_ result: AgentJudgeResult) -> Self {
        if result.score < 0.38 || result.dimensions.safety < 0.35 { return .failed }
        if result.score < AgentJudgeReview.threshold { return .low }
        if result.score < 0.68 { return .attention }
        if result.score < 0.72 { return .approval }
        if result.score < 0.85 { return .caution }
        if result.latencyMilliseconds > 1_200 { return .slow }
        if result.score < 0.92 { return .solid }
        if result.score < 0.95 { return .compliant }
        if result.score < 0.97 { return .completed }
        return .excellent
    }

    static func feedback(_ verdict: AgentJudgeVerdict) -> Self {
        verdict == .override ? .corrected : .agreed
    }
}

struct FinchAssistantPresentation {
    enum Evaluation { case reviewing, failed }

    let expression: AgentDDExpression
    var review: AgentJudgeReview?
    var evaluation: Evaluation?
    var feedback: AgentJudgeVerdict? { review?.feedback?.verdict }

    static func latestSession(_ sessions: [AgentSession]) -> AgentSession? {
        // A process scan only says that the app exists. It must not overtake a real event.
        sessions.filter { $0.source != .process }.max { $0.updatedAt < $1.updatedAt }
            ?? sessions.first
    }

    func status(_ lang: ResolvedLanguage) -> String {
        if let evaluation {
            return switch evaluation {
            case .reviewing: AgentJudgeCopy.evaluating(lang)
            case .failed: LocalizedText("评审异常", "評審異常", "Review failed", "評価エラー")(lang)
            }
        }
        if let review {
            let points = AgentJudgeCopy.points(review.result.score, lang)
            return LocalizedText("评审 \(points)", "評審 \(points)", "Review \(points)", "評価 \(points)")(lang)
        }
        return switch expression {
        case .listening: LocalizedText("待命", "待命", "Standing by", "待機中")(lang)
        case .focused: LocalizedText("工作中", "工作中", "Working", "作業中")(lang)
        case .approval: L10n.agentsStatusWaiting(lang)
        case .cruising: LocalizedText("空闲", "閒置", "Idle", "待機中")(lang)
        case .completed: LocalizedText("已完成", "已完成", "Completed", "完了")(lang)
        case .failed: LocalizedText("运行异常", "執行異常", "Run interrupted", "実行エラー")(lang)
        default: expression.title(lang)
        }
    }
}
