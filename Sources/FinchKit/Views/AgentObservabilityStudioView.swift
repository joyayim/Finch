import Foundation
import SwiftUI

enum AgentObservabilityStudioSection: String, Hashable {
    case prompts
    case datasets
    case evaluations
}

@MainActor
struct AgentObservabilityStudioView: View {
    let service: AgentObservabilityService
    let language: ResolvedLanguage
    let section: AgentObservabilityStudioSection

    var body: some View {
        switch section {
        case .prompts:
            AgentPromptStudio(service: service, language: language)
        case .datasets:
            AgentDatasetStudio(service: service, language: language)
        case .evaluations:
            AgentEvaluationStudio(service: service, language: language)
        }
    }
}

struct AgentStudioSidebar<Rows: View>: View {
    let title: String
    let actionTitle: String
    let actionDisabled: Bool
    let onAdd: () -> Void
    let selection: Binding<UUID?>
    @ViewBuilder let rows: () -> Rows

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(title).font(.headline)
                Spacer()
                Button(action: onAdd) { Label(actionTitle, systemImage: "plus") }
                    .labelStyle(.iconOnly)
                    .help(actionTitle)
                    .disabled(actionDisabled)
            }
            .padding(12)
            List(selection: selection) {
                rows()
            }
            .listStyle(.sidebar)
        }
        .frame(minWidth: 180, idealWidth: 225, maxWidth: 285)
    }
}

struct AgentStudioRow: View {
    let title: String
    let subtitle: String
    let symbol: String

    var body: some View {
        Label {
            VStack(alignment: .leading, spacing: 3) {
                Text(title).lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        } icon: {
            Image(systemName: symbol)
        }
        .padding(.vertical, 4)
    }
}

struct AgentStudioTextBlock: View {
    let title: String
    let value: String?
    let fallback: String

    var body: some View {
        GroupBox {
            Text(value ?? fallback)
                .font(.system(.body, design: .monospaced))
                .foregroundStyle(value == nil ? Color.secondary : Color.primary)
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, 5)
        } label: {
            Text(title)
        }
    }
}

struct AgentStudioEditor: View {
    let title: String
    @Binding var text: String
    var minimumHeight: CGFloat = 100

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.subheadline.weight(.semibold))
            TextEditor(text: $text)
                .font(.system(.body, design: .monospaced))
                .padding(6)
                .frame(minHeight: minimumHeight)
                .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(.quaternary))
                .accessibilityLabel(title)
        }
    }
}

struct AgentStudioForm<Content: View>: View {
    let title: String
    let language: ResolvedLanguage
    let canSave: Bool
    let onCancel: () -> Void
    let onSave: () -> Void
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.title2.bold()).padding(20)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: 13, content: content)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(20)
            }
            Divider()
            HStack {
                Spacer()
                Button(studioText(language, "Cancel", "取消"), action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(studioText(language, "Save", "保存"), action: onSave)
                    .keyboardShortcut(.defaultAction)
                    .buttonStyle(.borderedProminent)
                    .disabled(!canSave)
            }
            .padding(20)
        }
        .frame(width: 515, height: 505)
    }
}

func studioText(_ language: ResolvedLanguage, _ en: String, _ zhHans: String, _ zhHant: String? = nil, _ ja: String? = nil) -> String {
    LocalizedText(zhHans, zhHant ?? zhHans, en, ja ?? en)(language)
}

func studioTrim(_ value: String) -> String {
    value.trimmingCharacters(in: .whitespacesAndNewlines)
}

func studioOptional(_ value: String) -> String? {
    studioTrim(value).isEmpty ? nil : value
}

private struct AgentPromptStudio: View {
    let service: AgentObservabilityService
    let language: ResolvedLanguage
    @State private var selection: UUID?
    @State private var versionSelection: UUID?
    @State private var previewValues: [String: String] = [:]
    @State private var editor: PromptDraft?
    @State private var pendingDeletion: AgentPrompt?
    @State private var labelEditorShown = false
    @State private var labelName = ""

    private var prompt: AgentPrompt? { service.prompts.first { $0.id == selection } }
    private var selectedVersion: AgentPromptVersion? {
        prompt?.versions.first { $0.id == versionSelection } ?? prompt?.latestVersion
    }

    var body: some View {
        HSplitView {
            AgentStudioSidebar(title: tr("Prompts", "提示词"), actionTitle: tr("Create prompt", "新建提示词"), actionDisabled: false, onAdd: {
                editor = PromptDraft()
            }, selection: $selection) {
                ForEach(service.prompts.sorted { $0.updatedAt > $1.updatedAt }) { prompt in
                    AgentStudioRow(
                        title: prompt.name,
                        subtitle: tr("Versions: \(prompt.versions.count)", "版本：\(prompt.versions.count)"),
                        symbol: "doc.text"
                    )
                    .tag(prompt.id)
                }
            }
            if let prompt, let selectedVersion {
                ScrollView {
                    details(prompt, selectedVersion)
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minWidth: 375)
            } else {
                ContentUnavailableView(tr("No prompt selected", "未选择提示词"), systemImage: "doc.text", description: Text(tr(
                    "Create a prompt to keep versions and preview templates.", "创建提示词，保存历史版本并预览模板。"
                )))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { selection = selection ?? service.prompts.first?.id }
        .onChange(of: selectedVersion?.id, initial: true) { _, _ in
            previewValues = selectedVersion?.variables ?? [:]
        }
        .sheet(item: $editor) { draft in
            PromptEditor(draft: draft, language: language, existingNames: service.prompts.map(\.name)) { updated in
                guard let saved = service.savePrompt(
                    name: updated.name,
                    template: updated.template,
                    variables: updated.savedVariables,
                    model: studioOptional(updated.model)
                ) else { return }
                selection = saved.id
                versionSelection = saved.latestVersion?.id
                editor = nil
            }
        }
        .alert(tr("Delete prompt?", "删除提示词？"), isPresented: deletionPresented, presenting: pendingDeletion) { target in
            Button(tr("Delete", "删除"), role: .destructive) {
                service.deletePrompt(id: target.id)
                if selection == target.id { selection = service.prompts.first?.id }
            }
            Button(tr("Cancel", "取消"), role: .cancel) {}
        } message: { target in
            Text(tr("All versions of \(target.name) will be deleted.", "将删除 \(target.name) 的全部版本。"))
        }
    }

    private var deletionPresented: Binding<Bool> {
        Binding(get: { pendingDeletion != nil }, set: { if !$0 { pendingDeletion = nil } })
    }

    private func details(_ prompt: AgentPrompt, _ version: AgentPromptVersion) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(prompt.name).font(.title2.bold()).lineLimit(1)
                Spacer()
                Button(tr("New version", "新建版本")) { editor = PromptDraft(prompt: prompt, version: version) }
                Button(role: .destructive) { pendingDeletion = prompt } label: {
                    Label(tr("Delete prompt", "删除提示词"), systemImage: "trash").labelStyle(.iconOnly)
                }
                .help(tr("Delete prompt", "删除提示词"))
            }
            HStack {
                Picker(tr("Version", "版本"), selection: Binding(
                    get: { version.id },
                    set: { versionSelection = $0 }
                )) {
                    ForEach(prompt.versions.sorted { $0.number > $1.number }) { item in
                        Text("v\(item.number) · \(item.createdAt.formatted(.dateTime.month().day().hour().minute().locale(language.locale)))")
                            .tag(item.id)
                    }
                }
                if let model = version.model {
                    Text(model).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button(tr("Assign label", "设置标签")) {
                    labelName = ""
                    labelEditorShown = true
                }
                .popover(isPresented: $labelEditorShown, arrowEdge: .bottom) {
                    VStack(alignment: .leading, spacing: 10) {
                        Text(tr("Label v\(version.number)", "为 v\(version.number) 设置标签")).font(.headline)
                        TextField(tr("Label name (e.g. production)", "标签名称（例如 production）"), text: $labelName)
                            .textFieldStyle(.roundedBorder)
                        Text(tr("If the label already exists, it moves to this version.", "如标签已存在，将移至这个版本。"))
                            .font(.caption).foregroundStyle(.secondary)
                        HStack {
                            Spacer()
                            Button(tr("Assign", "设置")) {
                                if service.setPromptLabel(promptID: prompt.id, versionID: version.id, label: labelName) {
                                    labelEditorShown = false
                                }
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(studioTrim(labelName).isEmpty)
                        }
                    }
                    .padding(14)
                    .frame(width: 285)
                }
            }
            if !prompt.labels.isEmpty {
                Menu {
                    ForEach(prompt.labels, id: \.self) { label in
                        if let labeledVersion = prompt.version(forLabel: label) {
                            Button("\(label) · v\(labeledVersion.number)") { versionSelection = labeledVersion.id }
                        }
                    }
                } label: {
                    let current = prompt.labels.filter { prompt.version(forLabel: $0)?.id == version.id }
                    Label(current.isEmpty ? tr("Version labels", "版本标签") : current.joined(separator: ", "), systemImage: "tag")
                }
                .fixedSize()
            }
            AgentStudioTextBlock(title: tr("Template", "模板"), value: version.template, fallback: "")
            Text(tr("Template preview", "模板预览")).font(.headline)
            Text(tr("Variables are substituted locally. No model is called.", "仅在本地替换变量，不调用模型。"))
                .font(.caption).foregroundStyle(.secondary)
            ForEach(AgentPromptTemplate.variables(in: version.template), id: \.self) { key in
                TextField(key, text: Binding(get: { previewValues[key] ?? "" }, set: { previewValues[key] = $0 }))
                    .textFieldStyle(.roundedBorder)
            }
            AgentStudioTextBlock(
                title: tr("Rendered prompt", "渲染结果"),
                value: AgentPromptTemplate.render(version.template, using: previewValues),
                fallback: ""
            )
        }
    }

    private func tr(_ en: String, _ zh: String) -> String { studioText(language, en, zh) }
}

private struct PromptDraft: Identifiable {
    let id = UUID()
    var name = ""
    var template = ""
    var model = ""
    var values: [String: String] = [:]
    var isVersion = false

    init() {}

    init(prompt: AgentPrompt, version: AgentPromptVersion) {
        name = prompt.name
        template = version.template
        model = version.model ?? ""
        values = version.variables
        isVersion = true
    }

    var savedVariables: [String: String] {
        let variableNames = Set(AgentPromptTemplate.variables(in: template))
        return values.filter { variableNames.contains($0.key) && !$0.value.isEmpty }
    }

}

private struct PromptEditor: View {
    @State var draft: PromptDraft
    let language: ResolvedLanguage
    let existingNames: [String]
    let onSave: (PromptDraft) -> Void
    @Environment(\.dismiss) private var dismiss

    private var isDuplicate: Bool {
        !draft.isVersion && existingNames.contains { $0.localizedCaseInsensitiveCompare(studioTrim(draft.name)) == .orderedSame }
    }

    var body: some View {
        AgentStudioForm(
            title: draft.isVersion ? tr("New prompt version", "新建提示词版本") : tr("Create prompt", "新建提示词"),
            language: language,
            canSave: !studioTrim(draft.name).isEmpty && !studioTrim(draft.template).isEmpty && !isDuplicate,
            onCancel: { dismiss() },
            onSave: { onSave(draft) }
        ) {
            TextField(tr("Prompt name", "提示词名称"), text: $draft.name)
                .disabled(draft.isVersion)
            if isDuplicate {
                Text(tr("This prompt already exists. Select it to save a new version.", "此提示词已存在。请选择它后新建版本。"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            TextField(tr("Model (optional)", "模型（选填）"), text: $draft.model)
            AgentStudioEditor(title: tr("Template", "模板"), text: $draft.template)
            Text(tr("Use {{variable}} to add a template variable.", "用 {{variable}} 添加模板变量。"))
                .font(.caption).foregroundStyle(.secondary)
            ForEach(AgentPromptTemplate.variables(in: draft.template), id: \.self) { key in
                TextField(tr("Default for \(key)", "\(key) 的默认值"), text: Binding(
                    get: { draft.values[key] ?? "" },
                    set: { draft.values[key] = $0 }
                ))
            }
        }
    }

    private func tr(_ en: String, _ zh: String) -> String { studioText(language, en, zh) }
}

enum AgentPromptTemplate {
    private static let pattern = #"\{\{\s*([\p{L}\p{N}_.-]+)\s*\}\}"#

    static func variables(in template: String) -> [String] {
        var seen = Set<String>()
        return matches(in: template).compactMap { result in
            guard let range = Range(result.range(at: 1), in: template) else { return nil }
            let key = String(template[range])
            return seen.insert(key).inserted ? key : nil
        }
    }

    static func render(_ template: String, using values: [String: String]) -> String {
        var result = ""
        var cursor = template.startIndex
        for match in matches(in: template) {
            guard let full = Range(match.range, in: template),
                  let key = Range(match.range(at: 1), in: template) else { continue }
            result += String(template[cursor..<full.lowerBound])
            result += values[String(template[key])] ?? String(template[full])
            cursor = full.upperBound
        }
        result += String(template[cursor...])
        return result
    }

    private static func matches(in template: String) -> [NSTextCheckingResult] {
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [] }
        return regex.matches(in: template, range: NSRange(template.startIndex..., in: template))
    }
}
