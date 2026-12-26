import Foundation
import Testing
@testable import FinchKit

@Suite("Agent Activity Reader Tests")
struct AgentActivityReaderTests {

    @Test("Antigravity transcript yields latest request and current focus")
    func testAntigravityTranscript() {
        let lines = [
            #"{"step_index":0,"type":"USER_INPUT","content":"<USER_REQUEST>\n旧任务\n</USER_REQUEST>"}"#,
            #"{"step_index":1,"type":"PLANNER_RESPONSE","tool_calls":[{"name":"update_focus","args":{"focus":"\"Old focus\""}}]}"#,
            #"{"step_index":2,"type":"USER_INPUT","content":"<USER_REQUEST>\n优化 AI 面板显示任务\n</USER_REQUEST>\n<ADDITIONAL_METADATA>x</ADDITIONAL_METADATA>"}"#,
            #"{"step_index":3,"type":"PLANNER_RESPONSE","tool_calls":[{"name":"update_focus","args":{"focus":"\"Writing activity reader\""}},{"name":"edit_file","args":{"Path":"\"/a/b/AIAgentsView.swift\""}}]}"#
        ].joined(separator: "\n")
        let summary = AgentActivityReader.parseAntigravityTranscript(lines)
        #expect(summary.request == "优化 AI 面板显示任务")
        #expect(summary.currentStep == "Writing activity reader")
    }

    @Test("Antigravity falls back to tool description without focus")
    func testAntigravityToolFallback() {
        let lines = [
            #"{"type":"USER_INPUT","content":"<USER_REQUEST>\n修 bug\n</USER_REQUEST>"}"#,
            #"{"type":"PLANNER_RESPONSE","tool_calls":[{"name":"run_command","args":{"CommandLine":"\"swift build\"","toolSummary":"\"Package build\""}}]}"#
        ].joined(separator: "\n")
        #expect(AgentActivityReader.parseAntigravityTranscript(lines).currentStep == "运行：Package build")
    }

    @Test("Claude Code transcript yields prompt, todo step and project")
    func testClaudeTranscript() {
        let lines = [
            #"{"type":"user","cwd":"/Users/me/Finch","message":{"role":"user","content":"重构播放器"}}"#,
            #"{"type":"assistant","cwd":"/Users/me/Finch","message":{"content":[{"type":"tool_use","name":"Edit","input":{"file_path":"/x/Player.swift"}}]}}"#,
            #"{"type":"assistant","cwd":"/Users/me/Finch","message":{"content":[{"type":"tool_use","name":"TodoWrite","input":{"todos":[{"content":"a","status":"completed"},{"content":"b","activeForm":"拆分播放状态","status":"in_progress"}]}}]}}"#
        ].joined(separator: "\n")
        let s = AgentActivityReader.parseClaudeCodeTranscript(lines)
        #expect(s.request == "重构播放器")
        #expect(s.currentStep == "拆分播放状态")
        #expect(s.project == "Finch")
    }

    @Test("Merge replaces bare process telemetry with task activity")
    func testMerge() {
        let procs = AIAgentBridgeService.parseProcessListOutput(
            "123 1.6 17:42:30 /Applications/Antigravity.app/Contents/MacOS/Antigravity\n"
        )
        #expect(procs.count == 1)
        let activity = AgentActivity(
            agent: "Antigravity", sessionID: "abc", title: "AI 进程状态显示优化",
            currentStep: "编辑 AIAgentsView.swift", project: "Finch", isRunning: true, updatedAt: Date()
        )
        let merged = AIAgentBridgeService.mergeProcesses(procs, with: [activity])
        #expect(merged.count == 1)
        #expect(merged[0].headline == "AI 进程状态显示优化")
        #expect(merged[0].stepLine == "编辑 AIAgentsView.swift")
        #expect(merged[0].isWorking)
        #expect(merged[0].processInfo?.contains("CPU 1.6%") == true)
    }
}
