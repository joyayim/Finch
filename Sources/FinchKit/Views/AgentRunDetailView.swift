import AppKit
import SwiftUI

struct AgentRunDetailView: View {
    let session: AgentSession
    let bridge: AIAgentBridgeService
    let language: ResolvedLanguage
    let onCopyHook: () -> Void
    let onBack: () -> Void

    @State private var copiedOutput = false
    @State private var copyTask: Task<Void, Never>?

    private var dispatchedRun: DispatchedAgentRun? {
        bridge.dispatchedRun(for: session)
    }

    private var statusColor: Color {
        let lower = session.status.lowercased()
        if lower == "handed_off" { return Color(hex: "#38BDF8") }
        if lower == "failed" || lower == "error" { return Color(hex: "#FB7185") }
        if lower == "cancelled" || lower == "canceled" { return Color(hex: "#FBBF24") }
        if session.isWorking || lower == "completed" { return Color(hex: "#34D399") }
        return Color(hex: "#94A3B8")
    }

    var body: some View {
        VStack(spacing: 8) {
            topBar
            taskSection
            contentSection
            bottomActionBar
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onDisappear {
            copyTask?.cancel()
        }
    }

    private var topBar: some View {
        HStack(spacing: 7) {
            Button(action: onBack) {
                HStack(spacing: 3) {
                    Image(systemName: "chevron.left")
                        .font(.system(size: 10, weight: .bold))
                    Text(Copy.back(language))
                        .font(.system(size: 10.5, weight: .semibold))
                }
                .foregroundStyle(.white.opacity(0.84))
                .padding(.horizontal, 8)
                .frame(height: 24)
                .background(.white.opacity(0.08), in: Capsule())
            }
            .buttonStyle(.plain)

            HStack(spacing: 5) {
                Circle()
                    .fill(statusColor)
                    .frame(width: 6.5, height: 6.5)
                Text(session.agent)
                    .font(.system(size: 12.5, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
            }

            Text(session.statusLabel(in: language))
                .font(.system(size: 9.5, weight: .semibold))
                .foregroundStyle(statusColor)
                .padding(.horizontal, 6.5)
                .padding(.vertical, 2)
                .background(statusColor.opacity(0.14), in: Capsule())

            if let project = dispatchedRun?.workingDirectory.lastPathComponent ?? session.project,
               !project.isEmpty {
                Label(project, systemImage: "folder")
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(.white.opacity(0.58))
                    .lineLimit(1)
                    .help(dispatchedRun?.workingDirectory.path ?? project)
            }

            Spacer(minLength: 4)

            elapsedBadge
        }
    }

    @ViewBuilder
    private var elapsedBadge: some View {
        if let run = dispatchedRun {
            if let finishedAt = run.finishedAt {
                Text(formatDuration(finishedAt.timeIntervalSince(run.startedAt)))
                    .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.60))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(.white.opacity(0.06), in: Capsule())
            } else {
                TimelineView(.periodic(from: run.startedAt, by: 1.0)) { context in
                    Text(formatDuration(context.date.timeIntervalSince(run.startedAt)))
                        .font(.system(size: 9.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(run.status == "running" ? Color(hex: "#34D399") : .white.opacity(0.60))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(.white.opacity(0.06), in: Capsule())
                }
            }
        } else {
            TimelineView(.periodic(from: session.updatedAt, by: 15.0)) { context in
                Text(formatDuration(context.date.timeIntervalSince(session.updatedAt)))
                    .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.52))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2.5)
                    .background(.white.opacity(0.05), in: Capsule())
            }
        }
    }

    private var taskSection: some View {
        VStack(alignment: .leading, spacing: 4) {
            let taskText = dispatchedRun?.task ?? session.task ?? session.headline
            ScrollView {
                Text(verbatim: taskText)
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.92))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxHeight: 42)
            .scrollIndicators(.hidden)

            let stepText = dispatchedRun?.currentStep ?? session.stepLine(in: language) ?? session.detail
            if !stepText.isEmpty {
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Image(systemName: session.isWorking ? "arrow.triangle.2.circlepath" : "info.circle")
                        .font(.system(size: 9, weight: .semibold))
                    Text(verbatim: stepText)
                        .lineLimit(1)
                        .textSelection(.enabled)
                }
                .font(.system(size: 10))
                .foregroundStyle(session.isWorking ? Color(hex: "#34D399").opacity(0.9) : .white.opacity(0.60))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .islandCard(cornerRadius: 11, tintOpacity: 0.055)
    }

    @ViewBuilder
    private var contentSection: some View {
        if let run = dispatchedRun {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 2) {
                        if run.logs.isEmpty {
                            Text(Copy.waitingLogs(language))
                                .font(.system(size: 10.5, design: .monospaced))
                                .foregroundStyle(.white.opacity(0.45))
                                .padding(.vertical, 4)
                        } else {
                            ForEach(Array(run.logs.enumerated()), id: \.offset) { _, line in
                                Text(verbatim: line)
                                    .font(.system(size: 10.5, design: .monospaced))
                                    .foregroundStyle(.white.opacity(0.86))
                                    .textSelection(.enabled)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                            }
                        }
                        Color.clear
                            .frame(height: 1)
                            .id("agent-run-log-bottom")
                    }
                    .padding(9)
                }
                .onAppear {
                    proxy.scrollTo("agent-run-log-bottom", anchor: .bottom)
                }
                .onChange(of: run.logs.count) { _, _ in
                    proxy.scrollTo("agent-run-log-bottom", anchor: .bottom)
                }
                .onChange(of: run.logs.last) { _, _ in
                    proxy.scrollTo("agent-run-log-bottom", anchor: .bottom)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .islandCard(cornerRadius: 12, tintOpacity: 0.05)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    if !session.detail.isEmpty {
                        detailRow(title: Copy.detailTitle(language), value: session.detail, monospaced: false)
                    }
                    if let processInfo = session.processInfo, !processInfo.isEmpty {
                        detailRow(title: Copy.processTitle(language), value: processInfo, monospaced: true)
                    }
                    if let model = session.model, !model.isEmpty {
                        detailRow(title: Copy.modelTitle(language), value: model, monospaced: true)
                    }
                    if session.tokensUsed > 0 {
                        detailRow(title: Copy.tokensTitle(language), value: "\(session.tokensUsed) tokens", monospaced: true)
                    }

                    Button(action: onCopyHook) {
                        HStack(spacing: 5) {
                            Image(systemName: "link.badge.plus")
                                .font(.system(size: 10, weight: .semibold))
                            Text(Copy.copyHookCommand(language))
                                .font(.system(size: 10, weight: .bold))
                        }
                        .foregroundStyle(Color(hex: "#38BDF8"))
                        .padding(.horizontal, 10)
                        .frame(height: 25)
                        .background(Color(hex: "#38BDF8").opacity(0.15), in: Capsule())
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 2)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .islandCard(cornerRadius: 12, tintOpacity: 0.05)
        }
    }

    private func detailRow(title: String, value: String, monospaced: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9, weight: .semibold))
                .foregroundStyle(.white.opacity(0.45))
            Text(verbatim: value)
                .font(monospaced ? .system(size: 10.5, design: .monospaced) : .system(size: 11))
                .foregroundStyle(.white.opacity(0.88))
                .textSelection(.enabled)
        }
    }

    private var bottomActionBar: some View {
        HStack(spacing: 8) {
            if let run = dispatchedRun, run.status == "running", run.tool.supportsDirectRun {
                Button {
                    bridge.cancelDispatchedRun(id: run.id)
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 9, weight: .bold))
                        Text(Copy.stopTask(language))
                            .font(.system(size: 10, weight: .bold))
                    }
                    .foregroundStyle(Color(hex: "#FDA4AF"))
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Color(hex: "#FB7185").opacity(0.20), in: Capsule())
                }
                .buttonStyle(.plain)
            }

            Spacer()

            Button(action: copyOutput) {
                HStack(spacing: 4) {
                    Image(systemName: copiedOutput ? "checkmark" : "doc.on.doc")
                        .font(.system(size: 9.5, weight: .semibold))
                    Text(copiedOutput ? Copy.copied(language) : Copy.copyLogs(language))
                        .font(.system(size: 10, weight: .semibold))
                }
                .foregroundStyle(copiedOutput ? Color(hex: "#34D399") : .white.opacity(0.85))
                .padding(.horizontal, 10)
                .frame(height: 26)
                .background(.white.opacity(0.09), in: Capsule())
            }
            .buttonStyle(.plain)
        }
    }

    private func copyOutput() {
        let text: String
        if let run = dispatchedRun, !run.logs.isEmpty {
            text = run.logs.joined(separator: "\n")
        } else {
            text = [session.task, session.currentStep, session.detail, session.processInfo]
                .compactMap { $0 }
                .filter { !$0.isEmpty }
                .joined(separator: "\n")
        }
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        copiedOutput = true
        copyTask?.cancel()
        copyTask = Task { @MainActor in
            do { try await Task.sleep(for: .milliseconds(1500)) } catch { return }
            copiedOutput = false
        }
    }

    private func formatDuration(_ interval: TimeInterval) -> String {
        let total = max(0, Int(interval))
        let minutes = total / 60
        let seconds = total % 60
        if minutes >= 60 {
            let hours = minutes / 60
            return String(format: "%dh %02dm", hours, minutes % 60)
        }
        if minutes > 0 {
            return String(format: "%dm %02ds", minutes, seconds)
        }
        return "\(seconds)s"
    }

    private enum Copy {
        static let back = LocalizedText("返回", "返回", "Back", "戻る")
        static let waitingLogs = LocalizedText("正在等待工具输出日志…", "正在等待工具輸出日誌…", "Waiting for tool output…", "ツールの出力を待っています…")
        static let detailTitle = LocalizedText("详情", "詳情", "Details", "詳細")
        static let processTitle = LocalizedText("进程信息", "處理程序資訊", "Process Info", "プロセス情報")
        static let modelTitle = LocalizedText("模型", "模型", "Model", "モデル")
        static let tokensTitle = LocalizedText("Token 用量", "Token 用量", "Token Usage", "トークン使用量")
        static let copyHookCommand = LocalizedText("复制 Hook 接入指令", "複製 Hook 接入指令", "Copy Hook Command", "Hook 接続コマンドをコピー")
        static let stopTask = LocalizedText("停止任务", "停止任務", "Stop Task", "タスクを停止")
        static let copyLogs = LocalizedText("复制日志/输出", "複製日誌/輸出", "Copy Logs / Output", "ログ/出力をコピー")
        static let copied = LocalizedText("已复制", "已複製", "Copied", "コピー済み")
    }
}
