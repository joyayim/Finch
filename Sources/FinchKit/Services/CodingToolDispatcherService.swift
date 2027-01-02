import AppKit
import Foundation
import Observation

public struct CodingTool: Identifiable, Hashable, Sendable {
    public enum Kind: Hashable, Sendable {
        case cli(executablePath: String)
        case guiApp(bundleURL: URL)
    }

    public let id: String
    public let name: String
    public let kind: Kind
    public var isRunning: Bool
    public let iconName: String
    public let supportsDirectRun: Bool

    public init(
        id: String,
        name: String,
        kind: Kind,
        isRunning: Bool = false,
        iconName: String,
        supportsDirectRun: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.kind = kind
        self.isRunning = isRunning
        self.iconName = iconName
        if let supportsDirectRun {
            self.supportsDirectRun = supportsDirectRun
        } else if case .cli = kind {
            self.supportsDirectRun = true
        } else {
            self.supportsDirectRun = false
        }
    }
}

public struct DispatchedAgentRun: Identifiable, Equatable, Sendable {
    public static let maxLogLines = 300

    public let id: String
    public let tool: CodingTool
    public let task: String
    public let workingDirectory: URL
    public var status: String
    public var currentStep: String
    public var logs: [String]
    public let startedAt: Date
    public var finishedAt: Date?
    public var exitCode: Int32?

    public init(
        id: String,
        tool: CodingTool,
        task: String,
        workingDirectory: URL,
        status: String,
        currentStep: String,
        logs: [String] = [],
        startedAt: Date = Date(),
        finishedAt: Date? = nil,
        exitCode: Int32? = nil
    ) {
        self.id = id
        self.tool = tool
        self.task = task
        self.workingDirectory = workingDirectory
        self.status = status
        self.currentStep = currentStep
        if logs.count > Self.maxLogLines {
            self.logs = Array(logs.suffix(Self.maxLogLines))
        } else {
            self.logs = logs
        }
        self.startedAt = startedAt
        self.finishedAt = finishedAt
        self.exitCode = exitCode
    }

    public mutating func appendLogLines(_ rawLines: [String]) {
        guard !rawLines.isEmpty else { return }
        for raw in rawLines {
            let cleaned = Self.sanitizeLogLine(raw)
            logs.append(cleaned)
            let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                currentStep = trimmed
            }
        }
        if logs.count > Self.maxLogLines {
            logs.removeFirst(logs.count - Self.maxLogLines)
        }
    }

    private static let ansiRegex = try? NSRegularExpression(pattern: #"\u{001B}\[[0-9;?]*[A-Za-z]"#)

    private static func sanitizeLogLine(_ raw: String) -> String {
        let withoutCR = raw.replacingOccurrences(of: "\r", with: "")
        guard let regex = ansiRegex else { return withoutCR }
        let range = NSRange(withoutCR.startIndex..<withoutCR.endIndex, in: withoutCR)
        return regex.stringByReplacingMatches(in: withoutCR, options: [], range: range, withTemplate: "")
    }
}

@MainActor
@Observable
public final class CodingToolDispatcherService {
    public static let shared = CodingToolDispatcherService()

    public private(set) var installedTools: [CodingTool] = []
    public private(set) var isDetecting: Bool = false

    @ObservationIgnored private var lastDetectedAt: Date?
    @ObservationIgnored private let cacheTTL: TimeInterval = 15
    @ObservationIgnored private var activeProcesses: [String: RunningProcessBox] = [:]

    @ObservationIgnored var copyToPasteboard: (String) -> Void = { text in
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    @ObservationIgnored var launchGUIApp: (URL, URL?) -> Void = { bundleURL, workingDirectory in
        let config = NSWorkspace.OpenConfiguration()
        config.activates = true
        let isClaudeApp = bundleURL.lastPathComponent.lowercased() == "claude.app"
        if !isClaudeApp,
           let dir = workingDirectory,
           CodingToolDispatcherService.directoryExists(dir) {
            NSWorkspace.shared.open([dir], withApplicationAt: bundleURL, configuration: config) { _, error in
                if error != nil {
                    let fallbackConfig = NSWorkspace.OpenConfiguration()
                    fallbackConfig.activates = true
                    NSWorkspace.shared.openApplication(at: bundleURL, configuration: fallbackConfig)
                }
            }
        } else {
            NSWorkspace.shared.openApplication(at: bundleURL, configuration: config)
        }
    }

    private struct RunningAppSnapshot: Sendable {
        let localizedName: String?
        let bundleURL: URL?
        let executableName: String?
    }

    private struct CLISpec: Sendable {
        let id: String
        let name: String
        let binaryName: String
        let iconName: String
    }

    private struct GUISpec: Sendable {
        let id: String
        let name: String
        let bundleName: String
        let iconName: String
    }

    private nonisolated static let cliSpecs: [CLISpec] = [
        CLISpec(id: "cli-codex", name: "Codex", binaryName: "codex", iconName: "terminal.fill"),
        CLISpec(id: "cli-claude", name: "Claude Code", binaryName: "claude", iconName: "terminal.fill"),
        CLISpec(id: "cli-gemini", name: "Gemini CLI", binaryName: "gemini", iconName: "terminal.fill"),
        CLISpec(id: "cli-aider", name: "Aider", binaryName: "aider", iconName: "terminal.fill"),
    ]

    private nonisolated static let guiSpecs: [GUISpec] = [
        GUISpec(id: "app-antigravity", name: "Antigravity", bundleName: "Antigravity", iconName: "sparkles"),
        GUISpec(id: "app-cursor", name: "Cursor", bundleName: "Cursor", iconName: "cursorarrow.rays"),
        GUISpec(id: "app-windsurf", name: "Windsurf", bundleName: "Windsurf", iconName: "wind"),
        GUISpec(id: "app-claude", name: "Claude", bundleName: "Claude", iconName: "bubble.left.and.text.bubble.right"),
        GUISpec(id: "app-vscode", name: "Visual Studio Code", bundleName: "Visual Studio Code", iconName: "chevron.left.forwardslash.chevron.right"),
        GUISpec(id: "app-zed", name: "Zed", bundleName: "Zed", iconName: "bolt.horizontal.fill"),
        GUISpec(id: "app-xcode", name: "Xcode", bundleName: "Xcode", iconName: "hammer.fill"),
    ]

    private nonisolated static let toolRankOrder: [String: Int] = [
        "cli-codex": 0,
        "cli-claude": 1,
        "cli-gemini": 2,
        "cli-aider": 3,
        "app-antigravity": 4,
        "app-cursor": 5,
        "app-windsurf": 6,
        "app-claude": 7,
        "app-vscode": 8,
        "app-zed": 9,
        "app-xcode": 10,
    ]

    private final class RunningProcessBox: @unchecked Sendable {
        private let lock = NSLock()
        let process: Process
        let stdoutPipe: Pipe
        let stderrPipe: Pipe
        private var run: DispatchedAgentRun
        private var stdoutRemainder = ""
        private var stderrRemainder = ""
        private var isCancelled = false
        private var isFinished = false
        private var pendingMainSync = false

        init(process: Process, stdoutPipe: Pipe, stderrPipe: Pipe, initialRun: DispatchedAgentRun) {
            self.process = process
            self.stdoutPipe = stdoutPipe
            self.stderrPipe = stderrPipe
            self.run = initialRun
        }

        func ingestChunk(_ data: Data, isError: Bool) -> Bool {
            guard !data.isEmpty else { return false }
            let text = String(decoding: data, as: UTF8.self)
            lock.lock()
            defer { lock.unlock() }
            if isCancelled { return false }

            let combined = (isError ? stderrRemainder : stdoutRemainder) + text
            let parts = combined.components(separatedBy: "\n")
            let completeLines = Array(parts.dropLast())
            let trailing = parts.last ?? ""
            if isError {
                stderrRemainder = trailing
            } else {
                stdoutRemainder = trailing
            }
            if !completeLines.isEmpty {
                run.appendLogLines(completeLines)
            }
            if !pendingMainSync {
                pendingMainSync = true
                return true
            }
            return false
        }

        func consumeSnapshotForSync() -> (snapshot: DispatchedAgentRun, isFinished: Bool) {
            lock.lock()
            defer { lock.unlock() }
            pendingMainSync = false
            return (run, isFinished)
        }

        func finalize(exitCode: Int32, language: ResolvedLanguage) -> DispatchedAgentRun {
            lock.lock()
            defer { lock.unlock() }
            var tailLines: [String] = []
            if !stdoutRemainder.isEmpty {
                tailLines.append(stdoutRemainder)
                stdoutRemainder = ""
            }
            if !stderrRemainder.isEmpty {
                tailLines.append(stderrRemainder)
                stderrRemainder = ""
            }
            if !tailLines.isEmpty && !isCancelled {
                run.appendLogLines(tailLines)
            }
            isFinished = true
            run.exitCode = exitCode
            run.finishedAt = run.finishedAt ?? Date()
            if !isCancelled {
                run.status = (exitCode == 0) ? "completed" : "failed"
                if run.currentStep.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    run.currentStep = (exitCode == 0)
                        ? Copy.completedStep(language)
                        : Copy.failedStep(exitCode, language)
                }
            }
            return run
        }

        func markCancelled(stepText: String) -> DispatchedAgentRun {
            lock.lock()
            defer { lock.unlock() }
            isCancelled = true
            run.status = "cancelled"
            run.finishedAt = Date()
            run.currentStep = stepText
            run.appendLogLines([stepText])
            return run
        }
    }

    public init() {}

    // MARK: - Pure Helpers

    public nonisolated static func cliArguments(for toolIdentifier: String, task: String) -> [String] {
        var key = URL(fileURLWithPath: toolIdentifier).lastPathComponent.lowercased()
        if key.hasPrefix("cli-") {
            key = String(key.dropFirst(4))
        }
        switch key {
        case "codex":
            return ["exec", task]
        case "claude":
            return ["-p", task]
        case "gemini":
            return ["-p", task]
        case "aider":
            return ["--message", task, "--yes-always"]
        case "sh", "bash", "zsh":
            return ["-c", task]
        default:
            return [task]
        }
    }

    public nonisolated static func cliInvocation(
        for tool: CodingTool,
        task: String
    ) -> (executableURL: URL, arguments: [String])? {
        guard case .cli(let executablePath) = tool.kind else { return nil }
        return (
            executableURL: URL(fileURLWithPath: executablePath),
            arguments: cliArguments(for: executablePath, task: task)
        )
    }

    public nonisolated static func sortTools(_ tools: [CodingTool]) -> [CodingTool] {
        tools.sorted { lhs, rhs in
            if lhs.isRunning != rhs.isRunning { return lhs.isRunning }
            if lhs.supportsDirectRun != rhs.supportsDirectRun { return lhs.supportsDirectRun }
            let lhsRank = toolRankOrder[lhs.id] ?? Int.max
            let rhsRank = toolRankOrder[rhs.id] ?? Int.max
            if lhsRank != rhsRank { return lhsRank < rhsRank }
            return lhs.name < rhs.name
        }
    }

    // MARK: - Detection

    public func detectInstalledTools() async -> [CodingTool] {
        if let last = lastDetectedAt,
           Date().timeIntervalSince(last) < cacheTTL,
           !installedTools.isEmpty {
            return installedTools
        }
        return await performDetection()
    }

    public func refreshInstalledTools() async -> [CodingTool] {
        await performDetection()
    }

    private func performDetection() async -> [CodingTool] {
        isDetecting = true
        let runningApps = NSWorkspace.shared.runningApplications
            .filter { !$0.isTerminated }
            .map {
                RunningAppSnapshot(
                    localizedName: $0.localizedName,
                    bundleURL: $0.bundleURL,
                    executableName: $0.executableURL?.lastPathComponent
                )
            }
        let pathEnv = ProcessInfo.processInfo.environment["PATH"] ?? ""
        let homeURL = FileManager.default.homeDirectoryForCurrentUser

        let detected = await Task.detached(priority: .utility) {
            Self.scanInstalledTools(
                runningApps: runningApps,
                pathEnv: pathEnv,
                homeURL: homeURL
            )
        }.value

        installedTools = detected
        lastDetectedAt = .now
        isDetecting = false
        return detected
    }

    private nonisolated static func scanInstalledTools(
        runningApps: [RunningAppSnapshot],
        pathEnv: String,
        homeURL: URL
    ) -> [CodingTool] {
        let fm = FileManager.default
        let runningCLIBasenames = runningCLIProcessNames()
        let searchDirs = cliSearchDirectories(homeURL: homeURL, pathEnv: pathEnv)
        var results: [CodingTool] = []

        // Detect CLI tools
        for spec in cliSpecs {
            var foundPath: String?
            for dir in searchDirs {
                let candidate = URL(fileURLWithPath: dir, isDirectory: true)
                    .appendingPathComponent(spec.binaryName)
                    .path
                if fm.isExecutableFile(atPath: candidate) {
                    foundPath = candidate
                    break
                }
            }
            if let foundPath {
                let isRunning = runningCLIBasenames.contains(spec.binaryName.lowercased())
                results.append(CodingTool(
                    id: spec.id,
                    name: spec.name,
                    kind: .cli(executablePath: foundPath),
                    isRunning: isRunning,
                    iconName: spec.iconName,
                    supportsDirectRun: true
                ))
            }
        }

        // Detect GUI apps
        let appSearchRoots: [URL] = [
            URL(fileURLWithPath: "/Applications", isDirectory: true),
            homeURL.appendingPathComponent("Applications", isDirectory: true),
        ]
        for spec in guiSpecs {
            let matchingRunning = runningApps.first { snapshot in
                guard let bundleURL = snapshot.bundleURL else { return false }
                let path = bundleURL.path
                if path.contains(".app/Contents/") { return false }
                guard bundleURL.pathExtension.lowercased() == "app" else { return false }
                let appBaseName = bundleURL.deletingPathExtension().lastPathComponent
                return appBaseName.caseInsensitiveCompare(spec.bundleName) == .orderedSame
            }

            if let running = matchingRunning, let bundleURL = running.bundleURL {
                results.append(CodingTool(
                    id: spec.id,
                    name: spec.name,
                    kind: .guiApp(bundleURL: bundleURL),
                    isRunning: true,
                    iconName: spec.iconName,
                    supportsDirectRun: false
                ))
                continue
            }

            for root in appSearchRoots {
                let candidate = root.appendingPathComponent("\(spec.bundleName).app", isDirectory: true)
                var isDir: ObjCBool = false
                if fm.fileExists(atPath: candidate.path, isDirectory: &isDir), isDir.boolValue {
                    results.append(CodingTool(
                        id: spec.id,
                        name: spec.name,
                        kind: .guiApp(bundleURL: candidate),
                        isRunning: false,
                        iconName: spec.iconName,
                        supportsDirectRun: false
                    ))
                    break
                }
            }
        }

        return sortTools(results)
    }

    private nonisolated static func cliSearchDirectories(homeURL: URL, pathEnv: String) -> [String] {
        let fm = FileManager.default
        var candidates: [String] = [
            "/opt/homebrew/bin",
            "/usr/local/bin",
            homeURL.appendingPathComponent(".local/bin", isDirectory: true).path,
            homeURL.appendingPathComponent(".npm-global/bin", isDirectory: true).path,
        ]

        let nvmNodeRoot = homeURL.appendingPathComponent(".nvm/versions/node", isDirectory: true)
        if let versions = try? fm.contentsOfDirectory(atPath: nvmNodeRoot.path) {
            for version in versions.sorted(by: >) {
                let binDir = nvmNodeRoot
                    .appendingPathComponent(version, isDirectory: true)
                    .appendingPathComponent("bin", isDirectory: true)
                    .path
                candidates.append(binDir)
            }
        }

        for entry in pathEnv.split(separator: ":") {
            let trimmed = String(entry).trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                candidates.append(trimmed)
            }
        }

        var seen = Set<String>()
        return candidates.filter { seen.insert($0).inserted }
    }

    private nonisolated static func runningCLIProcessNames() -> Set<String> {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/ps")
        process.arguments = ["-axo", "comm="]
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard process.terminationStatus == 0, let output = String(data: data, encoding: .utf8) else {
                return []
            }
            var names = Set<String>()
            for rawLine in output.components(separatedBy: .newlines) {
                let comm = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !comm.isEmpty else { continue }
                // Exclude GUI Claude.app executable from matching CLI `claude`.
                if comm.contains("Claude.app/Contents/MacOS/Claude") { continue }
                let lower = comm.lowercased()
                if lower.contains("helper") || lower.contains("crashpad") || lower.contains("renderer") { continue }
                let base = URL(fileURLWithPath: comm).lastPathComponent.lowercased()
                names.insert(base)
            }
            return names
        } catch {
            return []
        }
    }

    private nonisolated static func directoryExists(_ url: URL) -> Bool {
        var isDir: ObjCBool = false
        return FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir) && isDir.boolValue
    }

    // MARK: - Dispatch & Lifecycle

    @discardableResult
    public func dispatch(
        task: String,
        to tool: CodingTool,
        workingDirectory: URL,
        bridge: AIAgentBridgeService
    ) -> DispatchedAgentRun {
        let lang = L10n.currentLanguage
        let runID = UUID().uuidString.lowercased()

        switch tool.kind {
        case .guiApp(let bundleURL):
            copyToPasteboard(task)
            launchGUIApp(bundleURL, workingDirectory)
            let handoffStep = Copy.handoffStep(tool.name, lang)
            let run = DispatchedAgentRun(
                id: runID,
                tool: tool,
                task: task,
                workingDirectory: workingDirectory,
                status: "handed_off",
                currentStep: handoffStep,
                logs: [handoffStep],
                startedAt: .now,
                finishedAt: nil,
                exitCode: nil
            )
            bridge.upsertDispatchedRun(run)
            return run

        case .cli:
            guard let invocation = Self.cliInvocation(for: tool, task: task) else {
                let failed = DispatchedAgentRun(
                    id: runID,
                    tool: tool,
                    task: task,
                    workingDirectory: workingDirectory,
                    status: "failed",
                    currentStep: Copy.launchFailedStep(tool.name, "Invalid CLI invocation", lang),
                    logs: [Copy.launchFailedStep(tool.name, "Invalid CLI invocation", lang)],
                    startedAt: .now,
                    finishedAt: .now,
                    exitCode: -1
                )
                bridge.upsertDispatchedRun(failed)
                return failed
            }

            let execURL = invocation.executableURL
            let args = invocation.arguments
            let startingStep = Copy.startingStep(tool.name, lang)
            let commandPreview = "$ \(execURL.lastPathComponent) \(args.joined(separator: " "))"
            let initialRun = DispatchedAgentRun(
                id: runID,
                tool: tool,
                task: task,
                workingDirectory: workingDirectory,
                status: "running",
                currentStep: startingStep,
                logs: [commandPreview],
                startedAt: .now
            )

            let process = Process()
            process.executableURL = execURL
            process.arguments = args
            process.currentDirectoryURL = Self.directoryExists(workingDirectory)
                ? workingDirectory
                : FileManager.default.homeDirectoryForCurrentUser
            process.standardInput = FileHandle.nullDevice

            var env = ProcessInfo.processInfo.environment
            let homeURL = FileManager.default.homeDirectoryForCurrentUser
            var pathEntries = [execURL.deletingLastPathComponent().path]
            pathEntries.append(contentsOf: Self.cliSearchDirectories(homeURL: homeURL, pathEnv: env["PATH"] ?? ""))
            var seen = Set<String>()
            let mergedPath = pathEntries.filter { seen.insert($0).inserted }.joined(separator: ":")
            env["PATH"] = mergedPath
            process.environment = env

            let stdoutPipe = Pipe()
            let stderrPipe = Pipe()
            process.standardOutput = stdoutPipe
            process.standardError = stderrPipe

            let box = RunningProcessBox(
                process: process,
                stdoutPipe: stdoutPipe,
                stderrPipe: stderrPipe,
                initialRun: initialRun
            )
            activeProcesses[runID] = box

            stdoutPipe.fileHandleForReading.readabilityHandler = { [weak self, weak bridge] handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    return
                }
                if box.ingestChunk(data, isError: false) {
                    Task { @MainActor [weak self, weak bridge] in
                        self?.syncBox(runID: runID, box: box, bridge: bridge)
                    }
                }
            }

            stderrPipe.fileHandleForReading.readabilityHandler = { [weak self, weak bridge] handle in
                let data = handle.availableData
                if data.isEmpty {
                    handle.readabilityHandler = nil
                    return
                }
                if box.ingestChunk(data, isError: true) {
                    Task { @MainActor [weak self, weak bridge] in
                        self?.syncBox(runID: runID, box: box, bridge: bridge)
                    }
                }
            }

            process.terminationHandler = { [weak self, weak bridge] proc in
                stdoutPipe.fileHandleForReading.readabilityHandler = nil
                stderrPipe.fileHandleForReading.readabilityHandler = nil
                if let remainingOut = try? stdoutPipe.fileHandleForReading.readToEnd(), !remainingOut.isEmpty {
                    _ = box.ingestChunk(remainingOut, isError: false)
                }
                if let remainingErr = try? stderrPipe.fileHandleForReading.readToEnd(), !remainingErr.isEmpty {
                    _ = box.ingestChunk(remainingErr, isError: true)
                }
                let finalRun = box.finalize(exitCode: proc.terminationStatus, language: lang)
                Task { @MainActor [weak self, weak bridge] in
                    self?.activeProcesses.removeValue(forKey: runID)
                    bridge?.upsertDispatchedRun(finalRun)
                }
            }

            do {
                try process.run()
                bridge.upsertDispatchedRun(initialRun)
                return initialRun
            } catch {
                stdoutPipe.fileHandleForReading.readabilityHandler = nil
                stderrPipe.fileHandleForReading.readabilityHandler = nil
                activeProcesses.removeValue(forKey: runID)
                let step = Copy.launchFailedStep(tool.name, error.localizedDescription, lang)
                let failedRun = DispatchedAgentRun(
                    id: runID,
                    tool: tool,
                    task: task,
                    workingDirectory: workingDirectory,
                    status: "failed",
                    currentStep: step,
                    logs: [commandPreview, step],
                    startedAt: initialRun.startedAt,
                    finishedAt: .now,
                    exitCode: -1
                )
                bridge.upsertDispatchedRun(failedRun)
                return failedRun
            }
        }
    }

    private func syncBox(runID: String, box: RunningProcessBox, bridge: AIAgentBridgeService?) {
        let (snapshot, isFinished) = box.consumeSnapshotForSync()
        if isFinished {
            activeProcesses.removeValue(forKey: runID)
        }
        bridge?.upsertDispatchedRun(snapshot)
    }

    public func cancel(runID: String, bridge: AIAgentBridgeService? = nil) {
        let id = runID.hasPrefix("dispatch-") ? String(runID.dropFirst("dispatch-".count)) : runID
        let cancelledStep = Copy.cancelledStep(L10n.currentLanguage)

        if let box = activeProcesses.removeValue(forKey: id) {
            let snapshot = box.markCancelled(stepText: cancelledStep)
            if box.process.isRunning {
                box.process.terminate()
            }
            bridge?.upsertDispatchedRun(snapshot)
        } else if let bridge,
                  let idx = bridge.dispatchedRuns.firstIndex(where: { $0.id == id }),
                  bridge.dispatchedRuns[idx].status == "running" {
            var copy = bridge.dispatchedRuns[idx]
            copy.status = "cancelled"
            copy.finishedAt = .now
            copy.currentStep = cancelledStep
            copy.appendLogLines([cancelledStep])
            bridge.upsertDispatchedRun(copy)
        }
    }

    private enum Copy {
        static func startingStep(_ toolName: String, _ lang: ResolvedLanguage) -> String {
            LocalizedText(
                "正在启动 \(toolName)…",
                "正在啟動 \(toolName)…",
                "Starting \(toolName)…",
                "\(toolName) を起動中…"
            )(lang)
        }

        static func handoffStep(_ toolName: String, _ lang: ResolvedLanguage) -> String {
            LocalizedText(
                "已复制任务并唤起 \(toolName)，请在窗口中粘贴执行（若已接入 Hook 将自动接管进度）",
                "已複製任務並喚起 \(toolName)，請在視窗中貼上執行（若已接入 Hook 將自動接管進度）",
                "Copied task and opened \(toolName). Paste in the app to run (Hook will auto-sync progress if connected).",
                "タスクをコピーして \(toolName) を起動しました。ウィンドウに貼り付けて実行してください（Hook 接続済みなら進捗を自動同期します）。"
            )(lang)
        }

        static func completedStep(_ lang: ResolvedLanguage) -> String {
            LocalizedText("执行完成", "執行完成", "Completed", "完了")(lang)
        }

        static func failedStep(_ exitCode: Int32, _ lang: ResolvedLanguage) -> String {
            LocalizedText(
                "执行失败（退出码 \(exitCode)）",
                "執行失敗（結束碼 \(exitCode)）",
                "Failed (exit code \(exitCode))",
                "失敗（終了コード \(exitCode)）"
            )(lang)
        }

        static func launchFailedStep(_ toolName: String, _ detail: String, _ lang: ResolvedLanguage) -> String {
            LocalizedText(
                "无法启动 \(toolName)：\(detail)",
                "無法啟動 \(toolName)：\(detail)",
                "Couldn't launch \(toolName): \(detail)",
                "\(toolName) を起動できませんでした：\(detail)"
            )(lang)
        }

        static func cancelledStep(_ lang: ResolvedLanguage) -> String {
            LocalizedText(
                "已手动停止任务",
                "已手動停止任務",
                "Task stopped by user",
                "タスクを停止しました"
            )(lang)
        }
    }
}
