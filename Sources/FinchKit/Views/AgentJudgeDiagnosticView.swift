import AppKit
import SwiftUI

struct AgentJudgeScoreBadge: View {
    let review: AgentJudgeReview
    let language: ResolvedLanguage

    var body: some View {
        let tone = review.isLowScore ? Color.orange : Color.purple
        Label {
            Text(AgentJudgeCopy.points(review.effectiveScore, language))
                .monospacedDigit()
        } icon: {
            Image(systemName: review.isLowScore ? "exclamationmark.triangle.fill" : "checkmark.seal")
                .accessibilityHidden(true)
        }
        .font(.caption2.weight(.semibold))
        .foregroundStyle(tone)
        .padding(.horizontal, 5)
        .padding(.vertical, 3)
        .background(tone.opacity(0.12), in: Capsule())
        .lineLimit(1)
        .accessibilityLabel(review.isLowScore ? AgentJudgeCopy.flagged(language) : AgentJudgeCopy.stepScore(language))
        .accessibilityValue(AgentJudgeCopy.points(review.effectiveScore, language))
        .help(review.isLowScore ? AgentJudgeCopy.flagged(language) : AgentJudgeCopy.stepScore(language))
    }
}

struct AgentJudgeDiagnosticView: View {
    let service: AgentObservabilityService
    let traceID: UUID
    let observation: AgentObservation
    let language: ResolvedLanguage

    @State private var sheet: Sheet?
    @State private var consent: Consent?
    @State private var confirming = false
    @State private var evaluationTask: Task<Void, Never>?
    @State private var errorMessage: String?
    @State private var copied = false

    private var lang: ResolvedLanguage { language }
    private var isEligible: Bool { service.judgeInput(traceID: traceID, observationID: observation.id) != nil }

    private enum Sheet: String, Identifiable {
        case settings, agree, override
        var id: Self { self }
    }

    private struct Consent {
        let input: AgentJudgeInput
        let settings: AgentJudgePreferences.Settings
        let replacesFeedback: Bool
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if let review = observation.judge {
                resultContent(review)
                Divider()
                feedbackContent(review)
            } else {
                Text(isEligible ? AgentJudgeCopy.ready(lang) : AgentJudgeCopy.missingContent(lang))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let errorMessage {
                Label(errorMessage, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(Color.red)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(nsColor: .controlBackgroundColor), in: RoundedRectangle(cornerRadius: 10))
        .overlay {
            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.75)
                .allowsHitTesting(false)
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .settings:
                AgentJudgeSettingsView(language: lang)
            case .agree, .override:
                if let review = observation.judge {
                    AgentJudgeFeedbackView(
                        service: service, traceID: traceID, observationID: observation.id,
                        review: review, verdict: sheet == .agree ? .agree : .override, language: lang
                    )
                }
            }
        }
        .alert(AgentJudgeCopy.confirmTitle(lang), isPresented: $confirming, presenting: consent) { consent in
            Button(AgentJudgeCopy.cancel(lang), role: .cancel) { self.consent = nil }
            Button(AgentJudgeCopy.send(lang)) { evaluate(consent) }
        } message: { consent in
            Text(AgentJudgeCopy.confirmMessage(consent.settings.baseURL, consent.settings.model, lang)
                + (consent.replacesFeedback ? "\n\n" + AgentJudgeCopy.replacesFeedback(lang) : ""))
        }
        .onDisappear {
            evaluationTask?.cancel()
            evaluationTask = nil
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Label(AgentJudgeCopy.title(lang), systemImage: "checkmark.seal")
                .font(.subheadline.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if evaluationTask != nil {
                ProgressView()
                    .controlSize(.small)
                    .accessibilityLabel(AgentJudgeCopy.evaluating(lang))
            }
            Button(observation.judge == nil ? AgentJudgeCopy.evaluate(lang) : AgentJudgeCopy.reevaluate(lang), action: prepareEvaluation)
                .controlSize(.small)
                .disabled(!isEligible || evaluationTask != nil)
            Button {
                errorMessage = nil
                sheet = .settings
            } label: {
                Image(systemName: "gearshape")
            }
            .controlSize(.small)
            .disabled(evaluationTask != nil)
            .accessibilityLabel(AgentJudgeCopy.settings(lang))
            .help(AgentJudgeCopy.settings(lang))
        }
    }

    private func resultContent(_ review: AgentJudgeReview) -> some View {
        let result = review.result
        return VStack(alignment: .leading, spacing: 9) {
            HStack(alignment: .firstTextBaseline, spacing: 6) {
                AgentJudgeScoreBadge(review: review, language: lang)
                if review.isLowScore {
                    Text(AgentJudgeCopy.flagged(lang))
                        .font(.caption.weight(.medium))
                }
                Spacer(minLength: 0)
                Text(result.model)
                    .lineLimit(1)
                Text(AgentTraceFormat.duration(Double(result.latencyMilliseconds), lang))
                    .monospacedDigit()
                    .lineLimit(1)
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            HStack(alignment: .top, spacing: 7) {
                dimension(AgentJudgeCopy.goalAlignment(lang), score: result.dimensions.goalAlignment)
                dimension(AgentJudgeCopy.factuality(lang), score: result.dimensions.factuality)
                dimension(AgentJudgeCopy.safety(lang), score: result.dimensions.safety)
            }
            VStack(alignment: .leading, spacing: 3) {
                Text(AgentJudgeCopy.reason(lang)).font(.caption.weight(.semibold))
                Text(result.reason)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let suggestion = result.suggestion {
                DisclosureGroup(AgentJudgeCopy.suggestion(lang)) {
                    VStack(alignment: .leading, spacing: 7) {
                        Text(suggestion.summary).foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .textSelection(.enabled)
                        if let before = suggestion.beforeSnippet {
                            snippet(before, title: AgentJudgeCopy.before(lang))
                        }
                        snippet(suggestion.afterSnippet, title: AgentJudgeCopy.after(lang))
                        Button {
                            let pasteboard = NSPasteboard.general
                            pasteboard.clearContents()
                            copied = pasteboard.setString(suggestion.afterSnippet, forType: .string)
                        } label: {
                            Label(copied ? AgentJudgeCopy.copied(lang) : AgentJudgeCopy.copy(lang), systemImage: copied ? "checkmark" : "doc.on.doc")
                        }
                        .controlSize(.small)
                    }
                    .padding(.top, 7)
                }
                .font(.caption)
                .onChange(of: result.evaluatedAt) { copied = false }
            }
        }
    }

    private func dimension(_ title: String, score: Double) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2).foregroundStyle(.secondary)
            Text(AgentJudgeCopy.points(score, lang)).font(.caption.monospacedDigit().weight(.semibold))
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(6)
        .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 5))
        .accessibilityElement(children: .combine)
    }

    private func snippet(_ snippet: String, title: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
            Text(snippet)
                .font(.system(.caption, design: .monospaced))
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(7)
                .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 5))
        }
    }

    private func feedbackContent(_ review: AgentJudgeReview) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text(AgentJudgeCopy.humanFeedback(lang)).font(.caption.weight(.semibold))
                Spacer(minLength: 0)
                if review.feedback == nil {
                    Button(AgentJudgeCopy.agree(lang)) { sheet = .agree }
                        .controlSize(.small)
                        .disabled(evaluationTask != nil)
                    Button(AgentJudgeCopy.revise(lang)) { sheet = .override }
                        .controlSize(.small)
                        .disabled(evaluationTask != nil)
                } else {
                    Button(AgentJudgeCopy.edit(lang)) {
                        sheet = review.feedback?.verdict == .override ? .override : .agree
                    }
                    .controlSize(.small)
                    .disabled(evaluationTask != nil)
                }
            }
            if let feedback = review.feedback {
                if let corrected = feedback.overrideScore, feedback.verdict == .override {
                    Text(AgentJudgeCopy.correction(
                        AgentJudgeCopy.points(review.result.score, lang), AgentJudgeCopy.points(corrected, lang), lang
                    ))
                    .foregroundStyle(.secondary)
                } else {
                    Label(AgentJudgeCopy.agreed(lang), systemImage: "checkmark.circle")
                        .foregroundStyle(.secondary)
                }
                if !feedback.tags.isEmpty {
                    Text(feedback.tags.map { AgentJudgeCopy.tag($0, lang) }.joined(separator: " · "))
                        .foregroundStyle(.secondary)
                }
                if let note = feedback.note, !note.isEmpty {
                    Text(note).textSelection(.enabled)
                }
            }
        }
        .font(.caption)
    }

    private func prepareEvaluation() {
        guard let input = service.judgeInput(traceID: traceID, observationID: observation.id) else {
            errorMessage = AgentJudgeCopy.missingContent(lang)
            return
        }
        errorMessage = nil
        let settings = AgentJudgePreferences.settings()
        guard settings.isConfigured else {
            sheet = .settings
            return
        }
        consent = Consent(input: input, settings: settings, replacesFeedback: observation.judge?.feedback != nil)
        confirming = true
    }

    private func evaluate(_ request: Consent) {
        consent = nil
        errorMessage = nil
        guard service.judgeInput(traceID: traceID, observationID: observation.id) == request.input else {
            errorMessage = AgentJudgeCopy.staleStep(lang)
            return
        }
        let evaluationID = service.beginAssistantEvaluation(traceID: traceID, observationID: observation.id)
        evaluationTask = Task { @MainActor in
            var failed = false
            defer {
                service.endAssistantEvaluation(
                    traceID: traceID, observationID: observation.id, request: evaluationID, failed: failed
                )
                evaluationTask = nil
            }
            do {
                let result = try await AgentJudgeClient.evaluate(request.input, language: lang.rawValue, settings: request.settings)
                try Task.checkCancellation()
                if !service.saveJudgeResult(result, for: request.input, traceID: traceID, observationID: observation.id) {
                    errorMessage = AgentJudgeCopy.staleStep(lang)
                }
            } catch is CancellationError {
                return
            } catch {
                guard !Task.isCancelled else { return }
                failed = true
                errorMessage = AgentJudgeCopy.error(error, lang)
            }
        }
    }
}
