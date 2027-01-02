import AppKit
import Foundation
import Observation
import SwiftUI

private struct RunningProcessHandle: @unchecked Sendable {
    let process: Process
    let readHandle: FileHandle
}

@MainActor
@Observable
public final class NookMiniTerminalModel {
    public struct OutputLine: Identifiable, Equatable, Sendable {
        public enum Kind: Sendable {
            case command
            case output
            case status
        }

        public let id: Int
        public let text: String
        public let kind: Kind
    }

    public nonisolated static let maxOutputLines = 200
    private static let cwdDefaultsKey = "finch.nookMiniTerminalCwd"
    nonisolated private static let ansiRegex = try? NSRegularExpression(
        pattern: "\u{001B}(?:\\[[0-?]*[ -/]*[@-~]|\\][^\u{0007}\u{001B}]*(?:\u{0007}|\u{001B}\\\\)|[@-Z\\\\-_])"
    )

    public var commandInput: String = ""
    public private(set) var lines: [OutputLine] = []
    public var workingDirectory: String {
        didSet {
            defaults.set(workingDirectory, forKey: Self.cwdDefaultsKey)
        }
    }
    public private(set) var isRunning: Bool = false

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var nextLineID: Int = 1
    @ObservationIgnored private var previousDirectory: String?
    @ObservationIgnored private var activeProcess: Process?

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        if let saved = defaults.string(forKey: Self.cwdDefaultsKey) {
            var isDir: ObjCBool = false
            if FileManager.default.fileExists(atPath: saved, isDirectory: &isDir), isDir.boolValue {
                self.workingDirectory = saved
            } else {
                self.workingDirectory = home
            }
        } else {
            self.workingDirectory = home
        }
    }

    public var displayWorkingDirectory: String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let shortened: String
        if workingDirectory == home {
            shortened = "~"
        } else if workingDirectory.hasPrefix(home + "/") {
            shortened = "~" + String(workingDirectory.dropFirst(home.count))
        } else {
            shortened = workingDirectory
        }

        if shortened.count <= 20 {
            return shortened
        }
        let lastComponent = URL(fileURLWithPath: workingDirectory).lastPathComponent
        if shortened.hasPrefix("~") {
            return "~/…/\(lastComponent)"
        }
        return lastComponent.isEmpty ? shortened : lastComponent
    }

    public func clearOutput() {
        lines.removeAll()
    }

    public func resetWorkingDirectoryToHome() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        previousDirectory = workingDirectory
        workingDirectory = home
    }

    public func chooseWorkingDirectory() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.directoryURL = URL(fileURLWithPath: workingDirectory, isDirectory: true)
        if panel.runModal() == .OK, let url = panel.url {
            previousDirectory = workingDirectory
            workingDirectory = url.path
        }
    }

    public func terminateRunningCommand() {
        activeProcess?.terminate()
    }

    public func runCurrentCommand() {
        let trimmed = commandInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isRunning else { return }

        commandInput = ""
        appendLines(["$ \(trimmed)"], kind: .command)

        if trimmed == "clear" {
            clearOutput()
            return
        }

        if trimmed == "cd" || trimmed.hasPrefix("cd ") {
            handleChangeDirectory(trimmed)
            return
        }

        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: "/bin/zsh")
        process.arguments = ["-lc", trimmed]
        process.currentDirectoryURL = URL(fileURLWithPath: workingDirectory, isDirectory: true)
        process.standardInput = FileHandle.nullDevice
        process.standardOutput = pipe
        process.standardError = pipe

        var env = ProcessInfo.processInfo.environment
        env["TERM"] = "dumb"
        env["NO_COLOR"] = "1"
        env["CLICOLOR"] = "0"
        process.environment = env

        do {
            try process.run()
        } catch {
            appendLines(["[error: \(error.localizedDescription)]"], kind: .status)
            return
        }

        isRunning = true
        activeProcess = process
        let handle = RunningProcessHandle(process: process, readHandle: pipe.fileHandleForReading)

        Task.detached(priority: .userInitiated) { [weak self] in
            var pending = ""
            while true {
                let chunk = handle.readHandle.availableData
                if chunk.isEmpty { break }
                let text = String(decoding: chunk, as: UTF8.self)
                    .replacingOccurrences(of: "\r\n", with: "\n")
                pending.append(text)

                let parts = pending.split(separator: "\n", omittingEmptySubsequences: false)
                guard parts.count > 1 else { continue }
                let completed = parts.dropLast().map { Self.stripANSI(String($0)) }
                pending = String(parts.last ?? "")

                let capped = Array(completed.suffix(Self.maxOutputLines))
                if !capped.isEmpty {
                    await MainActor.run { [weak self] in
                        self?.appendLines(capped, kind: .output)
                    }
                }
            }

            if !pending.isEmpty {
                let tail = Self.stripANSI(pending)
                await MainActor.run { [weak self] in
                    self?.appendLines([tail], kind: .output)
                }
            }

            handle.process.waitUntilExit()
            let exitCode = handle.process.terminationStatus
            let finishedProcess = handle.process
            await MainActor.run { [weak self] in
                guard let self else { return }
                if self.activeProcess === finishedProcess {
                    self.activeProcess = nil
                }
                self.isRunning = false
                if exitCode != 0 {
                    self.appendLines(["[exit \(exitCode)]"], kind: .status)
                }
            }
        }
    }

    private func handleChangeDirectory(_ command: String) {
        let rawArg: String
        if command == "cd" {
            rawArg = "~"
        } else {
            rawArg = String(command.dropFirst(3))
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: CharacterSet(charactersIn: "\"'"))
        }

        let target: String
        if rawArg.isEmpty || rawArg == "~" {
            target = FileManager.default.homeDirectoryForCurrentUser.path
        } else if rawArg == "-" {
            target = previousDirectory ?? workingDirectory
        } else if rawArg.hasPrefix("~/") {
            target = FileManager.default.homeDirectoryForCurrentUser.path + String(rawArg.dropFirst(1))
        } else if rawArg.hasPrefix("/") {
            target = rawArg
        } else {
            target = URL(fileURLWithPath: workingDirectory, isDirectory: true)
                .appendingPathComponent(rawArg)
                .standardizedFileURL
                .path
        }

        let resolved = URL(fileURLWithPath: target).standardizedFileURL.path
        var isDir: ObjCBool = false
        guard FileManager.default.fileExists(atPath: resolved, isDirectory: &isDir), isDir.boolValue else {
            appendLines(["cd: no such directory: \(rawArg)"], kind: .status)
            return
        }

        previousDirectory = workingDirectory
        workingDirectory = resolved
    }

    private func appendLines(_ newTexts: [String], kind: OutputLine.Kind) {
        for text in newTexts {
            lines.append(OutputLine(id: nextLineID, text: text, kind: kind))
            nextLineID += 1
        }
        if lines.count > Self.maxOutputLines {
            lines.removeFirst(lines.count - Self.maxOutputLines)
        }
    }

    nonisolated static func stripANSI(_ raw: String) -> String {
        var cleaned = raw
        if let regex = ansiRegex {
            let range = NSRange(cleaned.startIndex..<cleaned.endIndex, in: cleaned)
            cleaned = regex.stringByReplacingMatches(in: cleaned, options: [], range: range, withTemplate: "")
        }
        cleaned = cleaned
            .replacingOccurrences(of: "\u{0007}", with: "")
            .replacingOccurrences(of: "\u{0008}", with: "")
        if cleaned.contains("\r") {
            cleaned = cleaned
                .split(separator: "\r", omittingEmptySubsequences: true)
                .last
                .map(String.init) ?? ""
        }
        return cleaned
    }
}

public struct NookMiniTerminalWidget: View {
    @Bindable public var model: NookMiniTerminalModel
    public let language: ResolvedLanguage

    public init(model: NookMiniTerminalModel, language: ResolvedLanguage) {
        self.model = model
        self.language = language
    }

    public var body: some View {
        let lang = language
        let emerald = Color(hex: "#10B981")

        VStack(alignment: .leading, spacing: 6) {
            // Top header: terminal icon, working-directory chip, clear button
            HStack(spacing: 5) {
                Image(systemName: "terminal.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(emerald)

                Button {
                    model.chooseWorkingDirectory()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "folder.fill")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.62))
                        Text(model.displayWorkingDirectory)
                            .font(.system(size: 9.5, weight: .medium, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.84))
                            .lineLimit(1)
                    }
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2.5)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                }
                .buttonStyle(.plain)
                .help(model.workingDirectory)
                .contextMenu {
                    Button(resolveNookText(LocalizedText("选择目录…", "選擇目錄…", "Choose Directory…", "ディレクトリを選択…"), in: lang)) {
                        model.chooseWorkingDirectory()
                    }
                    Button(resolveNookText(LocalizedText("重置为主目录 (~)", "重設為主目錄 (~)", "Reset to Home (~)", "ホーム (~) に戻す"), in: lang)) {
                        model.resetWorkingDirectoryToHome()
                    }
                }

                Spacer(minLength: 4)

                Button {
                    model.clearOutput()
                } label: {
                    Image(systemName: "trash")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(.white.opacity(model.lines.isEmpty ? 0.28 : 0.72))
                        .frame(width: 20, height: 20)
                        .background(Circle().fill(Color.white.opacity(0.07)))
                }
                .buttonStyle(.plain)
                .disabled(model.lines.isEmpty)
                .help(resolveNookText(LocalizedText("清空输出", "清除輸出", "Clear output", "出力をクリア"), in: lang))
            }

            // Middle scrollable ANSI-stripped output viewport
            ScrollViewReader { proxy in
                ScrollView(.vertical, showsIndicators: false) {
                    if model.lines.isEmpty {
                        Text(resolveNookText(LocalizedText("输入终端命令…", "輸入終端機命令…", "Run a shell command…", "シェルコマンドを実行…"), in: lang))
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.white.opacity(0.32))
                            .frame(maxWidth: .infinity, minHeight: 58, alignment: .center)
                    } else {
                        LazyVStack(alignment: .leading, spacing: 2) {
                            ForEach(model.lines) { line in
                                Text(line.text.isEmpty ? " " : line.text)
                                    .font(.system(size: 10, weight: .regular, design: .monospaced))
                                    .foregroundStyle(color(for: line.kind))
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .textSelection(.enabled)
                                    .id(line.id)
                            }
                        }
                        .padding(6)
                    }
                }
                .onChange(of: model.lines.last?.id) { _, lastID in
                    guard let lastID else { return }
                    withAnimation(.easeOut(duration: 0.12)) {
                        proxy.scrollTo(lastID, anchor: .bottom)
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 9, style: .continuous)
                    .fill(Color.black.opacity(0.28))
            )

            // Bottom command input bar
            HStack(spacing: 5) {
                Text("❯")
                    .font(.system(size: 10.5, weight: .bold, design: .monospaced))
                    .foregroundStyle(emerald)

                TextField(
                    resolveNookText(LocalizedText("zsh 命令…", "zsh 命令…", "zsh command…", "zsh コマンド…"), in: lang),
                    text: $model.commandInput
                )
                .textFieldStyle(.plain)
                .font(.system(size: 11, design: .monospaced))
                .foregroundStyle(.white)
                .onSubmit {
                    model.runCurrentCommand()
                }

                if model.isRunning {
                    Button {
                        model.terminateRunningCommand()
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(Color(hex: "#F87171"))
                    }
                    .buttonStyle(.plain)
                    .help(resolveNookText(LocalizedText("停止进程", "停止程序", "Stop process", "プロセスを停止"), in: lang))
                } else {
                    Button {
                        model.runCurrentCommand()
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 14))
                            .foregroundStyle(emerald)
                    }
                    .buttonStyle(.plain)
                    .help(resolveNookText(LocalizedText("运行命令", "執行命令", "Run command", "コマンドを実行"), in: lang))
                }
            }
            .padding(.horizontal, 7)
            .padding(.vertical, 4.5)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(Color.white.opacity(0.08))
            )
        }
        .padding(11)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .islandCard(cornerRadius: 18, tintOpacity: 0.06)
    }

    private func color(for kind: NookMiniTerminalModel.OutputLine.Kind) -> Color {
        switch kind {
        case .command: Color(hex: "#34D399")
        case .status: Color(hex: "#FBBF24")
        case .output: .white.opacity(0.86)
        }
    }
}
