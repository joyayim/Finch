import AppKit
import AVFoundation
import Foundation
import SwiftUI
import Testing
@testable import FinchKit

@Suite("Finch Core Tests")
struct FinchCoreTests {

    @Test("MirrorCameraService Never Adds Duplicate Inputs")
    func testMirrorCameraNeverAddsDuplicateInputs() {
        let session = AVCaptureSession()
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .front)
            ?? AVCaptureDevice.default(for: .video) else {
            return
        }
        var factoryCalls = 0
        let firstCount = MirrorCameraService.ensureSingleVideoInput(on: session) {
            factoryCalls += 1
            return try? AVCaptureDeviceInput(device: device)
        }
        let secondCount = MirrorCameraService.ensureSingleVideoInput(on: session) {
            factoryCalls += 1
            return try? AVCaptureDeviceInput(device: device)
        }
        #expect(firstCount <= 1)
        #expect(secondCount == firstCount)
        if firstCount == 1 {
            #expect(factoryCalls == 1)
        }
    }

    @Test("Touchscreen MacBook Pro Dynamic Island Geometry")
    func testDynamicIslandGeometry() {
        let metrics = ScreenIslandMetrics.resolve(
            screenFrame: CGRect(x: 0, y: 0, width: 1512, height: 993),
            safeAreaTop: 40,
            leftAux: CGRect(x: 0, y: 953, width: 726.5, height: 40),
            rightAux: CGRect(x: 785.5, y: 953, width: 726.5, height: 40),
            hasDirectTouch: true,
            displayName: "Built-in Retina Display"
        )

        #expect(metrics.cutoutRectInScreen.width == 59.0)
        #expect(metrics.cutoutRectInScreen.midX == 756.0)
        #expect(metrics.isDynamicIslandCutout == true)
        #expect(metrics.supportsDirectTouch == true)
        #expect(metrics.recommendedTopMargin == 5.0)
        #expect(metrics.cameraMaskSize.width == 63.0)
        #expect(metrics.systemIslandSafeSize == CGSize(width: 144.0, height: 36.0))
    }

    @Test("Nook Has No Duplicate Music Widget")
    func testNoDuplicateMusicWidget() {
        #expect(NookWidgetID.allCases.allSatisfy { $0.rawValue != "music" })
        #expect(NookWidgetID.allCases.contains(.calendar))
        #expect(NookWidgetID.allCases.contains(.pomodoro))
    }

    @Test("Island Material Renders Behind-Window VisualEffectView Without Foreground Blur Layer")
    @MainActor
    func testIslandMaterialRendersBehindWindowVisualEffect() {
        let state = AppState(defaults: UserDefaults(suiteName: "com.finch.test.material")!, startServices: false)
        state.materialTheme = .liquidGlass
        state.expansionMode = .expanded
        state.selectedTab = .nook

        let host = NSHostingView(rootView: DynamicIslandRootView(appState: state))
        host.frame = CGRect(origin: .zero, size: AppState.canvasSize)
        host.layoutSubtreeIfNeeded()

        let win = NSPanel(
            contentRect: NSRect(x: -2000, y: -2000, width: AppState.canvasSize.width, height: AppState.canvasSize.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        win.contentView = host
        win.displayIfNeeded()
        host.layoutSubtreeIfNeeded()

        func findVisualEffectViews(in view: NSView) -> [NSVisualEffectView] {
            var found: [NSVisualEffectView] = []
            if let ve = view as? NSVisualEffectView { found.append(ve) }
            for sub in view.subviews { found.append(contentsOf: findVisualEffectViews(in: sub)) }
            return found
        }

        func containsBackdropLayer(in layer: CALayer?) -> Bool {
            guard let layer else { return false }
            let typeName = String(describing: type(of: layer))
            if typeName.contains("CABackdropLayer") || typeName.contains("SDFLayer") {
                return true
            }
            return (layer.sublayers ?? []).contains(where: { containsBackdropLayer(in: $0) })
        }

        let blurViews = findVisualEffectViews(in: host)
        #expect(!blurViews.isEmpty)
        #expect(blurViews.allSatisfy { $0.blendingMode == .behindWindow })
        #expect(containsBackdropLayer(in: host.layer) == false)
    }

    @Test("Zero Menu-Bar Obstruction, Floating Bottom Dock & Adaptive Tab Sizing")
    @MainActor
    func testPassThroughHitTesting() {
        let state = AppState(defaults: UserDefaults(suiteName: "com.finch.test.hit")!, startServices: false)
        state.metrics = .fallbackM5Pro14
        state.expansionMode = .compact
        state.compactStyle = .companionPill
        state.widgets.isPomodoroRunning = true

        let host = PassThroughHostingView(rootView: Text("Island"))
        host.frame = CGRect(origin: .zero, size: AppState.canvasSize)
        host.activeHitRectsProvider = { state.activeHitRects(in: AppState.canvasSize) }
        host.exclusionRectProvider = { state.nativeIslandExclusionRect(in: AppState.canvasSize) }

        // Dead center of MacBook's native Dynamic Island MUST pass through (false) in compact mode
        #expect(host.hitTestTopDown(CGPoint(x: 400, y: 22)) == false)

        // Right companion pill MUST capture clicks/touches
        let rightPill = state.companionRightFrame(in: AppState.canvasSize)
        #expect(host.hitTestTopDown(CGPoint(x: rightPill.midX, y: rightPill.midY)) == true)

        // Expanded mode MUST sit strictly BELOW the macOS 45pt Menu Bar (zero obstruction!)
        state.expansionMode = .expanded
        state.selectedTab = .nook
        let expandedFrame = state.currentIslandCanvasFrame(in: AppState.canvasSize)
        #expect(expandedFrame.minY >= 45.0)
        // Entire top menu bar band (left labels, center native Dynamic Island, right status icons) passes through!
        #expect(host.hitTestTopDown(CGPoint(x: 120, y: 20)) == false)
        #expect(host.hitTestTopDown(CGPoint(x: 400, y: 20)) == false)
        #expect(host.hitTestTopDown(CGPoint(x: 680, y: 20)) == false)

        // Detached floating bottom dock sits 10pt below expanded card and captures hits
        let dockFrame = state.floatingDockCanvasFrame(in: AppState.canvasSize)
        #expect(dockFrame != nil)
        if let dock = dockFrame {
            #expect(dock.minY == expandedFrame.maxY + 10.0)
            #expect(host.hitTestTopDown(CGPoint(x: dock.midX, y: dock.midY)) == true)
            #expect(host.hitTestTopDown(CGPoint(x: dock.minX - 60, y: dock.midY)) == false)
        }

        // Adaptive tab width morphing: Nook > Lyrics > Mirror
        let nookWidth = state.currentIslandSize().width
        state.selectedTab = .lyrics
        state.lyricsImmersiveMode = true
        let lyricsWidth = state.currentIslandSize().width
        state.selectedTab = .mirror
        let mirrorWidth = state.currentIslandSize().width
        #expect(nookWidth > lyricsWidth)
        #expect(lyricsWidth > mirrorWidth)
    }

    @Test("Merged Wings Layout Geometry, Hit-Testing & Click-to-Expand")
    @MainActor
    func testMergedWingsGeometryAndClickToExpand() {
        let suiteName = "com.finch.test.merged.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults, startServices: false)
        state.metrics = .fallbackM5Pro14
        state.compactStyle = .mergedWings
        state.expansionMode = .compact
        state.calendar.setDemoMode(true)
        state.aiAgents.setDemoMode(true)
        state.widgets.isPomodoroRunning = false

        // 1. Balanced merged size & non-overlapping wings
        let expectedSize = CGSize(width: state.systemIslandClearanceWidth + 236.0, height: 36.0)
        #expect(state.currentIslandSize() == expectedSize)

        let exclusion = state.nativeIslandExclusionRect(in: AppState.canvasSize)
        let leftWing = state.mergedLeftWingFrame(in: AppState.canvasSize)
        let rightWing = state.mergedRightWingFrame(in: AppState.canvasSize)
        #expect(leftWing.intersects(exclusion) == false)
        #expect(rightWing.intersects(exclusion) == false)

        let host = PassThroughHostingView(rootView: Text("Island"))
        host.frame = CGRect(origin: .zero, size: AppState.canvasSize)
        host.activeHitRectsProvider = { state.activeHitRects(in: AppState.canvasSize) }
        host.exclusionRectProvider = { state.nativeIslandExclusionRect(in: AppState.canvasSize) }

        // Center native Dynamic Island passes through; both wings capture clicks
        #expect(host.hitTestTopDown(CGPoint(x: 400, y: 22)) == false)
        #expect(host.hitTestTopDown(CGPoint(x: leftWing.midX, y: leftWing.midY)) == true)
        #expect(host.hitTestTopDown(CGPoint(x: rightWing.midX, y: rightWing.midY)) == true)

        // 2. Hover right wing -> contextual agentSession peek; compact wings AND peek card stay live
        state.aiAgents.pendingApprovals.removeAll()
        state.previewWingOnHover(.right)
        state.peek(pinned: false)
        #expect(state.expansionMode == .peek)
        #expect(state.activePeekContent == .agentSession)
        #expect(host.hitTestTopDown(CGPoint(x: 400, y: 22)) == false)
        #expect(host.hitTestTopDown(CGPoint(x: leftWing.midX, y: leftWing.midY)) == true)
        #expect(host.hitTestTopDown(CGPoint(x: rightWing.midX, y: rightWing.midY)) == true)
        #expect(host.hitTestTopDown(CGPoint(x: 400, y: 100)) == true)

        // Hovering left wing during unpinned peek switches content to meeting
        if let meeting = state.calendar.nextMeeting, meeting.minutesUntil <= 60 {
            state.previewWingOnHover(.left)
            #expect(state.activePeekContent == .meeting(meeting.id))
        }

        // 3. Clicking left wing expands directly to .calendar (when meeting <= 60m)
        if let meeting = state.calendar.nextMeeting, meeting.minutesUntil <= 60 {
            state.activateCompactWing(.left)
            #expect(state.expansionMode == .expanded)
            #expect(state.selectedTab == .calendar)
            #expect(state.isPinnedByTouchOrClick == true)
        }

        // 4. Collapse and click right wing -> expands directly to .agents
        state.collapse()
        #expect(state.expansionMode == .compact)
        #expect(state.hoveredCompactWing == nil)
        state.activateCompactWing(.right)
        #expect(state.expansionMode == .expanded)
        #expect(state.selectedTab == .agents)
        #expect(state.isPinnedByTouchOrClick == true)

        // 5. Render DynamicIslandRootView across compact, peek, and expanded without layout errors
        let rootHost = NSHostingView(rootView: DynamicIslandRootView(appState: state))
        rootHost.frame = CGRect(origin: .zero, size: AppState.canvasSize)
        for mode in ExpansionMode.allCases {
            state.expansionMode = mode
            if mode == .peek {
                state.activePeekContent = .agentSession
            }
            rootHost.layoutSubtreeIfNeeded()
        }
    }

    @Test("Calendar Meeting URL Extractor")
    func testMeetingLinkExtraction() {
        let meet = MeetingLinkExtractor.extract(from: [nil, "Online", "Join here https://meet.google.com/xyz-abcd-efg please"])
        #expect(meet?.platform == "Google Meet")
        #expect(meet?.url.absoluteString == "https://meet.google.com/xyz-abcd-efg")

        let zoom = MeetingLinkExtractor.extract(from: ["https://us05web.zoom.us/j/123456789?pwd=abc", nil, nil])
        #expect(zoom?.platform == "Zoom")

        let teams = MeetingLinkExtractor.extract(from: [nil, nil, "https://teams.microsoft.com/l/meetup-join/19%3ameeting_123"])
        #expect(teams?.platform == "Teams")
    }

    @Test("Synced Lyrics LRC Parser")
    func testLyricsParser() {
        let lrc = """
        [00:00.00] Intro line
        [00:12.50] Second line
        [00:25.00] Third line
        """
        let lines = LyricsParser.parse(lrc: lrc)
        #expect(lines.count == 3)
        #expect(LyricsParser.activeLineIndex(in: lines, at: 5.0) == 0)
        #expect(LyricsParser.activeLineIndex(in: lines, at: 13.0) == 1)
        #expect(LyricsParser.activeLineIndex(in: lines, at: 40.0) == 2)
    }

    @Test("File Converter TXT -> PDF and PNG -> JPG/PDF")
    func testFileConverter() async throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("FinchConverterTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // TXT -> PDF
        let txtURL = tempDir.appendingPathComponent("sample.txt")
        try "Hello Finch Dynamic Island PDF!".write(to: txtURL, atomically: true, encoding: .utf8)
        let pdfURL = try await FileConverterService.convert(sourceURL: txtURL, to: .pdf, outputDirectory: tempDir)
        #expect(FileManager.default.fileExists(atPath: pdfURL.path))
        let pdfData = try Data(contentsOf: pdfURL)
        #expect(pdfData.count > 100)

        // PNG -> JPG & PDF
        let pngURL = tempDir.appendingPathComponent("dot.png")
        let img = NSImage(size: NSSize(width: 64, height: 64))
        img.lockFocus()
        NSColor.systemBlue.setFill()
        NSBezierPath(rect: NSRect(x: 0, y: 0, width: 64, height: 64)).fill()
        img.unlockFocus()
        if let tiff = img.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff),
           let pngData = rep.representation(using: .png, properties: [:]) {
            try pngData.write(to: pngURL)
        }
        let jpgURL = try await FileConverterService.convert(sourceURL: pngURL, to: .jpg, outputDirectory: tempDir)
        #expect(FileManager.default.fileExists(atPath: jpgURL.path))
        #expect(try Data(contentsOf: jpgURL).count > 100)

        let imgPdfURL = try await FileConverterService.convert(sourceURL: pngURL, to: .pdf, outputDirectory: tempDir)
        #expect(FileManager.default.fileExists(atPath: imgPdfURL.path))
        #expect(try Data(contentsOf: imgPdfURL).count > 100)
    }

    @Test("AI Agent Bridge End-to-End HTTP Event & Blocking Approval")
    @MainActor
    func testAIAgentBridgeHTTP() async throws {
        let testPort: UInt16 = 27991
        let bridge = AIAgentBridgeService(port: testPort)
        bridge.setDemoMode(false)

        var triggeredPeek = false
        bridge.onApprovalRequested = { _ in
            triggeredPeek = true
        }
        bridge.startServer(port: testPort)
        defer { bridge.stopServer() }

        // Wait briefly for NWListener ready
        for _ in 0..<25 {
            if bridge.isServerRunning { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(bridge.isServerRunning == true)

        // 1. Send event
        let eventURL = URL(string: "http://127.0.0.1:\(testPort)/api/agent/event")!
        var eventReq = URLRequest(url: eventURL)
        eventReq.httpMethod = "POST"
        eventReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        eventReq.httpBody = Data(#"{"agent":"Claude Code","session":"test-run","status":"running_tool","detail":"Testing","tokensUsed":1200}"#.utf8)
        let (_, eventResp) = try await URLSession.shared.data(for: eventReq)
        #expect((eventResp as? HTTPURLResponse)?.statusCode == 200)
        #expect(bridge.activeSessions.contains(where: { $0.session == "test-run" }))

        // 2. Send blocking approval (wait: true)
        let approvalURL = URL(string: "http://127.0.0.1:\(testPort)/api/agent/approval")!
        var approvalReq = URLRequest(url: approvalURL)
        approvalReq.httpMethod = "POST"
        approvalReq.setValue("application/json", forHTTPHeaderField: "Content-Type")
        approvalReq.httpBody = Data(#"{"agent":"Claude Code","tool":"Bash","command":"echo hi","cwd":"~","wait":true}"#.utf8)

        let responseTask = Task {
            let (data, _) = try await URLSession.shared.data(for: approvalReq)
            return String(data: data, encoding: .utf8) ?? ""
        }

        // Wait for pending approval to arrive
        for _ in 0..<40 {
            if !bridge.pendingApprovals.isEmpty { break }
            try await Task.sleep(for: .milliseconds(50))
        }
        #expect(triggeredPeek == true)
        let reqID = try #require(bridge.pendingApprovals.first?.id)

        // User taps Approve
        bridge.decideApproval(id: reqID, approved: true)
        let responseBody = try await responseTask.value
        #expect(responseBody.contains("\"decision\":\"approved\""))
    }

    @Test("Real User Data Mode Has Zero Fake Seeded Filler Data")
    @MainActor
    func testRealDataModeHasNoFillerData() {
        let suiteName = "com.finch.test.realdata.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults, startServices: false)
        #expect(state.demoModeEnabled == false)
        #expect(state.nowPlaying.hasActiveTrack == false)
        #expect(state.calendar.events.allSatisfy { !$0.isDemo })
        #expect(state.aiAgents.activeSessions.allSatisfy { !$0.id.hasPrefix("demo-") })
        #expect(state.aiAgents.usageProviders.isEmpty == true)
    }

    @Test("LRCLIB Synced Lyrics JSON Parser & Plain Lyrics Fallback")
    func testLRCLIBResponseParser() {
        let syncedJSON = Data(#"""
        {
          "id": 655383,
          "trackName": "Dressed In Black",
          "artistName": "Sia",
          "duration": 400.0,
          "syncedLyrics": "[00:11.21] I had given up\n[00:14.71] I didn't know who to trust, oh\n[00:21.05] So I designed a shell"
        }
        """#.utf8)
        let synced = NowPlayingService.parseLRCLIBResponse(syncedJSON, targetDuration: 400.0)
        #expect(synced.lrcToCache != nil)
        #expect(synced.lines.count == 3)
        #expect(synced.lines[0].text == "I had given up")
        #expect(abs(synced.lines[1].time - 14.71) < 0.05)

        let searchArrayJSON = Data(#"""
        [
          {"duration": 120.0, "syncedLyrics": "[00:05.00] Wrong length"},
          {"duration": 399.5, "syncedLyrics": "[00:10.00] Best match"}
        ]
        """#.utf8)
        let matched = NowPlayingService.parseLRCLIBResponse(searchArrayJSON, targetDuration: 400.0)
        #expect(matched.lines.count == 1)
        #expect(matched.lines[0].text == "Best match")

        let plainOnlyJSON = Data(#"""
        {"duration": 120.0, "plainLyrics": "Line one\nLine two\nLine three"}
        """#.utf8)
        let plain = NowPlayingService.parseLRCLIBResponse(plainOnlyJSON, targetDuration: 120.0)
        #expect(plain.lrcToCache == nil)
        #expect(plain.lines.count == 3)
        #expect(plain.lines[2].text == "Line three")
    }

    @Test("Local AI Agent Process Scanner Detects Running Coding Tools")
    func testLocalAIProcessScanner() {
        let samplePS = """
        68672   2.0 16:40:03 /Applications/Antigravity.app/Contents/MacOS/Antigravity
        68680   0.5 16:40:01 /Applications/Antigravity.app/Contents/Frameworks/Antigravity Helper (Renderer).app/Contents/MacOS/Antigravity Helper (Renderer)
        12345   3.2 00:12:10 /opt/homebrew/bin/claude
        99999   0.1 01:00:00 /usr/bin/find
        """
        let sessions = AIAgentBridgeService.parseProcessListOutput(samplePS)
        #expect(sessions.count == 2)
        #expect(sessions.contains(where: { $0.agent == "Antigravity" && $0.session == "PID 68672" && $0.status == "active" }))
        #expect(sessions.contains(where: { $0.agent == "Claude Code" && $0.session == "PID 12345" && $0.status == "active" }))
        #expect(sessions.allSatisfy { !$0.agent.lowercased().contains("helper") })
    }

    @Test("Tray, Widgets & Prompter Real Data Persistence & Demo Cleanup")
    @MainActor
    func testRealDataPersistenceAndDemoCleanup() throws {
        let tempDir = FileManager.default.temporaryDirectory.appendingPathComponent("FinchPersistTest-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        // Seed legacy demo widgets_state.json to verify cleanup
        let legacyWidgetsJSON = Data(#"""
        {
          "todos": [
            {"id":"DBD04D28-C3B4-4444-B9E7-92B93D0743EC","title":"验收触屏灵动岛下拉/横滑手势","isDone":false},
            {"id":"11111111-1111-1111-1111-111111111111","title":"用户真实待办","isDone":false}
          ],
          "noteText": "Finch 随手记：轻触顶部灵动岛随时展开，支持 Liquid Glass 与 PROLED 纯黑两种质感。"
        }
        """#.utf8)
        try legacyWidgetsJSON.write(to: tempDir.appendingPathComponent("widgets_state.json"))

        let widgets1 = WidgetsAndShortcutsService(storageDirectory: tempDir)
        #expect(widgets1.todos.count == 1)
        #expect(widgets1.todos[0].title == "用户真实待办")
        #expect(widgets1.noteText.isEmpty)
        widgets1.noteText = "真实会议记录"
        let widgets2 = WidgetsAndShortcutsService(storageDirectory: tempDir)
        #expect(widgets2.noteText == "真实会议记录")

        // Tray & clipboard persistence
        let tray1 = TrayAndClipboardService(storageDirectory: tempDir)
        #expect(tray1.clipboardHistory.isEmpty)
        tray1.addPocket(name: "发布材料")
        tray1.addDroppedText("https://developer.apple.com/documentation/xcode/notarizing-macos-software-before-distribution")
        let tray2 = TrayAndClipboardService(storageDirectory: tempDir)
        #expect(tray2.pockets.contains(where: { $0.name == "发布材料" }))
        #expect(tray2.clipboardHistory.count == 1)

        // Prompter persistence
        let prompter1 = PrompterService(storageDirectory: tempDir)
        #expect(prompter1.scriptText.isEmpty)
        prompter1.scriptText = "大家好，这是真实演讲稿"
        let prompter2 = PrompterService(storageDirectory: tempDir)
        #expect(prompter2.scriptText == "大家好，这是真实演讲稿")
    }
}
