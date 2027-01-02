import Foundation
import XCTest
@testable import FinchKit

final class CodingToolDispatcherTests: XCTestCase {
    private var tempDir: URL!

    override func setUp() {
        super.setUp()
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("finch-dispatcher-tests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
    }

    override func tearDown() {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
        super.tearDown()
    }

    func testCLICommandArgumentsConstruction() {
        let prompt = "Refactor networking layer"

        XCTAssertEqual(
            CodingToolDispatcherService.cliArguments(for: "/opt/homebrew/bin/codex", task: prompt),
            ["exec", prompt]
        )
        XCTAssertEqual(
            CodingToolDispatcherService.cliArguments(for: "claude", task: prompt),
            ["-p", prompt]
        )
        XCTAssertEqual(
            CodingToolDispatcherService.cliArguments(for: "cli-gemini", task: prompt),
            ["-p", prompt]
        )
        XCTAssertEqual(
            CodingToolDispatcherService.cliArguments(for: "/usr/local/bin/aider", task: prompt),
            ["--message", prompt, "--yes-always"]
        )

        let guiTool = CodingTool(
            id: "app-cursor",
            name: "Cursor",
            kind: .guiApp(bundleURL: URL(fileURLWithPath: "/Applications/Cursor.app")),
            isRunning: true,
            iconName: "cursorarrow.rays"
        )
        XCTAssertNil(CodingToolDispatcherService.cliInvocation(for: guiTool, task: prompt))

        let codexTool = CodingTool(
            id: "cli-codex",
            name: "Codex",
            kind: .cli(executablePath: "/opt/homebrew/bin/codex"),
            isRunning: false,
            iconName: "terminal.fill"
        )
        let invocation = CodingToolDispatcherService.cliInvocation(for: codexTool, task: prompt)
        XCTAssertEqual(invocation?.executableURL.path, "/opt/homebrew/bin/codex")
        XCTAssertEqual(invocation?.arguments, ["exec", prompt])
    }

    func testToolSortingPriority() {
        let tools = [
            CodingTool(id: "app-xcode", name: "Xcode", kind: .guiApp(bundleURL: URL(fileURLWithPath: "/Applications/Xcode.app")), isRunning: false, iconName: "hammer.fill"),
            CodingTool(id: "cli-gemini", name: "Gemini CLI", kind: .cli(executablePath: "/usr/local/bin/gemini"), isRunning: false, iconName: "terminal.fill"),
            CodingTool(id: "app-cursor", name: "Cursor", kind: .guiApp(bundleURL: URL(fileURLWithPath: "/Applications/Cursor.app")), isRunning: true, iconName: "cursorarrow.rays"),
            CodingTool(id: "cli-codex", name: "Codex", kind: .cli(executablePath: "/opt/homebrew/bin/codex"), isRunning: true, iconName: "terminal.fill"),
        ]

        let sorted = CodingToolDispatcherService.sortTools(tools)
        XCTAssertEqual(sorted.map(\.id), ["cli-codex", "app-cursor", "cli-gemini", "app-xcode"])
    }

    @MainActor
    func testUpsertDispatchedRunMergesIntoActiveSessionsWithRunningFirst() {
        let bridge = AIAgentBridgeService(port: 0, storageDirectory: tempDir)
        let codex = CodingTool(
            id: "cli-codex",
            name: "Codex",
            kind: .cli(executablePath: "/opt/homebrew/bin/codex"),
            iconName: "terminal.fill"
        )
        let cursor = CodingTool(
            id: "app-cursor",
            name: "Cursor",
            kind: .guiApp(bundleURL: URL(fileURLWithPath: "/Applications/Cursor.app")),
            iconName: "cursorarrow.rays"
        )

        let completedRun = DispatchedAgentRun(
            id: "run-completed",
            tool: codex,
            task: "Add unit tests",
            workingDirectory: tempDir,
            status: "completed",
            currentStep: "All tests passed",
            logs: ["done"]
        )
        let handedOffRun = DispatchedAgentRun(
            id: "run-handed-off",
            tool: cursor,
            task: "Polish UI layout",
            workingDirectory: tempDir,
            status: "handed_off",
            currentStep: "Opened Cursor",
            logs: ["opened"]
        )
        let runningRun = DispatchedAgentRun(
            id: "run-running",
            tool: codex,
            task: "Fix race condition",
            workingDirectory: tempDir,
            status: "running",
            currentStep: "Running swift test",
            logs: ["step 1"]
        )

        bridge.upsertDispatchedRun(completedRun)
        bridge.upsertDispatchedRun(handedOffRun)
        bridge.upsertDispatchedRun(runningRun)

        XCTAssertEqual(bridge.activeSessions.first?.id, "dispatch-run-running")
        XCTAssertTrue(bridge.activeSessions.contains(where: { $0.id == "dispatch-run-completed" }))
        XCTAssertTrue(bridge.activeSessions.contains(where: { $0.id == "dispatch-run-handed-off" }))

        if let session = bridge.activeSessions.first {
            XCTAssertEqual(bridge.dispatchedRun(for: session)?.id, "run-running")
        } else {
            XCTFail("Expected running dispatched session in activeSessions")
        }
    }

    @MainActor
    func testLogTruncationCapAndLiveCLIRun() async {
        let shTool = CodingTool(
            id: "cli-sh",
            name: "Shell",
            kind: .cli(executablePath: "/bin/sh"),
            iconName: "terminal.fill"
        )
        var run = DispatchedAgentRun(
            id: "cap-test",
            tool: shTool,
            task: "emit lines",
            workingDirectory: tempDir,
            status: "running",
            currentStep: "starting"
        )
        let lines = (1...350).map { "line-\($0)" }
        run.appendLogLines(lines)
        XCTAssertEqual(run.logs.count, DispatchedAgentRun.maxLogLines)
        XCTAssertEqual(run.logs.first, "line-51")
        XCTAssertEqual(run.logs.last, "line-350")
        XCTAssertEqual(run.currentStep, "line-350")

        let dispatcher = CodingToolDispatcherService()
        let bridge = AIAgentBridgeService(port: 0, storageDirectory: tempDir)
        bridge.toolDispatcher = dispatcher

        let dispatched = dispatcher.dispatch(
            task: "for i in $(seq 1 330); do echo \"step-$i\"; done",
            to: shTool,
            workingDirectory: tempDir,
            bridge: bridge
        )

        let deadline = Date().addingTimeInterval(5.0)
        while Date() < deadline {
            if bridge.dispatchedRuns.first(where: { $0.id == dispatched.id })?.status == "completed" {
                break
            }
            try? await Task.sleep(for: .milliseconds(50))
        }

        let finished = bridge.dispatchedRuns.first(where: { $0.id == dispatched.id })
        XCTAssertEqual(finished?.status, "completed")
        XCTAssertEqual(finished?.exitCode, 0)
        XCTAssertEqual(finished?.logs.count, DispatchedAgentRun.maxLogLines)
        XCTAssertEqual(finished?.logs.last, "step-330")
    }

    @MainActor
    func testCancelDispatchedRunFlow() async {
        let dispatcher = CodingToolDispatcherService()
        let bridge = AIAgentBridgeService(port: 0, storageDirectory: tempDir)
        bridge.toolDispatcher = dispatcher

        let shTool = CodingTool(
            id: "cli-sh",
            name: "Shell",
            kind: .cli(executablePath: "/bin/sh"),
            iconName: "terminal.fill"
        )

        let run = dispatcher.dispatch(
            task: "echo \"booting\"; sleep 30",
            to: shTool,
            workingDirectory: tempDir,
            bridge: bridge
        )

        XCTAssertEqual(run.status, "running")
        try? await Task.sleep(for: .milliseconds(100))

        bridge.cancelDispatchedRun(id: run.id)

        let cancelled = bridge.dispatchedRuns.first(where: { $0.id == run.id })
        XCTAssertEqual(cancelled?.status, "cancelled")
        XCTAssertNotNil(cancelled?.finishedAt)

        let mappedSession = bridge.activeSessions.first(where: { $0.id == "dispatch-\(run.id)" })
        XCTAssertEqual(mappedSession?.status, "cancelled")
        XCTAssertEqual(mappedSession?.isWorking, false)

        // Ensure process termination handler doesn't overwrite cancelled state
        try? await Task.sleep(for: .milliseconds(250))
        XCTAssertEqual(bridge.dispatchedRuns.first(where: { $0.id == run.id })?.status, "cancelled")
    }

    @MainActor
    func testHookEventTakesOverHandedOffAntigravityRun() throws {
        let dispatcher = CodingToolDispatcherService()
        dispatcher.copyToPasteboard = { _ in }
        dispatcher.launchGUIApp = { _, _ in }

        let bridge = AIAgentBridgeService(port: 0, storageDirectory: tempDir)
        bridge.toolDispatcher = dispatcher

        let antigravity = CodingTool(
            id: "app-antigravity",
            name: "Antigravity",
            kind: .guiApp(bundleURL: URL(fileURLWithPath: "/Applications/Antigravity.app")),
            isRunning: true,
            iconName: "sparkles"
        )

        let run = dispatcher.dispatch(
            task: "Verify Finch AI agent bridge integration",
            to: antigravity,
            workingDirectory: tempDir,
            bridge: bridge
        )
        XCTAssertEqual(run.status, "handed_off")

        let payload: [String: Any] = [
            "agent": "Antigravity",
            "session": "agy-hook-1",
            "status": "running",
            "detail": "Analyzing FinchKit",
            "step": "Analyzing FinchKit",
            "tokensUsed": 6400
        ]
        let body = try JSONSerialization.data(withJSONObject: payload)
        let req = ParsedHTTPRequest(
            method: "POST",
            path: "/api/agent/event",
            body: body,
            isLocalHookJSON: true
        )
        let response = bridge.processAgentEvent(req)
        XCTAssertNotNil(response)

        let updatedRun = bridge.dispatchedRuns.first(where: { $0.id == run.id })
        XCTAssertEqual(updatedRun?.status, "running")
        XCTAssertEqual(updatedRun?.logs.last, "[Hook] Analyzing FinchKit")

        let matchingSessions = bridge.activeSessions.filter { $0.agent == "Antigravity" }
        XCTAssertEqual(matchingSessions.count, 1)
        XCTAssertEqual(matchingSessions.first?.tokensUsed, 6400)
        XCTAssertEqual(matchingSessions.first?.status, "running")
    }
}
