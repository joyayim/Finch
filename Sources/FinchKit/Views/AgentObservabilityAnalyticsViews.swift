import SwiftUI

// Shared classifications for the overview, filter, and trace rows.
enum AgentTraceState: String, CaseIterable, Identifiable {
    case running, complete, error

    var id: Self { self }

    init(_ trace: AgentTrace) {
        if Self.isFailure(trace.status) {
            self = .error
        } else {
            self = trace.isComplete ? .complete : .running
        }
    }

    static func isFailure(_ status: String) -> Bool {
        let state = status.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        return ["error", "fail", "timeout"].contains { state.hasPrefix($0) }
    }

    var tint: Color {
        switch self {
        case .running: .blue
        case .complete: .green
        case .error: .red
        }
    }

    func title(_ lang: ResolvedLanguage) -> String {
        switch self {
        case .running: LocalizedText("运行中", "執行中", "Running", "実行中")(lang)
        case .complete: LocalizedText("已结束", "已結束", "Ended", "終了")(lang)
        case .error: LocalizedText("出错", "錯誤", "Error", "エラー")(lang)
        }
    }
}

enum AgentTracePeriod: CaseIterable, Identifiable {
    case lastDay, lastWeek, all

    var id: Self { self }

    var start: Date? {
        switch self {
        case .lastDay: Date().addingTimeInterval(-86_400)
        case .lastWeek: Calendar.current.date(byAdding: .day, value: -7, to: .now)
        case .all: nil
        }
    }

    func title(_ lang: ResolvedLanguage) -> String {
        switch self {
        case .lastDay: LocalizedText("过去 24 小时", "過去 24 小時", "Last 24 hours", "過去 24 時間")(lang)
        case .lastWeek: LocalizedText("过去 7 天", "過去 7 天", "Last 7 days", "過去 7 日間")(lang)
        case .all: LocalizedText("全部时间", "全部時間", "All time", "全期間")(lang)
        }
    }
}

enum AgentTraceFormat {
    static func duration(_ milliseconds: Double, _ lang: ResolvedLanguage) -> String {
        guard milliseconds.isFinite, milliseconds >= 0 else { return "—" }
        if milliseconds < 1_000 {
            return "\(milliseconds.formatted(.number.precision(.fractionLength(0)).locale(lang.locale))) ms"
        }
        return "\((milliseconds / 1_000).formatted(.number.precision(.fractionLength(0...2)).locale(lang.locale))) s"
    }

    static func cost(_ usd: Double, _ lang: ResolvedLanguage) -> String {
        guard usd.isFinite else { return "—" }
        return usd.formatted(.currency(code: "USD").precision(.fractionLength(2...6)).locale(lang.locale))
    }

    static func traceTitle(_ trace: AgentTrace) -> String {
        trace.task ?? trace.project ?? trace.session
    }
}

struct AgentTraceStateBadge: View {
    let state: AgentTraceState
    let language: ResolvedLanguage

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(state.tint).frame(width: 5, height: 5)
            Text(state.title(language))
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(state.tint.opacity(0.11), in: Capsule())
    }
}

struct AgentObservabilityOverviewView: View {
    let traces: [AgentTrace]
    let language: ResolvedLanguage
    let open: (AgentTrace) -> Void
    @State private var period: AgentTracePeriod = .lastWeek

    private var lang: ResolvedLanguage { language }
    private var metricsTraces: [AgentTrace] {
        guard let start = period.start else { return traces }
        return traces.filter { $0.startedAt >= start }
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                metrics(metricsTraces)
                if traces.isEmpty {
                    AgentObservabilityEmptyView(
                        title: LocalizedText("还没有追踪", "還沒有追蹤", "No traces yet", "トレースはまだありません")(lang),
                        message: LocalizedText("运行已连接的 Agent 后，追踪会显示在这里。", "執行已連接的 Agent 後，追蹤會顯示在這裡。", "Run a connected agent to see its traces here.", "接続済みの Agent を実行すると、ここにトレースが表示されます。")(lang),
                        icon: "waveform.path.ecg"
                    )
                    .frame(minHeight: 220)
                } else {
                    activityChart
                    recentTraces
                }
            }
            .padding(22)
        }
    }

    private func metrics(_ traces: [AgentTrace]) -> some View {
        let failedCount = traces.filter { AgentTraceState($0) == .error }.count
        var tokenTotal: Double?
        var costTotal: Double?
        for trace in traces {
            for observation in trace.observations {
                if let tokens = observation.tokens {
                    tokenTotal = (tokenTotal ?? 0) + Double(tokens)
                } else if observation.inputTokens != nil || observation.outputTokens != nil {
                    tokenTotal = (tokenTotal ?? 0) + Double(observation.inputTokens ?? 0) + Double(observation.outputTokens ?? 0)
                }
                if let cost = observation.costUSD {
                    costTotal = (costTotal ?? 0) + cost
                }
            }
        }
        let durations = traces.filter(\.isComplete).map(\.durationMilliseconds).sorted()
        let latency = durations.isEmpty ? nil : durations[max(0, Int(ceil(Double(durations.count) * 0.95)) - 1)]
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(LocalizedText("运行指标", "執行指標", "Run metrics", "実行指標")(lang))
                    .font(.headline)
                Spacer()
                Picker(LocalizedText("时间范围", "時間範圍", "Time range", "時間範囲")(lang), selection: $period) {
                    ForEach(AgentTracePeriod.allCases) { value in
                        Text(value.title(lang)).tag(value)
                    }
                }
                .labelsHidden()
                .fixedSize()
            }
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 140), spacing: 8)], spacing: 8) {
                metric(card: LocalizedText("追踪", "追蹤", "Traces", "トレース")(lang), value: traces.count.formatted(.number.locale(lang.locale)), icon: "point.3.connected.trianglepath.dotted", color: .purple)
                metric(card: LocalizedText("出错追踪", "錯誤追蹤", "Failed traces", "失敗トレース")(lang), value: failedCount.formatted(.number.locale(lang.locale)), icon: "exclamationmark.circle", color: .red)
                metric(card: LocalizedText("P95 延迟", "P95 延遲", "P95 latency", "P95 遅延")(lang), value: latency.map { AgentTraceFormat.duration($0, lang) } ?? "—", icon: "timer", color: .blue)
                metric(card: LocalizedText("已上报的 Token", "已回報的 Token", "Reported tokens", "報告済みトークン")(lang), value: tokenTotal?.formatted(.number.precision(.fractionLength(0)).locale(lang.locale)) ?? "—", icon: "number.square", color: .teal)
                metric(card: LocalizedText("已上报的成本", "已回報的成本", "Reported cost", "報告済みコスト")(lang), value: costTotal.map { AgentTraceFormat.cost($0, lang) } ?? "—", icon: "dollarsign.circle", color: .indigo)
            }
        }
    }

    private func metric(card: String, value: String, icon: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Label(card, systemImage: icon)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .font(.system(size: 21, weight: .semibold, design: .monospaced))
                .foregroundStyle(color)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
        .accessibilityElement(children: .combine)
    }

    private var activityChart: some View {
        let calendar = Calendar.current
        let days = (0..<7).compactMap { calendar.date(byAdding: .day, value: $0 - 6, to: calendar.startOfDay(for: .now)) }
        let counts = Dictionary(grouping: traces, by: { calendar.startOfDay(for: $0.startedAt) }).mapValues(\.count)
        let maxCount = max(1, days.compactMap { counts[$0] }.max() ?? 0)
        return VStack(alignment: .leading, spacing: 12) {
            Text(LocalizedText("最近 7 天的追踪", "最近 7 天的追蹤", "Traces over the last 7 days", "過去 7 日のトレース")(lang))
                .font(.headline)
            HStack(alignment: .bottom, spacing: 10) {
                ForEach(days, id: \.self) { date in
                    let count = counts[date, default: 0]
                    VStack(spacing: 5) {
                        Text(count.formatted(.number.locale(lang.locale)))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        RoundedRectangle(cornerRadius: 4)
                            .fill(Color.purple.opacity(count > 0 ? 0.64 : 0.12))
                            .frame(height: count == 0 ? 2 : 7 + CGFloat(count) / CGFloat(maxCount) * 75)
                        Text(date.formatted(.dateTime.weekday(.abbreviated).locale(lang.locale)))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity)
                    .accessibilityElement(children: .combine)
                }
            }
            .frame(height: 118, alignment: .bottom)
        }
        .padding(14)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 9))
    }

    private var recentTraces: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(LocalizedText("最近追踪", "最近追蹤", "Recent traces", "最近のトレース")(lang))
                .font(.headline)
                .padding(.bottom, 4)
            ForEach(traces.prefix(8)) { trace in
                Button { open(trace) } label: {
                    HStack(spacing: 9) {
                        AgentTraceStateBadge(state: AgentTraceState(trace), language: lang)
                        Text(AgentTraceFormat.traceTitle(trace)).lineLimit(1)
                        Spacer()
                        Text(trace.agent).foregroundStyle(.secondary).lineLimit(1)
                        Text(AgentTraceFormat.duration(trace.durationMilliseconds, lang))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        Image(systemName: "chevron.right")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .padding(8)
                    .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 7))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
            }
        }
    }
}

private struct AgentTraceSessionID: Hashable {
    let agent: String
    let session: String
}

private struct AgentTraceSession: Identifiable {
    let id: AgentTraceSessionID
    let traces: [AgentTrace]
}

struct AgentObservabilitySessionsView: View {
    let traces: [AgentTrace]
    let language: ResolvedLanguage
    let open: (AgentTrace) -> Void
    @State private var query = ""
    @State private var selectedSession: AgentTraceSessionID?

    private var lang: ResolvedLanguage { language }
    private var sessions: [AgentTraceSession] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let groups = Dictionary(grouping: traces) { AgentTraceSessionID(agent: $0.agent, session: $0.session) }
        return groups.compactMap { id, traces in
            let matches = search.isEmpty || [id.agent, id.session].contains { $0.localizedCaseInsensitiveContains(search) }
                || traces.contains { $0.project?.localizedCaseInsensitiveContains(search) == true }
            return matches ? AgentTraceSession(id: id, traces: traces) : nil
        }
        .sorted { ($0.traces.first?.startedAt ?? .distantPast) > ($1.traces.first?.startedAt ?? .distantPast) }
    }

    var body: some View {
        let sessions = sessions
        let visibleSession = selectedSession.flatMap { id in sessions.first { $0.id == id } } ?? sessions.first
        return HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 0) {
                TextField(LocalizedText("搜索会话", "搜尋工作階段", "Search sessions", "セッションを検索")(lang), text: $query)
                    .textFieldStyle(.roundedBorder)
                    .padding(12)
                Divider()
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(sessions) { session in
                            sessionButton(session, selected: visibleSession?.id == session.id)
                        }
                    }
                    .padding(8)
                }
            }
            .frame(minWidth: 218, idealWidth: 272, maxWidth: 310)
            Divider()
            if let visibleSession {
                sessionDetail(visibleSession)
            } else {
                AgentObservabilityEmptyView(
                    title: LocalizedText("没有会话", "沒有工作階段", "No sessions", "セッションがありません")(lang),
                    message: LocalizedText("匹配的 Agent 会话会显示在这里。", "符合條件的 Agent 工作階段會顯示在這裡。", "Matching agent sessions will appear here.", "一致する Agent セッションがここに表示されます。")(lang),
                    icon: "rectangle.stack"
                )
            }
        }
    }

    private func sessionButton(_ session: AgentTraceSession, selected: Bool) -> some View {
        Button { selectedSession = session.id } label: {
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(session.id.agent).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Spacer()
                    Text("\(session.traces.count)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                }
                Text(session.id.session).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(selected ? Color.purple.opacity(0.13) : .clear, in: RoundedRectangle(cornerRadius: 7))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    private func sessionDetail(_ session: AgentTraceSession) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 6) {
                Text(session.id.agent).font(.title3.weight(.semibold))
                Text(session.id.session)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .padding(.bottom, 10)
                ForEach(session.traces) { trace in
                    Button { open(trace) } label: {
                        HStack {
                            AgentTraceStateBadge(state: AgentTraceState(trace), language: lang)
                            Text(AgentTraceFormat.traceTitle(trace)).lineLimit(1)
                            Spacer()
                            Text(trace.startedAt.formatted(.dateTime.month().day().hour().minute().locale(lang.locale)))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            Image(systemName: "chevron.right").font(.caption2).foregroundStyle(.secondary)
                        }
                        .padding(8)
                        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 7))
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(18)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct AgentObservabilityEmptyView: View {
    let title: String
    let message: String
    let icon: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 27))
                .foregroundStyle(Color.purple.opacity(0.8))
                .accessibilityHidden(true)
            Text(title).font(.headline)
            Text(message).font(.subheadline).foregroundStyle(.secondary).multilineTextAlignment(.center)
        }
        .padding(18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
