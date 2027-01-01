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

    @Test("Finch Workspace Has No Duplicate Music Widget")
    func testNoDuplicateMusicWidget() {
        #expect(FinchWidgetID.allCases.allSatisfy { $0.rawValue != "music" })
        #expect(FinchWidgetID.allCases.contains(.calendar))
        #expect(FinchWidgetID.allCases.contains(.pomodoro))
    }

    @Test("Island Material Renders Behind-Window VisualEffectView Without Foreground Blur Layer")
    @MainActor
    func testIslandMaterialRendersBehindWindowVisualEffect() {
        let state = AppState(defaults: UserDefaults(suiteName: "com.finch.test.material")!, startServices: false)
        state.materialTheme = .liquidGlass
        state.expansionMode = .expanded
        state.selectedTab = .finch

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
        state.selectedTab = .finch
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

        // Adaptive tab width morphing: Finch > Lyrics > Mirror
        let finchWidth = state.currentIslandSize().width
        state.selectedTab = .lyrics
        state.lyricsImmersiveMode = true
        let lyricsWidth = state.currentIslandSize().width
        state.selectedTab = .mirror
        let mirrorWidth = state.currentIslandSize().width
        #expect(finchWidth > lyricsWidth)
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
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("finch-agent-bridge-test-\(UUID().uuidString)", isDirectory: true)
        let fixture = AgentSubscriptionFixture()
        let subscription = fixture.subscription()
        let observability = AgentObservabilityService(
            storageURL: directory.appendingPathComponent("traces.json"), subscription: subscription
        )
        observability.setPayloadCaptureEnabled(true)
        let bridge = AIAgentBridgeService(port: testPort, storageDirectory: directory, observability: observability)
        defer { try? FileManager.default.removeItem(at: directory) }
        bridge.setDemoMode(false)

        var triggeredPeek = false
        bridge.onApprovalRequested = { _ in
            triggeredPeek = true
        }
        bridge.startServer(port: testPort, scanLocalProcesses: false)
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
        let (freeData, eventResp) = try await URLSession.shared.data(for: eventReq)
        #expect((eventResp as? HTTPURLResponse)?.statusCode == 200)
        #expect(String(decoding: freeData, as: UTF8.self).contains("\"traceCaptured\":false"))
        #expect(bridge.activeSessions.contains(where: { $0.session == "test-run" }))
        #expect(!FileManager.default.fileExists(atPath: directory.appendingPathComponent("traces.json").path))

        try subscription.importReceipt(fixture.receipt())
        let traceID = UUID()
        eventReq.httpBody = Data(#"{"agent":"Claude Code","session":"test-run","status":"completed","traceId":"\#(traceID.uuidString)","traceEnd":true,"kind":"generation","input":"Test input","output":"Test output","model":"test-model","tokens":12}"#.utf8)
        let (paidData, paidResponse) = try await URLSession.shared.data(for: eventReq)
        #expect((paidResponse as? HTTPURLResponse)?.statusCode == 200)
        #expect(String(decoding: paidData, as: UTF8.self).contains("\"traceCaptured\":true"))
        let trace = try #require(observability.traces.first)
        #expect(trace.id == traceID && trace.isComplete && trace.totalTokens == 12)
        #expect(trace.observations.first?.output == "Test output")
        try subscription.removeReceipt()
        #expect(observability.traces.isEmpty)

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
        #expect(sessions.contains(where: { $0.agent == "Antigravity" && $0.session == "PID 68672" && $0.status == "detected" }))
        #expect(sessions.contains(where: { $0.agent == "Claude Code" && $0.session == "PID 12345" && $0.status == "detected" }))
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

    @Test("Multi-Language Resolution, Exhaustive Translations & Live Switching")
    @MainActor
    func testMultiLanguageEngine() {
        let originalLang = L10n.currentLanguage
        defer { L10n.setCurrentLanguage(originalLang) }

        #expect(ResolvedLanguage.resolve(preference: .system, preferredLanguages: ["zh-Hant-HK", "en"]) == .zhHant)
        #expect(ResolvedLanguage.resolve(preference: .system, preferredLanguages: ["zh-Hans-CN"]) == .zhHans)
        #expect(ResolvedLanguage.resolve(preference: .system, preferredLanguages: ["ja-JP", "en-US"]) == .ja)
        #expect(ResolvedLanguage.resolve(preference: .system, preferredLanguages: ["en-US"]) == .en)
        #expect(ResolvedLanguage.resolve(preference: .en, preferredLanguages: ["zh-Hant-HK"]) == .en)
        #expect(ResolvedLanguage.resolve(preference: .ja, preferredLanguages: ["zh-Hans-CN"]) == .ja)

        // Verify every catalog entry is non-empty in all 4 languages and English has no CJK characters
        func containsCJK(_ text: String) -> Bool {
            text.unicodeScalars.contains { scalar in
                (0x4E00...0x9FFF).contains(scalar.value)
                    || (0x3400...0x4DBF).contains(scalar.value)
                    || (0x3040...0x30FF).contains(scalar.value)
            }
        }
        #expect(!L10n.allEntries.isEmpty)
        for (key, entry) in L10n.allEntries {
            for lang in ResolvedLanguage.allCases {
                #expect(!entry(lang).trimmingCharacters(in: .whitespacesAndNewlines).isEmpty, "Empty translation for \(key) in \(lang)")
            }
            #expect(!containsCJK(entry(.en)), "Unexpected CJK in English string for \(key): \(entry(.en))")
        }

        let suiteName = "com.finch.test.l10n.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults, startServices: false)
        var callbackCount = 0
        state.onLanguageChanged = { callbackCount += 1 }

        state.appLanguage = .en
        #expect(callbackCount == 1)
        #expect(state.resolvedLanguage == .en)
        #expect(IslandTab.finch.localizedTitle(in: .en) == "Finch")
        #expect(SettingsTab.finch.toolbarTitle(in: .en) == "Finch")
        #expect(IslandTab.tray.localizedTitle(in: .en) == "Tray")
        #expect(SettingsTab.general.windowTitle(in: .en) == "General")
        #expect(state.widgets.pomodoroModeLabel == "Focus")

        state.appLanguage = .ja
        #expect(callbackCount == 2)
        #expect(state.resolvedLanguage == .ja)
        #expect(IslandTab.calendar.localizedTitle(in: .ja) == "カレンダー")
        #expect(state.widgets.pomodoroModeLabel == "集中")

        state.appLanguage = .zhHant
        #expect(callbackCount == 3)
        #expect(SettingsTab.general.windowTitle(in: .zhHant) == "一般")
        #expect(state.widgets.pomodoroModeLabel == "專注")

        state.appLanguage = .zhHans
        #expect(callbackCount == 4)
        #expect(SettingsTab.general.windowTitle(in: .zhHans) == "通用")
        #expect(IslandTab.finch.localizedTitle(in: .zhHans) == "Finch")
        #expect(state.widgets.pomodoroModeLabel == "专注")
    }

    @Test("Mac Preferences SettingsView Renders All 10 Tabs & Persists/Resets Settings")
    @MainActor
    func testMacPreferencesWindowAndReset() {
        let originalLang = L10n.currentLanguage
        defer { L10n.setCurrentLanguage(originalLang) }

        let suiteName = "com.finch.test.settings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults, startServices: false)
        let controller = SettingsWindowController(appState: state)
        let host = NSHostingView(rootView: SettingsView(appState: state))
        host.frame = NSRect(x: 0, y: 0, width: SettingsWindowController.defaultWidth, height: 780)

        for lang in AppLanguage.allCases where lang != .system {
            state.appLanguage = lang
            for tab in SettingsTab.allCases {
                state.selectedSettingsTab = tab
                controller.animateToTab(tab, animated: false)
                #expect(controller.window?.title == tab.windowTitle(in: state.resolvedLanguage))
                host.layoutSubtreeIfNeeded()
            }
        }

        // Verify persistence
        state.preferRoundButtons = false
        state.preventCloseOnMouseLeaveWhileTyping = false
        state.lockWhileTyping = true
        state.widgetPadding = 16.0
        state.virtualIslandEnabled = true
        state.virtualIslandWidth = 212.0
        state.virtualIslandHeightOffset = 14.0
        state.transparentVirtualIsland = true
        state.fullscreenBehavior = .allScreens
        state.mediaSourcePreference = .spotify
        state.showMenuBarIcon = false
        state.meetingAlertLeadMinutes = 30
        state.pullDownToExpandEnabled = false
        state.swipeUpToCollapseEnabled = false
        state.horizontalSwipeTabsEnabled = false
        state.showMirrorInDock = false
        state.clipboardMonitoringEnabled = false
        state.dragToTopOpensTray = false
        state.shakeToOpenTray = false

        let reloaded = AppState(defaults: defaults, startServices: false)
        #expect(reloaded.preferRoundButtons == false)
        #expect(reloaded.preventCloseOnMouseLeaveWhileTyping == false)
        #expect(reloaded.lockWhileTyping == true)
        #expect(reloaded.widgetPadding == 16.0)
        #expect(reloaded.virtualIslandEnabled == true)
        #expect(reloaded.virtualIslandWidth == 212.0)
        #expect(reloaded.virtualIslandHeightOffset == 14.0)
        #expect(reloaded.transparentVirtualIsland == true)
        #expect(reloaded.fullscreenBehavior == .allScreens)
        #expect(reloaded.mediaSourcePreference == .spotify)
        #expect(reloaded.showMenuBarIcon == false)
        #expect(reloaded.meetingAlertLeadMinutes == 30)
        #expect(reloaded.pullDownToExpandEnabled == false)
        #expect(reloaded.swipeUpToCollapseEnabled == false)
        #expect(reloaded.horizontalSwipeTabsEnabled == false)
        #expect(reloaded.showMirrorInDock == false)
        #expect(reloaded.clipboardMonitoringEnabled == false)
        #expect(reloaded.dragToTopOpensTray == false)
        #expect(reloaded.shakeToOpenTray == false)

        // Verify resetAllSettings restores defaults
        reloaded.resetAllSettings()
        #expect(reloaded.appLanguage == .system)
        #expect(reloaded.preferRoundButtons == true)
        #expect(reloaded.preventCloseOnMouseLeaveWhileTyping == true)
        #expect(reloaded.lockWhileTyping == false)
        #expect(reloaded.widgetPadding == 12.0)
        #expect(reloaded.virtualIslandEnabled == false)
        #expect(reloaded.virtualIslandWidth == 184.0)
        #expect(reloaded.virtualIslandHeightOffset == 8.0)
        #expect(reloaded.transparentVirtualIsland == false)
        #expect(reloaded.fullscreenBehavior == .notchedScreensOnly)
        #expect(reloaded.mediaSourcePreference == .system)
        #expect(reloaded.showMenuBarIcon == true)
        #expect(reloaded.meetingAlertLeadMinutes == 60)
        #expect(reloaded.pullDownToExpandEnabled == true)
        #expect(reloaded.swipeUpToCollapseEnabled == true)
        #expect(reloaded.horizontalSwipeTabsEnabled == true)
        #expect(reloaded.showMirrorInDock == true)
        #expect(reloaded.clipboardMonitoringEnabled == true)
        #expect(reloaded.dragToTopOpensTray == true)
        #expect(reloaded.shakeToOpenTray == true)
    }

    @Test("Native Dynamic Island Coexistence, Hover Corridor Bridge & Unified Morphing")
    @MainActor
    func testNativeDynamicIslandCoexistenceAndHoverMorphing() {
        let suiteName = "com.finch.test.hovermorph.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults, startServices: false)
        state.metrics = .fallbackM5Pro14
        state.compactStyle = .companionPill
        state.expansionMode = .compact
        state.hoverOpensWorkspace = true
        state.aiAgents.setDemoMode(true)
        state.nowPlaying.setDemoMode(true)

        let host = PassThroughHostingView(rootView: DynamicIslandRootView(appState: state))
        host.frame = CGRect(origin: .zero, size: AppState.canvasSize)
        host.activeHitRectsProvider = { state.activeHitRects(in: AppState.canvasSize) }
        host.exclusionRectProvider = { state.nativeIslandExclusionRect(in: AppState.canvasSize) }

        // 1. Native Dynamic Island center ALWAYS yields to macOS across all modes
        for mode in ExpansionMode.allCases {
            state.expansionMode = mode
            #expect(state.isCanvasPointInNativeIsland(CGPoint(x: 400, y: 20)) == true)
            #expect(state.isCanvasPointInHoverKeepAliveZone(CGPoint(x: 400, y: 20)) == false)
            host.layoutSubtreeIfNeeded()
        }

        // 2. Wing-to-card bridge & card-to-dock gap keep hover alive without obstructing menu bar clicks
        state.expansionMode = .expanded
        state.selectedTab = .finch
        let expandedFrame = state.currentIslandCanvasFrame(in: AppState.canvasSize)
        #expect(state.isCanvasPointInHoverKeepAliveZone(CGPoint(x: 450, y: 44)) == true)
        #expect(state.isCanvasPointInHoverKeepAliveZone(CGPoint(x: 400, y: expandedFrame.maxY + 5)) == true)
        #expect(host.hitTestTopDown(CGPoint(x: 450, y: 20)) == false)

        // 3. Smart hover wing routing
        #expect(state.preferredTabForHover(wing: .left) == .lyrics)
        #expect(state.preferredTabForHover(wing: .right) == .agents)

        // 4. Verify zero CABackdropLayer / SDFLayer after unifying the morphing shell
        let win = NSPanel(
            contentRect: NSRect(x: -2000, y: -2000, width: AppState.canvasSize.width, height: AppState.canvasSize.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        win.contentView = host
        for mode in [ExpansionMode.compact, .peek, .expanded, .compact] {
            state.expansionMode = mode
            win.displayIfNeeded()
            host.layoutSubtreeIfNeeded()
        }

        func containsBackdropLayer(in layer: CALayer?) -> Bool {
            guard let layer else { return false }
            let typeName = String(describing: type(of: layer))
            if typeName.contains("CABackdropLayer") || typeName.contains("SDFLayer") {
                return true
            }
            return (layer.sublayers ?? []).contains(where: { containsBackdropLayer(in: $0) })
        }
        #expect(containsBackdropLayer(in: host.layer) == false)
    }

    @Test("Symmetrical Dual Wings, 3-Tier Dynamic Shrinking & Zero Native Popover Hijack")
    @MainActor
    func testSymmetricalDualWingsAndDynamicShrinking() {
        let suiteName = "com.finch.test.dualwings.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults, startServices: false)
        state.metrics = .fallbackM5Pro14
        state.compactStyle = .mergedWings
        state.expansionMode = .compact

        let host = PassThroughHostingView(rootView: DynamicIslandRootView(appState: state))
        host.frame = CGRect(origin: .zero, size: AppState.canvasSize)
        host.activeHitRectsProvider = { state.activeHitRects(in: AppState.canvasSize) }
        host.exclusionRectProvider = { state.nativeIslandExclusionRect(in: AppState.canvasSize) }

        // 1. Idle Native Dynamic Island -> full symmetrical wings
        #expect(state.wingCompactness == .expandedWings)
        #expect(state.effectiveClearanceWidth == 144.0)
        #expect(state.mergedSingleWingWidth == 118.0)

        state.compactStyle = .companionPill
        let leftIdle = state.companionLeftFrame(in: AppState.canvasSize)
        let rightIdle = state.companionRightFrame(in: AppState.canvasSize)
        #expect(leftIdle != nil)
        if let l = leftIdle {
            #expect(abs((l.maxX + rightIdle.minX) / 2.0 - 400.0) < 0.01)
            #expect(l.intersects(state.nativeIslandExclusionRect(in: AppState.canvasSize)) == false)
            #expect(rightIdle.intersects(state.nativeIslandExclusionRect(in: AppState.canvasSize)) == false)
        }
        state.compactStyle = .mergedWings

        // Center-below pull-down sensor MUST pass through on native Dynamic Island Macs!
        #expect(host.hitTestTopDown(CGPoint(x: 400, y: 45)) == false)

        // 2. Active Music (like user's screenshot where native island widens to 143.5pt) -> compactIcons
        state.systemActivity.isSystemAudioOutputActive = true
        #expect(state.wingCompactness == .compactIcons)
        #expect(state.effectiveClearanceWidth >= 170.0)
        #expect(state.mergedSingleWingWidth == 58.0)
        #expect(state.mergedCompactFrame(in: AppState.canvasSize).width < 380.0)
        let exclMusic = state.nativeIslandExclusionRect(in: AppState.canvasSize)
        #expect(state.mergedLeftWingFrame(in: AppState.canvasSize).intersects(exclMusic) == false)
        #expect(state.mergedRightWingFrame(in: AppState.canvasSize).intersects(exclMusic) == false)
        host.layoutSubtreeIfNeeded()

        // 3. Hovering / Controlling Native Dynamic Island -> yieldedMicro
        state.isInteractingWithNativeIsland = true
        #expect(state.wingCompactness == .yieldedMicro)
        #expect(state.effectiveClearanceWidth >= 204.0)
        #expect(state.mergedSingleWingWidth == 40.0)
        let exclYield = state.nativeIslandExclusionRect(in: AppState.canvasSize)
        #expect(state.mergedLeftWingFrame(in: AppState.canvasSize).intersects(exclYield) == false)
        #expect(state.mergedRightWingFrame(in: AppState.canvasSize).intersects(exclYield) == false)
        host.layoutSubtreeIfNeeded()
    }

    @Test("Apple Music Cascading Lyrics Window, Progress Sweep & Zero Backdrop Layers")
    @MainActor
    func testCascadingLyricsWindowAndZeroBackdrop() {
        let suiteName = "com.finch.test.lyricswave.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults, startServices: false)
        state.expansionMode = .expanded
        state.selectedTab = .lyrics
        state.nowPlaying.setDemoMode(true)
        state.nowPlaying.elapsed = 0.0

        // Line 0 starts at 0.0, Line 1 starts at 12.0, Line 2 starts at 24.0
        let win0 = state.nowPlaying.visibleLyricWindow(radius: 3)
        #expect(state.nowPlaying.activeLyricIndex == 0)
        #expect(win0.contains(where: { $0.line.id == 1 }))
        let pStart = state.nowPlaying.activeLyricProgress
        state.nowPlaying.elapsed = 6.0
        let pMid = state.nowPlaying.activeLyricProgress
        #expect(pMid > pStart && pMid < 1.0)

        // Advance to line 1 — same line.id == 1 MUST stay in window for smooth vertical motion
        state.nowPlaying.elapsed = 12.5
        let win1 = state.nowPlaying.visibleLyricWindow(radius: 3)
        #expect(state.nowPlaying.activeLyricIndex == 1)
        #expect(win1.contains(where: { $0.line.id == 0 }))
        #expect(win1.contains(where: { $0.line.id == 1 }))
        #expect(win1.contains(where: { $0.line.id == 2 }))

        // Render both Immersive & Split modes across 3 transitions with zero CABackdropLayer
        let host = NSHostingView(rootView: DynamicIslandRootView(appState: state))
        host.frame = NSRect(x: 0, y: 0, width: AppState.canvasSize.width, height: AppState.canvasSize.height)
        let panel = NSPanel(
            contentRect: NSRect(x: -2000, y: -2000, width: AppState.canvasSize.width, height: AppState.canvasSize.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = host

        for immersive in [true, false] {
            state.lyricsImmersiveMode = immersive
            for t in [2.0, 14.0, 26.0] {
                state.nowPlaying.elapsed = t
                panel.displayIfNeeded()
                host.layoutSubtreeIfNeeded()
            }
        }

        func containsBackdropLayer(in layer: CALayer?) -> Bool {
            guard let layer else { return false }
            let typeName = String(describing: type(of: layer))
            if typeName.contains("CABackdropLayer") || typeName.contains("SDFLayer") {
                return true
            }
            return (layer.sublayers ?? []).contains(where: { containsBackdropLayer(in: $0) })
        }
        #expect(containsBackdropLayer(in: host.layer) == false)
    }

    @Test("Mac-Style Customizable Floating Dock, Settings Action & Reordering")
    @MainActor
    func testCustomizableFloatingDockAndSettingsButton() {
        let suiteName = "com.finch.test.dock.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let state = AppState(defaults: defaults, startServices: false)
        state.expansionMode = .expanded
        state.selectedTab = .finch

        // 1. Default Dock configuration
        #expect(state.dockTabs == AppState.defaultDockTabs)
        #expect(state.showMirrorInDock == true)
        #expect(state.showSettingsInDock == true)
        #expect(state.dockMagnificationEnabled == true)
        #expect(state.dockScale == 1.0)
        #expect(state.dockAutoHideEnabled == false)

        // 2. Settings button right of Mirror opens Preferences and collapses island
        var openedSettings = false
        state.onOpenSettings = { openedSettings = true }
        state.openSettingsFromDock(selecting: .liquid)
        #expect(openedSettings == true)
        #expect(state.selectedSettingsTab == .liquid)
        #expect(state.expansionMode == .compact)

        // 3. Reordering, toggling, cycle order & non-empty safeguard
        state.expansionMode = .expanded
        let initialDockWidth = state.floatingDockCanvasFrame(in: AppState.canvasSize)?.width ?? 0
        state.toggleDockTab(.prompter)
        state.toggleDockTab(.widgets)
        #expect(!state.dockTabs.contains(.prompter))
        #expect(!state.dockTabs.contains(.widgets))
        let shrunkDock = state.floatingDockCanvasFrame(in: AppState.canvasSize)!
        let mainCard = state.currentIslandCanvasFrame(in: AppState.canvasSize)
        #expect(shrunkDock.width < initialDockWidth)
        #expect(shrunkDock.minY == mainCard.maxY + 10.0)

        state.moveDockTab(.lyrics, direction: -1)
        #expect(state.dockTabs.first == .lyrics)
        state.selectedTab = .lyrics
        state.cycleTab(delta: 1)
        #expect(state.selectedTab == .finch)

        // Never allow removing the last remaining tab
        while state.dockTabs.count > 1 {
            state.toggleDockTab(state.dockTabs.last!)
        }
        let loneTab = state.dockTabs[0]
        state.toggleDockTab(loneTab)
        #expect(state.dockTabs == [loneTab])

        // 4. Persistence & Reset
        state.dockTabs = [.calendar, .lyrics, .agents]
        state.showSettingsInDock = false
        state.dockMagnificationEnabled = false
        state.dockScale = 1.12
        state.dockAutoHideEnabled = true

        let reloaded = AppState(defaults: defaults, startServices: false)
        #expect(reloaded.dockTabs == [.calendar, .lyrics, .agents])
        #expect(reloaded.showSettingsInDock == false)
        #expect(reloaded.dockMagnificationEnabled == false)
        #expect(abs(reloaded.dockScale - 1.12) < 0.001)
        #expect(reloaded.dockAutoHideEnabled == true)

        reloaded.resetDockToDefault()
        #expect(reloaded.dockTabs == AppState.defaultDockTabs)
        #expect(reloaded.showMirrorInDock == true)
        #expect(reloaded.showSettingsInDock == true)
        #expect(reloaded.dockMagnificationEnabled == true)
        #expect(reloaded.dockScale == 1.0)
        #expect(reloaded.dockAutoHideEnabled == false)

        // 5. Render Dock customization palette, hover magnification, and auto-hide with zero backdrop layers
        reloaded.expansionMode = .expanded
        reloaded.isCustomizingDock = true
        reloaded.hoveredDockSlotIndex = 1
        let paletteRect = reloaded.dockCustomizationCanvasFrame(in: AppState.canvasSize)
        #expect(paletteRect != nil)
        if let paletteRect {
            #expect(reloaded.activeHitRects(in: AppState.canvasSize).contains(paletteRect))
            #expect(reloaded.isCanvasPointInHoverKeepAliveZone(CGPoint(x: paletteRect.midX, y: paletteRect.midY)) == true)
        }

        let host = NSHostingView(rootView: DynamicIslandRootView(appState: reloaded))
        host.frame = NSRect(origin: .zero, size: AppState.canvasSize)
        let panel = NSPanel(
            contentRect: NSRect(x: -2000, y: -2000, width: AppState.canvasSize.width, height: AppState.canvasSize.height),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.contentView = host
        panel.displayIfNeeded()
        host.layoutSubtreeIfNeeded()

        reloaded.isCustomizingDock = false
        reloaded.dockAutoHideEnabled = true
        reloaded.isPointerHoveringDockZone = false
        panel.displayIfNeeded()
        host.layoutSubtreeIfNeeded()

        func containsBackdropLayer(in layer: CALayer?) -> Bool {
            guard let layer else { return false }
            let typeName = String(describing: type(of: layer))
            if typeName.contains("CABackdropLayer") || typeName.contains("SDFLayer") {
                return true
            }
            return (layer.sublayers ?? []).contains(where: { containsBackdropLayer(in: $0) })
        }
        #expect(containsBackdropLayer(in: host.layer) == false)
    }
}
