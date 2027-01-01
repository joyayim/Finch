import SwiftUI

struct AgentEvaluationStudio: View {
    let service: AgentObservabilityService
    let language: ResolvedLanguage
    @State private var selection: UUID?
    @State private var comparisonID: UUID?
    @State private var selectedItemID: UUID?
    @State private var sheet: EvaluationSheet?
    @State private var pendingDeletion: AgentEvaluationRun?
    @State private var lastExactMatchCount: Int?

    private var run: AgentEvaluationRun? { service.evaluationRuns.first { $0.id == selection } }
    private var usableDatasets: [AgentDataset] { service.datasets.filter { !$0.items.isEmpty } }

    var body: some View {
        HSplitView {
            AgentStudioSidebar(title: tr("Evaluations", "评估"), actionTitle: tr("Create review run", "新建评估"), actionDisabled: usableDatasets.isEmpty, onAdd: {
                sheet = .create
            }, selection: $selection) {
                ForEach(service.evaluationRuns) { run in
                    AgentStudioRow(title: run.name, subtitle: run.datasetName, symbol: "checklist")
                        .tag(run.id)
                }
            }
            if let run {
                ScrollView {
                    details(run)
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minWidth: 375)
            } else {
                ContentUnavailableView(tr("No evaluation selected", "未选择评估"), systemImage: "checklist", description: Text(
                    usableDatasets.isEmpty
                    ? tr("Add examples in Datasets before starting an evaluation.", "请先在数据集中添加样本，再开始评估。")
                    : tr("Create an offline run to review outputs and record scores.", "新建离线评估，检查输出并记录分数。")
                ))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { selection = selection ?? service.evaluationRuns.first?.id }
        .onChange(of: selection) { _, _ in
            selectedItemID = nil
            comparisonID = nil
            lastExactMatchCount = nil
        }
        .sheet(item: $sheet) { page in
            switch page {
            case .create:
                EvaluationRunEditor(language: language, datasets: usableDatasets) { datasetID, name, linkOutputs in
                    guard let saved = service.createEvaluationRun(
                        datasetID: datasetID,
                        name: name,
                        linkTraceOutputs: linkOutputs
                    ) else { return }
                    selection = saved.id
                    sheet = nil
                }
            case .output(let runID, let item):
                EvaluationOutputEditor(language: language, item: item) { value in
                    if service.setEvaluationRunItemOutput(runID: runID, itemID: item.id, actualOutput: studioOptional(value)) {
                        lastExactMatchCount = nil
                        sheet = nil
                    }
                }
            case .score(let runID, let item):
                EvaluationScoreEditor(language: language) { name, value, comment in
                    if service.scoreEvaluationRunItem(runID: runID, itemID: item.id, name: name, value: value, comment: studioOptional(comment)) != nil {
                        sheet = nil
                    }
                }
            }
        }
        .alert(tr("Delete evaluation?", "删除评估？"), isPresented: deletionPresented, presenting: pendingDeletion) { target in
            Button(tr("Delete", "删除"), role: .destructive) {
                service.deleteEvaluationRun(id: target.id)
                if selection == target.id { selection = service.evaluationRuns.first?.id }
            }
            Button(tr("Cancel", "取消"), role: .cancel) {}
        } message: { target in
            Text(tr("The saved outputs and scores for \(target.name) will be deleted.", "将删除 \(target.name) 中保存的输出和分数。"))
        }
    }

    private var deletionPresented: Binding<Bool> {
        Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } })
    }

    private func details(_ run: AgentEvaluationRun) -> some View {
        let comparisons = service.evaluationRuns.filter { $0.datasetID == run.datasetID && $0.id != run.id }
        let comparison = comparisons.first { $0.id == comparisonID }
        let item = run.items.first { $0.id == selectedItemID } ?? run.items.first
        return VStack(alignment: .leading, spacing: 16) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text(run.name).font(.title2.bold()).lineLimit(1)
                    Label(run.datasetName, systemImage: "tray.2").font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(role: .destructive) { pendingDeletion = run } label: {
                    Label(tr("Delete evaluation", "删除评估"), systemImage: "trash").labelStyle(.iconOnly)
                }
                .help(tr("Delete evaluation", "删除评估"))
            }
            Text(tr("Offline review. This run does not call any model or run agent tools.", "离线评估。此运行不会调用模型或执行 Agent 工具。"))
                .font(.caption).foregroundStyle(.secondary)
            HStack(spacing: 20) {
                let recorded = run.items.filter { $0.actualOutput != nil }.count
                let scored = run.items.filter { !$0.scores.isEmpty }.count
                Label(tr("Outputs: \(recorded)/\(run.items.count)", "已记录输出：\(recorded)/\(run.items.count)"), systemImage: "doc.text")
                Label(tr("Reviewed: \(scored)/\(run.items.count)", "已评估：\(scored)/\(run.items.count)"), systemImage: "checkmark.circle")
            }
            .font(.subheadline)
            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    Text(tr("Scores 1 for matching text and 0 for different text. Examples without an expected or actual output are skipped.", "文本相同得 1 分，不同得 0 分。缺少预期或实际输出的样本会跳过。"))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack {
                        Button(tr("Score exact matches", "运行精确匹配")) {
                            lastExactMatchCount = service.runExactMatchEvaluation(runID: run.id)
                        }
                        .disabled(!run.items.contains { $0.expectedOutput != nil && $0.actualOutput != nil })
                        if let lastExactMatchCount {
                            Text(tr("Examples scored in last pass: \(lastExactMatchCount)", "上次评分的样本数：\(lastExactMatchCount)"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } label: {
                Label(tr("Exact match", "精确匹配"), systemImage: "equal.circle")
            }
            if !comparisons.isEmpty {
                Picker(tr("Compare with", "对比评估"), selection: $comparisonID) {
                    Text(tr("No comparison", "不对比")).tag(nil as UUID?)
                    ForEach(comparisons) { candidate in
                        Text("\(candidate.name) · \(candidate.createdAt.formatted(.dateTime.month().day().hour().minute().locale(language.locale)))")
                            .tag(candidate.id as UUID?)
                    }
                }
            }
            if let comparison {
                scoreComparison(run, against: comparison)
            }
            if let item {
                Picker(tr("Example", "样本"), selection: Binding(
                    get: { item.id },
                    set: { selectedItemID = $0 }
                )) {
                    ForEach(Array(run.items.enumerated()), id: \.element.id) { number, item in
                        let summary = item.input.split(whereSeparator: \.isNewline).first ?? ""
                        Text("\(number + 1) · \(summary.prefix(70))").tag(item.id)
                    }
                }
                exampleDetails(item, run: run, comparison: comparison)
            }
        }
    }

    private func exampleDetails(_ item: AgentEvaluationRunItem, run: AgentEvaluationRun, comparison: AgentEvaluationRun?) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            AgentStudioTextBlock(title: tr("Input", "输入"), value: item.input, fallback: "—")
            AgentStudioTextBlock(title: tr("Expected output", "预期输出"), value: item.expectedOutput, fallback: "—")
            HStack {
                Spacer()
                Button(tr("Edit actual output", "编辑实际输出")) { sheet = .output(run.id, item) }
                Button(tr("Add score", "添加分数")) { sheet = .score(run.id, item) }
                    .disabled(item.actualOutput == nil)
            }
            AgentStudioTextBlock(title: tr("Actual output", "实际输出"), value: item.actualOutput, fallback: tr("No output recorded", "尚未记录输出"))
            if let comparison {
                let matchingItem = comparison.items.first { $0.datasetItemID == item.datasetItemID }
                AgentStudioTextBlock(
                    title: tr("Actual output · \(comparison.name)", "实际输出 · \(comparison.name)"),
                    value: matchingItem?.actualOutput,
                    fallback: matchingItem == nil ? tr("Example not in this run", "此次评估没有此样本") : tr("No output recorded", "尚未记录输出")
                )
            }
            ForEach(item.scores.reversed()) { score in
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(metricTitle(MetricKey(score))).font(.subheadline.weight(.semibold))
                            Text(score.source == "exact_match" ? tr("Automatic", "自动评分") : tr("Human", "人工评分"))
                                .font(.caption).foregroundStyle(.secondary)
                        }
                        if let comment = score.comment {
                            Text(comment).foregroundStyle(.secondary).textSelection(.enabled)
                        }
                    }
                    Spacer()
                    Text(format(score.value)).monospacedDigit()
                }
                .padding(8)
                .background(.quaternary.opacity(0.45), in: RoundedRectangle(cornerRadius: 6))
            }
        }
    }

    private func scoreComparison(_ run: AgentEvaluationRun, against comparison: AgentEvaluationRun) -> some View {
        let baselineIDs = Set(comparison.items.map(\.datasetItemID))
        let commonIDs = Set(run.items.map(\.datasetItemID)).intersection(baselineIDs)
        let current = scores(in: run, itemIDs: commonIDs)
        let baseline = scores(in: comparison, itemIDs: commonIDs)
        let metrics = Set(current.keys).union(baseline.keys)
            .sorted { metricTitle($0).localizedStandardCompare(metricTitle($1)) == .orderedAscending }
        return GroupBox {
            VStack(alignment: .leading, spacing: 8) {
                Text(tr("Average of the latest score per metric on shared examples. Counts show scored examples.", "按共同样本的每项最新分数取平均值。括号内是已评分的样本数。"))
                    .font(.caption).foregroundStyle(.secondary)
                if metrics.isEmpty {
                    Text(tr("No scores on shared examples yet.", "共同样本尚无分数。"))
                        .font(.caption).foregroundStyle(.secondary)
                } else {
                    Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 7) {
                        GridRow {
                            Text(tr("Metric", "评分项"))
                            Text(run.name).lineLimit(1)
                            Text(comparison.name).lineLimit(1)
                        }
                        .font(.subheadline.weight(.semibold))
                        Divider().gridCellUnsizedAxes(.horizontal)
                        ForEach(metrics, id: \.self) { metric in
                            GridRow {
                                Text(metricTitle(metric))
                                Text(formattedAverage(current[metric] ?? [])).monospacedDigit()
                                Text(formattedAverage(baseline[metric] ?? [])).monospacedDigit()
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        } label: {
            Text(tr("Score comparison", "分数对比"))
        }
    }

    private func scores(in run: AgentEvaluationRun, itemIDs: Set<UUID>) -> [MetricKey: [Double]] {
        var metrics: [MetricKey: [Double]] = [:]
        for item in run.items where itemIDs.contains(item.datasetItemID) {
            var latest: [MetricKey: AgentEvaluationScore] = [:]
            for score in item.scores where score.value.isFinite {
                let key = MetricKey(score)
                if latest[key].map({ $0.createdAt <= score.createdAt }) ?? true {
                    latest[key] = score
                }
            }
            for (key, score) in latest { metrics[key, default: []].append(score.value) }
        }
        return metrics
    }

    private func metricTitle(_ key: MetricKey) -> String {
        key.isExactMatch ? tr("Exact match", "精确匹配") : key.name
    }

    private func formattedAverage(_ values: [Double]) -> String {
        guard !values.isEmpty else { return "—" }
        let average = values.reduce(0.0) { $0 + $1 / Double(values.count) }
        return "\(format(average)) (\(values.count))"
    }

    private func format(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...3)).locale(language.locale))
    }

    private func tr(_ en: String, _ zh: String) -> String { studioText(language, en, zh) }

    private struct MetricKey: Hashable {
        let name: String
        let isExactMatch: Bool

        init(_ score: AgentEvaluationScore) {
            name = score.name
            isExactMatch = score.source == "exact_match"
        }
    }

    private enum EvaluationSheet: Identifiable {
        case create
        case output(UUID, AgentEvaluationRunItem)
        case score(UUID, AgentEvaluationRunItem)

        var id: String {
            switch self {
            case .create: return "create"
            case .output(_, let item): return "output-\(item.id.uuidString)"
            case .score(_, let item): return "score-\(item.id.uuidString)"
            }
        }
    }
}

private struct EvaluationRunEditor: View {
    let language: ResolvedLanguage
    let datasets: [AgentDataset]
    let onSave: (UUID, String, Bool) -> Void
    @State private var datasetID: UUID?
    @State private var name = ""
    @State private var linkOutputs = true
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AgentStudioForm(
            title: tr("Create offline review run", "新建离线评估"),
            language: language,
            canSave: datasetID != nil && !studioTrim(name).isEmpty,
            onCancel: { dismiss() },
            onSave: { if let datasetID { onSave(datasetID, name, linkOutputs) } }
        ) {
            TextField(tr("Run name", "评估名称"), text: $name)
            Picker(tr("Dataset", "数据集"), selection: $datasetID) {
                Text(tr("Select dataset", "选择数据集")).tag(nil as UUID?)
                ForEach(datasets) { dataset in
                    Text(dataset.name).tag(dataset.id as UUID?)
                }
            }
            Toggle(tr("Use outputs from linked traces when available", "优先使用关联追踪中已记录的输出"), isOn: $linkOutputs)
            Text(tr("You can paste actual outputs and score them by hand. No model or agent is run automatically.", "你可以粘贴实际输出并手动评分。这个流程不会自动调用模型或运行 Agent。"))
                .font(.caption).foregroundStyle(.secondary)
        }
        .onAppear { datasetID = datasets.first?.id }
    }

    private func tr(_ en: String, _ zh: String) -> String { studioText(language, en, zh) }
}

private struct EvaluationOutputEditor: View {
    let language: ResolvedLanguage
    let item: AgentEvaluationRunItem
    let onSave: (String) -> Void
    @State private var value = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AgentStudioForm(
            title: tr("Edit actual output", "编辑实际输出"),
            language: language,
            canSave: studioOptional(value) != item.actualOutput,
            onCancel: { dismiss() },
            onSave: { onSave(value) }
        ) {
            AgentStudioEditor(title: tr("Actual output", "实际输出"), text: $value, minimumHeight: 220)
            if !item.scores.isEmpty {
                Text(tr("Changing this output clears the scores for this example.", "修改输出会清除此样本的已有分数。"))
                    .font(.caption).foregroundStyle(.secondary)
            }
        }
        .onAppear { value = item.actualOutput ?? "" }
    }

    private func tr(_ en: String, _ zh: String) -> String { studioText(language, en, zh) }
}

private struct EvaluationScoreEditor: View {
    let language: ResolvedLanguage
    let onSave: (String, Double, String) -> Void
    @State private var name = ""
    @State private var value = ""
    @State private var comment = ""
    @Environment(\.dismiss) private var dismiss

    private var number: Double? {
        guard let number = Double(studioTrim(value)), number.isFinite else { return nil }
        return number
    }

    var body: some View {
        AgentStudioForm(
            title: tr("Add review score", "添加评估分数"),
            language: language,
            canSave: !studioTrim(name).isEmpty && number != nil,
            onCancel: { dismiss() },
            onSave: { if let number { onSave(name, number, comment) } }
        ) {
            TextField(tr("Metric name (e.g. Correctness)", "评分项（例如：正确性）"), text: $name)
            TextField(tr("Numeric score (e.g. 0.75)", "数值分数（例如：0.75）"), text: $value)
            AgentStudioEditor(title: tr("Comment (optional)", "备注（选填）"), text: $comment)
        }
    }

    private func tr(_ en: String, _ zh: String) -> String { studioText(language, en, zh) }
}
