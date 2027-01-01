import AppKit
import SwiftUI

struct AgentObservabilityTracesView: View {
    let service: AgentObservabilityService
    let language: ResolvedLanguage
    let focusTraceID: UUID?
    let hookPort: UInt16
    let focusObservationID: UUID?

    @State private var query = ""
    @State private var period: AgentTracePeriod = .all
    @State private var status: AgentTraceState?
    @State private var agent: String?
    @State private var project: String?
    @State private var model: String?
    @State private var selection: UUID?
    @State private var pendingDeletion: UUID?
    @State private var exportError: String?
    @State private var copiedSample = false

    init(
        service: AgentObservabilityService,
        language: ResolvedLanguage,
        focusTraceID: UUID?,
        hookPort: UInt16,
        focusObservationID: UUID? = nil
    ) {
        self.service = service
        self.language = language
        self.focusTraceID = focusTraceID
        self.hookPort = hookPort
        self.focusObservationID = focusObservationID
    }

    private var lang: ResolvedLanguage { language }

    var body: some View {
        let traces = service.search(query: query, agent: agent, project: project, model: model, from: period.start).filter { trace in
            status == nil || AgentTraceState(trace) == status
        }
        let selectedTrace = traces.first { $0.id == (selection ?? focusTraceID) } ?? traces.first
        VStack(spacing: 0) {
            filters
            Divider()
            HStack(spacing: 0) {
                traceList(traces, selectedTrace: selectedTrace)
                Divider()
                if let selectedTrace {
                    AgentTraceInspectorView(
                        trace: selectedTrace,
                        service: service,
                        language: lang,
                        focusObservationID: selectedTrace.id == focusTraceID ? focusObservationID : nil
                    )
                    .id(selectedTrace.id)
                } else if service.traces.isEmpty {
                    firstTraceHelp
                } else {
                    AgentObservabilityEmptyView(
                        title: LocalizedText("没有匹配的追踪", "沒有符合的追蹤", "No matching traces", "一致するトレースがありません")(lang),
                        message: LocalizedText("调整筛选条件，或运行已连接的 Agent。", "調整篩選條件，或執行已連接的 Agent。", "Adjust the filters or run a connected agent.", "フィルターを調整するか、接続済みの Agent を実行してください。")(lang),
                        icon: "magnifyingglass"
                    )
                }
            }
            .frame(maxHeight: .infinity)
        }
        .onChange(of: focusTraceID) { resetFilters() }
        .onChange(of: focusObservationID) { resetFilters() }
        .confirmationDialog(
            LocalizedText("删除此追踪？", "刪除此追蹤？", "Delete this trace?", "このトレースを削除しますか？")(lang),
            isPresented: Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } }),
            titleVisibility: .visible,
            presenting: pendingDeletion
        ) { id in
            Button(LocalizedText("删除追踪", "刪除追蹤", "Delete Trace", "トレースを削除")(lang), role: .destructive) {
                service.deleteTrace(id: id)
            }
        } message: { _ in
            Text(LocalizedText("这会从此 Mac 移除此追踪的步骤与评分。", "這會從此 Mac 移除此追蹤的步驟與評分。", "This removes the trace, its observations, and its scores from this Mac.", "トレースとその観測、スコアがこの Mac から削除されます。")(lang))
        }
        .alert(
            LocalizedText("导出失败", "匯出失敗", "Couldn't export", "エクスポートできませんでした")(lang),
            isPresented: Binding(get: { exportError != nil }, set: { if !$0 { exportError = nil } })
        ) {
            Button(LocalizedText("好", "好", "OK", "OK")(lang), role: .cancel) {}
        } message: {
            Text(exportError ?? "")
        }
    }

    private func resetFilters() {
        query = ""
        period = .all
        status = nil
        agent = nil
        project = nil
        model = nil
        selection = nil
    }

    private var firstTraceHelp: some View {
        VStack(spacing: 10) {
            Image(systemName: "waveform.path.ecg")
                .font(.system(size: 27))
                .foregroundStyle(Color.purple)
                .accessibilityHidden(true)
            Text(LocalizedText("还没有追踪", "還沒有追蹤", "No traces yet", "トレースはまだありません")(lang))
                .font(.headline)
            Text(LocalizedText(
                "运行已连接的 Agent，或在终端粘贴示例命令以生成一条测试追踪。",
                "執行已連接的 Agent，或在終端機貼上範例指令以產生一則測試追蹤。",
                "Run a connected agent or paste the example command into Terminal to record a test trace.",
                "接続済みの Agent を実行するか、例のコマンドをターミナルに貼り付けてテストトレースを記録します。"
            )(lang))
            .font(.subheadline)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 355)
            Button(action: copyExampleHook) {
                Label(
                    copiedSample
                        ? LocalizedText("已复制命令", "已複製指令", "Command Copied", "コマンドをコピーしました")(lang)
                        : LocalizedText("复制示例 Hook", "複製範例 Hook", "Copy Example Hook", "Hook の例をコピー")(lang),
                    systemImage: copiedSample ? "checkmark" : "doc.on.doc"
                )
            }
            .controlSize(.small)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func copyExampleHook() {
        let traceID = UUID().uuidString
        let command = """
        curl --noproxy 127.0.0.1 -sS -X POST http://127.0.0.1:\(hookPort)/api/agent/event \\
          -H 'Content-Type: application/json' \\
          -d '{"agent":"Finch Example","session":"hook-test","status":"completed","kind":"span","step":"hook_test","traceId":"\(traceID)","traceEnd":true}'
        """
        NSPasteboard.general.clearContents()
        copiedSample = NSPasteboard.general.setString(command, forType: .string)
    }

    private var filters: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(LocalizedText("搜索追踪或步骤", "搜尋追蹤或步驟", "Search traces or observations", "トレースや観測を検索")(lang), text: $query)
                .textFieldStyle(.plain)
                .frame(minWidth: 125)
            if !query.isEmpty {
                Button {
                    query = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(LocalizedText("清空搜索", "清除搜尋", "Clear search", "検索をクリア")(lang))
            }
            Divider().frame(height: 16)
            Picker(LocalizedText("时间范围", "時間範圍", "Time range", "時間範囲")(lang), selection: $period) {
                ForEach(AgentTracePeriod.allCases) { item in
                    Text(item.title(lang)).tag(item)
                }
            }
            .labelsHidden()
            .fixedSize()
            Picker(LocalizedText("状态", "狀態", "Status", "状態")(lang), selection: $status) {
                Text(LocalizedText("任意状态", "任何狀態", "Any status", "すべての状態")(lang)).tag(nil as AgentTraceState?)
                ForEach(AgentTraceState.allCases) { item in
                    Text(item.title(lang)).tag(Optional(item))
                }
            }
            .labelsHidden()
            .fixedSize()
            Picker("Agent", selection: $agent) {
                Text(LocalizedText("所有 Agent", "所有 Agent", "All agents", "すべての Agent")(lang)).tag(nil as String?)
                ForEach(Array(Set(service.traces.map(\.agent) + (agent.map { [$0] } ?? []))).sorted(), id: \.self) { name in
                    Text(name).tag(Optional(name))
                }
            }
            .labelsHidden()
            .frame(maxWidth: 135)
            additionalFilters
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }

    private var additionalFilters: some View {
        let title = LocalizedText("更多筛选", "更多篩選", "More filters", "追加フィルター")(lang)
        let currentTraces = service.traces
        let projects = Set(currentTraces.compactMap(\.project) + (project.map { [$0] } ?? []))
        var models = Set(model.map { [$0] } ?? [])
        for trace in currentTraces {
            for observation in trace.observations {
                if let model = observation.model { models.insert(model) }
            }
        }
        let isFiltered = project != nil || model != nil
        return Menu {
            Picker(LocalizedText("项目", "專案", "Project", "プロジェクト")(lang), selection: $project) {
                Text(LocalizedText("所有项目", "所有專案", "All projects", "すべてのプロジェクト")(lang)).tag(nil as String?)
                ForEach(projects.sorted(), id: \.self) { item in
                    Text(item).tag(Optional(item))
                }
            }
            Picker(LocalizedText("模型", "模型", "Model", "モデル")(lang), selection: $model) {
                Text(LocalizedText("所有模型", "所有模型", "All models", "すべてのモデル")(lang)).tag(nil as String?)
                ForEach(models.sorted(), id: \.self) { item in
                    Text(item).tag(Optional(item))
                }
            }
            if isFiltered {
                Divider()
                Button(LocalizedText("重置项目与模型", "重設專案與模型", "Reset Project and Model", "プロジェクトとモデルをリセット")(lang)) {
                    project = nil
                    model = nil
                }
            }
        } label: {
            Image(systemName: isFiltered ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .foregroundStyle(isFiltered ? Color.purple : Color.primary)
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(title)
        .accessibilityLabel(title)
    }

    private func traceList(_ traces: [AgentTrace], selectedTrace: AgentTrace?) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(LocalizedText("运行记录", "執行記錄", "Runs", "実行履歴")(lang))
                    .font(.subheadline.weight(.semibold))
                Text(traces.count.formatted(.number.locale(lang.locale)))
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()
                Menu {
                    if let selectedTrace {
                        Button(LocalizedText("导出选中追踪…", "匯出選取的追蹤…", "Export Selected Trace…", "選択したトレースをエクスポート…")(lang)) {
                            export([selectedTrace.id])
                        }
                        Button(LocalizedText("导出筛选结果…", "匯出篩選結果…", "Export Filtered Traces…", "絞り込んだトレースをエクスポート…")(lang)) {
                            export(Set(traces.map(\.id)))
                        }
                        Divider()
                        Button(LocalizedText(
                            "导出选中追踪的评审反馈…", "匯出選取追蹤的評審回饋…",
                            "Export Selected Judge Feedback…", "選択したトレースの評価フィードバックを書き出す…"
                        )(lang)) {
                            export([selectedTrace.id], feedback: true)
                        }
                        .disabled(!hasJudgeResults(selectedTrace))
                        Button(LocalizedText(
                            "导出筛选结果的评审反馈…", "匯出篩選結果的評審回饋…",
                            "Export Filtered Judge Feedback…", "絞り込んだ評価フィードバックを書き出す…"
                        )(lang)) {
                            export(Set(traces.map(\.id)), feedback: true)
                        }
                        .disabled(!traces.contains(where: hasJudgeResults))
                        Divider()
                        Button(LocalizedText("删除选中追踪…", "刪除選取的追蹤…", "Delete Selected Trace…", "選択したトレースを削除…")(lang), role: .destructive) {
                            pendingDeletion = selectedTrace.id
                        }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .disabled(selectedTrace == nil)
                .accessibilityLabel(LocalizedText("追踪操作", "追蹤動作", "Trace actions", "トレース操作")(lang))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            Divider()
            ScrollView {
                LazyVStack(spacing: 4) {
                    ForEach(traces) { trace in
                        traceRow(trace, selected: selectedTrace?.id == trace.id)
                    }
                }
                .padding(8)
            }
        }
        .frame(minWidth: 225, idealWidth: 290, maxWidth: 310)
    }

    private func traceRow(_ trace: AgentTrace, selected: Bool) -> some View {
        Button { selection = trace.id } label: {
            VStack(alignment: .leading, spacing: 5) {
                Text(AgentTraceFormat.traceTitle(trace))
                    .font(.subheadline.weight(.semibold))
                    .lineLimit(2)
                HStack(spacing: 5) {
                    AgentTraceStateBadge(state: AgentTraceState(trace), language: lang)
                    Text(trace.agent)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    Text(AgentTraceFormat.duration(trace.durationMilliseconds, lang))
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Text(trace.startedAt.formatted(.dateTime.month().day().hour().minute().locale(lang.locale)))
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                HStack(spacing: 5) {
                    let human = trace.scores.filter { $0.source == "human" }.max { $0.createdAt < $1.createdAt }
                    Label(
                        human.map { "\(AgentScoreDisplay.title($0, lang)) \(AgentScoreDisplay.value($0, lang))" }
                            ?? LocalizedText("待人工评分", "待人工評分", "Awaiting review", "手動評価待ち")(lang),
                        systemImage: human == nil ? "circle.dashed" : "checkmark.circle"
                    )
                    .lineLimit(1)
                    Spacer(minLength: 0)
                    if trace.scores.contains(where: { $0.source == "rule" }) {
                        Text(LocalizedText("规则评分", "規則評分", "Rule scores", "ルール評価")(lang))
                            .lineLimit(1)
                    }
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Color.purple.opacity(0.13) : Color.clear, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func hasJudgeResults(_ trace: AgentTrace) -> Bool {
        trace.observations.contains { $0.judge != nil }
    }

    private func export(_ ids: Set<UUID>, feedback: Bool = false) {
        Task { @MainActor in
            let panel = NSSavePanel()
            panel.allowedContentTypes = [.json]
            panel.nameFieldStringValue = feedback ? "finch-judge-feedback.json" : (ids.count == 1 ? "finch-trace.json" : "finch-traces.json")
            guard await panel.begin() == .OK, let destination = panel.url else { return }
            do {
                let data = try feedback ? service.exportJudgeFeedback(ids) : service.exportTraces(ids)
                try data.write(to: destination, options: .atomic)
            } catch {
                exportError = LocalizedText(
                    "请检查订阅权限和保存位置，然后重试。",
                    "請檢查訂閱權限和儲存位置，然後重試。",
                    "Check your subscription access and the save location, then try again.",
                    "サブスクリプションと保存先を確認して、もう一度お試しください。"
                )(lang)
            }
        }
    }
}

private struct AgentTraceInspectorView: View {
    let trace: AgentTrace
    let service: AgentObservabilityService
    let language: ResolvedLanguage
    let focusObservationID: UUID?

    @State private var focusedObservation: UUID?
    @State private var showTimeline = true
    @State private var scoreTarget: AgentTraceScoreTarget?

    private var lang: ResolvedLanguage { language }

    init(trace: AgentTrace, service: AgentObservabilityService, language: ResolvedLanguage, focusObservationID: UUID?) {
        self.trace = trace
        self.service = service
        self.language = language
        self.focusObservationID = focusObservationID
        _focusedObservation = State(initialValue: focusObservationID)
    }

    var body: some View {
        VSplitView {
            VStack(alignment: .leading, spacing: 0) {
                traceHeading
                Divider()
                ScrollViewReader { scroll in
                    ScrollView {
                        let duration = trace.durationMilliseconds
                        LazyVStack(spacing: 2) {
                            Button {
                                focusedObservation = nil
                            } label: {
                                Label(LocalizedText("追踪详情", "追蹤詳細資料", "Trace details", "トレースの詳細")(lang), systemImage: "point.3.connected.trianglepath.dotted")
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(focusedObservation == nil ? Color.purple : Color.primary)
                                    .padding(.vertical, 5)
                                    .padding(.horizontal, 8)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .background(focusedObservation == nil ? Color.purple.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 6))
                                    .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityAddTraits(focusedObservation == nil ? [.isSelected] : [])
                            ForEach(AgentTraceTreeRow.tree(trace.observations)) { row in
                                observationRow(row, traceDuration: duration)
                                    .id(row.id)
                            }
                        }
                        .padding(8)
                    }
                    .onChange(of: focusObservationID, initial: true) { _, id in
                        if let id, trace.observations.contains(where: { $0.id == id }) {
                            focusedObservation = id
                            scroll.scrollTo(id, anchor: .center)
                        } else {
                            focusedObservation = nil
                        }
                    }
                }
            }
            .frame(minHeight: 145, idealHeight: focusedObservation == nil ? 295 : 175)
            ScrollView {
                if let observation = trace.observations.first(where: { $0.id == focusedObservation }) {
                    observationDetail(observation)
                } else {
                    traceDetail
                }
            }
            .frame(minHeight: 170, idealHeight: focusedObservation == nil ? 295 : 390)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .sheet(item: $scoreTarget) { target in
            AgentTraceScoreEditor(service: service, trace: trace, observationID: target.observationID, language: lang)
        }
    }

    private var traceHeading: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top, spacing: 10) {
                Text(AgentTraceFormat.traceTitle(trace))
                    .font(.title3.weight(.semibold))
                    .lineLimit(2)
                    .textSelection(.enabled)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                Button {
                    scoreTarget = AgentTraceScoreTarget(observationID: nil)
                } label: {
                    Label(LocalizedText("评分", "評分", "Score", "評価")(lang), systemImage: "star.bubble")
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            HStack(spacing: 6) {
                AgentTraceStateBadge(state: AgentTraceState(trace), language: lang)
                Text(trace.agent).lineLimit(1)
                Text("·")
                Text(AgentTraceFormat.duration(trace.durationMilliseconds, lang)).monospacedDigit()
                Spacer(minLength: 2)
                Toggle(isOn: $showTimeline) {
                    Label(LocalizedText("时间线", "時間軸", "Timeline", "タイムライン")(lang), systemImage: "timeline.selection")
                        .lineLimit(1)
                }
                .toggleStyle(.button)
                .controlSize(.small)
            }
            .font(.caption)
            .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    private func observationRow(_ row: AgentTraceTreeRow, traceDuration: Double) -> some View {
        let observation = row.observation
        let selected = focusedObservation == observation.id
        let failed = observation.error != nil || AgentTraceState.isFailure(observation.status)
        return Button { focusedObservation = observation.id } label: {
            HStack(spacing: 4) {
                Color.clear.frame(width: CGFloat(min(row.depth, 7)) * 9, height: 1)
                Image(systemName: observationKindIcon(observation.kind))
                    .font(.caption2)
                    .foregroundStyle(failed ? Color.red : Color.purple)
                    .frame(width: 13)
                Text(observation.name)
                    .font(.caption.weight(selected ? .semibold : .regular))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if let judge = observation.judge {
                    AgentJudgeScoreBadge(review: judge, language: lang)
                }
                if showTimeline {
                    timelineBar(observation, traceDuration: traceDuration, failed: failed)
                        .frame(width: 104, height: 8)
                        .accessibilityHidden(true)
                }
                Text(AgentTraceFormat.duration(observation.durationMilliseconds, lang))
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .frame(width: 54, alignment: .trailing)
            }
            .padding(.vertical, 5)
            .padding(.horizontal, 6)
            .background(selected ? Color.purple.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 6))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
        .help(observation.name)
    }

    private func timelineBar(_ observation: AgentObservation, traceDuration: Double, failed: Bool) -> some View {
        let total = max(1, traceDuration)
        let start = min(1, max(0, observation.startedAt.timeIntervalSince(trace.startedAt) * 1_000 / total))
        let length = min(1, max(0, observation.durationMilliseconds / total))
        return GeometryReader { geo in
            let width = max(1, geo.size.width)
            let startX = min(max(0, width - 3), width * start)
            ZStack(alignment: .leading) {
                Capsule().fill(Color.secondary.opacity(0.12))
                Capsule()
                    .fill(failed ? Color.red.opacity(0.75) : Color.purple.opacity(0.72))
                    .frame(width: min(width - startX, max(3, length * width)))
                    .offset(x: startX)
            }
        }
    }

    private var traceDetail: some View {
        VStack(alignment: .leading, spacing: 12) {
            detailHeader(
                LocalizedText("追踪详情", "追蹤詳細資料", "Trace details", "トレースの詳細")(lang),
                observationID: nil
            )
            detailRow(LocalizedText("追踪 ID", "追蹤 ID", "Trace ID", "トレース ID")(lang), trace.id.uuidString)
            detailRow(LocalizedText("会话", "工作階段", "Session", "セッション")(lang), trace.session)
            if let turn = trace.turnID {
                detailRow(LocalizedText("轮次", "輪次", "Turn", "ターン")(lang), turn)
            }
            if let project = trace.project {
                detailRow(LocalizedText("项目", "專案", "Project", "プロジェクト")(lang), project)
            }
            detailRow(LocalizedText("开始时间", "開始時間", "Started", "開始")(lang), trace.startedAt.formatted(.dateTime.locale(lang.locale)))
            detailRow(LocalizedText("状态", "狀態", "Status", "状態")(lang), trace.status)
            let measuredTokens = trace.observations.contains { $0.tokens != nil || $0.inputTokens != nil || $0.outputTokens != nil }
            if measuredTokens {
                detailRow("Tokens", trace.totalTokens.formatted(.number.locale(lang.locale)))
            }
            if trace.observations.contains(where: { $0.costUSD != nil }) {
                detailRow(LocalizedText("成本", "成本", "Cost", "コスト")(lang), AgentTraceFormat.cost(trace.totalCostUSD, lang))
            }
            scoreList(trace.scores.filter { $0.observationID == nil })
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func observationDetail(_ observation: AgentObservation) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            detailHeader(observation.name, observationID: observation.id)
            AgentJudgeDiagnosticView(service: service, traceID: trace.id, observation: observation, language: lang)
                .id(observation.id)
            detailRow(LocalizedText("类型", "類型", "Type", "種類")(lang), observationKindTitle(observation.kind))
            detailRow(LocalizedText("步骤 ID", "步驟 ID", "Observation ID", "観測 ID")(lang), observation.id.uuidString)
            if let parent = observation.parentObservationID {
                detailRow(LocalizedText("上级步骤", "上層步驟", "Parent", "親の観測")(lang), parent.uuidString)
            }
            detailRow(LocalizedText("状态", "狀態", "Status", "状態")(lang), observation.status)
            detailRow(LocalizedText("延迟", "延遲", "Latency", "遅延")(lang), AgentTraceFormat.duration(observation.durationMilliseconds, lang))
            if let model = observation.model { detailRow(LocalizedText("模型", "模型", "Model", "モデル")(lang), model) }
            if let tokens = observation.tokens { detailRow("Tokens", tokens.formatted(.number.locale(lang.locale))) }
            if let tokens = observation.inputTokens { detailRow(LocalizedText("输入 Token", "輸入 Token", "Input tokens", "入力トークン")(lang), tokens.formatted(.number.locale(lang.locale))) }
            if let tokens = observation.outputTokens { detailRow(LocalizedText("输出 Token", "輸出 Token", "Output tokens", "出力トークン")(lang), tokens.formatted(.number.locale(lang.locale))) }
            if let cost = observation.costUSD { detailRow(LocalizedText("成本", "成本", "Cost", "コスト")(lang), AgentTraceFormat.cost(cost, lang)) }
            payloadBlock(LocalizedText("输入", "輸入", "Input", "入力")(lang), observation.input)
            payloadBlock(LocalizedText("输出", "輸出", "Output", "出力")(lang), observation.output)
            if let error = observation.error {
                payloadBlock(LocalizedText("错误", "錯誤", "Error", "エラー")(lang), error, isError: true)
            }
            scoreList(trace.scores.filter { $0.observationID == observation.id })
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func detailHeader(_ title: String, observationID: UUID?) -> some View {
        HStack(alignment: .top) {
            Text(title).font(.headline).textSelection(.enabled)
            Spacer()
            Button {
                scoreTarget = AgentTraceScoreTarget(observationID: observationID)
            } label: {
                Label(LocalizedText("添加评分…", "新增評分…", "Add Score…", "スコアを追加…")(lang), systemImage: "plus.circle")
                    .lineLimit(1)
            }
            .controlSize(.small)
        }
    }

    private func detailRow(_ title: String, _ value: String) -> some View {
        HStack(alignment: .top, spacing: 10) {
            Text(title).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                .frame(width: 94, alignment: .leading)
            Text(value).font(.caption).textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
    }

    private func payloadBlock(_ title: String, _ payload: String?, isError: Bool = false) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.subheadline.weight(.semibold))
            if let payload, !payload.isEmpty {
                Text(payload)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(isError ? Color.red : Color.primary)
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 6))
            } else {
                Text(LocalizedText("无已记录内容", "無已記錄內容", "No recorded content", "記録された内容はありません")(lang))
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private func scoreList(_ scores: [AgentScore]) -> some View {
        AgentScoreHistoryView(scores: scores, service: service, traceID: trace.id, language: lang)
    }

    private func observationKindIcon(_ kind: AgentObservationKind) -> String {
        switch kind {
        case .session: "rectangle.stack"
        case .span: "point.topleft.down.to.point.bottomright.curvepath"
        case .tool: "wrench.and.screwdriver"
        case .generation: "sparkles"
        case .event: "bolt.circle"
        }
    }

    private func observationKindTitle(_ kind: AgentObservationKind) -> String {
        switch kind {
        case .session: LocalizedText("会话", "工作階段", "Session", "セッション")(lang)
        case .span: LocalizedText("跨度", "跨度", "Span", "スパン")(lang)
        case .tool: LocalizedText("工具调用", "工具呼叫", "Tool call", "ツール呼び出し")(lang)
        case .generation: LocalizedText("模型生成", "模型生成", "Generation", "生成")(lang)
        case .event: LocalizedText("事件", "事件", "Event", "イベント")(lang)
        }
    }
}

private struct AgentTraceTreeRow: Identifiable {
    var id: UUID { observation.id }
    let observation: AgentObservation
    let depth: Int

    static func tree(_ observations: [AgentObservation]) -> [Self] {
        let ids = Set(observations.map(\.id))
        var roots: [AgentObservation] = []
        var children: [UUID: [AgentObservation]] = [:]
        for observation in observations {
            if let parent = observation.parentObservationID, parent != observation.id, ids.contains(parent) {
                children[parent, default: []].append(observation)
            } else {
                roots.append(observation)
            }
        }
        var visited = Set<UUID>()
        var rows: [Self] = []
        // Fall back to source order for any components without a root, such as a legacy cycle.
        for root in roots + observations where !visited.contains(root.id) {
            var stack = [Self(observation: root, depth: 0)]
            while let row = stack.popLast() {
                guard visited.insert(row.id).inserted else { continue }
                rows.append(row)
                for child in (children[row.id] ?? []).reversed() {
                    stack.append(Self(observation: child, depth: row.depth + 1))
                }
            }
        }
        return rows
    }
}

private struct AgentTraceScoreTarget: Identifiable {
    let id = UUID()
    let observationID: UUID?
}
