import SwiftUI

struct AgentObservabilityScoresView: View {
    let service: AgentObservabilityService
    let language: ResolvedLanguage
    let open: (AgentTrace) -> Void
    let openStep: (AgentTrace, AgentObservation) -> Void

    @State private var query = ""
    @State private var agent: String?
    @State private var reviewFilter = ReviewFilter.all
    @State private var selectedMetric: AgentScoreMetricKey?
    @State private var scoringTrace: AgentTrace?
    @State private var evaluationCount: Int?

    private var lang: ResolvedLanguage { language }
    private var scopedTraces: [AgentTrace] { service.search(query: query, agent: agent) }
    private var visibleTraces: [AgentTrace] {
        scopedTraces.filter { trace in
            switch reviewFilter {
            case .all: true
            case .pending: !hasReview(trace)
            case .reviewed: hasReview(trace)
            }
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            filters
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    reviewSummary
                    metricSummary
                    if service.traces.isEmpty {
                        AgentObservabilityEmptyView(
                            title: text("还没有可评分的运行", "還沒有可評分的執行", "No runs to score yet", "採点する実行がありません"),
                            message: text("这台 Mac 上的 Agent 结束一次活动后，运行会出现在这里。", "這部 Mac 上的 Agent 結束一次活動後，執行會顯示在這裡。", "Runs appear here after an agent on this Mac finishes an activity.", "この Mac の Agent が活動を終えると、ここに実行が表示されます。"),
                            icon: "star.bubble"
                        )
                        .frame(minHeight: 190)
                    } else if visibleTraces.isEmpty {
                        ContentUnavailableView.search(text: query)
                            .frame(minHeight: 150)
                    } else {
                        LazyVStack(spacing: 10) {
                            ForEach(visibleTraces) { trace in
                                runCard(trace)
                            }
                        }
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .sheet(item: $scoringTrace) { trace in
            AgentTraceScoreEditor(service: service, trace: trace, language: lang)
        }
        .onAppear { service.runTraceEvaluators() }
    }

    private var filters: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
            TextField(text("搜索运行", "搜尋執行", "Search runs", "実行を検索"), text: $query)
                .textFieldStyle(.plain)
                .frame(minWidth: 90)
            Picker("Agent", selection: $agent) {
                Text(text("所有 Agent", "所有 Agent", "All agents", "すべての Agent")).tag(nil as String?)
                ForEach(Array(Set(service.traces.map(\.agent))).sorted(), id: \.self) { name in
                    Text(name).tag(Optional(name))
                }
            }
            .labelsHidden()
            .frame(maxWidth: 155)
            Picker(text("评审状态", "評審狀態", "Review status", "レビュー状態"), selection: $reviewFilter) {
                Text(text("全部运行", "全部執行", "All runs", "すべての実行")).tag(ReviewFilter.all)
                Text(text("待人工评分", "待人工評分", "Awaiting review", "レビュー待ち")).tag(ReviewFilter.pending)
                Text(text("已人工评分", "已人工評分", "Reviewed", "レビュー済み")).tag(ReviewFilter.reviewed)
            }
            .labelsHidden()
            .fixedSize()
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 10)
    }

    private var reviewSummary: some View {
        let reviewed = scopedTraces.filter(hasReview).count
        let canEvaluate = visibleTraces.contains { trace in
            trace.isComplete && trace.observations.contains { $0.name != "local_activity" }
        }
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(text("运行评分", "執行評分", "Run scores", "実行スコア"))
                        .font(.headline)
                    Text(text(
                        "\(reviewed) / \(scopedTraces.count) 次运行已人工评分",
                        "\(reviewed) / \(scopedTraces.count) 次執行已人工評分",
                        "\(reviewed) of \(scopedTraces.count) runs reviewed",
                        "\(scopedTraces.count) 件中 \(reviewed) 件をレビュー済み"
                    ))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    evaluationCount = service.runTraceEvaluators(traceIDs: Set(visibleTraces.map(\.id)))
                } label: {
                    Label(text("运行规则评分", "執行規則評分", "Run rule evaluators", "ルール評価を実行"), systemImage: "play.circle")
                }
                .disabled(!canEvaluate)
            }
            Text(text(
                "规则根据上报的执行结果和工具状态评分。回答正确性与帮助程度支持人工评价。",
                "規則依上報的執行結果與工具狀態評分。回答正確性與幫助程度支援人工評價。",
                "Rules score reported execution and tool status. Review correctness and helpfulness with human scores.",
                "ルールは報告された実行結果とツールの状態を採点します。正確性や有用性は人が評価できます。"
            ))
            .font(.caption)
            .foregroundStyle(.secondary)
            if let evaluationCount {
                Text(text(
                    "已新增或更新 \(evaluationCount) 项规则评分",
                    "已新增或更新 \(evaluationCount) 項規則評分",
                    "\(evaluationCount) rule scores added or updated",
                    "\(evaluationCount) 件のルールスコアを追加または更新"
                ))
                .font(.caption)
            }
        }
    }

    @ViewBuilder
    private var metricSummary: some View {
        let scoredRuns = visibleTraces.map { trace in
            (trace: trace, scores: AgentScoreDisplay.latest(trace.scores.filter { $0.observationID == nil }))
        }
        let metrics = Set(scoredRuns.flatMap { $0.scores.map(AgentScoreMetricKey.init) })
            .sorted { lhs, rhs in
                if lhs.name != rhs.name { return lhs.name < rhs.name }
                if lhs.source != rhs.source { return lhs.source < rhs.source }
                return lhs.dataType.rawValue < rhs.dataType.rawValue
            }
        if let metric = metrics.first(where: { $0 == selectedMetric }) ?? metrics.first {
            GroupBox {
                VStack(alignment: .leading, spacing: 12) {
                    Picker(text("评分指标", "評分指標", "Score metric", "評価指標"), selection: Binding(
                        get: { metric },
                        set: { selectedMetric = $0 }
                    )) {
                        ForEach(metrics, id: \.self) { key in
                            Text("\(AgentScoreDisplay.title(key.name, lang)) · \(AgentScoreDisplay.source(key.source, lang)) · \(AgentScoreDisplay.type(key.dataType, lang))")
                                .tag(key)
                        }
                    }
                    Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 8) {
                        GridRow {
                            Text("Agent")
                            Text(text("得分", "得分", "Score", "スコア"))
                            Text(text("运行数", "執行數", "Runs", "実行数"))
                        }
                        .font(.caption.weight(.medium))
                        .foregroundStyle(.secondary)
                        ForEach(Array(Set(scoredRuns.map(\.trace.agent))).sorted(), id: \.self) { name in
                            let scores = scoredRuns.filter { $0.trace.agent == name }
                                .flatMap(\.scores).filter { AgentScoreMetricKey($0) == metric }
                            if !scores.isEmpty {
                                GridRow {
                                    Text(name).lineLimit(1)
                                    Text(aggregate(scores, metric: metric)).monospacedDigit()
                                    Text(scores.count.formatted(.number.locale(lang.locale))).monospacedDigit()
                                }
                                .font(.subheadline)
                            }
                        }
                    }
                    Text(text(
                        "每次运行取该指标的最新评分，再按 Agent 汇总。",
                        "每次執行取該指標的最新評分，再依 Agent 彙總。",
                        "Aggregates use each run’s latest score for this metric.",
                        "各実行のこの指標の最新スコアを集計しています。"
                    ))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(5)
            }
        }
    }

    private func runCard(_ trace: AgentTrace) -> some View {
        let scores = AgentScoreDisplay.latest(trace.scores.filter { $0.observationID == nil })
        let stepScoreCount = trace.scores.filter { $0.observationID != nil }.count
        let flaggedStep = trace.observations.last { $0.judge?.outcome == .autoFlaggedLow }
        let diagnosedStep = trace.observations.last { $0.judge != nil }
        let diagnosableStep = trace.observations.last { AgentJudgeInput(trace: trace, observation: $0) != nil }
        let judgeStep = flaggedStep ?? diagnosedStep ?? diagnosableStep
        return VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 10) {
                VStack(alignment: .leading, spacing: 5) {
                    Text(AgentTraceFormat.traceTitle(trace))
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(2)
                    HStack(spacing: 7) {
                        AgentTraceStateBadge(state: AgentTraceState(trace), language: lang)
                        Text(trace.agent).lineLimit(1)
                        Text(trace.startedAt.formatted(.dateTime.month().day().hour().minute().locale(lang.locale)))
                            .monospacedDigit()
                        if stepScoreCount > 0 {
                            Text(text("\(stepScoreCount) 项步骤评分", "\(stepScoreCount) 項步驟評分", "\(stepScoreCount) step scores", "\(stepScoreCount) 件のステップ評価"))
                        }
                    }
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
                Button { open(trace) } label: {
                    Image(systemName: "arrow.up.right.square")
                }
                .help(text("打开追踪详情", "開啟追蹤詳細資料", "Open trace details", "トレースの詳細を開く"))
                .accessibilityLabel(text("打开追踪详情", "開啟追蹤詳細資料", "Open trace details", "トレースの詳細を開く"))
                Button { scoringTrace = trace } label: {
                    Label(text("评分", "評分", "Score", "採点"), systemImage: "star.bubble")
                }
            }
            if let judgeStep {
                let label = flaggedStep == nil ? AgentObservabilityCopy.judgeStep(lang) : AgentObservabilityCopy.reviewFlag(lang)
                Button { openStep(trace, judgeStep) } label: {
                    Label(label, systemImage: flaggedStep == nil ? "waveform.path.ecg" : "exclamationmark.bubble")
                        .font(.caption.weight(.medium))
                        .foregroundStyle(flaggedStep == nil ? Color.accentColor : Color.orange)
                }
                .buttonStyle(.plain)
                .help(judgeStep.name)
            }
            if scores.isEmpty {
                Text(trace.observations.allSatisfy { $0.name == "local_activity" }
                    ? text("已记录本机活动，等待你评价任务结果。", "已記錄本機活動，等待你評價任務結果。", "Local activity recorded. Review the task result to add a score.", "ローカル活動を記録しました。タスクの結果を評価できます。")
                    : text("待评分", "待評分", "Awaiting a score", "採点待ち"))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        ForEach(scores) { score in
                            VStack(alignment: .leading, spacing: 4) {
                                HStack(spacing: 12) {
                                    Text(AgentScoreDisplay.title(score, lang))
                                    Text(AgentScoreDisplay.value(score, lang)).fontWeight(.semibold).monospacedDigit()
                                }
                                Text(AgentScoreDisplay.source(score, lang))
                                    .font(.caption2).foregroundStyle(.secondary)
                            }
                            .font(.caption)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .background(Color.accentColor.opacity(0.07), in: RoundedRectangle(cornerRadius: 7))
                            .help(score.comment ?? AgentScoreDisplay.title(score, lang))
                        }
                    }
                }
            }
        }
        .padding(13)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
    }

    private func hasReview(_ trace: AgentTrace) -> Bool {
        trace.scores.contains { $0.source == "human" && $0.observationID == nil }
    }

    private func aggregate(_ scores: [AgentScore], metric: AgentScoreMetricKey) -> String {
        if metric.dataType == .categorical {
            let groups = Dictionary(grouping: scores, by: { $0.stringValue ?? "" })
            return groups.keys.sorted().map { key in
                "\(AgentScoreDisplay.category(key, lang)) \(groups[key]?.count ?? 0)"
            }.joined(separator: " · ")
        }
        let values = scores.map(\.value).filter(\.isFinite)
        guard !values.isEmpty else { return "—" }
        let average = values.reduce(0) { $0 + $1 / Double(values.count) }
        if metric.dataType == .boolean || (metric.name == "tool_success_rate" && metric.source == "rule") {
            return average.formatted(.percent.precision(.fractionLength(0...1)).locale(lang.locale))
        }
        return average.formatted(.number.precision(.fractionLength(0...2)).locale(lang.locale))
    }

    private func text(_ simplified: String, _ traditional: String, _ english: String, _ japanese: String) -> String {
        LocalizedText(simplified, traditional, english, japanese)(lang)
    }

    private enum ReviewFilter: Hashable {
        case all, pending, reviewed
    }
}

private struct AgentScoreMetricKey: Hashable {
    let name: String
    let source: String
    let dataType: AgentScoreDataType

    init(_ score: AgentScore) {
        name = score.name
        source = score.source
        dataType = score.dataType
    }
}

enum AgentScoreDisplay {
    static func title(_ score: AgentScore, _ lang: ResolvedLanguage) -> String {
        title(score.name, lang)
    }

    static func title(_ name: String, _ lang: ResolvedLanguage) -> String {
        switch name {
        case "correctness": LocalizedText("正确性", "正確性", "Correctness", "正確性")(lang)
        case "helpfulness": LocalizedText("有用性", "有用性", "Helpfulness", "有用性")(lang)
        case "task_completed": LocalizedText("任务完成", "任務完成", "Task completed", "タスク完了")(lang)
        case "verdict": LocalizedText("结果评价", "結果評價", "Verdict", "結果判定")(lang)
        case "execution_success": LocalizedText("执行成功", "執行成功", "Execution success", "実行成功")(lang)
        case "tool_success_rate": LocalizedText("工具成功率", "工具成功率", "Tool success rate", "ツール成功率")(lang)
        default: name
        }
    }

    static func value(_ score: AgentScore, _ lang: ResolvedLanguage) -> String {
        switch score.dataType {
        case .categorical:
            return category(score.stringValue ?? "", lang)
        case .boolean:
            return score.value == 1
                ? LocalizedText("通过", "通過", "Pass", "合格")(lang)
                : LocalizedText("未通过", "未通過", "Fail", "不合格")(lang)
        case .numeric:
            guard score.value.isFinite else { return "—" }
            if score.name == "tool_success_rate" && score.source == "rule" {
                return score.value.formatted(.percent.precision(.fractionLength(0...1)).locale(lang.locale))
            }
            return score.value.formatted(.number.precision(.fractionLength(0...2)).locale(lang.locale))
        }
    }

    static func source(_ score: AgentScore, _ lang: ResolvedLanguage) -> String {
        source(score.source, lang)
    }

    static func source(_ source: String, _ lang: ResolvedLanguage) -> String {
        switch source {
        case "human": LocalizedText("人工评分", "人工評分", "Human score", "人による評価")(lang)
        case "rule": LocalizedText("规则评分", "規則評分", "Rule score", "ルール評価")(lang)
        default: source
        }
    }

    static func category(_ value: String, _ lang: ResolvedLanguage) -> String {
        switch value {
        case "pass": LocalizedText("通过", "通過", "Pass", "合格")(lang)
        case "review": LocalizedText("需复核", "需複核", "Needs review", "要確認")(lang)
        case "fail": LocalizedText("未通过", "未通過", "Fail", "不合格")(lang)
        default: value
        }
    }

    static func type(_ type: AgentScoreDataType, _ lang: ResolvedLanguage) -> String {
        switch type {
        case .numeric: LocalizedText("数值", "數值", "Numeric", "数値")(lang)
        case .boolean: LocalizedText("通过与否", "通過與否", "Boolean", "真偽値")(lang)
        case .categorical: LocalizedText("分类", "分類", "Category", "カテゴリ")(lang)
        }
    }

    static func latest(_ scores: [AgentScore]) -> [AgentScore] {
        var latest: [ScoreKey: AgentScore] = [:]
        for score in scores {
            let key = ScoreKey(metric: AgentScoreMetricKey(score), observationID: score.observationID)
            if latest[key].map({ $0.createdAt <= score.createdAt }) ?? true {
                latest[key] = score
            }
        }
        return latest.values.sorted { $0.createdAt > $1.createdAt }
    }

    private struct ScoreKey: Hashable {
        let metric: AgentScoreMetricKey
        let observationID: UUID?
    }
}

struct AgentScoreHistoryView: View {
    let scores: [AgentScore]
    let service: AgentObservabilityService
    let traceID: UUID
    let language: ResolvedLanguage
    @State private var pendingDeletion: AgentScore?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(LocalizedText("评分记录", "評分記錄", "Score history", "評価履歴")(language))
                .font(.subheadline.weight(.semibold))
            if scores.isEmpty {
                Text(LocalizedText("尚未评分", "尚未評分", "No scores yet", "まだ評価がありません")(language))
                    .font(.caption).foregroundStyle(.secondary)
            }
            ForEach(scores.sorted { $0.createdAt > $1.createdAt }) { score in
                VStack(alignment: .leading, spacing: 5) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(AgentScoreDisplay.title(score, language)).fontWeight(.semibold)
                        Spacer()
                        Text(AgentScoreDisplay.value(score, language)).monospacedDigit().fontWeight(.semibold)
                        if score.source == "human" {
                            Button(role: .destructive) { pendingDeletion = score } label: {
                                Image(systemName: "trash")
                            }
                            .buttonStyle(.borderless)
                            .accessibilityLabel(LocalizedText("删除评分", "刪除評分", "Delete score", "スコアを削除")(language))
                        }
                    }
                    HStack {
                        Text(AgentScoreDisplay.source(score, language))
                        Spacer()
                        Text(score.createdAt.formatted(.dateTime.month().day().hour().minute().locale(language.locale)))
                    }
                    .foregroundStyle(.secondary)
                    if let comment = score.comment {
                        Text(comment).foregroundStyle(.secondary).textSelection(.enabled)
                    }
                }
                .font(.caption)
                .padding(9)
                .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 7))
            }
        }
        .confirmationDialog(
            LocalizedText("删除这项评分？", "刪除此項評分？", "Delete this score?", "このスコアを削除しますか？")(language),
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { score in
            Button(LocalizedText("删除评分", "刪除評分", "Delete score", "スコアを削除")(language), role: .destructive) {
                service.deleteScore(traceID: traceID, scoreID: score.id)
                pendingDeletion = nil
            }
        }
    }
}
