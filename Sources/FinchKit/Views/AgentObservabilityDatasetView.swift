import SwiftUI

struct AgentDatasetStudio: View {
    let service: AgentObservabilityService
    let language: ResolvedLanguage
    @State private var selection: UUID?
    @State private var sheet: DatasetSheet?
    @State private var deletion: Deletion?

    private var dataset: AgentDataset? { service.datasets.first { $0.id == selection } }

    var body: some View {
        HSplitView {
            AgentStudioSidebar(title: tr("Datasets", "数据集"), actionTitle: tr("Create dataset", "新建数据集"), actionDisabled: false, onAdd: {
                sheet = .create
            }, selection: $selection) {
                ForEach(service.datasets.sorted { $0.updatedAt > $1.updatedAt }) { dataset in
                    AgentStudioRow(
                        title: dataset.name,
                        subtitle: tr("Examples: \(dataset.items.count)", "样本：\(dataset.items.count)"),
                        symbol: "tray.2"
                    )
                    .tag(dataset.id)
                }
            }
            if let dataset {
                ScrollView {
                    details(dataset)
                        .padding(20)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(minWidth: 375)
            } else {
                ContentUnavailableView(tr("No dataset selected", "未选择数据集"), systemImage: "tray.2", description: Text(tr(
                    "Create a dataset and add examples for repeatable review.", "创建数据集并添加样本，以便重复评估。"
                )))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .onAppear { selection = selection ?? service.datasets.first?.id }
        .sheet(item: $sheet) { screen in
            switch screen {
            case .create:
                DatasetEditor(language: language) { name, description in
                    guard let saved = service.createDataset(name: name, detail: studioOptional(description)) else { return }
                    selection = saved.id
                    sheet = nil
                }
            case .addItem(let datasetID):
                DatasetExampleEditor(language: language, traces: service.traces) { input, expected, traceID, observationID in
                    guard service.addDatasetItem(
                        datasetID: datasetID,
                        input: input,
                        expectedOutput: studioOptional(expected),
                        sourceTraceID: traceID,
                        sourceObservationID: observationID
                    ) != nil else { return }
                    sheet = nil
                }
            }
        }
        .alert(tr("Confirm deletion", "确认删除"), isPresented: deletionPresented, presenting: deletion) { target in
            Button(tr("Delete", "删除"), role: .destructive) { delete(target) }
            Button(tr("Cancel", "取消"), role: .cancel) {}
        } message: { target in
            switch target {
            case .dataset(let item):
                Text(tr("\(item.name), its examples, and its evaluation runs will be deleted.", "将删除 \(item.name)、其中的样本及其评估运行。"))
            case .item:
                Text(tr("This example will be removed from the dataset. Existing evaluations retain their saved examples.", "将从数据集中移除此样本。现有评估保留已保存的样本。"))
            }
        }
    }

    private var deletionPresented: Binding<Bool> {
        Binding(get: { deletion != nil }, set: { if !$0 { deletion = nil } })
    }

    private func details(_ dataset: AgentDataset) -> some View {
        LazyVStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(dataset.name).font(.title2.bold()).lineLimit(1)
                Spacer()
                Button(tr("Add example", "添加样本")) { sheet = .addItem(dataset.id) }
                Button(role: .destructive) { deletion = .dataset(dataset) } label: {
                    Label(tr("Delete dataset", "删除数据集"), systemImage: "trash").labelStyle(.iconOnly)
                }
                .help(tr("Delete dataset", "删除数据集"))
            }
            if let detail = dataset.detail {
                Text(detail).foregroundStyle(.secondary).textSelection(.enabled)
            }
            if dataset.items.isEmpty {
                Text(tr("Add a manual example or use the input from a recorded observation.", "手动添加样本，或使用已记录步骤的输入。"))
                    .foregroundStyle(.secondary)
                    .padding(.vertical, 12)
            }
            ForEach(dataset.items) { item in
                GroupBox {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            if let sourceTraceID = item.sourceTraceID {
                                if let trace = service.traces.first(where: { $0.id == sourceTraceID }) {
                                    let source = item.sourceObservationID.flatMap { linkedID in
                                        trace.observations.first { $0.id == linkedID }?.name
                                    }
                                    Label(
                                        [trace.agent, String(sourceTraceID.uuidString.prefix(8)), source].compactMap { $0 }.joined(separator: " · "),
                                        systemImage: "point.3.connected.trianglepath.dotted"
                                    )
                                } else {
                                    Text(tr("Source trace unavailable · \(sourceTraceID.uuidString.prefix(8))", "源追踪不可用 · \(sourceTraceID.uuidString.prefix(8))"))
                                }
                            }
                            Spacer()
                            Button(role: .destructive) { deletion = .item(dataset.id, item.id) } label: {
                                Label(tr("Remove example", "移除样本"), systemImage: "trash").labelStyle(.iconOnly)
                            }
                            .help(tr("Remove example", "移除样本"))
                        }
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        AgentStudioTextBlock(title: tr("Input", "输入"), value: item.input, fallback: "—")
                        AgentStudioTextBlock(title: tr("Expected output", "预期输出"), value: item.expectedOutput, fallback: "—")
                    }
                }
            }
        }
    }

    private func delete(_ target: Deletion) {
        switch target {
        case .dataset(let selected):
            service.deleteDataset(id: selected.id)
            if selection == selected.id { selection = service.datasets.first?.id }
        case .item(let datasetID, let itemID):
            service.deleteDatasetItem(datasetID: datasetID, itemID: itemID)
        }
    }

    private func tr(_ en: String, _ zh: String) -> String { studioText(language, en, zh) }

    private enum DatasetSheet: Identifiable {
        case create
        case addItem(UUID)

        var id: String {
            switch self {
            case .create: return "create"
            case .addItem(let id): return id.uuidString
            }
        }
    }

    private enum Deletion {
        case dataset(AgentDataset)
        case item(UUID, UUID)
    }
}

private struct DatasetEditor: View {
    let language: ResolvedLanguage
    let onSave: (String, String) -> Void
    @State private var name = ""
    @State private var detail = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        AgentStudioForm(
            title: studioText(language, "Create dataset", "新建数据集"),
            language: language,
            canSave: !studioTrim(name).isEmpty,
            onCancel: { dismiss() },
            onSave: { onSave(name, detail) }
        ) {
            TextField(studioText(language, "Dataset name", "数据集名称"), text: $name)
            AgentStudioEditor(title: studioText(language, "Description (optional)", "说明（选填）"), text: $detail)
        }
    }
}

private struct DatasetExampleEditor: View {
    let language: ResolvedLanguage
    let traces: [AgentTrace]
    let onSave: (String, String, UUID?, UUID?) -> Void
    @State private var sourceTraceID: UUID?
    @State private var sourceObservationID: UUID?
    @State private var input = ""
    @State private var expectedOutput = ""
    @Environment(\.dismiss) private var dismiss

    private var observationChoices: [AgentObservation] {
        traces.first(where: { $0.id == sourceTraceID })?.observations.filter { $0.input != nil } ?? []
    }

    private var recentSourceTraces: [AgentTrace] {
        Array(traces.lazy.filter { $0.observations.contains { $0.input != nil } }.prefix(100))
    }

    var body: some View {
        AgentStudioForm(
            title: tr("Add dataset example", "添加数据集样本"),
            language: language,
            canSave: !studioTrim(input).isEmpty && (sourceTraceID == nil || sourceObservationID != nil),
            onCancel: { dismiss() },
            onSave: { onSave(input, expectedOutput, sourceTraceID, sourceObservationID) }
        ) {
            if !recentSourceTraces.isEmpty {
                Picker(tr("Recent source trace", "近期源追踪"), selection: $sourceTraceID) {
                    Text(tr("Manual example", "手动样本")).tag(nil as UUID?)
                    ForEach(recentSourceTraces) { trace in
                        Text("\(trace.agent) · \(trace.task ?? trace.session) · \(trace.id.uuidString.prefix(8))")
                            .tag(trace.id as UUID?)
                    }
                }
            }
            if sourceTraceID != nil {
                Picker(tr("Observation", "观察步骤"), selection: $sourceObservationID) {
                    Text(tr("Select a step", "选择步骤")).tag(nil as UUID?)
                    ForEach(observationChoices) { observation in
                        Text("\(observation.name) · \(observation.id.uuidString.prefix(8))")
                            .tag(observation.id as UUID?)
                    }
                }
                Text(tr("Selecting a step copies its captured input into this example.", "选择步骤后，其记录的输入会复制到此样本。"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            AgentStudioEditor(title: tr("Input", "输入"), text: $input)
            AgentStudioEditor(title: tr("Expected output (optional)", "预期输出（选填）"), text: $expectedOutput)
        }
        .onChange(of: sourceTraceID) { _, _ in sourceObservationID = nil }
        .onChange(of: sourceObservationID) { _, selected in
            if let captured = observationChoices.first(where: { $0.id == selected })?.input {
                input = captured
            }
        }
    }

    private func tr(_ en: String, _ zh: String) -> String { studioText(language, en, zh) }
}
