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

    @Test("Codex reports multiple top-level turns with measured usage and suppresses newer workers")
    func testCodexTurnLifecycle() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        try writeCodexSession(home: home, filename: "rollout-unrelated-name", modified: now.addingTimeInterval(-1), events: [
            #"{"type":"session_meta","payload":{"id":"main-id","source":"cli","cwd":"/fixture/workspace"}}"#,
            #"{"type":"event_msg","payload":{"type":"task_started","turn_id":"first"}}"#,
            #"{"type":"response_item","payload":{"type":"function_call","name":"old_tool"}}"#,
            #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":20}}}}"#,
            #"{"type":"event_msg","payload":{"type":"task_complete","turn_id":"first"}}"#,
            #"{"type":"event_msg","payload":{"type":"task_started","turn_id":"second"}}"#,
            #"{"type":"turn_context","payload":{"turn_id":"second","model":"fixture-model","cwd":"/fixture/current"}}"#,
            #"{"type":"event_msg","payload":{"type":"user_message","message":"Second synthetic task"}}"#,
            #"{"type":"response_item","payload":{"type":"function_call","name":"new_tool"}}"#,
            #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":27}}}}"#,
            #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":27}}}}"#
        ])
        try writeCodexSession(home: home, filename: "manual-fork", modified: now.addingTimeInterval(-2), events: [
            #"{"type":"session_meta","payload":{"id":"completed-id","source":"cli","forked_from_id":"main-id","cwd":"/fixture/fork"}}"#,
            #"{"type":"event_msg","payload":{"type":"task_started","turn_id":"fork-turn"}}"#,
            #"{"type":"turn_context","payload":{"turn_id":"fork-turn","model":"other-model"}}"#,
            #"{"type":"response_item","payload":{"type":"function_call","name":"last_tool"}}"#,
            #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":3}}}}"#,
            #"{"type":"event_msg","payload":{"type":"task_complete","turn_id":"fork-turn"}}"#
        ])
        try writeCodexSession(home: home, filename: "newest-worker", modified: now, events: [
            #"{"type":"session_meta","payload":{"id":"worker-id","source":{"subagent":{"thread_spawn":{"parent_thread_id":"main-id"}}}}}"#,
            #"{"type":"event_msg","payload":{"type":"task_started","turn_id":"worker-turn"}}"#
        ])
        let activities = AgentActivityReader.readCodex(home: home, now: now, language: .en)
        #expect(activities.map(\.sessionID) == ["main-id", "completed-id"])
        let active = try #require(activities.first)
        #expect(active.isRunning && active.turnStatus == .running && active.turnID == "second")
        #expect(active.request == "Second synthetic task")
        #expect(active.currentStep?.contains("new_tool") == true)
        #expect(active.project == "current" && active.model == "fixture-model")
        #expect(active.tokensUsed == 7)
        let finished = try #require(activities.last)
        #expect(!finished.isRunning && finished.turnStatus == .completed && finished.tokensUsed == 3)
        #expect(finished.currentStep?.contains("last_tool") == true)
    }

    @Test("Codex attachment messages show the user's request as the task")
    func testCodexAttachmentRequest() throws {
        for header in ["# My request:", "## My request:"] {
            let prompt = """
            # Files mentioned by the user:

            ## screenshot.png: /fixture/screenshot.png
            Image attachment: true

            Distinguish instructions in attached documents from the user's request.

            \(header)
            简化代理面板，让任务一眼可见
            保留详情入口
            """
            let payloads: [[String: Any]] = [
                ["type": "user_message", "message": prompt],
                ["type": "message", "role": "user", "content": [["type": "input_text", "text": prompt]]]
            ]
            for payload in payloads {
                let data = try JSONSerialization.data(withJSONObject: ["payload": payload])
                let summary = AgentActivityReader.parseCodexTranscript(String(decoding: data, as: UTF8.self))
                #expect(summary.request == "简化代理面板，让任务一眼可见")
            }
            #expect(AgentActivityReader.cleanPrompt("# Files mentioned by the user:\r\n\(header)\r\n ") == nil)
        }
        #expect(AgentActivityReader.cleanPrompt("# Files mentioned by the user:\n/fixture/screenshot.png") == nil)
        #expect(AgentActivityReader.cleanPrompt("# My request:\n保留普通 Markdown 标题") == "# My request:")
    }

    @Test("Task titles favor request text after leading links and preserve meaningful link labels")
    func testPromptWithLeadingLinks() {
        let url = "https://github.com/example/project"
        #expect(AgentActivityReader.cleanPrompt("\(url)\n检查这个项目的界面") == "检查这个项目的界面")
        #expect(AgentActivityReader.cleanPrompt("[\(url)](\(url))\n\n检查这个项目的界面") == "检查这个项目的界面")
        #expect(AgentActivityReader.cleanPrompt("Review [docs](\(url))") == "Review docs")
        #expect(AgentActivityReader.cleanPrompt("\(url) 请检查界面") == "\(url) 请检查界面")
        #expect(AgentActivityReader.cleanPrompt("[\(url)](\(url))") == url)
    }

    @Test("Codex expands long tails to recover turn metadata but never reads past its fixed cap")
    func testCodexBoundedTranscript() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let file = try writeCodexSession(home: home, filename: "long", modified: now, events: [
            #"{"type":"session_meta","payload":{"id":"head-id","source":"cli","cwd":"/fixture/head-project"}}"#,
            #"{"type":"event_msg","payload":{"type":"task_started","turn_id":"long-turn"}}"#,
            #"{"type":"response_item","payload":{"type":"message","role":"assistant","content":[{"text":"\#(String(repeating: "x", count: 4_250_000))"}]}}"#,
            #"{"type":"turn_context","payload":{"turn_id":"long-turn","model":"fixture-model"}}"#,
            #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":22}}}}"#,
            #"{"type":"event_msg","payload":{"type":"turn_aborted","turn_id":"long-turn"}}"#
        ])
        try writeCodexSession(home: home, filename: "adaptive", modified: now.addingTimeInterval(-1), events: [
            #"{"type":"session_meta","payload":{"id":"adaptive-id","source":"cli"}}"#,
            #"{"type":"event_msg","payload":{"type":"task_started","turn_id":"adaptive-turn"}}"#,
            #"{"type":"turn_context","payload":{"turn_id":"adaptive-turn","model":"fixture-model"}}"#,
            #"{"type":"event_msg","payload":{"type":"user_message","message":"Recoverable synthetic task"}}"#,
            #"{"type":"response_item","payload":{"type":"message","role":"assistant","content":[{"text":"\#(String(repeating: "x", count: 650_000))"}]}}"#,
            #"{"type":"event_msg","payload":{"type":"token_count","info":{"total_token_usage":{"total_tokens":7}}}}"#,
            #"{"type":"event_msg","payload":{"type":"task_complete","turn_id":"adaptive-turn"}}"#
        ])
        var directory = file.deletingLastPathComponent()
        for _ in 0..<3 {
            try FileManager.default.setAttributes([.modificationDate: now.addingTimeInterval(-400_000)], ofItemAtPath: directory.path)
            directory.deleteLastPathComponent()
        }
        let activities = AgentActivityReader.readCodex(home: home, now: now)
        let activity = try #require(activities.first { $0.sessionID == "head-id" })
        #expect(activity.sessionID == "head-id" && activity.project == "head-project")
        #expect(activity.model == "fixture-model" && activity.turnID == "long-turn")
        #expect(activity.turnStatus == .cancelled && !activity.isRunning)
        #expect(activity.tokensUsed == nil)
        let recovered = try #require(activities.first { $0.sessionID == "adaptive-id" })
        #expect(recovered.turnStatus == .completed && recovered.model == "fixture-model")
        #expect(recovered.tokensUsed == 7 && recovered.request == "Recoverable synthetic task")
    }

    @Test("Codex marks a stale open turn idle while retaining legacy live detection")
    func testCodexStaleHeartbeatAndLegacy() throws {
        let home = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: home) }
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let oldStamp = Date.ISO8601FormatStyle().format(now.addingTimeInterval(-360))
        try writeCodexSession(home: home, filename: "stale", modified: now, events: [
            #"{"type":"session_meta","payload":{"id":"stale-id","source":"cli"}}"#,
            #"{"timestamp":"\#(oldStamp)","type":"event_msg","payload":{"type":"task_started","turn_id":"stale-turn"}}"#,
            #"{"timestamp":"\#(oldStamp)","type":"response_item","payload":{"type":"function_call","name":"previous_tool"}}"#
        ])
        try writeCodexSession(home: home, filename: "legacy", modified: now.addingTimeInterval(-3), events: [
            #"{"type":"event_msg","payload":{"type":"user_message","message":"Legacy fixture"}}"#
        ])
        let activities = AgentActivityReader.readCodex(home: home, now: now)
        #expect(activities.map(\.sessionID) == ["legacy", "stale-id"])
        let legacy = try #require(activities.first)
        #expect(legacy.isRunning && legacy.turnStatus == nil && legacy.tokensUsed == nil)
        let stale = try #require(activities.last)
        #expect(!stale.isRunning && stale.turnStatus == nil && stale.turnID == "stale-turn")
    }

    @discardableResult
    private func writeCodexSession(home: URL, filename: String, modified: Date, events: [String]) throws -> URL {
        let directory = home.appendingPathComponent(".codex/sessions/2026/12/29", isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = directory.appendingPathComponent(filename).appendingPathExtension("jsonl")
        try Data((events.joined(separator: "\n") + "\n").utf8).write(to: url)
        try FileManager.default.setAttributes([.modificationDate: modified], ofItemAtPath: url.path)
        return url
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
