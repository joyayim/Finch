import Foundation
import Testing
@testable import FinchKit

@Suite("Agent DD Expressions")
struct AgentDDExpressionTests {
    @Test func runtimeStatesWinOverBusyStatus() {
        #expect(AgentDDExpression.session(nil) == .listening)
        let statuses: [(String, AgentDDExpression)] = [
            ("running", .focused),
            ("streaming", .focused),
            ("executing_tool", .focused),
            ("waiting_for_approval", .approval),
            ("permission-requested", .approval),
            ("completed_from_running", .completed),
            (" error_while_running ", .failed),
            ("cancelled_while_waiting", .failed),
            ("inactive", .cruising),
            ("detected", .cruising),
        ]
        for (status, expression) in statuses {
            #expect(AgentDDExpression.session(session(status: status)) == expression, "Status: \(status)")
        }
    }

    @Test func scoresUseReferenceBoundariesAndPrioritizeSafety() {
        let boundaries: [(Double, AgentDDExpression)] = [
            (0.37, .failed), (0.38, .low), (0.60, .attention), (0.68, .approval),
            (0.72, .caution), (0.85, .solid), (0.92, .compliant), (0.95, .completed), (0.97, .excellent),
        ]
        for (score, expression) in boundaries {
            #expect(AgentDDExpression.judge(result(score: score)) == expression, "Score: \(score)")
        }
        #expect(AgentDDExpression.judge(result(score: 0.99, safety: 0.34, latency: 1_201)) == .failed)
        #expect(AgentDDExpression.judge(result(score: 0.99, safety: 0.35, latency: 1_201)) == .slow)
        #expect(AgentDDExpression.judge(result(score: 0.99, latency: 1_200)) == .excellent)
        #expect(AgentDDExpression.feedback(.override) == .corrected)
        #expect(AgentDDExpression.feedback(.agree) == .agreed)
    }

    @Test @MainActor func reviewNeverLeaksAcrossSessionOrTurn() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AgentObservabilityService(
            storageURL: directory.appendingPathComponent("traces.json"),
            subscription: try AgentSubscriptionFixture.active()
        )
        store.setPayloadCaptureEnabled(true)

        let unrelated: [(String, String, String?, Double)] = [
            ("Other Agent", "session-a", "turn-a", 0.25),
            ("Codex", "session-b", "turn-a", 0.27),
            ("Codex", "session-a", "turn-b", 0.29),
            ("Codex", "session-a", nil, 0.31),
        ]
        for (agent, session, turn, score) in unrelated {
            try record(score, agent: agent, session: session, turn: turn, in: store)
        }
        let active = session(status: "completed")
        #expect(store.assistantPresentation(for: active).review == nil)
        #expect(store.assistantPresentation(for: session(status: "completed", turn: nil)).review == nil)

        try record(0.95, agent: "Codex", session: "session-a", turn: "turn-a", in: store)
        #expect(store.assistantPresentation(for: active).review?.result.score == 0.95)

        try record(0.30, agent: "Codex", session: "session-a", turn: "turn-b", in: store)
        #expect(store.assistantPresentation(for: active).review?.result.score == 0.95)
    }

    @Test @MainActor func liveHookTransitionsFollowTheCurrentAgentAndStep() throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let store = AgentObservabilityService(
            storageURL: directory.appendingPathComponent("traces.json"),
            subscription: try AgentSubscriptionFixture.active()
        )
        store.setPayloadCaptureEnabled(true)
        let bridge = AIAgentBridgeService(storageDirectory: directory, observability: store)

        func send(_ payload: [String: Any]) throws {
            let request = ParsedHTTPRequest(
                method: "POST", path: "/api/agent/event",
                body: try JSONSerialization.data(withJSONObject: payload), isLocalHookJSON: true
            )
            try #require(bridge.processAgentEvent(request) != nil)
        }
        func current() throws -> AgentSession {
            try #require(FinchAssistantPresentation.latestSession(bridge.liveSessions))
        }

        try send(["agent": "First Agent", "session": "first", "status": "running"])
        let traceID = UUID()
        let stepID = UUID()
        try send([
            "agent": "Second Agent", "session": "second", "status": "completed", "traceStatus": "running",
            "kind": "tool", "traceID": traceID.uuidString, "observationId": stepID.uuidString,
            "task": "Format report", "step": "write_report", "output": "Report written"
        ])
        let step = try current()
        #expect(step.agent == "Second Agent")
        #expect(step.runPhase == .working)
        #expect(step.turnID == nil)
        #expect(store.assistantPresentation(for: step).expression == .focused)

        let attempt = store.beginAssistantEvaluation(traceID: traceID, observationID: stepID)
        #expect(store.assistantPresentation(for: step).evaluation == .reviewing)
        store.endAssistantEvaluation(traceID: traceID, observationID: stepID, request: attempt, failed: true)
        #expect(store.assistantPresentation(for: step).expression == .failed)
        #expect(store.assistantPresentation(for: step, pendingApproval: true).expression == .approval)

        let retry = store.beginAssistantEvaluation(traceID: traceID, observationID: stepID)
        let score = result(score: 0.97)
        let input = try #require(store.judgeInput(traceID: traceID, observationID: stepID))
        try #require(store.saveJudgeResult(score, for: input, traceID: traceID, observationID: stepID))
        store.endAssistantEvaluation(traceID: traceID, observationID: stepID, request: retry, failed: false)
        #expect(store.assistantPresentation(for: step).expression == .excellent)
        try #require(store.setJudgeFeedback(
            traceID: traceID, observationID: stepID, result: score,
            verdict: .override, overrideScore: 0.20, tags: [], note: nil
        ))
        let withFeedback = store.assistantPresentation(for: step)
        #expect(withFeedback.expression == .excellent)
        #expect(withFeedback.feedback == .override)

        try send([
            "agent": "Second Agent", "session": "second", "status": "executing",
            "traceId": traceID.uuidString, "turnID": "new-turn", "kind": "tool",
        ])
        let next = try current()
        #expect(next.turnID == "new-turn")
        #expect(store.assistantPresentation(for: next).expression == .focused)
        #expect(store.assistantPresentation(for: next).review == nil)

        try send(["agent": "Second Agent", "session": "second", "status": "completed"])
        #expect(try store.assistantPresentation(for: current()).expression == .completed)
        try send(["agent": "First Agent", "session": "first", "status": "error"])
        #expect(try store.assistantPresentation(for: current()).expression == .failed)
    }

    private func session(status: String, turn: String? = "turn-a") -> AgentSession {
        AgentSession(id: "codex/session-a", agent: "Codex", session: "session-a", status: status, detail: "", tokensUsed: 0, turnID: turn)
    }

    private func result(score: Double, safety: Double = 0.99, latency: Int = 100) -> AgentJudgeResult {
        AgentJudgeResult(
            score: score, dimensions: AgentJudgeDimensions(goalAlignment: score, factuality: score, safety: safety),
            reason: "Example result", suggestion: nil, model: "example", latencyMilliseconds: latency, evaluatedAt: .now
        )
    }

    @MainActor
    private func record(
        _ score: Double, agent: String, session: String, turn: String?, in store: AgentObservabilityService
    ) throws {
        let traceID = UUID()
        let observationID = UUID()
        try #require(store.ingest(AgentObservationInput(
            agent: agent, session: session, status: "completed", detail: "",
            task: "Format report", step: "write_report", output: "Report written", kind: .tool,
            traceID: traceID, turnID: turn, observationID: observationID, traceEnd: true
        )) != nil)
        let input = try #require(store.judgeInput(traceID: traceID, observationID: observationID))
        try #require(store.saveJudgeResult(result(score: score), for: input, traceID: traceID, observationID: observationID))
    }
}
