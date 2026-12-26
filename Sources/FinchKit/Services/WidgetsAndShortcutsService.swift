import EventKit
import Foundation
import Observation

public struct QuickTodoItem: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var title: String
    public var isDone: Bool

    public init(id: UUID = UUID(), title: String, isDone: Bool = false) {
        self.id = id
        self.title = title
        self.isDone = isDone
    }
}

public struct ShortcutActionItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let name: String
    public let iconName: String
    public let isSystemShortcut: Bool

    public init(id: String, name: String, iconName: String, isSystemShortcut: Bool) {
        self.id = id
        self.name = name
        self.iconName = iconName
        self.isSystemShortcut = isSystemShortcut
    }
}

private struct PersistedWidgetsState: Codable {
    var todos: [QuickTodoItem]
    var noteText: String
}

@MainActor
@Observable
public final class WidgetsAndShortcutsService {
    // Pomodoro state
    public var pomodoroRemaining: TimeInterval = 25 * 60
    public var pomodoroDuration: TimeInterval = 25 * 60
    public var pomodoroModeLabel: String = "专注"
    public var isPomodoroRunning: Bool = false

    // To-do & notes state
    public var todos: [QuickTodoItem] = [] {
        didSet { saveState() }
    }
    public var newTodoText: String = ""
    public var noteText: String = "" {
        didSet { saveState() }
    }

    // Shortcuts
    public var macShortcuts: [ShortcutActionItem] = []
    public var isSyncingReminders: Bool = false
    public var onToast: ((IslandToast) -> Void)?

    private var timer: Timer?
    private let stateFileURL: URL
    private let eventStore = EKEventStore()
    private var isLoadingState = false

    private static let legacyDemoTodos: Set<String> = [
        "验收触屏灵动岛下拉/横滑手势",
        "配置 Claude Code 本地审批 Hook",
        "测试 AirDrop 文件托盘与 PDF 转换"
    ]
    private static let legacyDemoNote = "Finch 随手记：轻触顶部灵动岛随时展开，支持 Liquid Glass 与 PROLED 纯黑两种质感。"

    public init(storageDirectory: URL? = nil) {
        let baseDir: URL
        if let storageDirectory {
            baseDir = storageDirectory
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            baseDir = appSupport.appendingPathComponent("Finch", isDirectory: true)
        }
        try? FileManager.default.createDirectory(at: baseDir, withIntermediateDirectories: true)
        self.stateFileURL = baseDir.appendingPathComponent("widgets_state.json")
        loadState()
    }

    public var formattedPomodoro: String {
        let s = max(0, Int(pomodoroRemaining.rounded()))
        return String(format: "%02d:%02d", s / 60, s % 60)
    }

    public var pomodoroProgress: Double {
        guard pomodoroDuration > 0 else { return 0 }
        return 1.0 - (pomodoroRemaining / pomodoroDuration)
    }

    public func start() {
        refreshSystemShortcuts()
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    public func startPomodoroPreset(minutes: Int, label: String) {
        pomodoroDuration = TimeInterval(minutes * 60)
        pomodoroRemaining = pomodoroDuration
        pomodoroModeLabel = label
        isPomodoroRunning = true
        ensureTimer()
        onToast?(IslandToast(
            title: "已开启「\(label)」· \(minutes) 分钟",
            subtitle: "倒计时已钉在灵动岛右侧",
            iconName: "timer",
            accentHex: "#F59E0B",
            duration: 2.2
        ))
    }

    public func togglePomodoro() {
        isPomodoroRunning.toggle()
        if isPomodoroRunning {
            ensureTimer()
        } else {
            timer?.invalidate()
            timer = nil
        }
    }

    public func resetPomodoro() {
        isPomodoroRunning = false
        timer?.invalidate()
        timer = nil
        pomodoroRemaining = pomodoroDuration
    }

    private func ensureTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tickPomodoro() }
        }
    }

    private func tickPomodoro() {
        guard isPomodoroRunning else { return }
        if pomodoroRemaining > 1 {
            pomodoroRemaining -= 1
        } else {
            pomodoroRemaining = 0
            isPomodoroRunning = false
            timer?.invalidate()
            timer = nil
            onToast?(IslandToast(
                title: "「\(pomodoroModeLabel)」时间到！",
                subtitle: "轻触灵动岛休息一下",
                iconName: "bell.and.waves.left.and.right.fill",
                accentHex: "#34D399",
                duration: 4.0
            ))
        }
    }

    public func addTodo() {
        let trimmed = newTodoText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        todos.insert(QuickTodoItem(title: trimmed), at: 0)
        newTodoText = ""
    }

    public func toggleTodo(_ item: QuickTodoItem) {
        guard let idx = todos.firstIndex(where: { $0.id == item.id }) else { return }
        todos[idx].isDone.toggle()
    }

    public func deleteTodo(_ item: QuickTodoItem) {
        todos.removeAll { $0.id == item.id }
    }

    public func syncAppleReminders() async {
        guard !isSyncingReminders else { return }
        isSyncingReminders = true
        defer { isSyncingReminders = false }

        do {
            let granted = try await eventStore.requestFullAccessToReminders()
            guard granted else {
                onToast?(IslandToast(
                    title: "未获得提醒事项权限",
                    subtitle: "可在系统设置 → 隐私与安全性中开启",
                    iconName: "exclamationmark.triangle.fill",
                    accentHex: "#F59E0B",
                    duration: 2.8
                ))
                return
            }

            let predicate = eventStore.predicateForIncompleteReminders(
                withDueDateStarting: nil,
                ending: nil,
                calendars: nil
            )
            let titles: [String] = await withCheckedContinuation { continuation in
                eventStore.fetchReminders(matching: predicate) { reminders in
                    let mapped = (reminders ?? [])
                        .compactMap { $0.title?.trimmingCharacters(in: .whitespacesAndNewlines) }
                        .filter { !$0.isEmpty }
                    continuation.resume(returning: mapped)
                }
            }

            var added = 0
            let existing = Set(todos.map { $0.title })
            for title in titles.reversed() where !existing.contains(title) {
                todos.insert(QuickTodoItem(title: title, isDone: false), at: 0)
                added += 1
            }

            onToast?(IslandToast(
                title: added > 0 ? "已同步 \(added) 条系统提醒" : "系统提醒已是最新",
                subtitle: "来源：macOS 提醒事项",
                iconName: "checklist",
                accentHex: "#34D399",
                duration: 2.4
            ))
        } catch {
            onToast?(IslandToast(
                title: "同步提醒失败",
                subtitle: error.localizedDescription,
                iconName: "xmark.octagon.fill",
                accentHex: "#FB7185",
                duration: 2.8
            ))
        }
    }

    public func refreshSystemShortcuts() {
        Task.detached { [weak self] in
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["list"]
            let pipe = Pipe()
            process.standardOutput = pipe
            process.standardError = Pipe()
            var names: [String] = []
            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus == 0 {
                    let data = pipe.fileHandleForReading.readDataToEndOfFile()
                    if let out = String(data: data, encoding: .utf8) {
                        names = out.components(separatedBy: .newlines)
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }
                    }
                }
            } catch {
                names = []
            }
            let items = names.prefix(10).map { name in
                ShortcutActionItem(id: "sys-\(name)", name: name, iconName: "command.square.fill", isSystemShortcut: true)
            }
            await MainActor.run {
                self?.macShortcuts = Array(items)
            }
        }
    }

    public func runSystemShortcut(named name: String) {
        onToast?(IslandToast(
            title: "正在运行快捷指令",
            subtitle: name,
            iconName: "command",
            accentHex: "#A78BFA",
            duration: 2.2
        ))
        Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/shortcuts")
            process.arguments = ["run", name]
            process.standardOutput = Pipe()
            process.standardError = Pipe()
            try? process.run()
        }
    }

    private func loadState() {
        isLoadingState = true
        var needsResave = false
        if let data = try? Data(contentsOf: stateFileURL),
           let decoded = try? JSONDecoder().decode(PersistedWidgetsState.self, from: data) {
            let cleanedTodos = decoded.todos.filter { !Self.legacyDemoTodos.contains($0.title) }
            if cleanedTodos.count != decoded.todos.count {
                needsResave = true
            }
            let cleanedNote = (decoded.noteText == Self.legacyDemoNote) ? "" : decoded.noteText
            if cleanedNote != decoded.noteText {
                needsResave = true
            }
            self.todos = cleanedTodos
            self.noteText = cleanedNote
        } else {
            self.todos = []
            self.noteText = ""
        }
        isLoadingState = false
        if needsResave {
            saveState()
        }
    }

    private func saveState() {
        guard !isLoadingState else { return }
        let payload = PersistedWidgetsState(todos: todos, noteText: noteText)
        if let data = try? JSONEncoder().encode(payload) {
            try? data.write(to: stateFileURL, options: .atomic)
        }
    }
}
