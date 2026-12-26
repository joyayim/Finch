import AppKit
import SwiftUI

public struct SettingsView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var hookSnippet: String {
        """
        # 在 Claude Code 或任意终端 Agent 中发送事件 / 触发灵动岛审批:
        curl -s -X POST http://127.0.0.1:\(appState.aiAgents.listeningPort)/api/agent/approval \\
          -H 'Content-Type: application/json' \\
          -d '{"agent":"Claude Code","tool":"Bash","command":"swift test","cwd":"~/Desktop/Finch","wait":true}'
        """
    }

    public var body: some View {
        Form {
            Section("硬件校准与灵动岛检测") {
                LabeledContent("当前主屏") {
                    Text(appState.metrics.displayName)
                        .foregroundStyle(.secondary)
                }
                LabeledContent("物理切口尺寸") {
                    Text(String(format: "%.0f × %.0f pt（居中 x=%.1f）", appState.metrics.cutoutRectInScreen.width, appState.metrics.cutoutRectInScreen.height, appState.metrics.cutoutRectInScreen.midX))
                        .font(.system(.body, design: .monospaced))
                }
                LabeledContent("直触屏幕能力") {
                    Label(appState.metrics.supportsDirectTouch ? "多点触控已就绪" : "键鼠模式", systemImage: appState.metrics.supportsDirectTouch ? "hand.tap.fill" : "cursorarrow")
                        .foregroundStyle(appState.metrics.supportsDirectTouch ? .green : .secondary)
                }
            }

            Section("外观与悬浮胶囊") {
                Picker("视觉材质", selection: $appState.materialTheme) {
                    ForEach(MaterialTheme.allCases) { theme in
                        Text(theme.rawValue).tag(theme)
                    }
                }
                .pickerStyle(.segmented)

                Picker("收起态形态", selection: $appState.compactStyle) {
                    ForEach(CompactStyle.allCases) { style in
                        Text(style.rawValue).tag(style)
                    }
                }
                .pickerStyle(.segmented)

                HStack {
                    Text("悬浮上边距微调")
                    Slider(value: $appState.topMarginOffset, in: -3...8, step: 0.5)
                    Text(String(format: "%.1f pt", appState.effectiveTopMargin))
                        .font(.system(.caption, design: .monospaced))
                        .frame(width: 52, alignment: .trailing)
                }

                HStack {
                    Text("系统灵动岛避让宽度")
                    Slider(value: $appState.systemIslandClearanceWidth, in: 120...200, step: 2)
                    Text(String(format: "%.0f pt", appState.systemIslandClearanceWidth))
                        .font(.system(.caption, design: .monospaced))
                        .frame(width: 52, alignment: .trailing)
                }
            }

            Section("触屏与鼠标双模交互") {
                Toggle("鼠标悬停灵动岛自动预览（触屏点按会自动固定）", isOn: $appState.hoverToOpenEnabled)
                Toggle("触控/操作触觉反馈（Haptics）", isOn: $appState.hapticsEnabled)
                if appState.hoverToOpenEnabled {
                    HStack {
                        Text("悬停触发延迟")
                        Slider(
                            value: Binding(
                                get: { Double(appState.hoverDelayMs) },
                                set: { appState.hoverDelayMs = Int($0) }
                            ),
                            in: 80...450,
                            step: 10
                        )
                        Text("\(appState.hoverDelayMs) ms")
                            .font(.system(.caption, design: .monospaced))
                            .frame(width: 58, alignment: .trailing)
                    }
                }
            }

            Section("数据源与演示模式") {
                Toggle("演示模式（无外部播放/会议/Agent时展示体验数据）", isOn: $appState.demoModeEnabled)
                    .onChange(of: appState.demoModeEnabled) { _, _ in
                        appState.applyDemoModeChange()
                    }

                HStack {
                    Text("系统日历访问：\(appState.calendar.hasFullAccess ? "已授权" : "未授权")")
                    Spacer()
                    Button("连接系统日历") {
                        Task { await appState.calendar.requestAccess() }
                    }
                }

                HStack(spacing: 8) {
                    Button("模拟 AI 审批") { appState.triggerDemoApproval() }
                    Button("模拟会议提醒") { appState.triggerDemoMeetingPeek() }
                    Button("模拟文件收纳") { appState.triggerDemoFileToast() }
                }
            }

            Section("AI 代理本地桥接（127.0.0.1:\(appState.aiAgents.listeningPort)）") {
                HStack {
                    Circle()
                        .fill(appState.aiAgents.isServerRunning ? Color.green : Color.red)
                        .frame(width: 8, height: 8)
                    Text(appState.aiAgents.isServerRunning ? "桥接服务运行中" : "未启动")
                    Spacer()
                    Button(appState.copiedHook ? "已复制脚本" : "复制接入命令") {
                        let pb = NSPasteboard.general
                        pb.clearContents()
                        pb.setString(hookSnippet, forType: .string)
                        appState.copiedHook = true
                    }
                }
                Text(hookSnippet)
                    .font(.system(size: 10.5, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }
        .formStyle(.grouped)
        .frame(width: 540, height: 560)
    }
}
