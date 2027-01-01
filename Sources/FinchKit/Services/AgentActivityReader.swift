import CoreFoundation
import Foundation
import SQLite3

public enum AgentActivityTurnStatus: String, Equatable, Sendable {
    case running
    case completed
    case cancelled
    case failed
}

/// What a local AI tool is actually working on, recovered from its on-disk session logs.
public struct AgentActivity: Equatable, Sendable {
    public var agent: String
    public var sessionID: String
    /// Conversation title / summary (e.g. "AI 进程状态显示优化").
    public var title: String?
    /// The latest request the user typed.
    public var request: String?
    /// What the AI is doing right now (focus / plan step / latest tool call).
    public var currentStep: String?
    /// Workspace / project folder name.
    public var project: String?
    public var isRunning: Bool
    public var updatedAt: Date
    public var turnID: String?
    public var turnStatus: AgentActivityTurnStatus?
    public var model: String?
    /// Tokens attributable to this turn, when its cumulative usage baseline was observed.
    public var tokensUsed: Int?

    public init(
        agent: String,
        sessionID: String,
        title: String? = nil,
        request: String? = nil,
        currentStep: String? = nil,
        project: String? = nil,
        isRunning: Bool,
        updatedAt: Date,
        turnID: String? = nil,
        turnStatus: AgentActivityTurnStatus? = nil,
        model: String? = nil,
        tokensUsed: Int? = nil
    ) {
        self.agent = agent
        self.sessionID = sessionID
        self.title = title
        self.request = request
        self.currentStep = currentStep
        self.project = project
        self.isRunning = isRunning
        self.updatedAt = updatedAt
        self.turnID = turnID
        self.turnStatus = turnStatus
        self.model = model
        self.tokensUsed = tokensUsed
    }
}

/// Reads task-level activity from Antigravity, Claude Code and Codex local session logs.
/// Everything here is read-only and best effort: missing files simply yield no activity.
public enum AgentActivityReader {
    /// Idle sessions touched within this window are still shown (as "刚完成").
    public static let recentWindow: TimeInterval = 10 * 60
    private static let tailBytes = 512 * 1024
    private static let codexTailWindows = [tailBytes, 2 * 1_024 * 1_024, 4 * 1_024 * 1_024]

    public static func readAll(
        home: URL = FileManager.default.homeDirectoryForCurrentUser,
        now: Date = Date(),
        language: ResolvedLanguage = .zhHans
    ) -> [AgentActivity] {
        readAntigravity(home: home, now: now, language: language)
            + readClaudeCode(home: home, now: now, language: language)
            + readCodex(home: home, now: now, language: language)
    }

    // MARK: - Antigravity

    public static func readAntigravity(home: URL, now: Date = Date(), language: ResolvedLanguage = .zhHans) -> [AgentActivity] {
        let dbURL = home.appendingPathComponent(".gemini/antigravity/conversation_summaries.db")
        guard FileManager.default.fileExists(atPath: dbURL.path) else { return [] }

        var db: OpaquePointer?
        let uri = "file:\(dbURL.path)?mode=ro"
        guard sqlite3_open_v2(uri, &db, SQLITE_OPEN_READONLY | SQLITE_OPEN_URI, nil) == SQLITE_OK, let db else {
            sqlite3_close(db)
            return []
        }
        defer { sqlite3_close(db) }
        sqlite3_busy_timeout(db, 250)

        let sql = """
        SELECT conversation_id, title, preview, workspace_uris, status, app_data_dir,
               CAST(strftime('%s', last_modified_time) AS INTEGER) AS mtime
        FROM conversation_summaries
        WHERE nesting_depth = 0 AND killed = 0
          AND (status LIKE '%RUNNING%' OR CAST(strftime('%s', last_modified_time) AS INTEGER) >= ?)
        ORDER BY last_modified_time DESC
        LIMIT 4
        """
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt else { return [] }
        defer { sqlite3_finalize(stmt) }
        sqlite3_bind_int64(stmt, 1, Int64(now.timeIntervalSince1970 - recentWindow))

        func column(_ idx: Int32) -> String {
            guard let cString = sqlite3_column_text(stmt, idx) else { return "" }
            return String(cString: cString)
        }

        var results: [AgentActivity] = []
        while sqlite3_step(stmt) == SQLITE_ROW {
            let convID = column(0)
            let title = column(1).nilIfBlank ?? column(2).nilIfBlank
            let project = firstWorkspaceName(fromJSON: column(3))
            let isRunning = column(4).uppercased().contains("RUNNING")
            let appDataDir = column(5).nilIfBlank ?? "antigravity"
            let mtime = Date(timeIntervalSince1970: TimeInterval(sqlite3_column_int64(stmt, 6)))

            let transcriptURL = home
                .appendingPathComponent(".gemini/\(appDataDir)/brain/\(convID)/.system_generated/logs/transcript.jsonl")
            let parsed = readTail(of: transcriptURL).map { parseAntigravityTranscript($0, language: language) } ?? TranscriptSummary()

            results.append(AgentActivity(
                agent: "Antigravity",
                sessionID: convID,
                title: title ?? parsed.request,
                request: parsed.request,
                currentStep: isRunning ? parsed.currentStep : nil,
                project: project,
                isRunning: isRunning,
                updatedAt: mtime
            ))
        }
        return results
    }

    struct TranscriptSummary: Equatable {
        var request: String?
        var currentStep: String?
    }

    /// Parses the tail of an Antigravity `transcript.jsonl`.
    static func parseAntigravityTranscript(_ text: String, language: ResolvedLanguage = .zhHans) -> TranscriptSummary {
        var summary = TranscriptSummary()
        var focus: String?
        var planStep: String?
        var lastTool: String?

        for line in text.split(separator: "\n").reversed() {
            guard let obj = jsonObject(line) else { continue }
            let type = obj["type"] as? String ?? ""

            if type == "USER_INPUT", summary.request == nil, let content = obj["content"] as? String {
                summary.request = extractUserRequest(content)
            }
            if type == "PLANNER_RESPONSE", let calls = obj["tool_calls"] as? [[String: Any]] {
                for call in calls.reversed() {
                    let name = call["name"] as? String ?? ""
                    let args = (call["args"] as? [String: Any]) ?? [:]
                    switch name {
                    case "update_focus":
                        if focus == nil { focus = decodedArg(args["focus"]) }
                    case "update_steps":
                        if planStep == nil { planStep = inProgressStep(fromJSON: decodedArg(args["steps"]), language: language) }
                    default:
                        if lastTool == nil, summary.request == nil { lastTool = describeAntigravityTool(name: name, args: args, language: language) }
                    }
                }
            }
            // Stop once we hit the latest user turn: older focus/steps belong to a previous task.
            if summary.request != nil { break }
        }

        summary.currentStep = focus ?? planStep ?? lastTool
        if let focus, let planStep, !focus.contains(planStep) {
            summary.currentStep = "\(focus) · \(planStep)"
        }
        return summary
    }

    static func describeAntigravityTool(name: String, args: [String: Any], language: ResolvedLanguage = .zhHans) -> String? {
        func arg(_ key: String) -> String? { decodedArg(args[key])?.nilIfBlank }
        func base(_ key: String) -> String? { arg(key).map { URL(fileURLWithPath: $0).lastPathComponent } }

        let runPrefix = LocalizedText("运行：", "執行：", "Run: ", "実行：")(language)
        let editPrefix = LocalizedText("编辑 ", "編輯 ", "Edit ", "編集 ")(language)
        let writePrefix = LocalizedText("写入 ", "寫入 ", "Write ", "書込 ")(language)
        let readPrefix = LocalizedText("阅读 ", "閱讀 ", "Read ", "閲覧 ")(language)
        let searchPrefix = LocalizedText("搜索：", "搜尋：", "Search: ", "検索：")(language)
        let subagentPrefix = LocalizedText("委派子代理：", "委派子代理：", "Subagent: ", "サブエージェント：")(language)
        let callToolPrefix = LocalizedText("调用工具 ", "呼叫工具 ", "Call ", "ツール実行 ")(language)
        let workflowLabel = LocalizedText("运行工作流", "執行工作流", "Running workflow", "ワークフロー実行中")(language)
        let askLabel = LocalizedText("等待你回答问题", "等待你回答問題", "Waiting for your answer", "回答待ち")(language)
        let callPrefix = LocalizedText("调用 ", "呼叫 ", "Call ", "呼び出し ")(language)

        switch name {
        case "run_command":
            if let s = arg("toolSummary") { return "\(runPrefix)\(s)" }
            return arg("CommandLine").map { "\(runPrefix)\($0.truncated(40))" }
        case "edit_file": return base("Path").map { "\(editPrefix)\($0)" }
        case "write_file": return base("Path").map { "\(writePrefix)\($0)" }
        case "read_file": return base("Path").map { "\(readPrefix)\($0)" }
        case "search_web": return arg("query").map { "\(searchPrefix)\($0.truncated(40))" }
        case "invoke_subagent": return "\(subagentPrefix)\(arg("Role") ?? "agent")"
        case "call_mcp_tool": return "\(callToolPrefix)\(arg("ToolName") ?? "MCP")"
        case "run_workflow": return workflowLabel
        case "ask_question": return askLabel
        case "manage_task", "schedule", "send_message", "list_plugin_accounts": return nil
        case "": return nil
        default: return "\(callPrefix)\(name)"
        }
    }

    // MARK: - Claude Code

    public static func readClaudeCode(home: URL, now: Date = Date(), language: ResolvedLanguage = .zhHans) -> [AgentActivity] {
        let root = home.appendingPathComponent(".claude/projects", isDirectory: true)
        guard let latest = newestFiles(in: root, depth: 2, ext: "jsonl", newerThan: now.addingTimeInterval(-recentWindow), limit: 2)
            .first else { return [] }
        guard let text = readTail(of: latest.url) else { return [] }
        let parsed = parseClaudeCodeTranscript(text, language: language)
        let isRunning = now.timeIntervalSince(latest.mtime) < 90
        return [AgentActivity(
            agent: "Claude Code",
            sessionID: latest.url.deletingPathExtension().lastPathComponent,
            title: parsed.title ?? parsed.request,
            request: parsed.request,
            currentStep: isRunning ? parsed.currentStep : nil,
            project: parsed.project ?? latest.url.deletingLastPathComponent().lastPathComponent.split(separator: "-").last.map(String.init),
            isRunning: isRunning,
            updatedAt: latest.mtime
        )]
    }

    struct ClaudeSummary: Equatable {
        var title: String?
        var request: String?
        var currentStep: String?
        var project: String?
    }

    static func parseClaudeCodeTranscript(_ text: String, language: ResolvedLanguage = .zhHans) -> ClaudeSummary {
        var s = ClaudeSummary()
        var todoStep: String?
        var lastTool: String?

        for line in text.split(separator: "\n").reversed() {
            guard let obj = jsonObject(line) else { continue }
            let type = obj["type"] as? String ?? ""
            if s.project == nil, let cwd = obj["cwd"] as? String { s.project = URL(fileURLWithPath: cwd).lastPathComponent }
            if type == "summary", s.title == nil { s.title = (obj["summary"] as? String)?.nilIfBlank }

            guard let message = obj["message"] as? [String: Any] else { continue }
            if type == "user", s.request == nil {
                if let str = message["content"] as? String {
                    s.request = cleanPrompt(str)
                } else if let parts = message["content"] as? [[String: Any]] {
                    let texts = parts.filter { ($0["type"] as? String) == "text" }.compactMap { $0["text"] as? String }
                    if let first = texts.first { s.request = cleanPrompt(first) }
                }
            }
            if type == "assistant", s.request == nil, let parts = message["content"] as? [[String: Any]] {
                for part in parts.reversed() where (part["type"] as? String) == "tool_use" {
                    let name = part["name"] as? String ?? ""
                    let input = part["input"] as? [String: Any] ?? [:]
                    if name == "TodoWrite", todoStep == nil, let todos = input["todos"] as? [[String: Any]] {
                        if let active = todos.first(where: { ($0["status"] as? String) == "in_progress" }) {
                            todoStep = (active["activeForm"] as? String) ?? (active["content"] as? String)
                        }
                    } else if lastTool == nil {
                        lastTool = describeClaudeTool(name: name, input: input, language: language)
                    }
                }
            }
            if s.request != nil, s.project != nil { break }
        }
        s.currentStep = todoStep ?? lastTool
        return s
    }

    static func describeClaudeTool(name: String, input: [String: Any], language: ResolvedLanguage = .zhHans) -> String? {
        func base(_ key: String) -> String? { (input[key] as? String).map { URL(fileURLWithPath: $0).lastPathComponent } }
        let runPrefix = LocalizedText("运行：", "執行：", "Run: ", "実行：")(language)
        let editPrefix = LocalizedText("编辑 ", "編輯 ", "Edit ", "編集 ")(language)
        let writePrefix = LocalizedText("写入 ", "寫入 ", "Write ", "書込 ")(language)
        let readPrefix = LocalizedText("阅读 ", "閱讀 ", "Read ", "閲覧 ")(language)
        let grepPrefix = LocalizedText("搜索代码：", "搜尋程式碼：", "Grep: ", "コード検索：")(language)
        let searchPrefix = LocalizedText("搜索：", "搜尋：", "Search: ", "検索：")(language)
        let fetchLabel = LocalizedText("读取网页", "讀取網頁", "Fetch web page", "Webページ取得")(language)
        let subagentPrefix = LocalizedText("委派子代理：", "委派子代理：", "Subagent: ", "サブエージェント：")(language)
        let callPrefix = LocalizedText("调用 ", "呼叫 ", "Call ", "呼び出し ")(language)
        switch name {
        case "Bash":
            if let d = (input["description"] as? String)?.nilIfBlank { return "\(runPrefix)\(d)" }
            return (input["command"] as? String).map { "\(runPrefix)\($0.truncated(40))" }
        case "Edit", "MultiEdit": return base("file_path").map { "\(editPrefix)\($0)" }
        case "Write": return base("file_path").map { "\(writePrefix)\($0)" }
        case "Read": return base("file_path").map { "\(readPrefix)\($0)" }
        case "Grep", "Glob": return (input["pattern"] as? String).map { "\(grepPrefix)\($0.truncated(30))" }
        case "WebSearch": return (input["query"] as? String).map { "\(searchPrefix)\($0.truncated(40))" }
        case "WebFetch": return fetchLabel
        case "Task": return "\(subagentPrefix)\((input["description"] as? String) ?? "task")"
        default: return name.isEmpty ? nil : "\(callPrefix)\(name)"
        }
    }

    // MARK: - Codex

    public static func readCodex(home: URL, now: Date = Date(), language: ResolvedLanguage = .zhHans) -> [AgentActivity] {
        let root = home.appendingPathComponent(".codex/sessions", isDirectory: true)
        let candidates = newestFiles(
            in: root, depth: 4, ext: "jsonl",
            newerThan: now.addingTimeInterval(-recentWindow), limit: 64,
            pruneStaleDirectories: false
        )
        var identified: [AgentActivity] = []
        var legacy: [AgentActivity] = []
        var seen: Set<String> = []
        for (url, modifiedAt) in candidates {
            guard let transcript = readCodexSnapshot(of: url, language: language) else { continue }
            let sessionID = transcript.metadata.id ?? url.deletingPathExtension().lastPathComponent
            guard seen.insert(sessionID).inserted else { continue }
            let turn = transcript.turn
            let detail = transcript.detail
            guard turn != nil || detail.request != nil || detail.currentStep != nil else { continue }

            let status: AgentActivityTurnStatus?
            let isRunning: Bool
            let updatedAt: Date
            if let terminal = turn?.status, terminal != .running {
                status = terminal
                isRunning = false
                updatedAt = turn?.endedAt ?? modifiedAt
            } else if turn?.status == .running {
                updatedAt = turn?.lastActivityAt ?? modifiedAt
                let age = now.timeIntervalSince(updatedAt)
                isRunning = (-60...180).contains(age)
                status = isRunning ? .running : nil
            } else {
                updatedAt = modifiedAt
                isRunning = (-60..<90).contains(now.timeIntervalSince(modifiedAt))
                status = nil
            }
            let session = AgentActivity(
                agent: "OpenAI Codex",
                sessionID: sessionID,
                title: detail.request,
                request: detail.request,
                currentStep: detail.currentStep,
                project: turn?.project ?? detail.project ?? transcript.metadata.project,
                isRunning: isRunning,
                updatedAt: updatedAt,
                turnID: turn?.id,
                turnStatus: status,
                model: turn?.model,
                tokensUsed: turn?.tokensUsed
            )
            if transcript.metadata.id == nil { legacy.append(session) } else { identified.append(session) }
            if identified.count >= 8 { break }
        }
        let activities = identified + legacy
        return Array(activities.sorted {
            if $0.isRunning != $1.isRunning { return $0.isRunning }
            return $0.updatedAt > $1.updatedAt
        }.prefix(6))
    }

    private struct CodexSessionMetadata {
        var id: String?
        var project: String?
        var isAuxiliary = false
    }

    private struct CodexSnapshot {
        let metadata: CodexSessionMetadata
        let turn: CodexTurn?
        let detail: ClaudeSummary
    }

    private struct CodexTurn {
        let id: String?
        let lineOffset: Int
        var status: AgentActivityTurnStatus?
        var started = false
        var endedAt: Date?
        var lastActivityAt: Date?
        var model: String?
        var project: String?
        var baselineTokens: Int?
        var latestTokens: Int?

        var tokensUsed: Int? {
            guard started, id != nil, let baselineTokens, let latestTokens, latestTokens >= baselineTokens
            else { return nil }
            return latestTokens - baselineTokens
        }
    }

    private static func readCodexSnapshot(of url: URL, language: ResolvedLanguage) -> CodexSnapshot? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        do {
            let size = try handle.seekToEnd()
            try handle.seek(toOffset: 0)
            let header = try handle.read(upToCount: min(Int(clamping: size), 128 * 1024)) ?? Data()
            let headerText = String(decoding: header, as: UTF8.self)
            var metadata = CodexSessionMetadata()
            if let first = headerText.split(separator: "\n", maxSplits: 1).first,
               let object = jsonObject(first), object["type"] as? String == "session_meta",
               let payload = object["payload"] as? [String: Any] {
                let source = payload["source"]
                metadata.id = (payload["id"] as? String)?.nilIfBlank
                metadata.project = codexProject(payload["cwd"])
                // A manually forked conversation is a normal workspace session. The source,
                // not the presence of a parent identifier, distinguishes workers and reviewers.
                metadata.isAuxiliary = (source as? [String: Any])?["subagent"] != nil
                    || ["subagent", "review", "compact", "memory_consolidation"].contains((source as? String ?? "").lowercased())
            }
            guard !metadata.isAuxiliary else { return nil }

            var snapshot: CodexSnapshot?
            for budget in codexTailWindows {
                let byteCount = min(size, UInt64(budget))
                let offset = size - byteCount
                guard let tail = try readCodexTail(handle: handle, offset: offset, byteCount: Int(byteCount)) else {
                    if metadata.id == nil { break }
                    continue
                }
                let lines = tail.split(separator: "\n")
                let turn = parseCodexTimeline(lines, startsAtBeginning: offset == 0)
                let detail = parseCodexTranscript(lines[(turn?.lineOffset ?? 0)...], language: language)
                snapshot = CodexSnapshot(metadata: metadata, turn: turn, detail: detail)
                guard offset > 0, metadata.id != nil else { break }

                // Large tool results can push the actual turn boundary and context out of the
                // usual tail. Look farther back only for recent logs with evidence of activity.
                let missingBoundary = turn?.started != true
                let missingBaseline = turn?.latestTokens != nil && turn?.tokensUsed == nil
                let missingContextAtEdge = turn?.model == nil && (turn?.lineOffset ?? 0) < 4
                let hasActivity = turn != nil || detail.request != nil || detail.currentStep != nil
                    || tail.contains("\"token_count\"")
                if !hasActivity || !(missingBoundary || missingBaseline || missingContextAtEdge) { break }
            }
            return snapshot
        } catch {
            return nil
        }
    }

    private static func readCodexTail(handle: FileHandle, offset: UInt64, byteCount: Int) throws -> String? {
        try handle.seek(toOffset: offset > 0 ? offset - 1 : 0)
        let bytes = try handle.read(upToCount: byteCount + (offset > 0 ? 1 : 0)) ?? Data()
        if offset == 0 { return String(decoding: bytes, as: UTF8.self) }
        guard let newline = bytes.firstIndex(of: 0x0A) else { return nil }
        return String(decoding: bytes[bytes.index(after: newline)...], as: UTF8.self)
    }

    private static func parseCodexTimeline(
        _ lines: [Substring], startsAtBeginning: Bool
    ) -> CodexTurn? {
        var turn: CodexTurn?
        var lastCumulative: Int?
        var sawTurnBoundary = false
        var sawStartOrEnd = false
        for (index, line) in lines.enumerated() {
            guard let object = jsonObject(line),
                  let kind = object["type"] as? String, let payload = object["payload"] as? [String: Any] else { continue }
            let type = payload["type"] as? String
            let id = (payload["turn_id"] as? String)?.nilIfBlank

            if kind == "turn_context" {
                if turn == nil || (id != nil && turn?.id != id) {
                    turn = CodexTurn(id: id, lineOffset: index)
                }
                if let model = (payload["model"] as? String)?.nilIfBlank { turn?.model = model }
                if let project = codexProject(payload["cwd"]) { turn?.project = project }
                if let stamp = codexTimestamp(object["timestamp"]) { turn?.lastActivityAt = stamp }
                sawTurnBoundary = true
                continue
            }

            if kind == "event_msg", type == "task_started" || type == "turn_started" {
                let priorContext = turn.flatMap { existing in existing.id == id && !existing.started ? existing : nil }
                let baseline = lastCumulative ?? (
                    startsAtBeginning && !sawStartOrEnd && (!sawTurnBoundary || priorContext != nil) ? 0 : nil
                )
                turn = priorContext ?? CodexTurn(id: id, lineOffset: index)
                turn?.status = .running
                turn?.started = true
                turn?.baselineTokens = baseline
                if let stamp = codexTimestamp(object["timestamp"]) { turn?.lastActivityAt = stamp }
                sawTurnBoundary = true
                sawStartOrEnd = true
                continue
            }

            if kind == "event_msg", let type, let status = codexTerminalStatus(type) {
                sawStartOrEnd = true
                if let active = turn, active.started, active.status == .running,
                   let id, let activeID = active.id, id != activeID {
                    continue
                }
                if turn == nil || (id != nil && turn?.id != id) {
                    turn = CodexTurn(id: id, lineOffset: index)
                }
                turn?.status = status
                turn?.endedAt = codexTimestamp(object["timestamp"])
                sawTurnBoundary = true
                continue
            }

            if kind == "event_msg", type == "token_count",
               let info = payload["info"] as? [String: Any],
               let totals = info["total_token_usage"] as? [String: Any],
               let total = codexTokenTotal(totals["total_tokens"]) {
                if turn?.status == .running || turn?.status == nil {
                    if let lastCumulative, total < lastCumulative { turn?.baselineTokens = nil }
                    turn?.latestTokens = total
                }
                lastCumulative = total
            }

            if turn?.status == .running, kind == "response_item" || kind == "event_msg",
               let stamp = codexTimestamp(object["timestamp"]) {
                let latest = max(turn?.lastActivityAt ?? stamp, stamp)
                turn?.lastActivityAt = latest
            }
        }
        return turn
    }

    private static func codexTerminalStatus(_ type: String) -> AgentActivityTurnStatus? {
        switch type {
        case "task_complete", "turn_complete": .completed
        case "turn_aborted", "task_aborted", "turn_cancelled", "turn_canceled": .cancelled
        case "task_failed", "turn_failed": .failed
        default: nil
        }
    }

    private static func codexTimestamp(_ raw: Any?) -> Date? {
        guard let value = raw as? String else { return nil }
        return (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(value))
            ?? (try? Date.ISO8601FormatStyle(includingFractionalSeconds: false).parse(value))
    }

    private static func codexTokenTotal(_ raw: Any?) -> Int? {
        guard let number = raw as? NSNumber, CFGetTypeID(number) != CFBooleanGetTypeID(),
              let count = Int(number.stringValue), count >= 0 else { return nil }
        return count
    }

    private static func codexProject(_ raw: Any?) -> String? {
        guard let cwd = (raw as? String)?.nilIfBlank else { return nil }
        return URL(fileURLWithPath: cwd).lastPathComponent.nilIfBlank
    }

    static func parseCodexTranscript(_ text: String, language: ResolvedLanguage = .zhHans) -> ClaudeSummary {
        parseCodexTranscript(text.split(separator: "\n")[...], language: language)
    }

    private static func parseCodexTranscript(_ lines: ArraySlice<Substring>, language: ResolvedLanguage) -> ClaudeSummary {
        var s = ClaudeSummary()
        var planStep: String?
        var lastTool: String?
        var sawPlan = false
        let runLabel = LocalizedText("运行终端命令", "執行終端機指令", "Running a terminal command", "ターミナルコマンドを実行中")(language)
        let patchLabel = LocalizedText("修改代码", "修改程式碼", "Applying patch", "コード修正中")(language)
        let callPrefix = LocalizedText("调用 ", "呼叫 ", "Call ", "呼び出し ")(language)

        for line in lines.reversed() {
            guard let obj = jsonObject(line), let payload = obj["payload"] as? [String: Any] else { continue }
            let ptype = payload["type"] as? String ?? ""
            if s.project == nil, let cwd = payload["cwd"] as? String { s.project = URL(fileURLWithPath: cwd).lastPathComponent }

            if s.request == nil {
                if ptype == "user_message", let msg = payload["message"] as? String {
                    s.request = cleanPrompt(msg)
                } else if ptype == "message", (payload["role"] as? String) == "user",
                          let parts = payload["content"] as? [[String: Any]],
                          let txt = parts.compactMap({ $0["text"] as? String }).first(where: { !$0.hasPrefix("<") }) {
                    s.request = cleanPrompt(txt)
                }
            }
            if s.request == nil, ptype == "function_call" || ptype == "custom_tool_call" {
                let name = payload["name"] as? String ?? ""
                if name == "update_plan" {
                    if !sawPlan {
                        sawPlan = true
                        let args = (payload["arguments"] as? String).flatMap { jsonObject(Substring($0)) }
                        let plan = args?["plan"] as? [[String: Any]]
                        planStep = (plan?.first(where: { ($0["status"] as? String) == "in_progress" })?["step"] as? String)?.truncated(110)
                    }
                } else if lastTool == nil {
                    if ["exec_command", "shell", "shell_command"].contains(name) {
                        lastTool = runLabel
                    } else if name == "apply_patch" {
                        lastTool = patchLabel
                    } else if !name.isEmpty {
                        lastTool = "\(callPrefix)\(name.truncated(54))"
                    }
                }
            }
            if s.request != nil, s.project != nil { break }
        }
        s.currentStep = planStep ?? lastTool
        return s
    }

    // MARK: - Helpers

    static func readTail(of url: URL) -> String? {
        guard let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        let size = (try? handle.seekToEnd()) ?? 0
        let offset = size > UInt64(tailBytes) ? size - UInt64(tailBytes) : 0
        try? handle.seek(toOffset: offset)
        guard let data = try? handle.readToEnd() else { return nil }
        var text = String(decoding: data, as: UTF8.self)
        if offset > 0, let firstNewline = text.firstIndex(of: "\n") {
            text = String(text[text.index(after: firstNewline)...])
        }
        return text
    }

    private static func newestFiles(
        in root: URL, depth: Int, ext: String, newerThan cutoff: Date, limit: Int,
        pruneStaleDirectories: Bool = true
    ) -> [(url: URL, mtime: Date)] {
        let fm = FileManager.default
        guard fm.fileExists(atPath: root.path) else { return [] }
        var found: [(URL, Date)] = []
        var frontier = [root]
        for level in 0..<depth {
            var next: [URL] = []
            for dir in frontier {
                let keys: [URLResourceKey] = [.contentModificationDateKey, .isDirectoryKey]
                guard let items = try? fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: keys, options: [.skipsHiddenFiles]) else { continue }
                for item in items {
                    let values = try? item.resourceValues(forKeys: Set(keys))
                    let mtime = values?.contentModificationDate ?? .distantPast
                    if values?.isDirectory == true {
                        // Directories get a fresh mtime when new files appear; prune stale trees cheaply.
                        if level < depth - 1,
                           !pruneStaleDirectories || mtime >= cutoff.addingTimeInterval(-86_400 * 2) || level == 0 {
                            next.append(item)
                        }
                    } else if item.pathExtension == ext, mtime >= cutoff {
                        found.append((item, mtime))
                    }
                }
            }
            frontier = next
        }
        return found.sorted { $0.1 > $1.1 }.prefix(limit).map { (url: $0.0, mtime: $0.1) }
    }

    static func jsonObject(_ line: Substring) -> [String: Any]? {
        guard line.first == "{" else { return nil }
        return (try? JSONSerialization.jsonObject(with: Data(line.utf8))) as? [String: Any]
    }

    /// Antigravity stores tool args as JSON-encoded strings (e.g. `"\"Fix bug\""`).
    static func decodedArg(_ value: Any?) -> String? {
        guard let raw = value as? String else { return nil }
        if raw.hasPrefix("\""),
           let decoded = try? JSONSerialization.jsonObject(with: Data(raw.utf8), options: .fragmentsAllowed) as? String {
            return decoded
        }
        return raw
    }

    static func inProgressStep(fromJSON json: String?, language: ResolvedLanguage = .zhHans) -> String? {
        guard let json,
              let steps = (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [[String: Any]] else { return nil }
        guard let idx = steps.firstIndex(where: { ($0["status"] as? String) == "in_progress" }),
              let title = steps[idx]["title"] as? String else { return nil }
        let prefix = LocalizedText("步骤", "步驟", "Step", "ステップ")(language)
        return "\(prefix) \(idx + 1)/\(steps.count) \(title)"
    }

    static func extractUserRequest(_ content: String) -> String? {
        var body = content
        if let start = content.range(of: "<USER_REQUEST>"),
           let end = content.range(of: "</USER_REQUEST>", range: start.upperBound..<content.endIndex) {
            body = String(content[start.upperBound..<end.lowerBound])
        } else if content.hasPrefix("<") {
            return nil
        }
        return cleanPrompt(body)
    }

    static func cleanPrompt(_ raw: String) -> String? {
        var trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.hasPrefix("# Files mentioned by the user:") {
            let lines = trimmed.components(separatedBy: .newlines)
            guard let requestHeader = lines.firstIndex(where: {
                ["# My request:", "## My request:"].contains($0.trimmingCharacters(in: .whitespaces))
            }) else { return nil }
            trimmed = lines.dropFirst(requestHeader + 1)
                .joined(separator: "\n")
                .trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard !trimmed.isEmpty, !trimmed.hasPrefix("<"), !trimmed.hasPrefix("Caveat:") else { return nil }
        let lines = trimmed.split(separator: "\n").map {
            $0.trimmingCharacters(in: .whitespaces)
                .replacingOccurrences(of: #"\[([^\]]+)\]\(https?://[^\s)]+\)"#, with: "$1", options: .regularExpression)
        }
        let requestLine = lines.first { line in
            let isURL = line.hasPrefix("https://") || line.hasPrefix("http://")
            return !line.isEmpty && (!isURL || line.rangeOfCharacter(from: .whitespaces) != nil)
        }
        return (requestLine ?? lines.first)?.truncated(80)
    }

    private static func firstWorkspaceName(fromJSON json: String) -> String? {
        guard let arr = (try? JSONSerialization.jsonObject(with: Data(json.utf8))) as? [String],
              let first = arr.first else { return nil }
        let path = URL(string: first)?.path ?? first
        return URL(fileURLWithPath: path).lastPathComponent.nilIfBlank
    }
}

extension String {
    var nilIfBlank: String? {
        let t = trimmingCharacters(in: .whitespacesAndNewlines)
        return t.isEmpty ? nil : t
    }

    func truncated(_ max: Int) -> String {
        count > max ? String(prefix(max)) + "…" : self
    }
}
