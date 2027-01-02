import AppKit
import Observation
import SwiftUI

@MainActor
@Observable
final class CodingToolDispatchUIState {
    struct PendingConfirmation: Equatable {
        let task: String
        let tool: CodingTool
    }

    private static let lastDirectoryKey = "finch.codingToolDispatch.lastWorkingDirectory"

    var tools: [CodingTool] = []
    var selectedToolID: String?
    var workingDirectory: URL
    var pendingConfirmation: PendingConfirmation?
    var lastDispatchedRunID: String?

    init() {
        let fm = FileManager.default
        if let saved = UserDefaults.standard.string(forKey: Self.lastDirectoryKey),
           !saved.isEmpty {
            var isDir: ObjCBool = false
            if fm.fileExists(atPath: saved, isDirectory: &isDir), isDir.boolValue {
                self.workingDirectory = URL(fileURLWithPath: saved, isDirectory: true)
                return
            }
        }
        let desktop = fm.urls(for: .desktopDirectory, in: .userDomainMask).first
        self.workingDirectory = desktop ?? fm.homeDirectoryForCurrentUser
    }

    var selectedTool: CodingTool? {
        if let id = selectedToolID, let match = tools.first(where: { $0.id == id }) {
            return match
        }
        return tools.first
    }

    func refreshTools(force: Bool = false) async {
        let dispatcher = CodingToolDispatcherService.shared
        let detected = force
            ? await dispatcher.refreshInstalledTools()
            : await dispatcher.detectInstalledTools()
        tools = detected
        if selectedToolID == nil || !detected.contains(where: { $0.id == selectedToolID }) {
            selectedToolID = detected.first?.id
        }
    }

    func chooseDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = workingDirectory
        NSApp.activate(ignoringOtherApps: true)
        if panel.runModal() == .OK, let url = panel.url {
            workingDirectory = url
            UserDefaults.standard.set(url.path, forKey: Self.lastDirectoryKey)
        }
    }

    func stageConfirmation(task: String, tool: CodingTool) {
        let trimmed = task.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        selectedToolID = tool.id
        pendingConfirmation = PendingConfirmation(task: trimmed, tool: tool)
    }

    @discardableResult
    func dispatchNow(task: String, tool: CodingTool, bridge: AIAgentBridgeService) -> DispatchedAgentRun? {
        let trimmed = task.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let run = bridge.toolDispatcher.dispatch(
            task: trimmed,
            to: tool,
            workingDirectory: workingDirectory,
            bridge: bridge
        )
        selectedToolID = tool.id
        lastDispatchedRunID = run.id
        pendingConfirmation = nil
        return run
    }
}

struct CodingToolSendMenuButton: View {
    let taskText: String
    @Bindable var state: CodingToolDispatchUIState
    let language: ResolvedLanguage
    let accent: Color

    var body: some View {
        Menu {
            if state.tools.isEmpty {
                Text(Copy.noToolsDetected(language))
                Divider()
                Button {
                    Task { await state.refreshTools(force: true) }
                } label: {
                    Label(Copy.rescan(language), systemImage: "arrow.clockwise")
                }
            } else {
                ForEach(state.tools) { tool in
                    Button {
                        state.stageConfirmation(task: taskText, tool: tool)
                    } label: {
                        Label(menuLabel(for: tool), systemImage: tool.iconName)
                    }
                }
                Divider()
                Button {
                    Task { await state.refreshTools(force: true) }
                } label: {
                    Label(Copy.rescan(language), systemImage: "arrow.clockwise")
                }
            }
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "paperplane")
                    .font(.system(size: 8.5, weight: .semibold))
                Text(Copy.sendTo(language))
                    .font(.system(size: 9.5, weight: .medium))
            }
            .foregroundStyle(.white.opacity(0.68))
            .padding(.horizontal, 6.5)
            .frame(height: 20)
            .background(.white.opacity(0.055), in: Capsule())
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help(Copy.sendTo(language))
        .accessibilityLabel(Copy.sendTo(language))
    }

    private func menuLabel(for tool: CodingTool) -> String {
        let dot = tool.isRunning ? "🟢 " : ""
        let kindTag = tool.supportsDirectRun ? "CLI" : "App"
        return "\(dot)\(tool.name) · \(kindTag)"
    }
}

struct CodingToolPendingConfirmBar: View {
    @Bindable var state: CodingToolDispatchUIState
    let aiAgents: AIAgentBridgeService
    let language: ResolvedLanguage
    let accent: Color

    var body: some View {
        if let pending = state.pendingConfirmation {
            HStack(spacing: 7) {
                HStack(spacing: 4) {
                    Image(systemName: pending.tool.iconName)
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(accent)
                    Text(pending.tool.name)
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.92))
                    Text(pending.tool.supportsDirectRun ? "CLI" : "App")
                        .font(.system(size: 8.5, weight: .semibold, design: .monospaced))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 4)
                        .padding(.vertical, 1)
                        .background(accent.opacity(0.14), in: Capsule())
                }
                .fixedSize()

                Text(verbatim: pending.task)
                    .font(.system(size: 10))
                    .foregroundStyle(.white.opacity(0.65))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    state.chooseDirectory()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "folder")
                            .font(.system(size: 9, weight: .semibold))
                        Text(verbatim: state.workingDirectory.lastPathComponent)
                            .font(.system(size: 9.5, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.white.opacity(0.78))
                    .padding(.horizontal, 6.5)
                    .frame(height: 21)
                    .background(.white.opacity(0.08), in: Capsule())
                }
                .buttonStyle(.plain)
                .help(state.workingDirectory.path)

                Button {
                    state.pendingConfirmation = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.white.opacity(0.55))
                        .frame(width: 20, height: 20)
                        .background(.white.opacity(0.06), in: Circle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.cancel(language))

                Button {
                    _ = state.dispatchNow(task: pending.task, tool: pending.tool, bridge: aiAgents)
                } label: {
                    Text(Copy.run(language))
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.black.opacity(0.88))
                        .padding(.horizontal, 9)
                        .frame(height: 21)
                        .background(accent, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(.white.opacity(0.06), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(accent.opacity(0.28), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }
}

struct CodingToolQuickDispatchStrip: View {
    @Binding var query: String
    @Bindable var state: CodingToolDispatchUIState
    let aiAgents: AIAgentBridgeService
    let language: ResolvedLanguage
    let accent: Color
    let onDispatched: () -> Void

    private var canDispatch: Bool {
        !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && state.selectedTool != nil
    }

    var body: some View {
        if !state.tools.isEmpty {
            HStack(spacing: 6) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 4) {
                        ForEach(state.tools) { tool in
                            let isSelected = tool.id == state.selectedTool?.id
                            Button {
                                state.selectedToolID = tool.id
                            } label: {
                                HStack(spacing: 4) {
                                    if tool.isRunning {
                                        Circle()
                                            .fill(Color(hex: "#34D399"))
                                            .frame(width: 5, height: 5)
                                    }
                                    Image(systemName: tool.iconName)
                                        .font(.system(size: 8.5, weight: .semibold))
                                    Text(verbatim: tool.name)
                                        .font(.system(size: 9.5, weight: isSelected ? .semibold : .medium))
                                        .lineLimit(1)
                                    Text(tool.supportsDirectRun ? "CLI" : "App")
                                        .font(.system(size: 8, weight: .medium, design: .monospaced))
                                        .foregroundStyle(isSelected ? accent.opacity(0.9) : .white.opacity(0.4))
                                }
                                .foregroundStyle(isSelected ? .white : .white.opacity(0.68))
                                .padding(.horizontal, 7)
                                .frame(height: 21)
                                .background(
                                    isSelected ? accent.opacity(0.18) : Color.white.opacity(0.05),
                                    in: Capsule()
                                )
                                .overlay {
                                    if isSelected {
                                        Capsule()
                                            .strokeBorder(accent.opacity(0.38), lineWidth: 1)
                                            .allowsHitTesting(false)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    state.chooseDirectory()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "folder")
                            .font(.system(size: 8.5, weight: .medium))
                        Text(verbatim: state.workingDirectory.lastPathComponent)
                            .font(.system(size: 9, weight: .medium))
                            .lineLimit(1)
                    }
                    .foregroundStyle(.white.opacity(0.62))
                    .padding(.horizontal, 6)
                    .frame(height: 21)
                    .background(.white.opacity(0.05), in: Capsule())
                }
                .buttonStyle(.plain)
                .help(state.workingDirectory.path)
                .fixedSize()

                Button {
                    guard let tool = state.selectedTool else { return }
                    let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard !trimmed.isEmpty else { return }
                    if state.dispatchNow(task: trimmed, tool: tool, bridge: aiAgents) != nil {
                        query = ""
                        onDispatched()
                    }
                } label: {
                    HStack(spacing: 3.5) {
                        Image(systemName: "paperplane.fill")
                            .font(.system(size: 8.5, weight: .bold))
                        Text(Copy.dispatch(language))
                            .font(.system(size: 9.5, weight: .bold))
                    }
                    .foregroundStyle(canDispatch ? .black.opacity(0.88) : .white.opacity(0.4))
                    .padding(.horizontal, 8)
                    .frame(height: 21)
                    .background(canDispatch ? Color(hex: "#34D399") : Color.white.opacity(0.07), in: Capsule())
                }
                .buttonStyle(.plain)
                .disabled(!canDispatch)
                .fixedSize()
            }
        }
    }
}

struct CodingToolDispatchFeedbackBar: View {
    @Bindable var state: CodingToolDispatchUIState
    let aiAgents: AIAgentBridgeService
    let language: ResolvedLanguage
    let accent: Color
    let onOpenAgents: () -> Void

    var body: some View {
        if let runID = state.lastDispatchedRunID,
           let run = aiAgents.dispatchedRuns.first(where: { $0.id == runID }) {
            let dotColor = statusColor(for: run.status)
            HStack(spacing: 7) {
                Circle()
                    .fill(dotColor)
                    .frame(width: 6, height: 6)
                Text(Copy.statusSummary(toolName: run.tool.name, status: run.status, language: language))
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white.opacity(0.86))
                    .lineLimit(1)
                Spacer(minLength: 4)
                Button(action: onOpenAgents) {
                    Text(Copy.viewInAgents(language))
                        .font(.system(size: 9.5, weight: .bold))
                        .foregroundStyle(accent)
                        .padding(.horizontal, 7)
                        .frame(height: 19)
                        .background(accent.opacity(0.14), in: Capsule())
                }
                .buttonStyle(.plain)
                Button {
                    state.lastDispatchedRunID = nil
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 8.5, weight: .bold))
                        .foregroundStyle(.white.opacity(0.48))
                        .frame(width: 18, height: 18)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Copy.dismiss(language))
            }
            .padding(.horizontal, 9)
            .frame(height: 26)
            .background(.white.opacity(0.055), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .strokeBorder(dotColor.opacity(0.30), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }

    private func statusColor(for status: String) -> Color {
        switch status.lowercased() {
        case "running": Color(hex: "#34D399")
        case "handed_off": Color(hex: "#38BDF8")
        case "completed": Color(hex: "#34D399")
        case "failed": Color(hex: "#FB7185")
        case "cancelled": Color(hex: "#FBBF24")
        default: Color(hex: "#94A3B8")
        }
    }
}

private enum Copy {
    static let sendTo = LocalizedText("发送到…", "傳送到…", "Send to…", "送信先…")
    static let noToolsDetected = LocalizedText("未检测到编程工具", "未偵測到程式設計工具", "No coding tools detected", "開発ツールが検出されませんでした")
    static let rescan = LocalizedText("重新检测", "重新偵測", "Rescan", "再スキャン")
    static let run = LocalizedText("执行", "執行", "Run", "実行")
    static let cancel = LocalizedText("取消", "取消", "Cancel", "キャンセル")
    static let dispatch = LocalizedText("派发", "派發", "Dispatch", "送信")
    static let dismiss = LocalizedText("关闭提示", "關閉提示", "Dismiss", "閉じる")
    static let viewInAgents = LocalizedText("在 AI 代理中查看 →", "在 AI 代理中檢視 →", "View in AI Agents →", "AI エージェントで確認 →")

    static func statusSummary(toolName: String, status: String, language: ResolvedLanguage) -> String {
        switch status.lowercased() {
        case "running":
            return LocalizedText(
                "已派发给 \(toolName) · 正在运行…",
                "已派發給 \(toolName) · 正在執行…",
                "Dispatched to \(toolName) · Running…",
                "\(toolName) に送信 · 実行中…"
            )(language)
        case "handed_off":
            return LocalizedText(
                "已唤起 \(toolName) · 请在窗口中粘贴执行",
                "已喚起 \(toolName) · 請在視窗中貼上執行",
                "Opened \(toolName) · Paste to run",
                "\(toolName) を起動 · 貼り付けて実行"
            )(language)
        case "completed":
            return LocalizedText(
                "已派发给 \(toolName) · 已完成",
                "已派發給 \(toolName) · 已完成",
                "Dispatched to \(toolName) · Completed",
                "\(toolName) に送信 · 完了"
            )(language)
        case "failed":
            return LocalizedText(
                "已派发给 \(toolName) · 执行失败",
                "已派發給 \(toolName) · 執行失敗",
                "Dispatched to \(toolName) · Failed",
                "\(toolName) に送信 · 失敗"
            )(language)
        case "cancelled":
            return LocalizedText(
                "已派发给 \(toolName) · 已停止",
                "已派發給 \(toolName) · 已停止",
                "Dispatched to \(toolName) · Stopped",
                "\(toolName) に送信 · 停止"
            )(language)
        default:
            return LocalizedText(
                "已派发给 \(toolName)",
                "已派發給 \(toolName)",
                "Dispatched to \(toolName)",
                "\(toolName) に送信済み"
            )(language)
        }
    }
}
