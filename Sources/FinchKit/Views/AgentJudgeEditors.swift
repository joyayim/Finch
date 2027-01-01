import SwiftUI

struct AgentJudgeFeedbackView: View {
    let service: AgentObservabilityService
    let traceID: UUID
    let observationID: UUID
    let review: AgentJudgeReview
    let language: ResolvedLanguage

    @Environment(\.dismiss) private var dismiss
    @State private var verdict: AgentJudgeVerdict
    @State private var revisedScore: String
    @State private var tags: Set<AgentJudgeTag>
    @State private var note: String
    @State private var failed = false

    private var lang: ResolvedLanguage { language }
    private var score: Double? {
        guard let score = Double(revisedScore.trimmingCharacters(in: .whitespacesAndNewlines)),
              (0...1).contains(score) else { return nil }
        return score
    }

    init(
        service: AgentObservabilityService, traceID: UUID, observationID: UUID,
        review: AgentJudgeReview, verdict: AgentJudgeVerdict, language: ResolvedLanguage
    ) {
        self.service = service
        self.traceID = traceID
        self.observationID = observationID
        self.review = review
        self.language = language
        _verdict = State(initialValue: verdict)
        _revisedScore = State(initialValue: String(review.feedback?.overrideScore ?? review.result.score))
        _tags = State(initialValue: Set(review.feedback?.tags ?? []))
        _note = State(initialValue: review.feedback?.note ?? "")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    Text(AgentJudgeCopy.humanFeedback(lang)).font(.headline)
                    LabeledContent(AgentJudgeCopy.originalScore(lang), value: AgentJudgeCopy.points(review.result.score, lang))
                    Picker(AgentJudgeCopy.verdict(lang), selection: $verdict) {
                        Text(AgentJudgeCopy.agree(lang)).tag(AgentJudgeVerdict.agree)
                        Text(AgentJudgeCopy.revise(lang)).tag(AgentJudgeVerdict.override)
                    }
                    .pickerStyle(.segmented)
                    if verdict == .override {
                        LabeledContent(AgentJudgeCopy.revisedScore(lang)) {
                            TextField("0–1", text: $revisedScore)
                                .frame(width: 95)
                                .accessibilityLabel(AgentJudgeCopy.revisedScore(lang))
                        }
                        Text(AgentJudgeCopy.originalPreserved(lang))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    VStack(alignment: .leading, spacing: 6) {
                        Text(AgentJudgeCopy.attribution(lang)).font(.subheadline.weight(.semibold))
                        ForEach(AgentJudgeTag.allCases) { tag in
                            Toggle(AgentJudgeCopy.tag(tag, lang), isOn: Binding(
                                get: { tags.contains(tag) },
                                set: { if $0 { tags.insert(tag) } else { tags.remove(tag) } }
                            ))
                            .toggleStyle(.checkbox)
                        }
                    }
                    TextField(AgentJudgeCopy.note(lang), text: $note, axis: .vertical)
                        .lineLimit(3...6)
                    if failed {
                        Text(AgentJudgeCopy.staleStep(lang)).font(.caption).foregroundStyle(.red)
                    }
                }
                .padding(20)
            }
            .frame(maxHeight: 470)
            Divider()
            HStack {
                Spacer()
                Button(AgentJudgeCopy.cancel(lang), role: .cancel) { dismiss() }
                Button(AgentJudgeCopy.save(lang), action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(verdict == .override && score == nil)
            }
            .padding(16)
        }
        .textFieldStyle(.roundedBorder)
        .frame(width: 420)
    }

    private func save() {
        if service.setJudgeFeedback(
            traceID: traceID, observationID: observationID, result: review.result,
            verdict: verdict, overrideScore: verdict == .override ? score : nil,
            tags: AgentJudgeTag.allCases.filter { tags.contains($0) }, note: note
        ) {
            dismiss()
        } else {
            failed = true
        }
    }
}

struct AgentJudgeSettingsView: View {
    let language: ResolvedLanguage

    @Environment(\.dismiss) private var dismiss
    @State private var settings: AgentJudgePreferences.Settings
    @State private var baseURL: String
    @State private var model: String
    @State private var apiKey = ""
    @State private var errorMessage: String?

    private var lang: ResolvedLanguage { language }

    init(language: ResolvedLanguage) {
        self.language = language
        let settings = AgentJudgePreferences.settings()
        _settings = State(initialValue: settings)
        _baseURL = State(initialValue: settings.baseURL)
        _model = State(initialValue: settings.model)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Label(AgentJudgeCopy.settings(lang), systemImage: "checkmark.seal")
                    .font(.headline)
                Text(AgentJudgeCopy.settingsDescription(lang))
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 9) {
                    GridRow {
                        Text(AgentJudgeCopy.endpoint(lang)).font(.subheadline)
                        TextField("https://api.openai.com/v1", text: $baseURL)
                            .accessibilityLabel(AgentJudgeCopy.endpoint(lang))
                    }
                    GridRow {
                        Text(AgentJudgeCopy.model(lang)).font(.subheadline)
                        TextField("gpt-4o-mini", text: $model)
                            .accessibilityLabel(AgentJudgeCopy.model(lang))
                    }
                    GridRow {
                        Text(AgentJudgeCopy.key(lang)).font(.subheadline)
                        SecureField(settings.hasAPIKey ? AgentJudgeCopy.keyConfigured(lang) : AgentJudgeCopy.key(lang), text: $apiKey)
                            .accessibilityLabel(AgentJudgeCopy.key(lang))
                    }
                }
                if settings.hasStoredAPIKey {
                    HStack(alignment: .firstTextBaseline, spacing: 8) {
                        Text(AgentJudgeCopy.keychain(lang))
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer(minLength: 0)
                        Button(AgentJudgeCopy.removeKey(lang), role: .destructive, action: removeKey)
                            .controlSize(.small)
                    }
                } else {
                    Text(AgentJudgeCopy.keychain(lang))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                if let errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.circle")
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(20)
            Divider()
            HStack {
                Spacer()
                Button(AgentJudgeCopy.cancel(lang), role: .cancel) { dismiss() }
                Button(AgentJudgeCopy.save(lang), action: save)
                    .keyboardShortcut(.defaultAction)
                    .disabled(baseURL.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(16)
        }
        .textFieldStyle(.roundedBorder)
        .frame(width: 460)
    }

    private func save() {
        do {
            try AgentJudgePreferences.save(baseURL: baseURL, model: model, apiKey: apiKey)
            dismiss()
        } catch {
            errorMessage = AgentJudgeCopy.error(error, lang, isSettings: true)
        }
    }

    private func removeKey() {
        do {
            try AgentJudgePreferences.removeAPIKey()
            settings = AgentJudgePreferences.settings()
            errorMessage = nil
        } catch {
            errorMessage = AgentJudgeCopy.error(error, lang, isSettings: true)
        }
    }
}
