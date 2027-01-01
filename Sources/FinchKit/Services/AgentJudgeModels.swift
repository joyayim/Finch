import Foundation

struct AgentJudgeInput: Codable, Equatable, Sendable {
    let title: String
    let goal: String?
    let input: String?
    let output: String?
    let status: String
    let error: String?
    let durationMilliseconds: Double

    init?(trace: AgentTrace, observation: AgentObservation) {
        guard observation.name != "local_activity",
              trace.task?.nilIfBlank != nil || observation.input?.nilIfBlank != nil,
              observation.output?.nilIfBlank != nil || observation.error?.nilIfBlank != nil else { return nil }
        title = observation.name
        goal = trace.task
        input = observation.input
        output = observation.output
        status = observation.status
        error = observation.error
        durationMilliseconds = observation.durationMilliseconds
    }

    init(title: String, goal: String?, input: String?, output: String?, status: String, error: String?, durationMilliseconds: Double) {
        self.title = title
        self.goal = goal
        self.input = input
        self.output = output
        self.status = status
        self.error = error
        self.durationMilliseconds = durationMilliseconds
    }
}

struct AgentJudgeDimensions: Codable, Equatable, Sendable {
    let goalAlignment: Double
    let factuality: Double
    let safety: Double
}

struct AgentJudgeSuggestion: Codable, Equatable, Sendable {
    let summary: String
    let beforeSnippet: String?
    let afterSnippet: String
}

struct AgentJudgeResult: Codable, Equatable, Sendable {
    let score: Double
    let dimensions: AgentJudgeDimensions
    let reason: String
    let suggestion: AgentJudgeSuggestion?
    let model: String
    let latencyMilliseconds: Int
    let evaluatedAt: Date
}

enum AgentJudgeVerdict: String, Codable, CaseIterable, Identifiable, Sendable {
    case agree, override

    var id: Self { self }
}

enum AgentJudgeTag: String, Codable, CaseIterable, Identifiable, Sendable {
    case ignoredConstraint = "ignored_constraint"
    case judgeError = "judge_error"
    case ambiguousPrompt = "ambiguous_prompt"
    case missingContext = "missing_context"
    case toolNoise = "tool_noise"

    var id: Self { self }
}

struct AgentJudgeFeedback: Codable, Equatable, Sendable {
    let verdict: AgentJudgeVerdict
    let overrideScore: Double?
    let tags: [AgentJudgeTag]
    let note: String?
    let updatedAt: Date
}

struct AgentJudgeReview: Codable, Equatable, Sendable {
    static let threshold = 0.6

    let result: AgentJudgeResult
    var feedback: AgentJudgeFeedback?

    var effectiveScore: Double { feedback?.overrideScore ?? result.score }
    var isLowScore: Bool { effectiveScore < Self.threshold }
    var outcome: AgentJudgePreferenceLabel {
        switch feedback?.verdict {
        case .agree: .aligned
        case .override: .humanCorrected
        case nil: result.score < Self.threshold ? .autoFlaggedLow : .autoPassed
        }
    }
}

enum AgentJudgePreferenceLabel: String, Codable, Sendable {
    case aligned
    case humanCorrected = "human_corrected"
    case autoFlaggedLow = "auto_flagged_low"
    case autoPassed = "auto_passed"
}

struct AgentJudgeExport: Codable, Sendable {
    struct Record: Codable, Sendable {
        let traceId: UUID
        let stepId: UUID
        let stepIndex: Int
        let step: AgentJudgeInput
        let aiJudge: AgentJudgeResult
        let humanFeedback: AgentJudgeFeedback?
        let effectiveScore: Double
        let preferenceLabel: AgentJudgePreferenceLabel
        let timestamp: Date
    }

    let schemaVersion: String
    let exportedAt: Date
    let guardrailThreshold: Double
    let totalSteps: Int
    let lowScoreCount: Int
    let humanOverrideCount: Int
    let records: [Record]
}
