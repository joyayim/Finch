import Foundation
import Testing
@testable import FinchKit

@MainActor
@Suite("Agent Observability")
struct AgentObservabilityTests {
    private func storeURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("finch-observability-\(UUID().uuidString)", isDirectory: true)
            .appendingPathComponent("traces.json")
    }

    private func request(_ payload: [String: Any], extraHeader: String = "") throws -> ParsedHTTPRequest {
        let body = try JSONSerialization.data(withJSONObject: payload)
        var headers = [
            "POST /api/agent/event HTTP/1.1", "Host: 127.0.0.1:27182",
            "Content-Type: application/json; charset=utf-8", "Content-Length: \(body.count)"
        ]
        if !extraHeader.isEmpty { headers.append(extraHeader) }
        var request = Data((headers.joined(separator: "\r\n") + "\r\n\r\n").utf8)
        request.append(body)
        return try #require(AIAgentBridgeService.tryParseHTTP(request))
    }

    @Test func hookPermissionsAndProtocolKeepLiveEventsSeparateFromTracing() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let fixture = AgentSubscriptionFixture()
        let subscription = fixture.subscription()
        let store = AgentObservabilityService(storageURL: url, subscription: subscription)
        let bridge = AIAgentBridgeService(storageDirectory: url.deletingLastPathComponent(), observability: store)
        let id = UUID()
        let session = "example\tshort"
        let payload: [String: Any] = [
            "agent": "Codex", "session": session, "turnId": "turn-1", "traceId": id.uuidString,
            "status": "running", "kind": "session", "timestamp": "2026-12-29T18:23:50.000Z",
            "tokensUsed": 999
        ]
        let start = try request(payload)
        let freeBody = try #require(bridge.processAgentEvent(start))
        let freeDecoded = try #require(JSONSerialization.jsonObject(with: Data(freeBody.utf8)) as? [String: Any])
        #expect(freeDecoded["traceCaptured"] as? Bool == false)
        #expect(freeDecoded["id"] as? String == "Codex::\(session)")
        #expect(bridge.hookSessions.first?.tokensUsed == 999)
        #expect(store.traces.isEmpty)

        try subscription.importReceipt(fixture.receipt())
        let browser = try request(payload, extraHeader: "Origin: https://example.invalid")
        #expect(!browser.isLocalHookJSON)
        #expect(bridge.processAgentEvent(browser)?.contains(#""traceCaptured":false"#) == true)
        #expect(store.traces.isEmpty)

        #expect(start.isLocalHookJSON)
        let paidBody = try #require(bridge.processAgentEvent(start))
        let paidDecoded = try #require(JSONSerialization.jsonObject(with: Data(paidBody.utf8)) as? [String: Any])
        #expect(paidDecoded["traceCaptured"] as? Bool == true)
        #expect(paidDecoded["traceId"] as? String == id.uuidString)
        let rootID = try #require(paidDecoded["observationId"] as? String)
        store.setPayloadCaptureEnabled(true)
        let generation = try request([
            "agent": "Codex", "session": session, "turnId": "turn-1", "traceId": id.uuidString,
            "status": "done", "traceStatus": "completed", "kind": "generation", "traceEnd": true,
            "parentObservationId": rootID, "inputTokens": 8, "outputTokens": 3, "output": "test answer",
            "durationMs": 200, "timestamp": "2026-12-29T18:23:50.250Z"
        ])
        #expect(bridge.processAgentEvent(generation)?.contains(#""traceCaptured":true"#) == true)
        let trace = try #require(store.traces.first)
        #expect(store.traces.count == 1)
        #expect(trace.isComplete)
        #expect(trace.totalTokens == 11)
        #expect(trace.observations.last?.output == "test answer")
        #expect(trace.observations.last?.parentObservationID?.uuidString == rootID)
    }

    @Test func nativeDetectionOnlyPersistsCompletedMetadataAndYieldsToInstrumentedHooks() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = AgentObservabilityService(storageURL: url, subscription: try AgentSubscriptionFixture.active())
        store.setPayloadCaptureEnabled(true)
        let bridge = AIAgentBridgeService(storageDirectory: url.deletingLastPathComponent(), observability: store)
        let running = AgentSession(
            id: "act-openai-codex-12345", agent: "OpenAI Codex", session: "12345",
            status: "running", detail: "private tool detail", tokensUsed: 400,
            task: "private task", currentStep: "private step", project: "private project",
            source: .localSession
        )
        var idle = running
        idle.status = "idle"
        let timestamp = Date(timeIntervalSince1970: 1_800_200_000)

        bridge.observeLocalActivity([idle], at: timestamp)
        bridge.observeLocalActivity([running], at: timestamp)
        #expect(store.traces.isEmpty)
        bridge.observeLocalActivity([idle], at: timestamp.addingTimeInterval(5))
        let native = try #require(store.traces.first)
        #expect(native.isComplete && native.durationMilliseconds == 5_000)
        #expect(native.observations.first?.name == "local_activity")
        #expect(native.observations.first?.output == nil && native.task == nil && native.project == nil)
        #expect(native.totalTokens == 0)

        let parallel = AgentSession(
            id: "act-openai-codex-other", agent: "OpenAI Codex", session: "other",
            status: "running", detail: "", tokensUsed: 0, source: .localSession
        )
        var parallelIdle = parallel
        parallelIdle.status = "completed"
        bridge.observeLocalActivity([running, parallel], at: timestamp.addingTimeInterval(6))
        let hook = try request(["agent": "Codex", "session": "12345", "status": "done"])
        #expect(bridge.processAgentEvent(hook)?.contains(#""traceCaptured":true"#) == true)
        bridge.observeLocalActivity([idle, parallelIdle], at: timestamp.addingTimeInterval(8))
        #expect(store.traces.count == 3)
        #expect(store.traces.filter { $0.observations.first?.name == "local_activity" }.count == 2)
        #expect(store.traces.contains { $0.session == "other" })
    }

    @Test func liveSessionsKeepIndependentLocalWorkAndExcludeExpiredHooksAndExamples() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let bridge = AIAgentBridgeService(storageDirectory: url.deletingLastPathComponent())
        let now = Date()
        bridge.detectedProcessSessions = [
            AgentSession(
                id: "native-shared", agent: "OpenAI Codex", session: "shared",
                status: "running", detail: "", tokensUsed: 10, updatedAt: now.addingTimeInterval(-5),
                task: "Local detail", model: "local-model", source: .localSession
            ),
            AgentSession(
                id: "native-other", agent: "OpenAI Codex", session: "other",
                status: "running", detail: "", tokensUsed: 0, updatedAt: now,
                source: .localSession
            )
        ]
        bridge.hookSessions = [
            AgentSession(id: "hook-shared", agent: "Codex", session: "shared", status: "done", detail: "", tokensUsed: 0, updatedAt: now),
            AgentSession(id: "hook-stale", agent: "Codex", session: "stale", status: "running", detail: "", tokensUsed: 0, updatedAt: now.addingTimeInterval(-700))
        ]
        bridge.setDemoMode(true)
        bridge.recomputeActiveSessions(at: now)
        #expect(bridge.liveSessions.map(\.id) == ["native-other", "hook-shared"])
        #expect(bridge.liveSessions.last?.task == "Local detail")
        #expect(bridge.liveSessions.last?.model == "local-model")
        #expect(bridge.activeSessions.contains { $0.source == .demo })
    }

    @Test func lockedAccountingDoesNotCaptureReadOrModifyCachedData() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let fixture = AgentSubscriptionFixture()
        let subscription = fixture.subscription()
        let observability = AgentObservabilityService(storageURL: url, subscription: subscription)
        let event = AgentObservationInput(agent: "Codex", session: "S1", status: "done", detail: "")

        #expect(observability.ingest(event) == nil)
        #expect(observability.savePrompt(name: "draft", template: "hello") == nil)
        #expect(!FileManager.default.fileExists(atPath: url.path))

        try subscription.importReceipt(fixture.receipt(duration: 120))
        let trace = try #require(observability.ingest(event))
        _ = try #require(observability.savePrompt(name: "draft", template: "hello"))
        let dataset = try #require(observability.createDataset(name: "example"))
        _ = try #require(observability.addDatasetItem(datasetID: dataset.id, input: "sample"))
        let run = try #require(observability.createEvaluationRun(datasetID: dataset.id, name: "baseline"))
        let score = try #require(observability.score(traceID: trace.id, name: "quality", value: 0.75))
        let diskContents = try Data(contentsOf: url)

        fixture.clock.advance(by: 120)
        #expect(observability.traces.isEmpty)
        #expect(observability.search(query: "codex").isEmpty)
        #expect(observability.prompts.isEmpty)
        #expect(observability.datasets.isEmpty)
        #expect(observability.evaluationRuns.isEmpty)
        #expect(observability.ingest(event) == nil)
        #expect(observability.score(traceID: trace.id, name: "quality", value: 1) == nil)
        #expect(observability.runTraceEvaluators() == 0)
        observability.deleteScore(traceID: trace.id, scoreID: score.id)
        #expect(observability.runExactMatchEvaluation(runID: run.id) == 0)
        #expect(throws: AgentObservabilityError.subscriptionRequired) {
            try observability.exportTraces([trace.id])
        }
        observability.deleteTrace(id: trace.id)
        observability.deleteDataset(id: dataset.id)
        #expect(try Data(contentsOf: url) == diskContents)

        let reopened = AgentObservabilityService(storageURL: url, subscription: subscription)
        #expect(reopened.traces.isEmpty)
        try subscription.importReceipt(fixture.receipt())
        #expect(reopened.traces.map(\.id) == [trace.id])
        #expect(reopened.prompts.map(\.name) == ["draft"])
        #expect(reopened.datasets.map(\.id) == [dataset.id])
        #expect(reopened.evaluationRuns.map(\.id) == [run.id])
        #expect(reopened.traces.first?.scores.first { $0.id == score.id }?.value == score.value)
    }

    @Test func traceScoreTypesValidatePersistAndDecodeLegacyScores() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let subscription = try AgentSubscriptionFixture.active()
        let observability = AgentObservabilityService(storageURL: url, subscription: subscription)
        let trace = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "typed-scores", status: "running", detail: "", kind: .session
        )))
        let observationID = try #require(trace.observations.first?.id)
        let numeric = try #require(observability.score(traceID: trace.id, name: "quality", value: 0.75))
        let boolean = try #require(observability.score(
            traceID: trace.id, observationID: observationID, name: "accepted", value: 1, dataType: .boolean
        ))
        let rejected = try #require(observability.score(
            traceID: trace.id, name: "rejected", value: 0, dataType: .boolean
        ))
        let categorical = try #require(observability.score(
            traceID: trace.id, name: "review", value: 0, comment: "Reviewed locally",
            dataType: .categorical, stringValue: " approved "
        ))
        #expect(numeric.dataType == .numeric && numeric.stringValue == nil)
        #expect(boolean.dataType == .boolean && boolean.observationID == observationID)
        #expect(categorical.stringValue == "approved" && categorical.source == "human")
        #expect(observability.score(
            traceID: trace.id, name: "invalid boolean", value: 0.5, dataType: .boolean
        ) == nil)
        #expect(observability.score(
            traceID: trace.id, name: "invalid category", value: 0, dataType: .categorical, stringValue: " "
        ) == nil)
        #expect(observability.score(traceID: trace.id, name: "invalid value", value: .infinity) == nil)
        #expect(observability.score(
            traceID: trace.id, observationID: UUID(), name: "missing node", value: 1
        ) == nil)
        let reopened = AgentObservabilityService(storageURL: url, subscription: subscription)
        let persisted = try #require(reopened.traces.first?.scores)
        #expect(persisted.map(\.id) == [numeric.id, boolean.id, rejected.id, categorical.id])
        #expect(persisted.map(\.dataType) == [.numeric, .boolean, .boolean, .categorical])
        #expect(persisted.map(\.value) == [0.75, 1, 0, 0])
        #expect(persisted.last?.stringValue == "approved" && persisted.last?.comment == "Reviewed locally")
        #expect(persisted[1].observationID == observationID)
        #expect(abs(persisted[0].createdAt.timeIntervalSince(numeric.createdAt)) < 0.001)
        reopened.deleteScore(traceID: trace.id, scoreID: boolean.id)
        #expect(reopened.traces.first?.scores.map(\.id) == [numeric.id, rejected.id, categorical.id])
        let afterDeletion = AgentObservabilityService(storageURL: url, subscription: subscription)
        #expect(afterDeletion.traces.first?.scores.map(\.id) == [numeric.id, rejected.id, categorical.id])

        let legacyData = try JSONEncoder().encode(numeric)
        var legacyObject = try #require(JSONSerialization.jsonObject(with: legacyData) as? [String: Any])
        legacyObject.removeValue(forKey: "dataType")
        legacyObject.removeValue(forKey: "stringValue")
        let legacy = try JSONDecoder().decode(
            AgentScore.self, from: JSONSerialization.data(withJSONObject: legacyObject)
        )
        #expect(legacy == numeric)
    }

    @Test func traceRulesUpdateStableScoresAcrossRetriesAndOutOfOrderEvents() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let subscription = try AgentSubscriptionFixture.active()
        let observability = AgentObservabilityService(storageURL: url, subscription: subscription)
        let traceID = UUID()
        let rootID = UUID()
        let firstToolID = UUID()
        let secondToolID = UUID()
        let timestamp = Date(timeIntervalSince1970: 1_800_000_000)
        _ = observability.ingest(AgentObservationInput(
            agent: "Codex", session: "rules", status: "running", detail: "", kind: .session,
            traceID: traceID, observationID: rootID, timestamp: timestamp
        ))
        _ = observability.ingest(AgentObservationInput(
            agent: "Codex", session: "rules", status: "failed", detail: "", kind: .tool,
            traceID: traceID, observationID: firstToolID, timestamp: timestamp.addingTimeInterval(1)
        ))
        _ = observability.ingest(AgentObservationInput(
            agent: "Codex", session: "rules", status: "done", detail: "", kind: .tool,
            traceID: traceID, observationID: secondToolID, timestamp: timestamp.addingTimeInterval(2)
        ))
        #expect(observability.traces.first?.scores.isEmpty == true)
        let completed = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "rules", status: "completed", detail: "", kind: .session,
            traceID: traceID, observationID: rootID, traceEnd: true, timestamp: timestamp.addingTimeInterval(3)
        )))
        let execution = try #require(completed.scores.first { $0.name == "execution_success" })
        let tools = try #require(completed.scores.first { $0.name == "tool_success_rate" })
        #expect(execution.source == "rule" && execution.dataType == .boolean && execution.value == 1)
        #expect(tools.source == "rule" && tools.value == 0.5)
        let human = try #require(observability.score(traceID: traceID, name: "execution_success", value: 0.25))
        #expect(observability.runTraceEvaluators() == 0)
        #expect(observability.traces.first?.scores.count == 3)

        _ = observability.ingest(AgentObservationInput(
            agent: "Codex", session: "rules", status: "done", detail: "", kind: .tool,
            traceID: traceID, observationID: firstToolID, timestamp: timestamp.addingTimeInterval(4)
        ))
        _ = observability.ingest(AgentObservationInput(
            agent: "Codex", session: "rules", status: "failed", detail: "", kind: .tool,
            traceID: traceID, observationID: firstToolID, timestamp: timestamp.addingTimeInterval(1.5)
        ))
        let updatedTools = try #require(observability.traces.first?.scores.first { $0.name == "tool_success_rate" })
        #expect(updatedTools.id == tools.id && updatedTools.createdAt == tools.createdAt && updatedTools.value == 1)
        #expect(updatedTools.comment == "2 of 2 tool observations with explicit completion or failure status reported completion.")
        #expect(observability.traces.first?.scores.contains(human) == true)
        let reopened = AgentObservabilityService(storageURL: url, subscription: subscription)
        let persistedTools = try #require(reopened.traces.first?.scores.first { $0.id == updatedTools.id })
        #expect(persistedTools.value == 1 && persistedTools.source == "rule" && persistedTools.dataType == .numeric)
        #expect(abs(persistedTools.createdAt.timeIntervalSince(updatedTools.createdAt)) < 0.001)
        #expect(reopened.runTraceEvaluators() == 0)

        _ = observability.ingest(AgentObservationInput(
            agent: "Codex", session: "rules", status: "failed", detail: "", kind: .session,
            traceID: traceID, observationID: rootID, traceEnd: true, timestamp: timestamp.addingTimeInterval(5)
        ))
        let failed = try #require(observability.traces.first?.scores.first { $0.source == "rule" && $0.name == "execution_success" })
        #expect(failed.id == execution.id && failed.value == 0)
        for toolID in [firstToolID, secondToolID] {
            _ = observability.ingest(AgentObservationInput(
                agent: "Codex", session: "rules", status: "running", detail: "", kind: .tool,
                traceID: traceID, observationID: toolID, timestamp: timestamp.addingTimeInterval(6)
            ))
        }
        #expect(observability.traces.first?.scores.contains { $0.name == "tool_success_rate" } == false)
        _ = observability.ingest(AgentObservationInput(
            agent: "Codex", session: "rules", status: "idle", detail: "", kind: .session,
            traceID: traceID, observationID: rootID, traceEnd: true, timestamp: timestamp.addingTimeInterval(7)
        ))
        #expect(observability.traces.first?.scores == [human])
        #expect(observability.runTraceEvaluators() == 0)
    }

    @Test func traceRuleBackfillSkipsNativeRunningAndUnknownEvidence() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let timestamp = Date(timeIntervalSince1970: 1_800_000_000)
        let nativeObservation = AgentObservation(
            kind: .session, name: "local_activity", status: "completed", startedAt: timestamp, endedAt: timestamp
        )
        let tool = AgentObservation(
            kind: .tool, name: "tool_call", status: "done", startedAt: timestamp, endedAt: timestamp
        )
        let unknownTool = AgentObservation(
            kind: .tool, name: "tool_call", status: "idle", startedAt: timestamp, endedAt: timestamp
        )
        let eligible = AgentTrace(
            agent: "Codex", session: "eligible", startedAt: timestamp, endedAt: timestamp,
            status: "completed", observations: [tool]
        )
        let native = AgentTrace(
            agent: "Codex", session: "native", startedAt: timestamp, endedAt: timestamp,
            status: "completed", observations: [nativeObservation]
        )
        let running = AgentTrace(
            agent: "Codex", session: "running", startedAt: timestamp,
            status: "running", observations: [tool]
        )
        let contradictory = AgentTrace(
            agent: "Codex", session: "running-with-end", startedAt: timestamp, endedAt: timestamp,
            status: "running", observations: [tool]
        )
        let unknown = AgentTrace(
            agent: "Codex", session: "unknown", startedAt: timestamp, endedAt: timestamp,
            status: "idle", observations: [unknownTool]
        )
        let incompleteEvidence = AgentTrace(
            agent: "Codex", session: "unknown-tool", startedAt: timestamp, endedAt: timestamp,
            status: "completed", observations: [unknownTool]
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try encoder.encode([eligible, native, running, contradictory, unknown, incompleteEvidence]).write(to: url)
        let subscription = try AgentSubscriptionFixture.active()
        let observability = AgentObservabilityService(storageURL: url, subscription: subscription)
        #expect(observability.traces.allSatisfy { $0.scores.isEmpty })
        #expect(observability.runTraceEvaluators(traceIDs: [eligible.id]) == 2)
        #expect(observability.runTraceEvaluators(traceIDs: [UUID()]) == 0)
        #expect(observability.runTraceEvaluators() == 1)
        #expect(observability.runTraceEvaluators() == 0)
        for trace in observability.traces where [native.id, running.id, contradictory.id, unknown.id].contains(trace.id) {
            #expect(trace.scores.isEmpty)
        }
        let missingToolResult = try #require(observability.traces.first { $0.id == incompleteEvidence.id })
        #expect(missingToolResult.scores.map(\.name) == ["execution_success"])
        let reopened = AgentObservabilityService(storageURL: url, subscription: subscription)
        #expect(reopened.traces.first { $0.id == eligible.id }?.scores.count == 2)
    }

    @Test func captureIsOptInAndRedactsCommonCredentialsOnDiskAndExport() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let observability = AgentObservabilityService(storageURL: url, subscription: try AgentSubscriptionFixture.active())
        let rawInput = "my secret outline"
        let rawToken = "a-long-token-value"
        let rawKey = "super-secret-key"
        let event = AgentObservationInput(
            agent: "Codex",
            session: "S1",
            status: "done",
            detail: "old hook raw details",
            project: "/Users/someone/Finch",
            task: "my raw task",
            step: "my raw step",
            input: rawInput,
            output: "Bearer \(rawToken)",
            error: #"{"api_key":"\#(rawKey)"}"#
        )
        let metadataOnly = try #require(observability.ingest(event))
        let metadataObservation = try #require(metadataOnly.observations.first)
        #expect(metadataOnly.project == "Finch")
        #expect(metadataOnly.task == nil)
        #expect(metadataObservation.name == "done")
        #expect(metadataObservation.input == nil)
        #expect(metadataObservation.output == nil)
        #expect(metadataObservation.error == nil)
        #expect(!String(decoding: try Data(contentsOf: url), as: UTF8.self).contains(rawInput))

        observability.setPayloadCaptureEnabled(true)
        let captured = try #require(observability.ingest(event))
        let capturedObservation = try #require(captured.observations.first)
        #expect(capturedObservation.input == rawInput)
        #expect(capturedObservation.output == "Bearer [REDACTED]")
        #expect(capturedObservation.error?.contains("[REDACTED]") == true)
        let exported = String(decoding: try observability.exportTraces([captured.id]), as: UTF8.self)
        let onDisk = String(decoding: try Data(contentsOf: url), as: UTF8.self)
        #expect(!exported.contains(rawToken) && !onDisk.contains(rawToken))
        #expect(!exported.contains(rawKey) && !onDisk.contains(rawKey))
        let attrs = try FileManager.default.attributesOfItem(atPath: url.path)
        #expect((attrs[.posixPermissions] as? Int) == 0o600)
    }

    @Test func typedObservationUpdatesKeepStableParentsAndParallelTurns() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let subscription = try AgentSubscriptionFixture.active()
        let observability = AgentObservabilityService(storageURL: url, subscription: subscription)
        let traceID = UUID()
        let parentID = UUID()
        let toolID = UUID()
        let timestamp = Date(timeIntervalSince1970: 1_800_000_000)

        let running = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "S1", status: "running", detail: "", kind: .session,
            traceID: traceID, turnID: "first", observationID: parentID, timestamp: timestamp
        )))
        let parallel = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "S1", status: "running", detail: "", kind: .session,
            turnID: "second", timestamp: timestamp
        )))
        #expect(running.id == traceID && parallel.id != traceID)

        let tool = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "S1", status: "done", detail: "", kind: .tool,
            durationMilliseconds: 125, turnID: "first", observationID: toolID,
            parentObservationID: parentID, inputTokens: 12, outputTokens: 5,
            timestamp: timestamp.addingTimeInterval(0.25)
        )))
        #expect(!tool.isComplete)
        #expect(tool.observations.last?.parentObservationID == parentID)
        #expect(tool.totalTokens == 17)

        let done = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "S1", status: "completed", detail: "", kind: .session,
            traceID: traceID, observationID: parentID, parentObservationID: toolID,
            traceEnd: true, timestamp: timestamp.addingTimeInterval(0.5)
        )))
        #expect(done.isComplete)
        #expect(done.observations.count == 2)
        #expect(done.observations.first(where: { $0.id == parentID })?.parentObservationID == nil)

        let late = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "S1", status: "done", detail: "", kind: .generation,
            traceID: traceID, turnID: "first", inputTokens: 2, outputTokens: 4,
            timestamp: timestamp.addingTimeInterval(0.375)
        )))
        #expect(late.status == "completed")
        #expect(late.totalTokens == 23)
        #expect(late.durationMilliseconds == 500)
        #expect(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "another", status: "failed", detail: "", traceID: traceID
        )) == nil)

        let reopened = AgentObservabilityService(storageURL: url, subscription: subscription)
        #expect(reopened.traces.count == 2)
        let reopenedTool = try #require(
            reopened.traces.first { $0.id == traceID }?.observations.first { $0.id == toolID }
        )
        #expect(reopenedTool.durationMilliseconds == 125)
    }

    @Test func promptVersionsAndEvaluationResultsStayLinkedAcrossEdits() throws {
        let url = storeURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let observability = AgentObservabilityService(storageURL: url, subscription: try AgentSubscriptionFixture.active())
        let v1 = try #require(observability.savePrompt(name: "Answer", template: "Template 1", labels: ["production"]))
        let v2 = try #require(observability.savePrompt(name: "answer", template: "Template 2"))
        let oldVersion = try #require(v1.latestVersion)
        let newVersion = try #require(v2.latestVersion)
        #expect(v1.id == v2.id)
        #expect(v2.version(forLabel: "production")?.id == oldVersion.id)
        #expect(observability.setPromptLabel(promptID: v2.id, versionID: newVersion.id, label: "Production"))
        #expect(observability.prompts.first?.version(forLabel: "production")?.id == newVersion.id)

        observability.setPayloadCaptureEnabled(true)
        let observedAt = Date(timeIntervalSince1970: 1_810_000_000)
        let source = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "S1", status: "running", detail: "",
            output: "correct output", timestamp: observedAt
        )))
        let sourceObservation = try #require(source.observations.first)
        _ = try #require(observability.ingest(AgentObservationInput(
            agent: "Codex", session: "S1", status: "done", detail: "",
            output: "different last output", timestamp: observedAt.addingTimeInterval(1)
        )))
        let dataset = try #require(observability.createDataset(name: "evaluation"))
        _ = try #require(observability.addDatasetItem(
            datasetID: dataset.id, input: "question", expectedOutput: "correct output",
            sourceTraceID: source.id, sourceObservationID: sourceObservation.id
        ))
        let run = try #require(observability.createEvaluationRun(datasetID: dataset.id, name: "First run"))
        let item = try #require(run.items.first)
        #expect(item.actualOutput == "correct output")
        #expect(observability.scoreEvaluationRunItem(runID: run.id, itemID: item.id, name: "human", value: 0.5) != nil)
        #expect(observability.runExactMatchEvaluation(runID: run.id) == 1)
        #expect(observability.runExactMatchEvaluation(runID: run.id) == 1)
        let scores = try #require(observability.evaluationRuns.first?.items.first?.scores)
        #expect(scores.count == 2)
        #expect(scores.first(where: { $0.source == "exact_match" })?.value == 1)
        #expect(observability.setEvaluationRunItemOutput(runID: run.id, itemID: item.id, actualOutput: "incorrect output"))
        #expect(observability.evaluationRuns.first?.finishedAt == nil)
        #expect(observability.evaluationRuns.first?.items.first?.scores.isEmpty == true)
        #expect(observability.runExactMatchEvaluation(runID: run.id) == 1)
        #expect(observability.evaluationRuns.first?.items.first?.scores.first?.value == 0)
    }
}
