import SwiftUI

public struct WidgetsBentoView: View {
    @Bindable public var appState: AppState

    public init(appState: AppState) {
        self.appState = appState
    }

    private var lang: ResolvedLanguage { appState.resolvedLanguage }

    public var body: some View {
        HStack(spacing: 10) {
            todosCard
            notesCard
            shortcutsCard
                .frame(width: 176)
        }
        .padding(.horizontal, appState.widgetPadding + 2)
        .padding(.vertical, appState.widgetPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var todosCard: some View {
        @Bindable var widgets = appState.widgets
        return VStack(alignment: .leading, spacing: 7) {
            HStack {
                Label(L10n.widgetTodos(lang), systemImage: "checklist")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Color(hex: "#38BDF8"))
                Spacer()
                Button {
                    Task { await appState.widgets.syncAppleReminders() }
                } label: {
                    Text(appState.widgets.isSyncingReminders ? L10n.widgetsSyncing(lang) : L10n.widgetsSyncReminders(lang))
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(Capsule().fill(Color(hex: "#38BDF8").opacity(0.14)))
                }
                .buttonStyle(.plain)
                Text("\(appState.widgets.todos.filter { !$0.isDone }.count)")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundStyle(.white.opacity(0.5))
            }

            HStack(spacing: 5) {
                TextField(L10n.widgetsAddTodoPlaceholder(lang), text: $widgets.newTodoText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 11.5))
                    .foregroundStyle(.white)
                    .onSubmit { appState.widgets.addTodo() }
                Button { appState.widgets.addTodo() } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(.system(size: 16))
                        .foregroundStyle(Color(hex: "#38BDF8"))
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(RoundedRectangle(cornerRadius: 9).fill(Color.white.opacity(0.08)))

            if appState.widgets.todos.isEmpty {
                Text(L10n.widgetsEmptyTodos(lang))
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.42))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
            } else {
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(appState.widgets.todos) { item in
                            HStack(spacing: 6) {
                                Button { appState.widgets.toggleTodo(item) } label: {
                                    HStack(spacing: 6) {
                                        Image(systemName: item.isDone ? "checkmark.circle.fill" : "circle")
                                            .font(.system(size: 13))
                                            .foregroundStyle(item.isDone ? Color(hex: "#34D399") : .white.opacity(0.45))
                                        Text(item.title)
                                            .font(.system(size: 11.5))
                                            .foregroundStyle(item.isDone ? .white.opacity(0.42) : .white.opacity(0.92))
                                            .strikethrough(item.isDone)
                                            .lineLimit(1)
                                        Spacer()
                                    }
                                }
                                .buttonStyle(.plain)

                                Button { appState.widgets.deleteTodo(item) } label: {
                                    Image(systemName: "xmark")
                                        .font(.system(size: 9))
                                        .foregroundStyle(.white.opacity(0.32))
                                }
                                .buttonStyle(.plain)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .islandCard(cornerRadius: 18, tintOpacity: 0.06)
    }

    private var notesCard: some View {
        @Bindable var widgets = appState.widgets
        return VStack(alignment: .leading, spacing: 6) {
            Label(L10n.widgetNotes(lang), systemImage: "note.text")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(hex: "#A78BFA"))
            ZStack(alignment: .topLeading) {
                if widgets.noteText.isEmpty {
                    Text(L10n.widgetsNotesPlaceholder(lang))
                        .font(.system(size: 11.5))
                        .foregroundStyle(.white.opacity(0.34))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .allowsHitTesting(false)
                }
                TextEditor(text: $widgets.noteText)
                    .font(.system(size: 12))
                    .foregroundStyle(.white.opacity(0.92))
                    .scrollContentBackground(.hidden)
                    .background(Color.clear)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .islandCard(cornerRadius: 18, tintOpacity: 0.06)
    }

    private var shortcutsCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label(L10n.widgetShortcuts(lang), systemImage: "command")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(Color(hex: "#34D399"))

            ScrollView(.vertical, showsIndicators: false) {
                VStack(spacing: 6) {
                    ForEach(appState.widgets.macShortcuts) { sc in
                        Button { appState.widgets.runSystemShortcut(named: sc.name) } label: {
                            actionTile(sc.name, icon: sc.iconName, accent: "#A78BFA")
                        }.buttonStyle(.plain)
                    }

                    Button { appState.widgets.startPomodoroPreset(minutes: 25, mode: .focus) } label: {
                        actionTile(L10n.widgetsFocus25(lang), icon: "timer", accent: "#FBBF24")
                    }.buttonStyle(.plain)

                    Button { appState.trayAndClipboard.shareViaAirDrop() } label: {
                        actionTile(L10n.widgetsAirDropTray(lang), icon: "paperplane.fill", accent: "#38BDF8")
                    }.buttonStyle(.plain)

                    Button { appState.trayAndClipboard.clearUnpinnedClipboard() } label: {
                        actionTile(L10n.widgetsClearClipboard(lang), icon: "trash", accent: "#94A3B8")
                    }.buttonStyle(.plain)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .frame(maxHeight: .infinity)
        .islandCard(cornerRadius: 18, tintOpacity: 0.06)
    }

    private func actionTile(_ title: String, icon: String, accent: String) -> some View {
        HStack(spacing: 7) {
            Image(systemName: icon)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color(hex: accent))
                .frame(width: 16)
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.white.opacity(0.92))
                .lineLimit(1)
            Spacer()
        }
        .padding(.horizontal, 9)
        .frame(height: 32)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.white.opacity(0.08)))
    }
}
