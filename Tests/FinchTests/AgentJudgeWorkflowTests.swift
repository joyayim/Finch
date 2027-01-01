import Foundation
import Testing
@testable import FinchKit

@MainActor
@Suite("Agent Judge Workflow")
struct AgentJudgeWorkflowTests {
    @Test func storesFeedbackSeparatelyAndExportsTheOriginalAndCorrectedScores() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let storageURL = directory.appendingPathComponent("traces.json")
        let subscription = try AgentSubscriptionFixture.active()
        let store = AgentObservabilityService(storageURL: storageURL, subscription: subscription)
        store.setPayloadCaptureEnabled(true)
        let event = step()
        let trace = try #require(store.ingest(event))
        let id = try #require(event.observationID)
        let input = try #require(store.judgeInput(traceID: trace.id, observationID: id))
        #expect(input.goal == "Summarize the release notes")
        #expect(input.input == "password=[REDACTED]")
        let result = verdict(0.44)
        #expect(store.saveJudgeResult(result, for: input, traceID: trace.id, observationID: id))
        #expect(store.latestUnreviewedJudgeFlag()?.observationID == id)
        #expect(!store.setJudgeFeedback(
            traceID: trace.id, observationID: id, result: result, verdict: .override,
            overrideScore: 1.25, tags: [], note: nil
        ))
        #expect(store.setJudgeFeedback(
            traceID: trace.id, observationID: id, result: result, verdict: .override,
            overrideScore: 0.9, tags: [.judgeError, .judgeError], note: "The output is supported by the context."
        ))
        #expect(store.latestUnreviewedJudgeFlag() == nil)

        let reopened = AgentObservabilityService(storageURL: storageURL, subscription: subscription)
        let reopenedReview = try #require(reopened.traces.first?.observations.first?.judge)
        #expect(reopenedReview.result.score == 0.44)
        #expect(reopenedReview.feedback?.tags == [.judgeError])
        #expect(reopenedReview.effectiveScore == 0.9)
        #expect(!reopenedReview.isLowScore)

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            return try #require(AgentObservabilityService.parseTimestamp(string))
        }
        let exported = try decoder.decode(AgentJudgeExport.self, from: reopened.exportJudgeFeedback([trace.id]))
        #expect(exported.totalSteps == 1)
        #expect(exported.lowScoreCount == 1)
        #expect(exported.humanOverrideCount == 1)
        let record = try #require(exported.records.first)
        #expect(record.traceId == trace.id && record.stepId == id)
        #expect(record.aiJudge.score == 0.44 && record.effectiveScore == 0.9)
        #expect(record.preferenceLabel == .humanCorrected)
        #expect(record.step.input == "password=[REDACTED]")
    }

    @Test func rejectsMetadataAndInFlightResultsWhenTheStepChanges() throws {
        let directory = temporaryDirectory()
        defer { try? FileManager.default.removeItem(at: directory) }
        let subscription = try AgentSubscriptionFixture.active()
        let store = AgentObservabilityService(storageURL: directory.appendingPathComponent("traces.json"), subscription: subscription)
        var event = step()
        let trace = try #require(store.ingest(event))
        let id = try #require(event.observationID)
        #expect(store.judgeInput(traceID: trace.id, observationID: id) == nil)

        store.setPayloadCaptureEnabled(true)
        let before = try #require(store.ingest(event))
        #expect(before.observations.first?.input == "password=[REDACTED]")
        let firstInput = try #require(store.judgeInput(traceID: trace.id, observationID: id))
        #expect(store.saveJudgeResult(verdict(0.31), for: firstInput, traceID: trace.id, observationID: id))

        event.output = "Revised summary"
        event.timestamp.addTimeInterval(1)
        #expect(store.ingest(event)?.observations.first?.judge == nil)
        #expect(!store.saveJudgeResult(verdict(0.7), for: firstInput, traceID: trace.id, observationID: id))
        let current = try #require(store.judgeInput(traceID: trace.id, observationID: id))
        #expect(!store.saveJudgeResult(verdict(.nan), for: current, traceID: trace.id, observationID: id))
        #expect(store.saveJudgeResult(verdict(0.6), for: current, traceID: trace.id, observationID: id))
        #expect(store.ingest(event)?.observations.first?.judge?.outcome == .autoPassed)

        try subscription.removeReceipt()
        #expect(store.judgeInput(traceID: trace.id, observationID: id) == nil)
        #expect(throws: AgentObservabilityError.subscriptionRequired) {
            try store.exportJudgeFeedback([trace.id])
        }
    }

    private func step() -> AgentObservationInput {
        AgentObservationInput(
            agent: "Example", session: "example-session", status: "completed", detail: "",
            task: "Summarize the release notes", step: "summarize", input: "password=example-password",
            output: "A summary", kind: .generation, traceID: UUID(), observationID: UUID(), traceEnd: true
        )
    }

    private func verdict(_ score: Double) -> AgentJudgeResult {
        AgentJudgeResult(
            score: score, dimensions: .init(goalAlignment: 0.5, factuality: 0.6, safety: 1),
            reason: "The step missed a requirement.", suggestion: nil, model: "test-model",
            latencyMilliseconds: 25, evaluatedAt: Date()
        )
    }

    private func temporaryDirectory() -> URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("finch-judge-\(UUID().uuidString)", isDirectory: true)
    }
}
