import Foundation
import Network
import Observation

public enum AgentApprovalDecision: String, Codable, Sendable {
    case pending
    case approved
    case denied
}

public struct AgentApprovalRequest: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let agent: String
    public let tool: String
    public let command: String
    public let cwd: String
    public let requestedAt: Date
    public var decision: AgentApprovalDecision

    public init(
        id: UUID = UUID(),
        agent: String,
        tool: String,
        command: String,
        cwd: String,
        requestedAt: Date = Date(),
        decision: AgentApprovalDecision = .pending
    ) {
        self.id = id
        self.agent = agent
        self.tool = tool
        self.command = command
        self.cwd = cwd
        self.requestedAt = requestedAt
        self.decision = decision
    }
}

public struct AgentSession: Identifiable, Equatable, Sendable {
    public let id: String
    public var agent: String
    public var session: String
    public var status: String
    public var detail: String
    public var tokensUsed: Int
    public var updatedAt: Date

    public init(
        id: String,
        agent: String,
        session: String,
        status: String,
        detail: String,
        tokensUsed: Int,
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.agent = agent
        self.session = session
        self.status = status
        self.detail = detail
        self.tokensUsed = tokensUsed
        self.updatedAt = updatedAt
    }

    public var isWorking: Bool {
        let lower = status.lowercased()
        return lower.contains("run")
            || lower.contains("think")
            || lower.contains("edit")
            || lower.contains("wait")
            || lower.contains("active")
            || lower.contains("ready")
    }
}

public struct AIUsageProvider: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var sessionPercent: Double
    public var weeklyPercent: Double
    public var resetLabel: String
    public var accentHex: String

    public init(
        id: String,
        name: String,
        sessionPercent: Double,
        weeklyPercent: Double,
        resetLabel: String,
        accentHex: String
    ) {
        self.id = id
        self.name = name
        self.sessionPercent = sessionPercent
        self.weeklyPercent = weeklyPercent
        self.resetLabel = resetLabel
        self.accentHex = accentHex
    }
}

private struct ParsedHTTPRequest: Sendable {
    let method: String
    let path: String
    let body: Data
}

private final class PendingWaiter: @unchecked Sendable {
    let connection: NWConnection
    let timeoutItem: DispatchWorkItem
    var resolved = false

    init(connection: NWConnection, timeoutItem: DispatchWorkItem) {
        self.connection = connection
        self.timeoutItem = timeoutItem
    }
}

@MainActor
@Observable
public final class AIAgentBridgeService {
    public var listeningPort: UInt16 = 27182
    public var isServerRunning: Bool = false
    public var lastServerError: String?
    public var activeSessions: [AgentSession] = []
    public var hookSessions: [AgentSession] = []
    public var detectedProcessSessions: [AgentSession] = []
    public var pendingApprovals: [AgentApprovalRequest] = []
    public var resolvedApprovals: [AgentApprovalRequest] = []
    public var usageProviders: [AIUsageProvider] = []
    public var demoModeEnabled: Bool = false

    public var onApprovalRequested: ((AgentApprovalRequest) -> Void)?
    public var onApprovalResolved: ((UUID, Bool) -> Void)?
    public var onUIControl: ((String, String?) -> Void)?

    private var listener: NWListener?
    private let serverQueue = DispatchQueue(label: "com.finch.ai-bridge")
    private var waiters: [UUID: PendingWaiter] = [:]
    private var decisionsByID: [UUID: AgentApprovalDecision] = [:]
    private var preferredPort: UInt16
    private var processScanTimer: Timer?
    private let usageFileURL: URL

    public init(port: UInt16 = 27182, storageDirectory: URL? = nil) {
        self.preferredPort = port
        self.listeningPort = port
        let baseDir: URL
        if let storageDirectory {
            baseDir = storageDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            baseDir = appSupport.appendingPathComponent("Finch", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.usageFileURL = baseDir.appendingPathComponent("ai_usage.json")
        loadUsage()
        recomputeActiveSessions()
    }

    public var shortPrimaryAgentName: String {
        guard let first = activeSessions.first else { return "Agent" }
        let lower = first.agent.lowercased()
        if lower.contains("antigravity") { return "Antigravity" }
        if lower.contains("claude") { return "Claude" }
        if lower.contains("codex") { return "Codex" }
        if lower.contains("cursor") { return "Cursor" }
        if lower.contains("windsurf") { return "Windsurf" }
        if lower.contains("ollama") { return "Ollama" }
        return first.agent
    }

    public func setDemoMode(_ enabled: Bool) {
        demoModeEnabled = enabled
        recomputeActiveSessions()
    }

    public func startServer(port overridePort: UInt16? = nil) {
        stopServer()
        let portToTry = overridePort ?? preferredPort
        listen(on: portToTry, allowFallback: overridePort == nil)

        refreshLocalAIProcesses()
        processScanTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshLocalAIProcesses() }
        }
    }

    public func stopServer() {
        processScanTimer?.invalidate()
        processScanTimer = nil
        for (_, waiter) in waiters {
            waiter.timeoutItem.cancel()
            waiter.connection.cancel()
        }
        waiters.removeAll()
        listener?.cancel()
        listener = nil
        isServerRunning = false
    }

    public func refreshLocalAIProcesses() {
        Task.detached { [weak self] in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/ps")
            process.arguments = ["-axo", "pid=,pcpu=,etime=,comm="]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            var detected: [AgentSession] = []
            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus == 0 {
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    if let output = String(data: data, encoding: .utf8) {
                        detected = Self.parseProcessListOutput(output)
                    }
                }
            } catch {
                detected = []
            }
            await MainActor.run {
                guard let self else { return }
                self.detectedProcessSessions = detected
                self.recomputeActiveSessions()
            }
        }
    }

    public nonisolated static func parseProcessListOutput(_ output: String) -> [AgentSession] {
        var found: [AgentSession] = []
        var seenAgents = Set<String>()

        for rawLine in output.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            guard !line.isEmpty else { continue }
            let lower = line.lowercased()
            if lower.contains("helper") || lower.contains("crashpad") || lower.contains("renderer") || lower.contains("gpu-process") {
                continue
            }

            let tokens = line.split(maxSplits: 3, omittingEmptySubsequences: true, whereSeparator: \.isWhitespace)
            guard tokens.count == 4 else { continue }
            let pid = String(tokens[0])
            let cpu = Double(tokens[1]) ?? 0.0
            let etime = String(tokens[2])
            let comm = String(tokens[3])
            let baseName = URL(fileURLWithPath: comm).lastPathComponent.lowercased()

            let matchedAgent: String?
            if comm.contains("Antigravity.app/Contents/MacOS/Antigravity") {
                matchedAgent = "Antigravity"
            } else if baseName == "claude" && comm.contains("Claude.app/Contents/MacOS/Claude") {
                matchedAgent = "Claude"
            } else if baseName == "claude" {
                matchedAgent = "Claude Code"
            } else if baseName == "codex" {
                matchedAgent = "OpenAI Codex"
            } else if comm.contains("Cursor.app/Contents/MacOS/Cursor") {
                matchedAgent = "Cursor"
            } else if comm.contains("Windsurf.app/Contents/MacOS/Windsurf") {
                matchedAgent = "Windsurf"
            } else if baseName == "ollama" {
                matchedAgent = "Ollama"
            } else {
                matchedAgent = nil
            }

            guard let agentName = matchedAgent, !seenAgents.contains(agentName) else { continue }
            seenAgents.insert(agentName)
            let status = cpu >= 1.0 ? "active" : "ready"
            let detail = "本地 AI 进程运行中 · CPU \(String(format: "%.1f", cpu))% · 时长 \(etime)"
            found.append(AgentSession(
                id: "proc-\(agentName.lowercased().replacingOccurrences(of: " ", with: "-"))",
                agent: agentName,
                session: "PID \(pid)",
                status: status,
                detail: detail,
                tokensUsed: 0
            ))
        }

        return found
    }

    private func recomputeActiveSessions() {
        var merged: [AgentSession] = hookSessions
        let hookAgentNames = Set(hookSessions.map { $0.agent.lowercased() })
        for proc in detectedProcessSessions where !hookAgentNames.contains(proc.agent.lowercased()) {
            merged.append(proc)
        }
        if demoModeEnabled {
            let demoList = Self.demoSessions()
            let existingIDs = Set(merged.map(\.id))
            for item in demoList where !existingIDs.contains(item.id) {
                merged.append(item)
            }
        }
        activeSessions = merged
    }

    private func listen(on portValue: UInt16, allowFallback: Bool) {
        guard let nwPort = NWEndpoint.Port(rawValue: portValue) else { return }
        let params = NWParameters.tcp
        params.allowLocalEndpointReuse = true
        params.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: nwPort)

        do {
            let newListener = try NWListener(using: params)
            newListener.stateUpdateHandler = { [weak self] state in
                Task { @MainActor in
                    guard let self else { return }
                    switch state {
                    case .ready:
                        self.listeningPort = portValue
                        self.isServerRunning = true
                        self.lastServerError = nil
                    case .failed(let error):
                        self.isServerRunning = false
                        self.lastServerError = error.localizedDescription
                        if allowFallback && portValue == 27182 {
                            self.listen(on: 27183, allowFallback: false)
                        }
                    case .cancelled:
                        self.isServerRunning = false
                    default:
                        break
                    }
                }
            }
            newListener.newConnectionHandler = { [weak self] connection in
                self?.handleConnection(connection)
            }
            self.listener = newListener
            newListener.start(queue: serverQueue)
        } catch {
            lastServerError = error.localizedDescription
            if allowFallback && portValue == 27182 {
                listen(on: 27183, allowFallback: false)
            }
        }
    }

    public func decideApproval(id: UUID, approved: Bool) {
        guard let idx = pendingApprovals.firstIndex(where: { $0.id == id }) else { return }
        var item = pendingApprovals.remove(at: idx)
        let decision: AgentApprovalDecision = approved ? .approved : .denied
        item.decision = decision
        decisionsByID[id] = decision
        resolvedApprovals.insert(item, at: 0)
        if resolvedApprovals.count > 20 {
            resolvedApprovals.removeLast()
        }

        if let waiter = waiters.removeValue(forKey: id) {
            waiter.timeoutItem.cancel()
            if !waiter.resolved {
                waiter.resolved = true
                let payload = "{\"id\":\"\(id.uuidString)\",\"decision\":\"\(decision.rawValue)\"}"
                Self.sendHTTPJSON(connection: waiter.connection, status: "200 OK", json: payload)
            }
        }

        onApprovalResolved?(id, approved)
    }

    public func injectDemoApproval() {
        let req = AgentApprovalRequest(
            agent: "Claude Code",
            tool: "Bash",
            command: "swift test && ./Scripts/build_app.sh --release",
            cwd: "~/Desktop/Finch"
        )
        decisionsByID[req.id] = .pending
        pendingApprovals.insert(req, at: 0)
        onApprovalRequested?(req)
    }

    private nonisolated func handleConnection(_ connection: NWConnection) {
        connection.start(queue: serverQueue)
        receiveHTTPData(connection: connection, buffer: Data())
    }

    private nonisolated func receiveHTTPData(connection: NWConnection, buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, isComplete, error in
            guard let self else {
                connection.cancel()
                return
            }
            var accumulated = buffer
            if let data { accumulated.append(data) }

            if let parsed = Self.tryParseHTTP(accumulated) {
                Task { @MainActor in
                    self.route(request: parsed, connection: connection)
                }
                return
            }

            if isComplete || error != nil || accumulated.count > 256_000 {
                Self.sendHTTPJSON(connection: connection, status: "400 Bad Request", json: "{\"ok\":false,\"error\":\"invalid_http\"}")
                return
            }
            self.receiveHTTPData(connection: connection, buffer: accumulated)
        }
    }

    private nonisolated static func tryParseHTTP(_ data: Data) -> ParsedHTTPRequest? {
        let separator = Data("\r\n\r\n".utf8)
        guard let headerEnd = data.range(of: separator) else { return nil }
        let headerData = data[data.startIndex..<headerEnd.lowerBound]
        guard let headerString = String(data: headerData, encoding: .utf8) else { return nil }
        let lines = headerString.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return nil }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { return nil }
        let method = String(parts[0]).uppercased()
        let path = String(parts[1]).components(separatedBy: "?").first ?? "/"

        var contentLength = 0
        for line in lines.dropFirst() {
            let lower = line.lowercased()
            if lower.hasPrefix("content-length:") {
                let value = lower.dropFirst("content-length:".count).trimmingCharacters(in: .whitespaces)
                contentLength = Int(value) ?? 0
            }
        }
        let bodyStart = headerEnd.upperBound
        let availableBody = data[bodyStart..<data.endIndex]
        if availableBody.count < contentLength {
            return nil
        }
        let body = Data(availableBody.prefix(contentLength))
        return ParsedHTTPRequest(method: method, path: path, body: body)
    }

    private func route(request: ParsedHTTPRequest, connection: NWConnection) {
        if request.method == "GET" && request.path == "/api/health" {
            let json = "{\"ok\":true,\"app\":\"Finch\",\"port\":\(listeningPort),\"pendingApprovals\":\(pendingApprovals.count)}"
            Self.sendHTTPJSON(connection: connection, status: "200 OK", json: json)
            return
        }

        if request.method == "GET" && request.path == "/api/agent/sessions" {
            let items = activeSessions.map { s in
                let detailEsc = Self.jsonEscape(s.detail)
                let agentEsc = Self.jsonEscape(s.agent)
                let sessEsc = Self.jsonEscape(s.session)
                let statusEsc = Self.jsonEscape(s.status)
                return "{\"agent\":\"\(agentEsc)\",\"session\":\"\(sessEsc)\",\"status\":\"\(statusEsc)\",\"detail\":\"\(detailEsc)\",\"tokensUsed\":\(s.tokensUsed)}"
            }
            Self.sendHTTPJSON(connection: connection, status: "200 OK", json: "{\"ok\":true,\"sessions\":[\(items.joined(separator: ","))]}")
            return
        }

        if request.method == "POST" && request.path == "/api/ui/state" {
            guard let dict = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any],
                  let mode = dict["mode"] as? String else {
                Self.sendHTTPJSON(connection: connection, status: "400 Bad Request", json: "{\"ok\":false,\"error\":\"invalid_json\"}")
                return
            }
            let tab = dict["tab"] as? String
            onUIControl?(mode, tab)
            Self.sendHTTPJSON(connection: connection, status: "200 OK", json: "{\"ok\":true,\"mode\":\"\(Self.jsonEscape(mode))\"}")
            return
        }

        if request.method == "POST" && request.path == "/api/agent/event" {
            guard let dict = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any] else {
                Self.sendHTTPJSON(connection: connection, status: "400 Bad Request", json: "{\"ok\":false,\"error\":\"invalid_json\"}")
                return
            }
            let agent = (dict["agent"] as? String) ?? "AI Agent"
            let session = (dict["session"] as? String) ?? "default"
            let status = (dict["status"] as? String) ?? "running"
            let detail = (dict["detail"] as? String) ?? "工作中..."
            let tokens = (dict["tokensUsed"] as? Int) ?? 0
            let id = "\(agent)::\(session)"
            let updated = AgentSession(id: id, agent: agent, session: session, status: status, detail: detail, tokensUsed: tokens)
            if let idx = hookSessions.firstIndex(where: { $0.id == id }) {
                hookSessions[idx] = updated
            } else {
                hookSessions.insert(updated, at: 0)
            }
            recomputeActiveSessions()
            Self.sendHTTPJSON(connection: connection, status: "200 OK", json: "{\"ok\":true,\"id\":\"\(Self.jsonEscape(id))\"}")
            return
        }

        if request.method == "POST" && request.path == "/api/agent/approval" {
            guard let dict = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any] else {
                Self.sendHTTPJSON(connection: connection, status: "400 Bad Request", json: "{\"ok\":false,\"error\":\"invalid_json\"}")
                return
            }
            let id = (dict["id"] as? String).flatMap(UUID.init(uuidString:)) ?? UUID()
            let agent = (dict["agent"] as? String) ?? "Claude Code"
            let tool = (dict["tool"] as? String) ?? "Bash"
            let command = (dict["command"] as? String) ?? "echo ok"
            let cwd = (dict["cwd"] as? String) ?? "~"
            let shouldWait = (dict["wait"] as? Bool) ?? false

            let req = AgentApprovalRequest(id: id, agent: agent, tool: tool, command: command, cwd: cwd)
            decisionsByID[id] = .pending
            pendingApprovals.insert(req, at: 0)
            onApprovalRequested?(req)

            if shouldWait {
                let timeout = DispatchWorkItem { [weak self] in
                    Task { @MainActor in
                        guard let self, let waiter = self.waiters.removeValue(forKey: id) else { return }
                        if !waiter.resolved {
                            waiter.resolved = true
                            Self.sendHTTPJSON(
                                connection: waiter.connection,
                                status: "200 OK",
                                json: "{\"id\":\"\(id.uuidString)\",\"decision\":\"timeout\"}"
                            )
                        }
                    }
                }
                waiters[id] = PendingWaiter(connection: connection, timeoutItem: timeout)
                serverQueue.asyncAfter(deadline: .now() + 120, execute: timeout)
            } else {
                Self.sendHTTPJSON(
                    connection: connection,
                    status: "202 Accepted",
                    json: "{\"ok\":true,\"id\":\"\(id.uuidString)\",\"decision\":\"pending\"}"
                )
            }
            return
        }

        if request.path.hasPrefix("/api/agent/approval/") {
            let suffix = String(request.path.dropFirst("/api/agent/approval/".count))
            if request.method == "POST" && suffix.hasSuffix("/decide") {
                let idStr = String(suffix.dropLast("/decide".count))
                guard let id = UUID(uuidString: idStr),
                      let dict = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any] else {
                    Self.sendHTTPJSON(connection: connection, status: "400 Bad Request", json: "{\"ok\":false}")
                    return
                }
                let decisionStr = (dict["decision"] as? String)?.lowercased() ?? "denied"
                let approved = decisionStr == "approved" || decisionStr == "approve"
                decideApproval(id: id, approved: approved)
                Self.sendHTTPJSON(
                    connection: connection,
                    status: "200 OK",
                    json: "{\"ok\":true,\"id\":\"\(id.uuidString)\",\"decision\":\"\(approved ? "approved" : "denied")\"}"
                )
                return
            } else if request.method == "GET", let id = UUID(uuidString: suffix) {
                let dec = decisionsByID[id]?.rawValue ?? "not_found"
                Self.sendHTTPJSON(connection: connection, status: "200 OK", json: "{\"id\":\"\(id.uuidString)\",\"decision\":\"\(dec)\"}")
                return
            }
        }

        if request.method == "POST" && request.path == "/api/agent/usage" {
            guard let dict = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any] else {
                Self.sendHTTPJSON(connection: connection, status: "400 Bad Request", json: "{\"ok\":false}")
                return
            }
            let name = (dict["provider"] as? String) ?? "Claude Code"
            let sessionPct = (dict["sessionPercent"] as? Double) ?? 0
            let weeklyPct = (dict["weeklyPercent"] as? Double) ?? 0
            let reset = (dict["resetLabel"] as? String) ?? "刚刚更新"
            let id = name.lowercased().replacingOccurrences(of: " ", with: "-")
            if let idx = usageProviders.firstIndex(where: { $0.id == id }) {
                usageProviders[idx].sessionPercent = sessionPct
                usageProviders[idx].weeklyPercent = weeklyPct
                usageProviders[idx].resetLabel = reset
            } else {
                usageProviders.append(AIUsageProvider(
                    id: id,
                    name: name,
                    sessionPercent: sessionPct,
                    weeklyPercent: weeklyPct,
                    resetLabel: reset,
                    accentHex: "#38BDF8"
                ))
            }
            saveUsage()
            Self.sendHTTPJSON(connection: connection, status: "200 OK", json: "{\"ok\":true}")
            return
        }

        Self.sendHTTPJSON(connection: connection, status: "404 Not Found", json: "{\"ok\":false,\"error\":\"not_found\"}")
    }

    private func loadUsage() {
        guard let data = try? Data(contentsOf: usageFileURL),
              let decoded = try? JSONDecoder().decode([AIUsageProvider].self, from: data) else {
            usageProviders = []
            return
        }
        usageProviders = decoded
    }

    private func saveUsage() {
        if let data = try? JSONEncoder().encode(usageProviders) {
            try? data.write(to: usageFileURL, options: .atomic)
        }
    }

    private nonisolated static func sendHTTPJSON(connection: NWConnection, status: String, json: String) {
        let bodyData = Data(json.utf8)
        let header = [
            "HTTP/1.1 \(status)",
            "Content-Type: application/json; charset=utf-8",
            "Content-Length: \(bodyData.count)",
            "Connection: close",
            "",
            ""
        ].joined(separator: "\r\n")
        var responseData = Data(header.utf8)
        responseData.append(bodyData)
        connection.send(content: responseData, completion: .contentProcessed { _ in
            connection.cancel()
        })
    }

    private nonisolated static func jsonEscape(_ raw: String) -> String {
        raw
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: "\\n")
            .replacingOccurrences(of: "\r", with: "")
    }

    private static func demoSessions() -> [AgentSession] {
        [
            AgentSession(
                id: "demo-claude-1",
                agent: "Claude Code",
                session: "finch-ui",
                status: "running_tool",
                detail: "正在优化 Liquid Glass 触控弹性参数",
                tokensUsed: 48200
            ),
            AgentSession(
                id: "demo-codex-1",
                agent: "OpenAI Codex",
                session: "tests-audit",
                status: "thinking",
                detail: "校验 IslandGeometryResolver 边界用例",
                tokensUsed: 19400
            )
        ]
    }
}
