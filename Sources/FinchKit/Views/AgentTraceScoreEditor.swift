import SwiftUI

struct AgentTraceScoreEditor: View {
    let service: AgentObservabilityService
    let trace: AgentTrace
    var observationID: UUID? = nil
    let language: ResolvedLanguage

    @Environment(\.dismiss) private var dismiss
    @State private var metric: Metric = .correctness
    @State private var rating: Int?
    @State private var completed: Bool?
    @State private var verdict = ""
    @State private var customName = ""
    @State private var customValue = ""
    @State private var comment = ""
    @State private var failed = false

    private var lang: ResolvedLanguage { language }
    private var observation: AgentObservation? {
        trace.observations.first { $0.id == observationID }
    }
    private var output: String? {
        observationID == nil ? trace.observations.last(where: { $0.output != nil })?.output : observation?.output
    }
    private var scoreName: String {
        metric == .custom ? customName.trimmingCharacters(in: .whitespacesAndNewlines) : metric.rawValue
    }
    private var scoreValue: Double? {
        switch metric {
        case .correctness, .helpfulness:
            rating.map(Double.init)
        case .taskCompleted:
            completed.map { $0 ? 1 : 0 }
        case .verdict:
            ["pass": 1.0, "review": 0.5, "fail": 0.0][verdict]
        case .custom:
            if let number = try? Double(
                customValue.trimmingCharacters(in: .whitespacesAndNewlines),
                format: .number.locale(lang.locale)
            ), number.isFinite {
                number
            } else {
                nil
            }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    context
                    Picker(LocalizedText("评分指标", "評分指標", "Metric", "評価項目")(lang), selection: $metric) {
                        ForEach(Metric.allCases) { item in
                            Text(item.title(lang)).tag(item)
                        }
                    }
                    Text(metric.explanation(lang))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    scoreInput
                    TextField(
                        LocalizedText("评语（可选）", "評語（選填）", "Comment (optional)", "コメント（任意）")(lang),
                        text: $comment,
                        axis: .vertical
                    )
                    .lineLimit(3...6)
                    if failed {
                        Text(LocalizedText(
                            "无法保存评分，请确认此运行和订阅仍可用。",
                            "無法儲存評分，請確認此執行和訂閱仍可使用。",
                            "Couldn't save the score. Check that this run and your access are still available.",
                            "スコアを保存できませんでした。実行履歴と利用権限を確認してください。"
                        )(lang))
                        .font(.caption)
                        .foregroundStyle(.red)
                    }
                }
                .padding(20)
            }
            .frame(maxHeight: 460)
            Divider()
            HStack {
                Spacer()
                Button(LocalizedText("取消", "取消", "Cancel", "キャンセル")(lang), role: .cancel) {
                    dismiss()
                }
                Button(LocalizedText("保存评分", "儲存評分", "Save Score", "スコアを保存")(lang), action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(scoreName.isEmpty || scoreValue == nil)
            }
            .padding(16)
        }
        .textFieldStyle(.roundedBorder)
        .frame(width: 420)
    }

    private var context: some View {
        VStack(alignment: .leading, spacing: 7) {
            Text(LocalizedText("人工评分", "人工評分", "Human score", "手動評価")(lang))
                .font(.headline)
            Text(observation?.name ?? AgentTraceFormat.traceTitle(trace))
                .font(.subheadline.weight(.medium))
                .lineLimit(2)
                .textSelection(.enabled)
            Text(trace.agent)
                .font(.caption)
                .foregroundStyle(.secondary)
            if let output, !output.isEmpty {
                DisclosureGroup(LocalizedText("查看已记录输出", "查看已記錄輸出", "View recorded output", "記録された出力を表示")(lang)) {
                    Text(output)
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.top, 6)
                }
                .font(.caption)
            } else {
                Text(LocalizedText(
                    "此运行未记录输出，可根据你实际看到的结果评分。",
                    "此執行未記錄輸出，可依你實際看到的結果評分。",
                    "No output was recorded. Score the result you observed.",
                    "出力の記録はありません。実際に確認した結果を評価できます。"
                )(lang))
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
    }

    @ViewBuilder
    private var scoreInput: some View {
        switch metric {
        case .correctness, .helpfulness:
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    ForEach(1...5, id: \.self) { number in
                        Button {
                            rating = number
                        } label: {
                            Text(number.formatted(.number.locale(lang.locale)))
                                .font(.body.weight(.semibold).monospacedDigit())
                                .frame(maxWidth: .infinity)
                                .frame(height: 32)
                                .background(rating == number ? Color.accentColor.opacity(0.16) : Color.secondary.opacity(0.08), in: RoundedRectangle(cornerRadius: 7))
                                .overlay {
                                    RoundedRectangle(cornerRadius: 7)
                                        .stroke(rating == number ? Color.accentColor : .clear, lineWidth: 1)
                                }
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(number) / 5")
                        .accessibilityAddTraits(rating == number ? [.isSelected] : [])
                    }
                }
                HStack {
                    Text(LocalizedText("1 · 最低", "1 · 最低", "1 · Lowest", "1 · 最低")(lang))
                    Spacer()
                    Text(LocalizedText("5 · 最高", "5 · 最高", "5 · Highest", "5 · 最高")(lang))
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        case .taskCompleted:
            Picker(LocalizedText("完成情况", "完成情況", "Completion", "完了状況")(lang), selection: $completed) {
                Text(LocalizedText("请选择", "請選擇", "Choose", "選択してください")(lang)).tag(nil as Bool?)
                Text(LocalizedText("已完成", "已完成", "Completed", "完了")(lang)).tag(true as Bool?)
                Text(LocalizedText("未完成", "未完成", "Incomplete", "未完了")(lang)).tag(false as Bool?)
            }
        case .verdict:
            Picker(LocalizedText("评价", "評價", "Verdict", "判定")(lang), selection: $verdict) {
                Text(LocalizedText("请选择", "請選擇", "Choose", "選択してください")(lang)).tag("")
                Text(LocalizedText("通过", "通過", "Pass", "合格")(lang)).tag("pass")
                Text(LocalizedText("需要复核", "需要複核", "Needs review", "要確認")(lang)).tag("review")
                Text(LocalizedText("未通过", "未通過", "Fail", "不合格")(lang)).tag("fail")
            }
        case .custom:
            VStack(spacing: 10) {
                TextField(LocalizedText("评分名称", "評分名稱", "Score name", "スコア名")(lang), text: $customName)
                TextField(LocalizedText("数值", "數值", "Numeric value", "数値")(lang), text: $customValue)
            }
        }
    }

    private func save() {
        guard let scoreValue else { return }
        if service.score(
            traceID: trace.id,
            observationID: observationID,
            name: scoreName,
            value: scoreValue,
            comment: comment,
            dataType: metric.dataType,
            stringValue: metric == .verdict ? verdict : nil
        ) != nil {
            dismiss()
        } else {
            failed = true
        }
    }

    private enum Metric: String, CaseIterable, Identifiable {
        case correctness, helpfulness, taskCompleted = "task_completed", verdict, custom

        var id: Self { self }

        var dataType: AgentScoreDataType {
            switch self {
            case .taskCompleted: .boolean
            case .verdict: .categorical
            default: .numeric
            }
        }

        func title(_ lang: ResolvedLanguage) -> String {
            switch self {
            case .correctness: LocalizedText("正确性", "正確性", "Correctness", "正確性")(lang)
            case .helpfulness: LocalizedText("有用性", "有用性", "Helpfulness", "有用性")(lang)
            case .taskCompleted: LocalizedText("任务完成", "任務完成", "Task completion", "タスク完了")(lang)
            case .verdict: LocalizedText("结果评价", "結果評價", "Verdict", "結果判定")(lang)
            case .custom: LocalizedText("自定义数值", "自訂數值", "Custom number", "カスタム数値")(lang)
            }
        }

        func explanation(_ lang: ResolvedLanguage) -> String {
            switch self {
            case .correctness:
                LocalizedText("根据实际结果的准确程度，选择 1–5 分。", "依實際結果的準確程度，選擇 1–5 分。", "Rate the accuracy of the result from 1 to 5.", "結果の正確さを 1〜5 で評価します。")(lang)
            case .helpfulness:
                LocalizedText("根据结果对完成目标的帮助，选择 1–5 分。", "依結果對完成目標的幫助，選擇 1–5 分。", "Rate how useful the result was from 1 to 5.", "目標の達成に役立った度合いを 1〜5 で評価します。")(lang)
            case .taskCompleted:
                LocalizedText("记录 Agent 是否完成了你的任务目标。", "記錄 Agent 是否完成了你的任務目標。", "Record whether the agent achieved your task goal.", "Agent がタスクの目標を達成したかを記録します。")(lang)
            case .verdict:
                LocalizedText("将结果标记为通过、需要复核或未通过。", "將結果標記為通過、需要複核或未通過。", "Mark the result as pass, needs review, or fail.", "結果を合格、要確認、不合格で判定します。")(lang)
            case .custom:
                LocalizedText("填写指标名称及分数。同一指标请使用一致的评分尺度。", "填寫指標名稱及分數。同一指標請使用一致的評分尺度。", "Enter a metric and score using a consistent scale.", "評価項目と数値を入力します。同じ項目では尺度を統一してください。")(lang)
            }
        }
    }
}
