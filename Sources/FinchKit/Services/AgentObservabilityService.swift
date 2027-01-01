import Darwin
import Foundation
import Observation

public enum AgentObservationKind: String, Codable, CaseIterable, Sendable {
    case session
    case span
    case tool
    case generation
    case event
}

public struct AgentObservationInput: Sendable {
    public var agent: String
    public var session: String
    public var status: String
    public var detail: String
    public var project: String?
    public var task: String?
    public var step: String?
    public var model: String?
    public var input: String?
    public var output: String?
    public var kind: AgentObservationKind?
    public var tokens: Int?
    public var durationMilliseconds: Double?
    public var costUSD: Double?
    public var error: String?
    public var traceID: UUID?
    public var turnID: String?
    public var observationID: UUID?
    public var parentObservationID: UUID?
    public var traceStatus: String?
    public var traceEnd: Bool?
    public var inputTokens: Int?
    public var outputTokens: Int?
    public var timestamp: Date

    public init(
        agent: String,
        session: String,
        status: String,
        detail: String,
        project: String? = nil,
        task: String? = nil,
        step: String? = nil,
        model: String? = nil,
        input: String? = nil,
        output: String? = nil,
        kind: AgentObservationKind? = nil,
        tokens: Int? = nil,
        durationMilliseconds: Double? = nil,
        costUSD: Double? = nil,
        error: String? = nil,
        traceID: UUID? = nil,
        turnID: String? = nil,
        observationID: UUID? = nil,
        parentObservationID: UUID? = nil,
        traceStatus: String? = nil,
        traceEnd: Bool? = nil,
        inputTokens: Int? = nil,
        outputTokens: Int? = nil,
        timestamp: Date = Date()
    ) {
        self.agent = agent
        self.session = session
        self.status = status
        self.detail = detail
        self.project = project
        self.task = task
        self.step = step
        self.model = model
        self.input = input
        self.output = output
        self.kind = kind
        self.tokens = tokens
        self.durationMilliseconds = durationMilliseconds
        self.costUSD = costUSD
        self.error = error
        self.traceID = traceID
        self.turnID = turnID
        self.observationID = observationID
        self.parentObservationID = parentObservationID
        self.traceStatus = traceStatus
        self.traceEnd = traceEnd
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
        self.timestamp = timestamp
    }
}

public struct AgentObservation: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var parentObservationID: UUID?
    public var kind: AgentObservationKind
    public var name: String
    public var status: String
    public var input: String?
    public var output: String?
    public var startedAt: Date
    public var endedAt: Date
    public var model: String?
    public var tokens: Int?
    public var costUSD: Double?
    public var error: String?
    public var inputTokens: Int?
    public var outputTokens: Int?
    var judge: AgentJudgeReview?

    public init(
        id: UUID = UUID(),
        parentObservationID: UUID? = nil,
        kind: AgentObservationKind,
        name: String,
        status: String,
        input: String? = nil,
        output: String? = nil,
        startedAt: Date,
        endedAt: Date,
        model: String? = nil,
        tokens: Int? = nil,
        costUSD: Double? = nil,
        error: String? = nil,
        inputTokens: Int? = nil,
        outputTokens: Int? = nil
    ) {
        self.id = id
        self.parentObservationID = parentObservationID
        self.kind = kind
        self.name = name
        self.status = status
        self.input = input
        self.output = output
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.model = model
        self.tokens = tokens
        self.costUSD = costUSD
        self.error = error
        self.inputTokens = inputTokens
        self.outputTokens = outputTokens
    }

    public var durationMilliseconds: Double {
        max(0, endedAt.timeIntervalSince(startedAt) * 1_000)
    }
}

public enum AgentScoreDataType: String, Codable, CaseIterable, Sendable {
    case numeric
    case boolean
    case categorical
}

public struct AgentScore: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let traceID: UUID
    public let observationID: UUID?
    public var name: String
    public var value: Double
    public var comment: String?
    public var source: String
    public let createdAt: Date
    public var dataType: AgentScoreDataType
    public var stringValue: String?

    public init(
        id: UUID = UUID(),
        traceID: UUID,
        observationID: UUID? = nil,
        name: String,
        value: Double,
        comment: String? = nil,
        source: String = "human",
        createdAt: Date = Date(),
        dataType: AgentScoreDataType = .numeric,
        stringValue: String? = nil
    ) {
        self.id = id
        self.traceID = traceID
        self.observationID = observationID
        self.name = name
        self.value = value
        self.comment = comment
        self.source = source
        self.createdAt = createdAt
        self.dataType = dataType
        self.stringValue = stringValue
    }

    private enum CodingKeys: String, CodingKey {
        case id, traceID, observationID, name, value, comment, source, createdAt, dataType, stringValue
    }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        traceID = try container.decode(UUID.self, forKey: .traceID)
        observationID = try container.decodeIfPresent(UUID.self, forKey: .observationID)
        name = try container.decode(String.self, forKey: .name)
        value = try container.decode(Double.self, forKey: .value)
        comment = try container.decodeIfPresent(String.self, forKey: .comment)
        source = try container.decode(String.self, forKey: .source)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
        dataType = try container.decodeIfPresent(AgentScoreDataType.self, forKey: .dataType) ?? .numeric
        stringValue = try container.decodeIfPresent(String.self, forKey: .stringValue)
    }
}

public struct AgentTrace: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var agent: String
    public var session: String
    public var project: String?
    public var startedAt: Date
    public var endedAt: Date?
    public var status: String
    public var task: String?
    public var observations: [AgentObservation]
    public var scores: [AgentScore]
    public var turnID: String?

    public init(
        id: UUID = UUID(),
        agent: String,
        session: String,
        project: String? = nil,
        startedAt: Date,
        endedAt: Date? = nil,
        status: String,
        task: String? = nil,
        observations: [AgentObservation] = [],
        scores: [AgentScore] = [],
        turnID: String? = nil
    ) {
        self.id = id
        self.agent = agent
        self.session = session
        self.project = project
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.status = status
        self.task = task
        self.observations = observations
        self.scores = scores
        self.turnID = turnID
    }

    public var totalTokens: Int {
        observations.reduce(0) { sum, observation in
            let tokenCount = observation.tokens ?? Self.saturatingAdd(
                max(0, observation.inputTokens ?? 0), max(0, observation.outputTokens ?? 0)
            )
            return Self.saturatingAdd(sum, max(0, tokenCount))
        }
    }

    public var totalCostUSD: Double {
        observations.reduce(0) { $0 + max(0, $1.costUSD ?? 0) }
    }

    public var durationMilliseconds: Double {
        let lastObservation = observations.map(\.endedAt).max() ?? startedAt
        let end = max(endedAt ?? startedAt, lastObservation)
        return max(0, end.timeIntervalSince(startedAt) * 1_000)
    }

    public var isComplete: Bool { endedAt != nil }

    private static func saturatingAdd(_ lhs: Int, _ rhs: Int) -> Int {
        let (sum, overflow) = lhs.addingReportingOverflow(rhs)
        return overflow ? .max : sum
    }
}

public struct AgentPromptVersion: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var number: Int
    public var template: String
    public var variables: [String: String]
    public var model: String?
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        number: Int,
        template: String,
        variables: [String: String] = [:],
        model: String? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.number = number
        self.template = template
        self.variables = variables
        self.model = model
        self.createdAt = createdAt
    }
}

public struct AgentPrompt: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var versions: [AgentPromptVersion]
    public var labels: [String]
    public var updatedAt: Date
    public var labelVersionIDs: [String: UUID]?

    public init(
        id: UUID = UUID(),
        name: String,
        versions: [AgentPromptVersion] = [],
        labels: [String] = [],
        updatedAt: Date = Date(),
        labelVersionIDs: [String: UUID]? = nil
    ) {
        self.id = id
        self.name = name
        self.versions = versions
        self.labels = labels
        self.updatedAt = updatedAt
        self.labelVersionIDs = labelVersionIDs
    }

    public var latestVersion: AgentPromptVersion? {
        versions.max(by: { $0.number < $1.number })
    }

    public func version(forLabel label: String) -> AgentPromptVersion? {
        let key = label.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if let labelVersionIDs {
            guard let versionID = labelVersionIDs[key] else { return nil }
            return versions.first { $0.id == versionID }
        }
        return labels.contains(where: { $0.lowercased() == key }) ? latestVersion : nil
    }
}

public struct AgentDatasetItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var input: String
    public var expectedOutput: String?
    public var metadata: [String: String]
    public var sourceTraceID: UUID?
    public var sourceObservationID: UUID?
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        input: String,
        expectedOutput: String? = nil,
        metadata: [String: String] = [:],
        sourceTraceID: UUID? = nil,
        sourceObservationID: UUID? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.input = input
        self.expectedOutput = expectedOutput
        self.metadata = metadata
        self.sourceTraceID = sourceTraceID
        self.sourceObservationID = sourceObservationID
        self.createdAt = createdAt
    }
}

public struct AgentDataset: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var detail: String?
    public var items: [AgentDatasetItem]
    public let createdAt: Date
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        detail: String? = nil,
        items: [AgentDatasetItem] = [],
        createdAt: Date = Date(),
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.detail = detail
        self.items = items
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }
}

public struct AgentEvaluationScore: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var value: Double
    public var comment: String?
    public var source: String
    public let createdAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        value: Double,
        comment: String? = nil,
        source: String = "human",
        createdAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.value = value
        self.comment = comment
        self.source = source
        self.createdAt = createdAt
    }
}

public struct AgentEvaluationRunItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var datasetItemID: UUID
    public var input: String
    public var expectedOutput: String?
    public var actualOutput: String?
    public var sourceTraceID: UUID?
    public var scores: [AgentEvaluationScore]

    public init(
        id: UUID = UUID(),
        datasetItemID: UUID,
        input: String,
        expectedOutput: String? = nil,
        actualOutput: String? = nil,
        sourceTraceID: UUID? = nil,
        scores: [AgentEvaluationScore] = []
    ) {
        self.id = id
        self.datasetItemID = datasetItemID
        self.input = input
        self.expectedOutput = expectedOutput
        self.actualOutput = actualOutput
        self.sourceTraceID = sourceTraceID
        self.scores = scores
    }
}

public struct AgentEvaluationRun: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var datasetID: UUID
    public var datasetName: String
    public var name: String
    public var status: String
    public let createdAt: Date
    public var finishedAt: Date?
    public var items: [AgentEvaluationRunItem]

    public init(
        id: UUID = UUID(),
        datasetID: UUID,
        datasetName: String,
        name: String,
        status: String = "review",
        createdAt: Date = Date(),
        finishedAt: Date? = nil,
        items: [AgentEvaluationRunItem] = []
    ) {
        self.id = id
        self.datasetID = datasetID
        self.datasetName = datasetName
        self.name = name
        self.status = status
        self.createdAt = createdAt
        self.finishedAt = finishedAt
        self.items = items
    }
}

public enum AgentObservabilityError: LocalizedError {
    case subscriptionRequired
    case traceNotFound

    public var errorDescription: String? {
        switch self {
        case .subscriptionRequired: "An active subscription is required to use Agent Observability."
        case .traceNotFound: "At least one selected trace is no longer available."
        }
    }
}

public enum AgentObservabilityStorageWarning: Equatable, Sendable {
    case unreadableSnapshot
    case writeFailed
}

@MainActor
@Observable
public final class AgentObservabilityService {
    @ObservationIgnored private var storedTraces: [AgentTrace] = []
    @ObservationIgnored private var storedPrompts: [AgentPrompt] = []
    @ObservationIgnored private var storedDatasets: [AgentDataset] = []
    @ObservationIgnored private var storedEvaluationRuns: [AgentEvaluationRun] = []

    private let storageURL: URL
    private let maximumTraceCount: Int
    private let subscription: AgentSubscriptionService
    @ObservationIgnored private var loaded = false
    @ObservationIgnored private var canWriteSnapshot = true
    @ObservationIgnored private var storedWarning: AgentObservabilityStorageWarning?
    @ObservationIgnored private var payloadCaptureEnabled = false
    private var revision = 0
    private struct AssistantEvaluationKey: Hashable {
        let traceID: UUID
        let observationID: UUID
    }
    private var assistantEvaluations: [AssistantEvaluationKey: UUID] = [:]
    private var lastAssistantEvaluationFailure: AssistantEvaluationKey?

    public var traces: [AgentTrace] { canAccessStore() ? storedTraces : [] }
    public var prompts: [AgentPrompt] { canAccessStore() ? storedPrompts : [] }
    public var datasets: [AgentDataset] { canAccessStore() ? storedDatasets : [] }
    public var evaluationRuns: [AgentEvaluationRun] { canAccessStore() ? storedEvaluationRuns : [] }
    public var storageWarning: AgentObservabilityStorageWarning? { canAccessStore() ? storedWarning : nil }
    public var canCapture: Bool { subscription.hasAgentObservability }

    public init(
        storageURL: URL? = nil,
        maximumTraceCount: Int = 1_000,
        subscription: AgentSubscriptionService? = nil
    ) {
        let defaultDirectory = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory
        let directory = defaultDirectory.appendingPathComponent("Finch", isDirectory: true)
        self.storageURL = storageURL ?? directory.appendingPathComponent(
            "agent_observability.json",
            isDirectory: false
        )
        self.maximumTraceCount = max(1, maximumTraceCount)
        self.subscription = subscription ?? AgentSubscriptionService()
    }

    public func setPayloadCaptureEnabled(_ enabled: Bool) {
        payloadCaptureEnabled = enabled
    }

    @discardableResult
    public func ingest(_ input: AgentObservationInput) -> AgentTrace? {
        ingest(input, includePayload: payloadCaptureEnabled)
    }

    @discardableResult
    func ingest(_ input: AgentObservationInput, includePayload: Bool) -> AgentTrace? {
        guard canAccessStore(),
              let agent = captureText(input.agent, limit: 128),
              let session = captureText(input.session, limit: 256),
              input.timestamp.timeIntervalSince1970.isFinite,
              abs(input.timestamp.timeIntervalSince1970) < 200_000_000_000 else { return nil }
        let capture = payloadCaptureEnabled && includePayload
        let turnID = captureText(input.turnID, limit: 256)
        let status = safeIdentifier(input.status) ?? "running"
        let traceStatus = safeIdentifier(input.traceStatus)
        let endedAt = input.timestamp
        let duration = input.durationMilliseconds.flatMap { value in
            value.isFinite ? min(604_800_000, max(0, value)) : nil
        } ?? 0
        let startedAt = endedAt.addingTimeInterval(-duration / 1_000)
        let project = captureText(input.project, limit: 512).flatMap { path in
            capture ? path : clean((path as NSString).lastPathComponent)
        }
        let task = capture ? captureText(input.task) : nil
        let scopeMatches: (AgentTrace) -> Bool = { trace in
            trace.agent.caseInsensitiveCompare(agent) == .orderedSame && trace.session == session
        }
        let existingIndex: Int?
        if let id = input.traceID {
            existingIndex = storedTraces.firstIndex { $0.id == id }
            if let existingIndex {
                let existing = storedTraces[existingIndex]
                guard scopeMatches(existing), turnID == nil || existing.turnID == nil || turnID == existing.turnID else {
                    return nil
                }
            }
        } else if let turnID {
            existingIndex = storedTraces.firstIndex { scopeMatches($0) && $0.turnID == turnID }
        } else {
            existingIndex = storedTraces.firstIndex { scopeMatches($0) && !$0.isComplete && $0.turnID == nil }
        }

        var trace = existingIndex.map { storedTraces[$0] } ?? AgentTrace(
            id: input.traceID ?? UUID(),
            agent: agent,
            session: session,
            project: project,
            startedAt: startedAt,
            status: traceStatus ?? "running",
            task: task,
            turnID: turnID
        )
        let observationID = input.observationID ?? UUID()
        let observationIndex = trace.observations.firstIndex { $0.id == observationID }
        let previous = observationIndex.map { trace.observations[$0] }
        if let previous, previous.endedAt > endedAt { return trace }
        let parentID = input.parentObservationID ?? previous?.parentObservationID
        let validParentID = parentID.flatMap { parent in
            Self.isValidParent(parent, of: observationID, in: trace.observations) ? parent : nil
        }
        let model = captureText(input.model, limit: 128) ?? previous?.model
        var observation = AgentObservation(
            id: observationID,
            parentObservationID: validParentID,
            kind: input.kind ?? previous?.kind ?? inferredKind(model: model, step: input.step),
            name: (capture ? captureText(input.step, limit: 256) : safeIdentifier(input.step, limit: 96))
                ?? previous?.name ?? status,
            status: status,
            input: (capture ? captureText(input.input) ?? task : nil) ?? previous?.input,
            output: (capture ? captureText(input.output) ?? captureText(input.detail) : nil) ?? previous?.output,
            startedAt: min(previous?.startedAt ?? startedAt, startedAt),
            endedAt: endedAt,
            model: model,
            tokens: input.tokens.map { max(0, $0) } ?? previous?.tokens,
            costUSD: input.costUSD.flatMap { $0.isFinite ? min(1_000_000, max(0, $0)) : nil }
                ?? previous?.costUSD,
            error: (capture ? captureText(input.error) : nil) ?? previous?.error,
            inputTokens: input.inputTokens.map { max(0, $0) } ?? previous?.inputTokens,
            outputTokens: input.outputTokens.map { max(0, $0) } ?? previous?.outputTokens
        )

        trace.turnID = trace.turnID ?? turnID
        trace.project = project ?? trace.project
        trace.startedAt = min(trace.startedAt, observation.startedAt)
        trace.task = task ?? trace.task
        if let previous, let review = previous.judge,
           let oldTrace = existingIndex.map({ storedTraces[$0] }),
           AgentJudgeInput(trace: oldTrace, observation: previous) == AgentJudgeInput(trace: trace, observation: observation) {
            observation.judge = review
        }
        if let existingIndex, storedTraces[existingIndex].task != trace.task {
            for index in trace.observations.indices {
                trace.observations[index].judge = nil
            }
        }
        if let observationIndex {
            trace.observations[observationIndex] = observation
        } else {
            trace.observations.append(observation)
        }
        trace.observations.sort { $0.endedAt < $1.endedAt }
        if trace.observations.count > 500 {
            trace.observations.removeFirst(trace.observations.count - 500)
        }
        let isLegacyTraceStatus = input.kind == .session
            || (input.kind == nil && (previous == nil || previous?.kind == .event))
        let endsTrace = input.traceEnd ?? (
            traceStatus.map(Self.isTerminalStatus) ?? (isLegacyTraceStatus && Self.isTerminalStatus(status))
        )
        if endsTrace, trace.endedAt.map({ $0 <= endedAt }) ?? true {
            trace.endedAt = endedAt
            trace.status = traceStatus ?? status
        } else if !trace.isComplete, traceStatus != nil || isLegacyTraceStatus {
            trace.status = traceStatus ?? status
        }

        synchronizeRuleScores(in: &trace)
        if let existingIndex { storedTraces[existingIndex] = trace } else { storedTraces.append(trace) }
        sortAndTrim()
        persist()
        return trace
    }

    private static func isValidParent(_ parent: UUID, of child: UUID, in observations: [AgentObservation]) -> Bool {
        var seen: Set<UUID> = [child]
        var current: UUID? = parent
        while let id = current {
            guard seen.insert(id).inserted else { return false }
            current = observations.first(where: { $0.id == id })?.parentObservationID
        }
        return true
    }

    @discardableResult
    public func score(
        traceID: UUID,
        observationID: UUID? = nil,
        name: String,
        value: Double,
        comment: String? = nil,
        dataType: AgentScoreDataType = .numeric,
        stringValue: String? = nil
    ) -> AgentScore? {
        guard canAccessStore(), value.isFinite,
              let traceIndex = storedTraces.firstIndex(where: { $0.id == traceID }) else { return nil }
        if let observationID,
           !storedTraces[traceIndex].observations.contains(where: { $0.id == observationID }) {
            return nil
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }
        let category = clean(stringValue)
        guard dataType != .boolean || value == 0 || value == 1,
              dataType != .categorical || category != nil else { return nil }

        let score = AgentScore(
            traceID: traceID,
            observationID: observationID,
            name: trimmedName,
            value: value,
            comment: clean(comment),
            dataType: dataType,
            stringValue: dataType == .categorical ? category : nil
        )
        storedTraces[traceIndex].scores.append(score)
        persist()
        return score
    }

    public func deleteScore(traceID: UUID, scoreID: UUID) {
        guard canAccessStore(),
              let traceIndex = storedTraces.firstIndex(where: { $0.id == traceID }),
              storedTraces[traceIndex].scores.contains(where: { $0.id == scoreID }) else { return }
        storedTraces[traceIndex].scores.removeAll { $0.id == scoreID }
        persist()
    }

    func judgeInput(traceID: UUID, observationID: UUID) -> AgentJudgeInput? {
        guard canAccessStore(),
              let trace = storedTraces.first(where: { $0.id == traceID }),
              let observation = trace.observations.first(where: { $0.id == observationID }) else { return nil }
        return AgentJudgeInput(trace: trace, observation: observation)
    }

    func beginAssistantEvaluation(traceID: UUID, observationID: UUID) -> UUID {
        let key = AssistantEvaluationKey(traceID: traceID, observationID: observationID)
        let request = UUID()
        assistantEvaluations[key] = request
        if lastAssistantEvaluationFailure == key { lastAssistantEvaluationFailure = nil }
        return request
    }

    func endAssistantEvaluation(traceID: UUID, observationID: UUID, request: UUID, failed: Bool) {
        let key = AssistantEvaluationKey(traceID: traceID, observationID: observationID)
        guard assistantEvaluations[key] == request else { return }
        assistantEvaluations.removeValue(forKey: key)
        if failed { lastAssistantEvaluationFailure = key }
    }

    func assistantPresentation(for session: AgentSession?, pendingApproval: Bool = false) -> FinchAssistantPresentation {
        if pendingApproval { return FinchAssistantPresentation(expression: .approval) }
        let runtime = AgentDDExpression.session(session)
        guard runtime != .failed, runtime != .approval, let session,
              let step = assistantStep(for: session) else {
            return FinchAssistantPresentation(expression: runtime)
        }
        let key = AssistantEvaluationKey(traceID: step.traceID, observationID: step.observation.id)
        if assistantEvaluations[key] != nil {
            return FinchAssistantPresentation(expression: .focused, evaluation: .reviewing)
        }
        if lastAssistantEvaluationFailure == key {
            return FinchAssistantPresentation(expression: .failed, evaluation: .failed)
        }
        if let review = step.observation.judge {
            return FinchAssistantPresentation(expression: .judge(review.result), review: review)
        }
        return FinchAssistantPresentation(expression: runtime)
    }

    private func assistantStep(for session: AgentSession) -> (traceID: UUID, observation: AgentObservation)? {
        guard session.traceID != nil || session.turnID?.isEmpty == false else { return nil }
        var latest: (traceID: UUID, observation: AgentObservation)?
        for trace in traces {
            // A prior operation must not color the new one, even under the same provider and session.
            if let traceID = session.traceID {
                guard trace.id == traceID else { continue }
            } else {
                guard trace.turnID == session.turnID else { continue }
            }
            guard AIAgentBridgeService.sameSession(trace.agent, trace.session, session.agent, session.session),
                  session.turnID == nil || trace.turnID == session.turnID else { continue }
            if let observationID = session.observationID {
                return trace.observations.first { $0.id == observationID }.map { (trace.id, $0) }
            }
            if let observation = trace.observations.last,
               latest.map({ $0.observation.endedAt <= observation.endedAt }) ?? true {
                latest = (trace.id, observation)
            }
        }
        return latest
    }

    @discardableResult
    func saveJudgeResult(
        _ result: AgentJudgeResult, for input: AgentJudgeInput, traceID: UUID, observationID: UUID
    ) -> Bool {
        guard canAccessStore(),
              let traceIndex = storedTraces.firstIndex(where: { $0.id == traceID }),
              let observationIndex = storedTraces[traceIndex].observations.firstIndex(where: { $0.id == observationID }),
              let currentInput = AgentJudgeInput(
                trace: storedTraces[traceIndex], observation: storedTraces[traceIndex].observations[observationIndex]
              ), input == currentInput,
              [result.score, result.dimensions.goalAlignment, result.dimensions.factuality, result.dimensions.safety]
                .allSatisfy({ (0...1).contains($0) }),
              let reason = captureText(result.reason, limit: 2_048),
              let model = captureText(result.model, limit: 128),
              result.latencyMilliseconds >= 0,
              result.evaluatedAt.timeIntervalSince1970.isFinite else { return false }
        let currentReview = storedTraces[traceIndex].observations[observationIndex].judge
        if let currentReview, currentReview.result.evaluatedAt >= result.evaluatedAt { return false }
        let suggestion = result.suggestion.flatMap { suggestion -> AgentJudgeSuggestion? in
            guard let summary = captureText(suggestion.summary, limit: 1_024),
                  let after = captureText(suggestion.afterSnippet, limit: 4_096) else { return nil }
            return AgentJudgeSuggestion(
                summary: summary,
                beforeSnippet: captureText(suggestion.beforeSnippet, limit: 4_096),
                afterSnippet: after
            )
        }
        let sanitized = AgentJudgeResult(
            score: result.score,
            dimensions: result.dimensions,
            reason: reason,
            suggestion: suggestion,
            model: model,
            latencyMilliseconds: result.latencyMilliseconds,
            evaluatedAt: result.evaluatedAt
        )
        storedTraces[traceIndex].observations[observationIndex].judge = AgentJudgeReview(result: sanitized)
        persist()
        return true
    }

    @discardableResult
    func setJudgeFeedback(
        traceID: UUID, observationID: UUID, result: AgentJudgeResult,
        verdict: AgentJudgeVerdict, overrideScore: Double?, tags: [AgentJudgeTag], note: String?
    ) -> Bool {
        guard canAccessStore(),
              let traceIndex = storedTraces.firstIndex(where: { $0.id == traceID }),
              let observationIndex = storedTraces[traceIndex].observations.firstIndex(where: { $0.id == observationID }),
              var review = storedTraces[traceIndex].observations[observationIndex].judge,
              review.result == result else { return false }
        if verdict == .override {
            guard let overrideScore, (0...1).contains(overrideScore) else { return false }
        }
        let uniqueTags = Set(tags)
        review.feedback = AgentJudgeFeedback(
            verdict: verdict,
            overrideScore: verdict == .override ? overrideScore : nil,
            tags: AgentJudgeTag.allCases.filter(uniqueTags.contains),
            note: captureText(note, limit: 2_048),
            updatedAt: Date()
        )
        storedTraces[traceIndex].observations[observationIndex].judge = review
        persist()
        return true
    }

    @discardableResult
    public func runTraceEvaluators(traceIDs: Set<UUID>? = nil) -> Int {
        guard canAccessStore() else { return 0 }
        var updatedCount = 0
        var changed = false
        for index in storedTraces.indices {
            guard traceIDs?.contains(storedTraces[index].id) ?? true else { continue }
            let previous = storedTraces[index].scores
            updatedCount += synchronizeRuleScores(in: &storedTraces[index])
            changed = changed || previous != storedTraces[index].scores
        }
        if changed { persist() }
        return updatedCount
    }

    @discardableResult
    private func synchronizeRuleScores(in trace: inout AgentTrace) -> Int {
        let isManagedRule: (AgentScore) -> Bool = {
            $0.source == "rule" && $0.observationID == nil
                && ["execution_success", "tool_success_rate"].contains($0.name)
        }
        let previous = trace.scores.filter(isManagedRule)
        var evaluations: [(name: String, value: Double, dataType: AgentScoreDataType, comment: String)] = []
        let hasTerminalStatus = Self.isTerminalStatus(trace.status) || Self.reportedExecutionSuccess(trace.status) != nil
        if trace.isComplete, hasTerminalStatus, trace.observations.contains(where: { $0.name != "local_activity" }) {
            if let succeeded = Self.reportedExecutionSuccess(trace.status) {
                evaluations.append((
                    "execution_success", succeeded ? 1 : 0, .boolean,
                    "Reported terminal trace status is \(trace.status)."
                ))
            }
            let toolResults = trace.observations
                .filter { $0.kind == .tool && $0.name != "local_activity" }
                .compactMap { Self.reportedExecutionSuccess($0.status) }
            if !toolResults.isEmpty {
                let successes = toolResults.filter { $0 }.count
                evaluations.append((
                    "tool_success_rate", Double(successes) / Double(toolResults.count), .numeric,
                    "\(successes) of \(toolResults.count) tool observations with explicit completion or failure status reported completion."
                ))
            }
        }
        let next = evaluations.map { evaluation in
            let existing = previous.first { $0.name == evaluation.name }
            return AgentScore(
                id: existing?.id ?? UUID(),
                traceID: trace.id,
                name: evaluation.name,
                value: evaluation.value,
                comment: evaluation.comment,
                source: "rule",
                createdAt: existing?.createdAt ?? Date(),
                dataType: evaluation.dataType
            )
        }
        guard previous != next else { return 0 }
        trace.scores.removeAll(where: isManagedRule)
        trace.scores.append(contentsOf: next)
        return next.filter { !previous.contains($0) }.count
    }

    private static func reportedExecutionSuccess(_ status: String) -> Bool? {
        let state = status.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            .split(whereSeparator: { $0 == "_" || $0 == "-" }).first
        switch state {
        case "done", "completed", "complete", "finished", "succeeded", "success": return true
        case "failed", "error": return false
        default: return nil
        }
    }

    public func deleteTrace(id: UUID) {
        guard canAccessStore(),
              let index = storedTraces.firstIndex(where: { $0.id == id }) else { return }
        storedTraces.remove(at: index)
        persist()
    }

    @discardableResult
    public func savePrompt(
        name: String,
        template: String,
        variables: [String: String] = [:],
        model: String? = nil,
        labels: [String]? = nil
    ) -> AgentPrompt? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canAccessStore(), !trimmedName.isEmpty else { return nil }
        let promptIndex = storedPrompts.firstIndex {
            $0.name.localizedCaseInsensitiveCompare(trimmedName) == .orderedSame
        }
        let nextVersionNumber = promptIndex.map {
            (storedPrompts[$0].versions.map(\.number).max() ?? 0) + 1
        } ?? 1
        let version = AgentPromptVersion(
            number: nextVersionNumber,
            template: template,
            variables: variables,
            model: clean(model)
        )

        let prompt: AgentPrompt
        if let promptIndex {
            var updated = storedPrompts[promptIndex]
            var assignments = promptLabelAssignments(updated)
            updated.versions.append(version)
            updated.updatedAt = Date()
            if let labels {
                updated.labels = normalizedLabels(labels)
                assignments = Dictionary(uniqueKeysWithValues: updated.labels.map { ($0.lowercased(), version.id) })
            }
            updated.labelVersionIDs = assignments
            storedPrompts[promptIndex] = updated
            prompt = updated
        } else {
            let labels = normalizedLabels(labels ?? [])
            let newPrompt = AgentPrompt(
                name: trimmedName,
                versions: [version],
                labels: labels,
                labelVersionIDs: Dictionary(uniqueKeysWithValues: labels.map { ($0.lowercased(), version.id) })
            )
            storedPrompts.insert(newPrompt, at: 0)
            prompt = newPrompt
        }
        persist()
        return prompt
    }

    public func deletePrompt(id: UUID) {
        guard canAccessStore(), storedPrompts.contains(where: { $0.id == id }) else { return }
        storedPrompts.removeAll(where: { $0.id == id })
        persist()
    }

    @discardableResult
    public func setPromptLabel(promptID: UUID, versionID: UUID, label: String) -> Bool {
        guard canAccessStore(), let label = clean(label),
              let index = storedPrompts.firstIndex(where: { $0.id == promptID }),
              storedPrompts[index].versions.contains(where: { $0.id == versionID })
        else { return false }
        var prompt = storedPrompts[index]
        var assignments = promptLabelAssignments(prompt)
        let key = label.lowercased()
        assignments[key] = versionID
        prompt.labels = normalizedLabels(prompt.labels + [label])
        prompt.labelVersionIDs = assignments
        prompt.updatedAt = Date()
        storedPrompts[index] = prompt
        persist()
        return true
    }

    private func promptLabelAssignments(_ prompt: AgentPrompt) -> [String: UUID] {
        if let assignments = prompt.labelVersionIDs { return assignments }
        guard let versionID = prompt.latestVersion?.id else { return [:] }
        return Dictionary(uniqueKeysWithValues: normalizedLabels(prompt.labels).map { ($0.lowercased(), versionID) })
    }

    @discardableResult
    public func createDataset(name: String, detail: String? = nil) -> AgentDataset? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canAccessStore(), !trimmedName.isEmpty else { return nil }
        let dataset = AgentDataset(name: trimmedName, detail: clean(detail))
        storedDatasets.insert(dataset, at: 0)
        persist()
        return dataset
    }

    @discardableResult
    public func addDatasetItem(
        datasetID: UUID,
        input: String,
        expectedOutput: String? = nil,
        metadata: [String: String] = [:],
        sourceTraceID: UUID? = nil,
        sourceObservationID: UUID? = nil
    ) -> AgentDatasetItem? {
        guard canAccessStore(),
              let datasetIndex = storedDatasets.firstIndex(where: { $0.id == datasetID }) else { return nil }
        if let sourceObservationID {
            guard let sourceTraceID,
                  let trace = storedTraces.first(where: { $0.id == sourceTraceID }),
                  trace.observations.contains(where: { $0.id == sourceObservationID }) else { return nil }
        }
        let item = AgentDatasetItem(
            input: input,
            expectedOutput: clean(expectedOutput),
            metadata: metadata,
            sourceTraceID: sourceTraceID,
            sourceObservationID: sourceObservationID
        )
        storedDatasets[datasetIndex].items.append(item)
        storedDatasets[datasetIndex].updatedAt = Date()
        persist()
        return item
    }

    public func deleteDataset(id: UUID) {
        guard canAccessStore(), storedDatasets.contains(where: { $0.id == id }) else { return }
        storedDatasets.removeAll(where: { $0.id == id })
        storedEvaluationRuns.removeAll(where: { $0.datasetID == id })
        persist()
    }

    public func deleteDatasetItem(datasetID: UUID, itemID: UUID) {
        guard canAccessStore(),
              let index = storedDatasets.firstIndex(where: { $0.id == datasetID }),
              let itemIndex = storedDatasets[index].items.firstIndex(where: { $0.id == itemID })
        else { return }
        storedDatasets[index].items.remove(at: itemIndex)
        storedDatasets[index].updatedAt = Date()
        persist()
    }

    @discardableResult
    public func createEvaluationRun(
        datasetID: UUID,
        name: String,
        linkTraceOutputs: Bool = true
    ) -> AgentEvaluationRun? {
        guard canAccessStore(),
              let dataset = storedDatasets.first(where: { $0.id == datasetID }), !dataset.items.isEmpty
        else { return nil }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }
        let runItems = dataset.items.map { item in
            let trace = linkTraceOutputs
                ? item.sourceTraceID.flatMap { id in storedTraces.first(where: { $0.id == id }) }
                : nil
            let sourceOutput: String?
            if let sourceObservationID = item.sourceObservationID {
                sourceOutput = trace?.observations.first { $0.id == sourceObservationID }?.output
            } else {
                sourceOutput = trace?.observations.last(where: { $0.output != nil })?.output
            }
            return AgentEvaluationRunItem(
                datasetItemID: item.id,
                input: item.input,
                expectedOutput: item.expectedOutput,
                actualOutput: sourceOutput,
                sourceTraceID: trace?.id
            )
        }
        let run = AgentEvaluationRun(
            datasetID: dataset.id,
            datasetName: dataset.name,
            name: trimmedName,
            status: runItems.allSatisfy({ $0.actualOutput != nil }) ? "ready_for_review" : "review",
            items: runItems
        )
        storedEvaluationRuns.insert(run, at: 0)
        persist()
        return run
    }

    @discardableResult
    public func setEvaluationRunItemOutput(runID: UUID, itemID: UUID, actualOutput: String?) -> Bool {
        guard canAccessStore(),
              let runIndex = storedEvaluationRuns.firstIndex(where: { $0.id == runID }),
              let itemIndex = storedEvaluationRuns[runIndex].items.firstIndex(where: { $0.id == itemID })
        else { return false }
        let output = clean(actualOutput)
        guard storedEvaluationRuns[runIndex].items[itemIndex].actualOutput != output else { return true }
        storedEvaluationRuns[runIndex].items[itemIndex].actualOutput = output
        storedEvaluationRuns[runIndex].items[itemIndex].scores = []
        updateEvaluationStatus(runIndex)
        persist()
        return true
    }

    public func deleteEvaluationRun(id: UUID) {
        guard canAccessStore(), storedEvaluationRuns.contains(where: { $0.id == id }) else { return }
        storedEvaluationRuns.removeAll { $0.id == id }
        persist()
    }

    @discardableResult
    public func scoreEvaluationRunItem(
        runID: UUID,
        itemID: UUID,
        name: String,
        value: Double,
        comment: String? = nil
    ) -> AgentEvaluationScore? {
        guard canAccessStore(), value.isFinite,
              let runIndex = storedEvaluationRuns.firstIndex(where: { $0.id == runID }),
              let itemIndex = storedEvaluationRuns[runIndex].items.firstIndex(where: { $0.id == itemID })
        else {
            return nil
        }
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }
        let score = AgentEvaluationScore(
            name: trimmedName,
            value: value,
            comment: clean(comment)
        )
        storedEvaluationRuns[runIndex].items[itemIndex].scores.append(score)
        updateEvaluationStatus(runIndex)
        persist()
        return score
    }

    @discardableResult
    public func runExactMatchEvaluation(runID: UUID) -> Int {
        guard canAccessStore(),
              let runIndex = storedEvaluationRuns.firstIndex(where: { $0.id == runID })
        else { return 0 }
        var run = storedEvaluationRuns[runIndex]
        var comparisonCount = 0
        for index in run.items.indices {
            guard let actual = run.items[index].actualOutput, let expected = run.items[index].expectedOutput else { continue }
            run.items[index].scores.removeAll { $0.source == "exact_match" && $0.name == "exact_match" }
            run.items[index].scores.append(AgentEvaluationScore(
                name: "exact_match",
                value: actual == expected ? 1 : 0,
                source: "exact_match"
            ))
            comparisonCount += 1
        }
        guard comparisonCount > 0 else { return 0 }
        storedEvaluationRuns[runIndex] = run
        updateEvaluationStatus(runIndex)
        persist()
        return comparisonCount
    }

    private func updateEvaluationStatus(_ index: Int) {
        let items = storedEvaluationRuns[index].items
        if !items.isEmpty, items.allSatisfy({ !$0.scores.isEmpty }) {
            storedEvaluationRuns[index].status = "scored"
            storedEvaluationRuns[index].finishedAt = storedEvaluationRuns[index].finishedAt ?? Date()
        } else {
            storedEvaluationRuns[index].status = items.allSatisfy { $0.actualOutput != nil } ? "ready_for_review" : "review"
            storedEvaluationRuns[index].finishedAt = nil
        }
    }

    public func search(
        query: String = "",
        status: String? = nil,
        agent: String? = nil,
        project: String? = nil,
        model: String? = nil,
        from: Date? = nil,
        to: Date? = nil
    ) -> [AgentTrace] {
        guard canAccessStore() else { return [] }
        let trimmedQuery = query.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedStatus = clean(status)
        let trimmedAgent = clean(agent)
        let trimmedProject = clean(project)
        let trimmedModel = clean(model)

        return storedTraces.filter { trace in
            if let from, trace.startedAt < from { return false }
            if let to, trace.startedAt > to { return false }
            if let trimmedStatus,
               !trace.status.localizedCaseInsensitiveContains(trimmedStatus) {
                return false
            }
            if let trimmedProject,
               trace.project?.localizedCaseInsensitiveCompare(trimmedProject) != .orderedSame {
                return false
            }
            if let trimmedModel,
               !trace.observations.contains(where: { $0.model?.localizedCaseInsensitiveCompare(trimmedModel) == .orderedSame }) {
                return false
            }
            if let trimmedAgent,
               !trace.agent.localizedCaseInsensitiveCompare(trimmedAgent).isSame {
                return false
            }
            guard !trimmedQuery.isEmpty else { return true }
            let searchable = [
                trace.agent,
                trace.id.uuidString,
                trace.session,
                trace.turnID ?? "",
                trace.project ?? "",
                trace.task ?? "",
                trace.status
            ] + trace.observations.flatMap { observation in
                [
                    observation.id.uuidString,
                    observation.name,
                    observation.input ?? "",
                    observation.output ?? "",
                    observation.model ?? "",
                    observation.error ?? ""
                ]
            }
            return searchable.contains { $0.localizedCaseInsensitiveContains(trimmedQuery) }
        }
    }

    public func exportTraces(_ ids: Set<UUID>) throws -> Data {
        guard canAccessStore() else { throw AgentObservabilityError.subscriptionRequired }
        let selected = storedTraces.filter { ids.contains($0.id) }
        guard selected.count == ids.count else { throw AgentObservabilityError.traceNotFound }
        let encoder = Self.makeEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(selected)
    }

    func exportJudgeFeedback(_ traceIDs: Set<UUID>) throws -> Data {
        guard canAccessStore() else { throw AgentObservabilityError.subscriptionRequired }
        let traces = storedTraces.filter { traceIDs.contains($0.id) }
        guard traces.count == traceIDs.count else { throw AgentObservabilityError.traceNotFound }
        let records = traces.flatMap { trace in
            trace.observations.enumerated().compactMap { index, observation -> AgentJudgeExport.Record? in
                guard let review = observation.judge,
                      let step = AgentJudgeInput(trace: trace, observation: observation) else { return nil }
                return AgentJudgeExport.Record(
                    traceId: trace.id, stepId: observation.id, stepIndex: index + 1, step: step,
                    aiJudge: review.result, humanFeedback: review.feedback,
                    effectiveScore: review.effectiveScore, preferenceLabel: review.outcome, timestamp: observation.endedAt
                )
            }
        }
        let dataset = AgentJudgeExport(
            schemaVersion: "1.0.0",
            exportedAt: Date(),
            guardrailThreshold: AgentJudgeReview.threshold,
            totalSteps: records.count,
            lowScoreCount: records.filter { $0.aiJudge.score < AgentJudgeReview.threshold }.count,
            humanOverrideCount: records.filter { $0.humanFeedback?.verdict == .override }.count,
            records: records
        )
        let encoder = Self.makeEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return try encoder.encode(dataset)
    }

    func latestUnreviewedJudgeFlag() -> (traceID: UUID, observationID: UUID)? {
        var latest: (traceID: UUID, observationID: UUID, evaluatedAt: Date)?
        for trace in traces {
            for observation in trace.observations {
                guard let review = observation.judge, review.isLowScore, review.feedback == nil else { continue }
                if let latest, latest.evaluatedAt >= review.result.evaluatedAt { continue }
                latest = (trace.id, observation.id, review.result.evaluatedAt)
            }
        }
        return latest.map { ($0.traceID, $0.observationID) }
    }

    private func canAccessStore() -> Bool {
        _ = revision
        guard canCapture else { return false }
        if !loaded {
            load()
            loaded = true
        }
        return true
    }

    private func load() {
        guard FileManager.default.fileExists(atPath: storageURL.path) else { return }
        guard let data = try? Data(contentsOf: storageURL, options: .mappedIfSafe),
              let decoded = Self.decodeSnapshot(from: data) else {
            canWriteSnapshot = false
            storedWarning = .unreadableSnapshot
            return
        }
        storedTraces = decoded.traces
        storedPrompts = decoded.prompts
        storedDatasets = decoded.datasets
        storedEvaluationRuns = decoded.evaluationRuns
        sortAndTrim()
    }

    private nonisolated static func decodeSnapshot(from data: Data) -> AgentObservabilitySnapshot? {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let value = try container.decode(String.self)
            if let date = parseTimestamp(value) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid ISO 8601 timestamp")
        }
        if let snapshot = try? decoder.decode(AgentObservabilitySnapshot.self, from: data) {
            return snapshot
        }
        guard let legacyTraces = try? decoder.decode([AgentTrace].self, from: data) else { return nil }
        return AgentObservabilitySnapshot(
            traces: legacyTraces,
            prompts: [],
            datasets: [],
            evaluationRuns: []
        )
    }

    nonisolated static func parseTimestamp(_ value: String) -> Date? {
        (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(value))
            ?? (try? Date.ISO8601FormatStyle(includingFractionalSeconds: false).parse(value))
    }

    private nonisolated static func makeEncoder() -> JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(Date.ISO8601FormatStyle(includingFractionalSeconds: true).format(date))
        }
        return encoder
    }

    private func persist() {
        defer { revision &+= 1 }
        guard canCapture, canWriteSnapshot else { return }
        do {
            let directory = storageURL.deletingLastPathComponent()
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
            let snapshot = AgentObservabilitySnapshot(
                traces: storedTraces,
                prompts: storedPrompts,
                datasets: storedDatasets,
                evaluationRuns: storedEvaluationRuns
            )
            let data = try Self.makeEncoder().encode(snapshot)
            let temporary = directory.appendingPathComponent(".agent-observability-\(UUID().uuidString).tmp")
            defer { try? FileManager.default.removeItem(at: temporary) }
            guard FileManager.default.createFile(
                atPath: temporary.path, contents: data, attributes: [.posixPermissions: 0o600]
            ), Darwin.rename(temporary.path, storageURL.path) == 0 else {
                storedWarning = .writeFailed
                return
            }
            storedWarning = nil
        } catch {
            storedWarning = .writeFailed
        }
    }

    private func sortAndTrim() {
        storedTraces.sort { $0.startedAt > $1.startedAt }
        if storedTraces.count > maximumTraceCount {
            storedTraces = Array(storedTraces.prefix(maximumTraceCount))
        }
        var remainingObservations = 10_000
        for index in storedTraces.indices {
            guard remainingObservations > 0 else {
                storedTraces.removeSubrange(index...)
                break
            }
            let count = storedTraces[index].observations.count
            let retained = min(500, remainingObservations)
            if count > retained {
                storedTraces[index].observations.removeFirst(count - retained)
            }
            remainingObservations -= min(count, retained)
        }
    }

    private func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private func safeIdentifier(_ rawValue: String?, limit: Int = 64) -> String? {
        guard let value = captureText(rawValue, limit: limit),
              value.wholeMatch(of: /[\p{L}\p{N}_.:-]+/) != nil else { return nil }
        return value
    }

    private func captureText(_ value: String?, limit: Int = 8_192) -> String? {
        guard let value = clean(value) else { return nil }
        var text = String(decoding: value.utf8.prefix(32_768), as: UTF8.self)
        for (pattern, replacement) in Self.redactionPatterns {
            let span = NSRange(text.startIndex..<text.endIndex, in: text)
            text = pattern.stringByReplacingMatches(in: text, range: span, withTemplate: replacement)
        }
        return clean(String(decoding: text.utf8.prefix(limit), as: UTF8.self))
    }

    private static let redactionPatterns: [(NSRegularExpression, String)] = [
        (#"(?s)-----BEGIN [A-Z ]*PRIVATE KEY-----.*?(?:-----END [A-Z ]*PRIVATE KEY-----|$)"#, "[REDACTED]"),
        (#"(?i)\b(bearer\s+)[a-z0-9._~+/=-]+"#, "$1[REDACTED]"),
        (#"(?i)((?:api[-_ ]?key|authorization|password|passwd|client[-_ ]?secret|access[-_ ]?token|refresh[-_ ]?token|secret|token)[\"']?\s*[:=]\s*)(\"|')(?:\\.|[^\r\n])*?\2"#, "$1$2[REDACTED]$2"),
        (#"(?i)((?:api[-_ ]?key|authorization|password|passwd|client[-_ ]?secret|access[-_ ]?token|refresh[-_ ]?token|secret|token)[\"']?\s*[:=][ \t]*)(?![ \t\"']|\[REDACTED\])[^\s,;}]+(?=$|[\s,;}])"#, "$1[REDACTED]"),
        (#"\b(?:sk-(?:ant-|proj-)?[a-zA-Z0-9_-]{12,}|gh[opusr]_[a-zA-Z0-9]{12,}|github_pat_[a-zA-Z0-9_]{12,}|AKIA[A-Z0-9]{16})\b"#, "[REDACTED]")
    ].compactMap { pattern, replacement in
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        return (regex, replacement)
    }

    private func normalizedLabels(_ labels: [String]) -> [String] {
        var seen = Set<String>()
        return labels.compactMap { label in
            let trimmed = label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmed.isEmpty, seen.insert(trimmed.lowercased()).inserted else { return nil }
            return trimmed
        }
    }

    private func inferredKind(model: String?, step: String?) -> AgentObservationKind {
        if clean(model) != nil { return .generation }
        if let step = clean(step)?.lowercased(),
           step.contains("tool") || step.contains("command") {
            return .tool
        }
        return .event
    }

    private static func isTerminalStatus(_ status: String) -> Bool {
        let normalized = status.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let terminalStatuses = [
            "idle", "done", "completed", "complete", "finished",
            "failed", "error", "cancelled", "canceled", "stopped"
        ]
        return terminalStatuses.contains(normalized)
            || terminalStatuses.contains(where: { normalized.hasPrefix("\($0)_") || normalized.hasPrefix("\($0)-") })
    }
}

private struct AgentObservabilitySnapshot: Codable {
    var traces: [AgentTrace]
    var prompts: [AgentPrompt]
    var datasets: [AgentDataset]
    var evaluationRuns: [AgentEvaluationRun]
}

private extension ComparisonResult {
    var isSame: Bool { self == .orderedSame }
}
