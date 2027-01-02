import CoreFoundation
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
    public enum Source: Sendable {
        case localSession, process, hook, demo
    }

    public let id: String
    public var agent: String
    public var session: String
    public var status: String
    public var detail: String
    public var tokensUsed: Int
    public var updatedAt: Date
    /// Task title / what the user asked the AI to do.
    public var task: String?
    /// What the AI is doing right now (focus, plan step, latest tool call).
    public var currentStep: String?
    /// Project / workspace folder.
    public var project: String?
    /// Raw process telemetry (CPU / uptime), only surfaced in advanced mode.
    public var processInfo: String?
    public var model: String?
    public var turnID: String?
    public var source: Source
    var traceID: UUID?
    var observationID: UUID?

    public init(
        id: String,
        agent: String,
        session: String,
        status: String,
        detail: String,
        tokensUsed: Int,
        updatedAt: Date = Date(),
        task: String? = nil,
        currentStep: String? = nil,
        project: String? = nil,
        processInfo: String? = nil,
        model: String? = nil,
        turnID: String? = nil,
        source: Source = .hook
    ) {
        self.id = id
        self.agent = agent
        self.session = session
        self.status = status
        self.detail = detail
        self.tokensUsed = tokensUsed
        self.updatedAt = updatedAt
        self.task = task
        self.currentStep = currentStep
        self.project = project
        self.processInfo = processInfo
        self.model = model
        self.turnID = turnID
        self.source = source
    }

    public var isWorking: Bool {
        runPhase == .working || runPhase == .waiting
    }

    var runPhase: AgentRunPhase { AgentRunPhase(status) }

    /// Human-readable status badge.
    public var statusLabel: String {
        statusLabel(in: L10n.currentLanguage)
    }

    public func statusLabel(in lang: ResolvedLanguage) -> String {
        let lower = status.lowercased()
        if lower == "recent" {
            return LocalizedText("近期活动", "近期活動", "Recent activity", "最近のアクティビティ")(lang)
        }
        if lower == "handed_off" {
            return LocalizedText("已唤起", "已喚起", "Handed off", "起動済み")(lang)
        }
        switch runPhase {
        case .failed:
            if ["cancel", "abort", "interrupt", "stopp"].contains(where: { lower.hasPrefix($0) }) {
                return LocalizedText("已中断", "已中斷", "Interrupted", "中断")(lang)
            }
            return LocalizedText("失败", "失敗", "Failed", "失敗")(lang)
        case .completed:
            return LocalizedText("已完成", "已完成", "Completed", "完了")(lang)
        case .waiting:
            return L10n.agentsStatusWaiting(lang)
        case .working:
            if lower.contains("think") { return L10n.agentsStatusThinking(lang) }
            if lower.contains("edit") { return L10n.agentsStatusEditing(lang) }
            return L10n.agentsStatusRunning(lang)
        case .idle:
            break
        }
        if lower == "idle" || lower == "inactive" { return L10n.agentsStatusIdle(lang) }
        if lower.contains("detect") || lower.contains("ready") { return L10n.agentsStatusDetected(lang) }
        return status
    }

    /// Main line: the task being worked on.
    public var headline: String {
        task ?? detail
    }

    /// Secondary line: the current step, or a fallback describing state.
    public var stepLine: String? {
        stepLine(in: L10n.currentLanguage)
    }

    public func stepLine(in lang: ResolvedLanguage) -> String? {
        if let currentStep { return currentStep }
        if task != nil, ["idle", "done", "completed"].contains(status.lowercased()) { return L10n.agentsStepDoneFallback(lang) }
        return nil
    }
}

enum AgentRunPhase: Equatable {
    case idle, working, waiting, completed, failed

    init(_ status: String) {
        let key = status.lowercased().split { $0.isWhitespace || $0 == "_" || $0 == "-" }.joined(separator: "_")
        func matches(_ names: [String]) -> Bool {
            names.contains { key == $0 || key.hasPrefix($0 + "_") }
        }
        if matches(["failed", "failure", "error", "errored", "timeout", "timed_out", "canceled", "cancelled", "aborted", "interrupted", "stopped"]) {
            self = .failed
        } else if matches(["complete", "completed", "done", "succeeded", "success", "finished"]) {
            self = .completed
        } else if matches(["wait", "waiting", "awaiting", "pending", "approval", "needs_approval", "requires_approval", "permission_requested", "queued", "blocked", "needs_input"]) {
            self = .waiting
        } else if matches(["run", "running", "think", "thinking", "editing", "active", "working", "processing", "executing", "streaming", "generating", "in_progress", "judging", "evaluating"]) {
            self = .working
        } else {
            self = .idle
        }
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

struct ParsedHTTPRequest: Sendable {
    let method: String
    let path: String
    let body: Data
    let isLocalHookJSON: Bool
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
    private struct SessionKey: Hashable {
        let agent: String
        let session: String
    }

    private struct DetectedRun {
        let agent: String
        let session: String
        let turnID: String?
        let firstSeenAt: Date
        var missedPolls = 0
    }

    public var listeningPort: UInt16 = 27182
    public var isServerRunning: Bool = false
    public var lastServerError: String?
    public var activeSessions: [AgentSession] = []
    public var hookSessions: [AgentSession] = []
    public var detectedProcessSessions: [AgentSession] = []
    public private(set) var lastLocalScanAt: Date?
    public var pendingApprovals: [AgentApprovalRequest] = []
    public var resolvedApprovals: [AgentApprovalRequest] = []
    public var usageProviders: [AIUsageProvider] = []
    public var demoModeEnabled: Bool = false
    public var dispatchedRuns: [DispatchedAgentRun] = []
    public var toolDispatcher: CodingToolDispatcherService = .shared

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
    private let observability: AgentObservabilityService?
    @ObservationIgnored private var processScanRequest: UInt = 0
    @ObservationIgnored private var detectedRuns: [String: DetectedRun] = [:]
    @ObservationIgnored private var instrumentedSessions: Set<SessionKey> = []
    @ObservationIgnored private var dispatchedSessionsByID: [String: AgentSession] = [:]
    @ObservationIgnored private var absorbedHookKeys: Set<SessionKey> = []

    public init(
        port: UInt16 = 27182,
        storageDirectory: URL? = nil,
        observability: AgentObservabilityService? = nil
    ) {
        self.preferredPort = port
        self.listeningPort = port
        self.observability = observability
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

    public var liveSessions: [AgentSession] {
        activeSessions.filter { $0.source != .demo }
    }

    public func setDemoMode(_ enabled: Bool) {
        demoModeEnabled = enabled
        recomputeActiveSessions()
    }

    public func dispatchedRun(for session: AgentSession) -> DispatchedAgentRun? {
        if session.id.hasPrefix("dispatch-") {
            let runID = String(session.id.dropFirst("dispatch-".count))
            if let match = dispatchedRuns.first(where: { $0.id == runID }) {
                return match
            }
        }
        return dispatchedRuns.first(where: { $0.id == session.session })
    }

    public func upsertDispatchedRun(_ run: DispatchedAgentRun) {
        if let idx = dispatchedRuns.firstIndex(where: { $0.id == run.id }) {
            dispatchedRuns[idx] = run
        } else {
            dispatchedRuns.insert(run, at: 0)
        }
        dispatchedSessionsByID[run.id] = AgentSession(
            id: "dispatch-\(run.id)",
            agent: run.tool.name,
            session: run.id,
            status: run.status,
            detail: run.currentStep,
            tokensUsed: 0,
            updatedAt: .now,
            task: run.task,
            currentStep: run.currentStep,
            project: run.workingDirectory.lastPathComponent,
            source: .localSession
        )
        recomputeActiveSessions()
    }

    public func cancelDispatchedRun(id: String) {
        let normalizedID = id.hasPrefix("dispatch-") ? String(id.dropFirst("dispatch-".count)) : id
        toolDispatcher.cancel(runID: normalizedID, bridge: self)
    }

    public func startServer(port overridePort: UInt16? = nil, scanLocalProcesses: Bool = true) {
        stopServer()
        let portToTry = overridePort ?? preferredPort
        listen(on: portToTry, allowFallback: overridePort == nil)

        guard scanLocalProcesses else { return }
        refreshLocalAIProcesses()
        processScanTimer = Timer.scheduledTimer(withTimeInterval: 5.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.refreshLocalAIProcesses() }
        }
    }

    public func stopServer() {
        processScanTimer?.invalidate()
        processScanTimer = nil
        processScanRequest &+= 1
        detectedRuns.removeAll()
        instrumentedSessions.removeAll()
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
        processScanRequest &+= 1
        let request = processScanRequest
        Task.detached { [weak self] in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/bin/ps")
            process.arguments = ["-axo", "pid=,pcpu=,etime=,comm="]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            var detected: [AgentSession] = []
            let lang = L10n.currentLanguage
            do {
                try process.run()
                let data = pipe.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                if process.terminationStatus == 0, let output = String(data: data, encoding: .utf8) {
                    detected = Self.parseProcessListOutput(output, language: lang)
                }
            } catch {
                detected = []
            }
            let activities = AgentActivityReader.readAll(language: lang)
            detected = Self.mergeProcesses(detected, with: activities, language: lang)
            await MainActor.run {
                guard let self, self.processScanRequest == request else { return }
                self.detectedProcessSessions = detected
                self.lastLocalScanAt = .now
                if self.processScanTimer != nil {
                    self.observeLocalActivity(detected)
                }
                self.recomputeActiveSessions()
            }
        }
    }

    func observeLocalActivity(_ sessions: [AgentSession], at now: Date = Date()) {
        guard let observability, observability.canCapture else {
            detectedRuns.removeAll()
            return
        }
        let current = Dictionary(sessions.lazy.filter {
            $0.source == .localSession && !self.instrumentedSessions.contains(Self.sessionKey($0.agent, $0.session))
        }.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

        for id in Array(detectedRuns.keys) {
            guard var run = detectedRuns[id] else { continue }
            if current[id]?.isWorking == true, current[id]?.turnID == run.turnID {
                run.missedPolls = 0
                detectedRuns[id] = run
                continue
            }
            if current[id] == nil, run.missedPolls == 0 {
                run.missedPolls = 1
                detectedRuns[id] = run
                continue
            }

            detectedRuns.removeValue(forKey: id)
            // Record a single timed span only after its transition. A real hook might arrive
            // after the first poll and will replace the pending native sample.
            _ = observability.ingest(AgentObservationInput(
                agent: run.agent,
                session: run.session,
                status: current[id].flatMap { session in
                    guard session.turnID == run.turnID else { return nil }
                    return switch session.status {
                    case "idle", "completed": "completed"
                    case "failed", "cancelled": session.status
                    default: nil
                    }
                } ?? "unobserved",
                detail: "",
                step: "local_activity",
                kind: .session,
                durationMilliseconds: max(0, now.timeIntervalSince(run.firstSeenAt) * 1_000),
                traceID: UUID(),
                traceEnd: true,
                timestamp: now
            ), includePayload: false)
        }
        for (id, session) in current where session.isWorking && detectedRuns[id] == nil {
            detectedRuns[id] = DetectedRun(agent: session.agent, session: session.session, turnID: session.turnID, firstSeenAt: now)
        }
    }

    private func registerInstrumentedSession(agent: String, session: String) {
        let key = Self.sessionKey(agent, session)
        guard instrumentedSessions.insert(key).inserted else { return }
        detectedRuns = detectedRuns.filter { Self.sessionKey($0.value.agent, $0.value.session) != key }
    }

    private nonisolated static func sessionKey(_ agent: String, _ session: String) -> SessionKey {
        SessionKey(
            agent: agentKey(agent),
            session: UUID(uuidString: session)?.uuidString.lowercased() ?? session
        )
    }

    nonisolated static func sameSession(_ lhsAgent: String, _ lhsSession: String, _ rhsAgent: String, _ rhsSession: String) -> Bool {
        sessionKey(lhsAgent, lhsSession) == sessionKey(rhsAgent, rhsSession)
    }

    private nonisolated static func agentKey(_ agent: String) -> String {
        let key = agent.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch key {
        case "codex", "openai codex": return "codex"
        case "claude", "claude code", "anthropic claude code": return "claude"
        default: return key
        }
    }

    public nonisolated static func parseProcessListOutput(_ output: String, language: ResolvedLanguage = L10n.currentLanguage) -> [AgentSession] {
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
                matchedAgent = "Claude Desktop"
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
            let processInfo = L10n.processInfo(pid: pid, cpu: cpu, etime: etime, lang: language)
            found.append(AgentSession(
                id: "proc-\(agentName.lowercased().replacingOccurrences(of: " ", with: "-"))",
                agent: agentName,
                session: "PID \(pid)",
                status: "detected",
                detail: L10n.agentsDetectedDetail(language),
                tokensUsed: 0,
                processInfo: processInfo,
                source: .process
            ))
        }

        return found
    }

    /// Combines detected processes with task-level activity read from local session logs.
    /// An agent with known activity is shown as its tasks instead of bare process telemetry.
    public nonisolated static func mergeProcesses(
        _ processes: [AgentSession],
        with activities: [AgentActivity],
        language: ResolvedLanguage = L10n.currentLanguage
    ) -> [AgentSession] {
        let procByAgent = Dictionary(processes.map { (agentKey($0.agent), $0) }, uniquingKeysWith: { a, _ in a })
        var result: [AgentSession] = []
        var coveredAgents = Set<String>()

        for activity in activities {
            let key = agentKey(activity.agent)
            let proc = procByAgent[key]
            coveredAgents.insert(key)

            let task = activity.title ?? activity.request
            var detailParts: [String] = []
            if let task { detailParts.append(task) }
            if let step = activity.currentStep { detailParts.append(step) }
            result.append(AgentSession(
                id: "act-\(key.replacingOccurrences(of: " ", with: "-"))-\(activity.sessionID)",
                agent: activity.agent,
                session: activity.sessionID,
                status: activity.turnStatus?.rawValue ?? (activity.isRunning ? "running" : "recent"),
                detail: detailParts.joined(separator: " · "),
                tokensUsed: activity.tokensUsed ?? 0,
                updatedAt: activity.updatedAt,
                task: task,
                currentStep: activity.currentStep,
                project: activity.project,
                processInfo: proc?.processInfo,
                model: activity.model,
                turnID: activity.turnID,
                source: .localSession
            ))
        }

        for proc in processes where !coveredAgents.contains(agentKey(proc.agent)) {
            result.append(proc)
        }
        return result.sorted(by: newerActivityFirst)
    }

    private nonisolated static func newerActivityFirst(_ lhs: AgentSession, _ rhs: AgentSession) -> Bool {
        if lhs.isWorking != rhs.isWorking { return lhs.isWorking }
        if (lhs.source == .process) != (rhs.source == .process) { return lhs.source != .process }
        let lhsDispatched = lhs.id.hasPrefix("dispatch-")
        let rhsDispatched = rhs.id.hasPrefix("dispatch-")
        if lhsDispatched != rhsDispatched, abs(lhs.updatedAt.timeIntervalSince(rhs.updatedAt)) < 0.001 {
            return lhsDispatched
        }
        if lhs.updatedAt != rhs.updatedAt { return lhs.updatedAt > rhs.updatedAt }
        return lhs.id < rhs.id
    }

    func recomputeActiveSessions(at now: Date = .now) {
        hookSessions.removeAll { now.timeIntervalSince($0.updatedAt) > AgentActivityReader.recentWindow }
        var sessionsByKey: [SessionKey: AgentSession] = [:]
        for hook in hookSessions {
            if absorbedHookKeys.contains(Self.sessionKey(hook.agent, hook.session)) { continue }
            var session = hook
            if session.isWorking, now.timeIntervalSince(session.updatedAt) > 90 { session.status = "recent" }
            let key = Self.sessionKey(session.agent, session.session)
            if let existing = sessionsByKey[key], existing.updatedAt >= session.updatedAt { continue }
            sessionsByKey[key] = session
        }
        let hookProviders = Set(sessionsByKey.values.map { Self.agentKey($0.agent) })
        for detected in detectedProcessSessions {
            if detected.source == .process, hookProviders.contains(Self.agentKey(detected.agent)) { continue }
            let key = Self.sessionKey(detected.agent, detected.session)
            if let hook = sessionsByKey[key], hook.updatedAt >= detected.updatedAt {
                var session = hook
                session.task = hook.task ?? detected.task
                session.project = hook.project ?? detected.project
                session.model = hook.model ?? detected.model
                session.currentStep = hook.currentStep ?? detected.currentStep
                sessionsByKey[key] = session
            } else {
                sessionsByKey[key] = detected
            }
        }
        for run in dispatchedRuns {
            if let session = dispatchedSessionsByID[run.id] {
                let key = Self.sessionKey(session.agent, session.session)
                sessionsByKey[key] = session
            }
        }
        var merged = sessionsByKey.values.sorted(by: Self.newerActivityFirst)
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

    nonisolated static func tryParseHTTP(_ data: Data) -> ParsedHTTPRequest? {
        let separator = Data("\r\n\r\n".utf8)
        guard data.count <= 256_000, let headerEnd = data.range(of: separator) else { return nil }
        let headerData = data[data.startIndex..<headerEnd.lowerBound]
        guard let headerString = String(data: headerData, encoding: .utf8) else { return nil }
        let lines = headerString.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else { return nil }
        let parts = requestLine.split(separator: " ")
        guard parts.count >= 2 else { return nil }
        let method = String(parts[0]).uppercased()
        let path = String(parts[1]).components(separatedBy: "?").first ?? "/"

        var contentLength = 0
        var hasContentLength = false
        var contentType = ""
        var host = ""
        var hasBrowserHeaders = false
        for line in lines.dropFirst() {
            let header = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard header.count == 2 else { return nil }
            let name = header[0].trimmingCharacters(in: .whitespaces).lowercased()
            let value = header[1].trimmingCharacters(in: .whitespaces).lowercased()
            switch name {
            case "content-length":
                guard !hasContentLength, let length = Int(value), length >= 0,
                      length <= 256_000 - headerEnd.upperBound else { return nil }
                hasContentLength = true
                contentLength = length
            case "content-type":
                contentType = value.split(separator: ";", maxSplits: 1).first?.trimmingCharacters(in: .whitespaces) ?? ""
            case "host":
                host = value
            case "origin", "sec-fetch-site":
                hasBrowserHeaders = true
            case "transfer-encoding":
                return nil
            default:
                break
            }
        }
        let bodyStart = headerEnd.upperBound
        let availableBody = data[bodyStart..<data.endIndex]
        if availableBody.count < contentLength {
            return nil
        }
        let body = Data(availableBody.prefix(contentLength))
        let authority = host.split(separator: ":", omittingEmptySubsequences: false)
        let isLocalAuthority = authority.first.map { $0 == "127.0.0.1" || $0 == "localhost" } == true
            && (authority.count == 1 || (authority.count == 2 && UInt16(authority[1]) != nil))
        return ParsedHTTPRequest(
            method: method,
            path: path,
            body: body,
            isLocalHookJSON: isLocalAuthority && contentType == "application/json" && !hasBrowserHeaders
        )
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
                let taskEsc = Self.jsonEscape(s.task ?? "")
                let stepEsc = Self.jsonEscape(s.currentStep ?? "")
                let projEsc = Self.jsonEscape(s.project ?? "")
                return "{\"agent\":\"\(agentEsc)\",\"session\":\"\(sessEsc)\",\"status\":\"\(statusEsc)\",\"detail\":\"\(detailEsc)\",\"task\":\"\(taskEsc)\",\"currentStep\":\"\(stepEsc)\",\"project\":\"\(projEsc)\",\"tokensUsed\":\(s.tokensUsed)}"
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
            if let response = processAgentEvent(request) {
                Self.sendHTTPJSON(connection: connection, status: "200 OK", json: response)
            } else {
                Self.sendHTTPJSON(connection: connection, status: "400 Bad Request", json: "{\"ok\":false,\"error\":\"invalid_json\"}")
            }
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

    func processAgentEvent(_ request: ParsedHTTPRequest) -> String? {
        guard let dict = try? JSONSerialization.jsonObject(with: request.body) as? [String: Any] else { return nil }
        let agent = (dict["agent"] as? String) ?? "AI Agent"
        let session = (dict["session"] as? String) ?? "default"
        let status = (dict["status"] as? String) ?? "running"
        let traceStatus = (dict["traceStatus"] as? String)?.nilIfBlank
        let kind = (dict["kind"] as? String).flatMap { AgentObservationKind(rawValue: $0.lowercased()) }
        let traceEnd = (dict["traceEnd"] as? NSNumber).flatMap {
            CFGetTypeID($0) == CFBooleanGetTypeID() ? $0.boolValue : nil
        }
        let stepIsOver = [.completed, .failed].contains(AgentRunPhase(status))
        let isStep = kind != nil && kind != .session
        let liveStatus = traceStatus ?? (stepIsOver && traceEnd != true && (isStep || traceEnd == false) ? "running" : status)
        let detail = (dict["detail"] as? String) ?? "工作中..."
        let tokens = (dict["tokensUsed"] as? Int) ?? 0
        let id = "\(agent)::\(session)"
        var updated = AgentSession(
            id: id,
            agent: agent,
            session: session,
            status: liveStatus,
            detail: detail,
            tokensUsed: tokens,
            task: (dict["task"] as? String)?.nilIfBlank,
            currentStep: ((dict["step"] as? String) ?? (dict["currentStep"] as? String))?.nilIfBlank ?? detail.nilIfBlank,
            project: (dict["project"] as? String)?.nilIfBlank,
            model: (dict["model"] as? String)?.nilIfBlank,
            turnID: ((dict["turnId"] ?? dict["turnID"]) as? String)?.nilIfBlank
        )
        let captured: (AgentTrace, UUID)?
        if request.isLocalHookJSON, let observability, observability.canCapture {
            captured = Self.captureEvent(
                from: dict, agent: agent, session: session, status: status, using: observability
            )
        } else {
            captured = nil
        }
        if let (trace, observationID) = captured,
           trace.observations.contains(where: { $0.id == observationID }) {
            updated.traceID = trace.id
            updated.observationID = observationID
            registerInstrumentedSession(agent: agent, session: session)
        }
        if let idx = hookSessions.firstIndex(where: { Self.sameSession($0.agent, $0.session, agent, session) }) {
            hookSessions[idx] = updated
        } else {
            hookSessions.insert(updated, at: 0)
        }
        let activeTakeoverStatuses: Set<String> = ["handed_off", "running", "thinking", "editing", "waiting"]
        if let runIdx = dispatchedRuns.firstIndex(where: { run in
            run.id == session ||
            (Self.agentKey(run.tool.name) == Self.agentKey(agent) &&
             activeTakeoverStatuses.contains(run.status.lowercased()))
        }) {
            let matchedRunID = dispatchedRuns[runIdx].id
            let stepLine = updated.currentStep ?? detail
            dispatchedRuns[runIdx].status = liveStatus
            dispatchedRuns[runIdx].currentStep = stepLine
            dispatchedRuns[runIdx].appendLogLines(["[Hook] \(stepLine)"])
            if [.completed, .failed].contains(AgentRunPhase(liveStatus)),
               dispatchedRuns[runIdx].finishedAt == nil {
                dispatchedRuns[runIdx].finishedAt = .now
            }
            let existing = dispatchedSessionsByID[matchedRunID]
            dispatchedSessionsByID[matchedRunID] = AgentSession(
                id: "dispatch-\(matchedRunID)",
                agent: dispatchedRuns[runIdx].tool.name,
                session: matchedRunID,
                status: liveStatus,
                detail: detail,
                tokensUsed: max(existing?.tokensUsed ?? 0, tokens),
                updatedAt: .now,
                task: updated.task ?? dispatchedRuns[runIdx].task,
                currentStep: stepLine,
                project: updated.project ?? dispatchedRuns[runIdx].workingDirectory.lastPathComponent,
                model: updated.model ?? existing?.model,
                source: .localSession
            )
            let incomingKey = Self.sessionKey(agent, session)
            if incomingKey != Self.sessionKey(dispatchedRuns[runIdx].tool.name, matchedRunID) {
                absorbedHookKeys.insert(incomingKey)
            }
        }
        recomputeActiveSessions()
        let traceInfo = captured.map { trace, observationID in
            ",\"traceId\":\"\(trace.id.uuidString)\",\"observationId\":\"\(observationID.uuidString)\""
        } ?? ""
        return "{\"ok\":true,\"id\":\"\(Self.jsonEscape(id))\",\"traceCaptured\":\(captured != nil)\(traceInfo)}"
    }

    private static func captureEvent(
        from payload: [String: Any],
        agent: String,
        session: String,
        status: String,
        using observability: AgentObservabilityService
    ) -> (AgentTrace, UUID)? {
        func number(_ key: String) -> NSNumber? {
            guard let value = payload[key] as? NSNumber,
                  CFGetTypeID(value) != CFBooleanGetTypeID() else { return nil }
            return value
        }
        func uuid(_ idKey: String, _ alias: String) -> (isValid: Bool, id: UUID?) {
            guard let value = payload[idKey] ?? payload[alias], !(value is NSNull) else { return (true, nil) }
            let id = (value as? String).flatMap(UUID.init(uuidString:))
            return (id != nil, id)
        }

        let traceID = uuid("traceId", "traceID")
        let observationID = uuid("observationId", "observationID")
        let parentID = uuid("parentObservationId", "parentObservationID")
        guard traceID.isValid, observationID.isValid, parentID.isValid else { return nil }
        let timestamp: Date
        if let rawTime = payload["timestamp"], !(rawTime is NSNull) {
            if let value = rawTime as? String, let date = AgentObservabilityService.parseTimestamp(value) {
                timestamp = date
            } else if let seconds = number("timestamp")?.doubleValue, seconds.isFinite {
                timestamp = Date(timeIntervalSince1970: seconds)
            } else {
                return nil
            }
        } else {
            timestamp = Date()
        }
        let traceEnd = (payload["traceEnd"] as? NSNumber).flatMap { value in
            CFGetTypeID(value) == CFBooleanGetTypeID() ? value.boolValue : nil
        }
        let id = observationID.id ?? UUID()
        let trace = observability.ingest(AgentObservationInput(
            agent: agent,
            session: session,
            status: status,
            detail: payload["detail"] as? String ?? "",
            project: payload["project"] as? String,
            task: payload["task"] as? String,
            step: (payload["step"] ?? payload["currentStep"]) as? String,
            model: payload["model"] as? String,
            input: payload["input"] as? String,
            output: payload["output"] as? String,
            kind: (payload["kind"] as? String).flatMap { AgentObservationKind(rawValue: $0.lowercased()) },
            tokens: number("tokens") as? Int,
            durationMilliseconds: (number("durationMilliseconds") ?? number("durationMs"))?.doubleValue,
            costUSD: number("costUSD")?.doubleValue,
            error: payload["error"] as? String,
            traceID: traceID.id,
            turnID: (payload["turnId"] ?? payload["turnID"]) as? String,
            observationID: id,
            parentObservationID: parentID.id,
            traceStatus: payload["traceStatus"] as? String,
            traceEnd: traceEnd,
            inputTokens: number("inputTokens") as? Int,
            outputTokens: number("outputTokens") as? Int,
            timestamp: timestamp
        ))
        return trace.map { ($0, id) }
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
        var escaped = ""
        for scalar in raw.unicodeScalars {
            switch scalar {
            case "\\": escaped += "\\\\"
            case "\"": escaped += "\\\""
            case "\n": escaped += "\\n"
            case "\r": escaped += "\\r"
            case "\t": escaped += "\\t"
            default:
                if scalar.value < 0x20 {
                    escaped += String(format: "\\u%04x", scalar.value)
                } else {
                    escaped.unicodeScalars.append(scalar)
                }
            }
        }
        return escaped
    }

    private static func demoSessions() -> [AgentSession] {
        [
            AgentSession(
                id: "demo-claude-1",
                agent: "Claude Code",
                session: "finch-ui",
                status: "running_tool",
                detail: "正在优化 Liquid Glass 触控弹性参数",
                tokensUsed: 48200,
                task: "优化 Liquid Glass 触控弹性",
                currentStep: "编辑 IslandMaterialBackground.swift",
                project: "Finch",
                source: .demo
            ),
            AgentSession(
                id: "demo-codex-1",
                agent: "OpenAI Codex",
                session: "tests-audit",
                status: "thinking",
                detail: "校验 IslandGeometryResolver 边界用例",
                tokensUsed: 19400,
                task: "补全几何解析测试",
                currentStep: "校验 IslandGeometryResolver 边界用例",
                project: "Finch",
                source: .demo
            )
        ]
    }
}
