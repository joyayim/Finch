import AppKit
import CoreGraphics
import Foundation
import SwiftUI

public final class IslandPanel: NSPanel {
    public override init(
        contentRect: NSRect,
        styleMask style: NSWindow.StyleMask,
        backing backingStoreType: NSWindow.BackingStoreType,
        defer flag: Bool
    ) {
        super.init(
            contentRect: contentRect,
            styleMask: style,
            backing: backingStoreType,
            defer: flag
        )
        level = NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 3)
        collectionBehavior = [.canJoinAllSpaces, .stationary, .fullScreenAuxiliary, .ignoresCycle]
        isOpaque = false
        backgroundColor = .clear
        hasShadow = false
        isMovable = false
        acceptsMouseMovedEvents = true
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        titleVisibility = .hidden
        titlebarAppearsTransparent = true
    }

    public override func constrainFrameRect(_ frameRect: NSRect, to screen: NSScreen?) -> NSRect {
        // Critical: allow panel to sit directly inside the 40pt top menu bar / Dynamic Island band
        frameRect
    }

    public override var canBecomeKey: Bool { true }
    public override var canBecomeMain: Bool { false }
}

@MainActor
public final class PassThroughHostingView<Content: View>: NSHostingView<Content> {
    public var activeHitRectProvider: (() -> CGRect)?
    public var activeHitRectsProvider: (() -> [CGRect])?
    public var exclusionRectProvider: (() -> CGRect?)?
    public var onDirectTouchDetected: (() -> Void)?
    public var onFilesDropped: (([URL]) -> Void)?
    public var onTextDropped: ((String) -> Void)?
    public var onDragHoverChanged: ((Bool) -> Void)?
    public var onEscapePressed: (() -> Void)?

    public override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        allowedTouchTypes = [.direct, .indirect]
        registerForDraggedTypes([.fileURL, .URL, .string, .png, .tiff])
    }

    public override func acceptsFirstMouse(for event: NSEvent?) -> Bool {
        true
    }

    public func hitTestTopDown(_ topDownPoint: CGPoint) -> Bool {
        // Always let clicks/taps inside MacBook's native Dynamic Island pass through to MenuBarAgent.
        if let exclusion = exclusionRectProvider?(), exclusion.contains(topDownPoint) {
            return false
        }
        let rects = activeHitRectsProvider?() ?? (activeHitRectProvider.map { [$0()] } ?? [])
        return rects.contains { $0.insetBy(dx: -8.0, dy: -8.0).contains(topDownPoint) }
    }

    public override func hitTest(_ point: NSPoint) -> NSView? {
        let localPoint = superview != nil ? convert(point, from: superview) : point
        let topDownPoint = CGPoint(
            x: localPoint.x,
            y: isFlipped ? localPoint.y : (bounds.height - localPoint.y)
        )
        guard hitTestTopDown(topDownPoint) else {
            return nil
        }
        return super.hitTest(point) ?? self
    }

    public override func touchesBegan(with event: NSEvent) {
        let beganTouches = event.touches(matching: .began, in: self)
        if beganTouches.contains(where: { $0.type == .direct }) {
            onDirectTouchDetected?()
        }
        super.touchesBegan(with: event)
    }

    public override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape
            onEscapePressed?()
            return
        }
        super.keyDown(with: event)
    }

    // MARK: Drag & Drop Destination

    public override func draggingEntered(_ sender: any NSDraggingInfo) -> NSDragOperation {
        onDragHoverChanged?(true)
        return .copy
    }

    public override func draggingUpdated(_ sender: any NSDraggingInfo) -> NSDragOperation {
        onDragHoverChanged?(true)
        return .copy
    }

    public override func draggingExited(_ sender: (any NSDraggingInfo)?) {
        onDragHoverChanged?(false)
    }

    public override func draggingEnded(_ sender: any NSDraggingInfo) {
        onDragHoverChanged?(false)
    }

    public override func performDragOperation(_ sender: any NSDraggingInfo) -> Bool {
        defer { onDragHoverChanged?(false) }
        let pb = sender.draggingPasteboard

        if let urls = pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL],
           !urls.isEmpty {
            onFilesDropped?(urls)
            return true
        }
        if let str = pb.string(forType: .string), !str.isEmpty {
            onTextDropped?(str)
            return true
        }
        return false
    }
}

@MainActor
public final class IslandPanelController {
    public let appState: AppState
    public let panel: IslandPanel
    public let hostingView: PassThroughHostingView<AnyView>

    private var globalMouseMoveMonitor: Any?
    private var localMouseMoveMonitor: Any?
    private var localMouseDownMonitor: Any?
    private var globalMouseDownMonitor: Any?
    private var globalDragMonitor: Any?
    private var localKeyMonitor: Any?
    private var screenObserver: NSObjectProtocol?
    private var launcherHotKey: LauncherHotKey?
    private weak var keyWindowBeforeLauncher: NSWindow?
    public var isLauncherHotKeyRegistered: Bool { launcherHotKey?.isRegistered == true }

    private var hoverOpenTask: Task<Void, Never>?
    private var hoverCloseTask: Task<Void, Never>?
    private var dragEndResetTask: Task<Void, Never>?
    private var lastDragChangeCount: Int = NSPasteboard(name: .drag).changeCount
    private var dragSamples: [(time: TimeInterval, x: CGFloat)] = []
    private var pointerEnteredExpandedBody: Bool = false
    private var lastPointerSample: (time: TimeInterval, point: CGPoint)?

    public init(appState: AppState, rootView: AnyView) {
        self.appState = appState
        let canvas = AppState.canvasSize
        let (_, metrics) = ScreenIslandMetrics.resolvePreferredScreen()
        appState.metrics = metrics

        let panelRect = CGRect(
            x: metrics.cutoutRectInScreen.midX - canvas.width / 2.0,
            y: metrics.screenFrame.maxY - canvas.height,
            width: canvas.width,
            height: canvas.height
        )

        self.panel = IslandPanel(
            contentRect: panelRect,
            styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )

        let host = PassThroughHostingView(rootView: rootView)
        host.frame = CGRect(origin: .zero, size: canvas)
        host.autoresizingMask = [.width, .height]
        self.hostingView = host

        host.activeHitRectsProvider = { [weak appState] in
            guard let appState else { return [] }
            return appState.activeHitRects(in: AppState.canvasSize)
        }
        host.exclusionRectProvider = { [weak appState] in
            guard let appState else { return nil }
            return appState.nativeIslandExclusionRect(in: AppState.canvasSize)
        }
        host.onDirectTouchDetected = { [weak appState] in
            guard let appState else { return }
            appState.lastInteractionWasDirectTouch = true
            appState.isPinnedByTouchOrClick = true
        }
        host.onFilesDropped = { [weak appState] urls in
            guard let appState else { return }
            appState.trayAndClipboard.addFiles(urls)
            appState.isFileDragHovering = false
            appState.expand(to: .tray, pinned: true)
        }
        host.onTextDropped = { [weak appState] text in
            guard let appState else { return }
            appState.trayAndClipboard.addDroppedText(text)
            appState.isFileDragHovering = false
            appState.expand(to: .tray, pinned: true)
        }
        host.onDragHoverChanged = { [weak appState] hovering in
            guard let appState else { return }
            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                appState.isFileDragHovering = hovering
            }
        }
        host.onEscapePressed = { [weak appState] in
            appState?.collapse()
        }

        panel.contentView = host
        repositionPanel()
        applyWindowBehavior()
        syncPanelLevel()
        appState.onWindowBehaviorChanged = { [weak self] in
            self?.applyWindowBehavior()
            self?.syncPanelLevel()
        }
        appState.onLauncherPresentationChanged = { [weak self] presented in
            self?.changeLauncherFocus(presented: presented)
        }
        installMonitors()
        launcherHotKey = LauncherHotKey { [weak appState] in appState?.toggleLauncher() }
        launcherHotKey?.register()
    }

    public func syncPanelLevel() {
        let baseStatus = Int(CGWindowLevelForKey(.statusWindow))
        if appState.expansionMode == .compact && !appState.isFileDragHovering {
            // Stay at or below MenuBarAgent (layer 26) so Apple's native Dynamic Island always draws above compact wings
            panel.level = NSWindow.Level(rawValue: baseStatus)
        } else {
            // Expanded workspace & floating dock sit below the 45pt menu bar, above desktop windows
            panel.level = NSWindow.Level(rawValue: baseStatus + 2)
        }
    }

    public func applyWindowBehavior() {
        let shouldShowInFullscreen: Bool
        switch appState.fullscreenBehavior {
        case .allScreens:
            shouldShowInFullscreen = true
        case .notchedScreensOnly:
            shouldShowInFullscreen = appState.metrics.isDynamicIslandCutout
                || appState.metrics.menuBarHeight >= 37
                || appState.virtualIslandEnabled
        case .never:
            shouldShowInFullscreen = false
        }
        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        if shouldShowInFullscreen {
            behavior.insert(.fullScreenAuxiliary)
        }
        panel.collectionBehavior = behavior
    }

    public func show() {
        repositionPanel()
        panel.orderFrontRegardless()
    }

    public func hide() {
        panel.orderOut(nil)
    }

    private func changeLauncherFocus(presented: Bool) {
        hoverOpenTask?.cancel()
        hoverOpenTask = nil
        hoverCloseTask?.cancel()
        hoverCloseTask = nil
        pointerEnteredExpandedBody = false
        syncPanelLevel()

        if presented {
            keyWindowBeforeLauncher = NSApp.keyWindow
            panel.makeKeyAndOrderFront(nil)
        } else {
            if panel.isKeyWindow {
                if let previous = keyWindowBeforeLauncher, previous !== panel, previous.isVisible {
                    previous.makeKey()
                } else if keyWindowBeforeLauncher !== panel || appState.expansionMode == .compact {
                    panel.resignKey()
                }
            }
            keyWindowBeforeLauncher = nil
        }
    }

    public func teardown() {
        launcherHotKey?.unregister()
        launcherHotKey = nil
        appState.onLauncherPresentationChanged = nil
        hoverOpenTask?.cancel()
        hoverCloseTask?.cancel()
        dragEndResetTask?.cancel()
        if let m = globalMouseMoveMonitor { NSEvent.removeMonitor(m) }
        if let m = localMouseMoveMonitor { NSEvent.removeMonitor(m) }
        if let m = localMouseDownMonitor { NSEvent.removeMonitor(m) }
        if let m = globalMouseDownMonitor { NSEvent.removeMonitor(m) }
        if let m = globalDragMonitor { NSEvent.removeMonitor(m) }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m) }
        if let o = screenObserver { NotificationCenter.default.removeObserver(o) }
    }

    public func repositionPanel() {
        let (_, metrics) = ScreenIslandMetrics.resolvePreferredScreen()
        appState.metrics = metrics
        let canvas = AppState.canvasSize
        let originX = metrics.cutoutRectInScreen.midX - canvas.width / 2.0
        let originY = metrics.screenFrame.maxY - canvas.height
        panel.setFrame(CGRect(x: originX, y: originY, width: canvas.width, height: canvas.height), display: true)
    }

    private func screenRect(forTopDownCanvasRect rect: CGRect) -> CGRect {
        let pFrame = panel.frame
        return CGRect(
            x: pFrame.minX + rect.minX,
            y: pFrame.maxY - rect.maxY,
            width: rect.width,
            height: rect.height
        )
    }

    private func isPointInsideFinch(_ screenPoint: CGPoint, padding: CGFloat) -> Bool {
        let exclusion = screenRect(forTopDownCanvasRect: appState.nativeIslandExclusionRect())
        if (appState.expansionMode == .compact || appState.expansionMode == .peek) && exclusion.contains(screenPoint) {
            return false
        }
        return appState.activeHitRects().contains { rect in
            screenRect(forTopDownCanvasRect: rect).insetBy(dx: -padding, dy: -padding).contains(screenPoint)
        }
    }

    private func installMonitors() {
        screenObserver = NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.repositionPanel() }
        }

        globalMouseMoveMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.mouseMoved]) { [weak self] _ in
            Task { @MainActor in self?.handlePointerMoved() }
        }

        localMouseMoveMonitor = NSEvent.addLocalMonitorForEvents(matching: [.mouseMoved]) { [weak self] event in
            Task { @MainActor in self?.handlePointerMoved() }
            return event
        }

        localMouseDownMonitor = NSEvent.addLocalMonitorForEvents(matching: [.leftMouseDown]) { [weak self] event in
            Task { @MainActor in
                self?.appState.lastInteractionWasDirectTouch = false
            }
            return event
        }

        globalMouseDownMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in self?.handleGlobalPointerDown() }
        }

        globalDragMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDragged]) { [weak self] _ in
            Task { @MainActor in self?.handleGlobalDrag() }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { [weak self] event in
            if event.keyCode == 53, let self, self.appState.expansionMode != .compact {
                if self.appState.isLauncherPresented {
                    guard event.window === self.panel else { return event }
                    // Keep native IME cancellation and the launcher's staged actions in the field editor.
                    if self.panel.firstResponder is NSTextView { return event }
                    self.appState.dismissLauncher()
                } else {
                    self.appState.collapse()
                }
                return nil
            }
            return event
        }
    }

    private func handlePointerMoved() {
        // Keyboard search stays in place when the pointer crosses the notch or leaves the island.
        guard !appState.isLauncherPresented else { return }
        let mouseLoc = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        var pointerSpeed: CGFloat = 0
        if let prev = lastPointerSample {
            let dt = now - prev.time
            if dt > 0.002 && dt < 0.25 {
                let dx = mouseLoc.x - prev.point.x
                let dy = mouseLoc.y - prev.point.y
                pointerSpeed = hypot(dx, dy) / CGFloat(dt)
            }
        }
        lastPointerSample = (now, mouseLoc)

        let canvasPoint = CGPoint(
            x: mouseLoc.x - panel.frame.minX,
            y: panel.frame.maxY - mouseLoc.y
        )
        let centerHalfWidth = appState.effectiveClearanceWidth / 2.0 + 4.0
        let inNativeIsland = appState.isCanvasPointInNativeIsland(canvasPoint)
            || (!appState.isUsingVirtualIsland && canvasPoint.y <= 43.0 && abs(canvasPoint.x - AppState.canvasSize.width / 2.0) <= centerHalfWidth)
        let inNativePopoverZone = !appState.isUsingVirtualIsland
            && abs(canvasPoint.x - AppState.canvasSize.width / 2.0) <= 185.0
            && canvasPoint.y <= 260.0

        // Coordinated Native Dynamic Island ownership: immediately yield when hovering/controlling Apple's native island
        if inNativeIsland {
            hoverOpenTask?.cancel()
            hoverOpenTask = nil
            appState.hoveredCompactWing = nil
            appState.isPointerHoveringIsland = false
            appState.isPointerHoveringPullSensor = false
            if !appState.isInteractingWithNativeIsland {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                    appState.isInteractingWithNativeIsland = true
                    appState.hoverParallaxOffset = .zero
                }
            }
            if appState.expansionMode != .compact && !appState.isLockedOpen {
                appState.collapse(clearPin: true)
            }
            syncPanelLevel()
            return
        } else if appState.isInteractingWithNativeIsland {
            if inNativePopoverZone {
                hoverOpenTask?.cancel()
                hoverOpenTask = nil
                appState.isPointerHoveringIsland = false
                return
            } else {
                withAnimation(.spring(response: 0.34, dampingFraction: 0.82)) {
                    appState.isInteractingWithNativeIsland = false
                }
            }
        }

        syncPanelLevel()
        let inside = appState.isCanvasPointInHoverKeepAliveZone(canvasPoint)
        let wasHovering = appState.isPointerHoveringIsland
        appState.isPointerHoveringIsland = inside
        appState.isPointerHoveringPullSensor = appState.isUsingVirtualIsland
            && !inNativeIsland
            && appState.pullDownSensorRect().insetBy(dx: -8, dy: -4).contains(canvasPoint)

        if appState.expansionMode == .compact {
            pointerEnteredExpandedBody = false
            if appState.isPointerHoveringDockZone {
                appState.isPointerHoveringDockZone = false
            }
        } else if appState.expansionMode == .expanded {
            let mainCard = appState.currentIslandCanvasFrame()
            if mainCard.insetBy(dx: -8, dy: -8).contains(canvasPoint) {
                pointerEnteredExpandedBody = true
            }
            let nearDock = canvasPoint.y >= mainCard.maxY - 12.0
                && canvasPoint.y <= mainCard.maxY + 86.0
                && abs(canvasPoint.x - AppState.canvasSize.width / 2.0) <= max(240.0, mainCard.width * 0.5)
            if appState.isPointerHoveringDockZone != nearDock {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                    appState.isPointerHoveringDockZone = nearDock
                }
            }
        } else {
            if appState.currentIslandCanvasFrame().insetBy(dx: -8, dy: -8).contains(canvasPoint) {
                pointerEnteredExpandedBody = true
            }
            if appState.isPointerHoveringDockZone {
                appState.isPointerHoveringDockZone = false
            }
        }

        let isTypingInIsland = panel.isKeyWindow && (panel.firstResponder is NSTextView)
        if isTypingInIsland && appState.lockWhileTyping && appState.expansionMode == .expanded {
            appState.isLockedOpen = true
        }

        if inside {
            let targetParallax = CGSize(
                width: max(-3.2, min(3.2, (canvasPoint.x - AppState.canvasSize.width / 2.0) * 0.014)),
                height: max(-1.5, min(2.2, (canvasPoint.y - 24.0) * 0.016))
            )
            withAnimation(.interactiveSpring(response: 0.22, dampingFraction: 0.78)) {
                appState.hoverParallaxOffset = targetParallax
            }

            if !wasHovering && appState.expansionMode == .compact {
                appState.triggerHaptic(.alignment)
            }

            if canvasPoint.y <= 44.0 && !inNativeIsland {
                if canvasPoint.x < AppState.canvasSize.width / 2.0 - 20.0 {
                    appState.previewWingOnHover(.left)
                    if appState.expansionMode == .expanded && !appState.isPinnedByTouchOrClick {
                        let preferred = appState.preferredTabForHover(wing: .left)
                        if appState.selectedTab != preferred {
                            appState.selectTab(preferred)
                        }
                    }
                } else if canvasPoint.x > AppState.canvasSize.width / 2.0 + 20.0 {
                    appState.previewWingOnHover(.right)
                    if appState.expansionMode == .expanded && !appState.isPinnedByTouchOrClick {
                        let preferred = appState.preferredTabForHover(wing: .right)
                        if appState.selectedTab != preferred {
                            appState.selectTab(preferred)
                        }
                    }
                } else {
                    appState.hoveredCompactWing = nil
                }
            }

            hoverCloseTask?.cancel()
            hoverCloseTask = nil
            if appState.expansionMode == .compact && appState.hoverToOpenEnabled && hoverOpenTask == nil {
                let baseDelay = max(60, appState.hoverDelayMs)
                let delay = pointerSpeed > 950 ? baseDelay + 55 : baseDelay
                hoverOpenTask = Task { [weak self] in
                    try? await Task.sleep(for: .milliseconds(delay))
                    guard let self, !Task.isCancelled else { return }
                    self.hoverOpenTask = nil
                    if self.appState.isPointerHoveringIsland && self.appState.expansionMode == .compact {
                        if self.appState.hoverOpensWorkspace {
                            let tab = self.appState.preferredTabForHover(wing: self.appState.hoveredCompactWing)
                            self.appState.expand(to: tab, pinned: false)
                        } else {
                            self.appState.peek(pinned: false)
                        }
                    }
                }
            }
        } else {
            withAnimation(.interactiveSpring(response: 0.24, dampingFraction: 0.80)) {
                appState.hoverParallaxOffset = .zero
            }
            appState.hoveredCompactWing = nil
            hoverOpenTask?.cancel()
            hoverOpenTask = nil

            let canAutoRetract = !appState.isLockedOpen
                && !appState.isCustomizingDock
                && !appState.isFileDragHovering
                && !(isTypingInIsland && appState.preventCloseOnMouseLeaveWhileTyping)
                && (!appState.isPinnedByTouchOrClick || (!appState.lastInteractionWasDirectTouch && pointerEnteredExpandedBody))

            if appState.expansionMode != .compact && canAutoRetract && hoverCloseTask == nil {
                let closeDelayMs = inNativeIsland ? 140 : 220
                hoverCloseTask = Task { [weak self] in
                    try? await Task.sleep(for: .milliseconds(closeDelayMs))
                    guard let self, !Task.isCancelled else { return }
                    self.hoverCloseTask = nil
                    if !self.appState.isPointerHoveringIsland && !self.appState.isLockedOpen {
                        self.appState.collapse(clearPin: true)
                    }
                }
            }
        }
    }

    private func handleGlobalPointerDown() {
        let mouseLoc = NSEvent.mouseLocation
        if appState.isLauncherPresented {
            // Local reads can be waiting for a macOS permission dialog outside the panel.
            guard !appState.isLauncherReadingLocalContext else { return }
            if !isPointInsideFinch(mouseLoc, padding: 0) { appState.dismissLauncher() }
            return
        }
        let canvasPoint = CGPoint(
            x: mouseLoc.x - panel.frame.minX,
            y: panel.frame.maxY - mouseLoc.y
        )
        let centerHalfWidth = appState.effectiveClearanceWidth / 2.0 + 4.0
        let clickedNativeIsland = appState.isCanvasPointInNativeIsland(canvasPoint)
            || (!appState.isUsingVirtualIsland && canvasPoint.y <= 43.0 && abs(canvasPoint.x - AppState.canvasSize.width / 2.0) <= centerHalfWidth)

        if clickedNativeIsland {
            hoverOpenTask?.cancel()
            hoverOpenTask = nil
            withAnimation(.spring(response: 0.28, dampingFraction: 0.80)) {
                appState.isInteractingWithNativeIsland = true
            }
            if appState.expansionMode != .compact && !appState.isLockedOpen {
                appState.collapse(clearPin: true)
            }
            syncPanelLevel()
            return
        }

        guard appState.expansionMode != .compact, !appState.isLockedOpen else { return }
        if !isPointInsideFinch(mouseLoc, padding: 12) {
            appState.collapse(clearPin: true)
            syncPanelLevel()
        }
    }

    private func handleGlobalDrag() {
        let dragPB = NSPasteboard(name: .drag)
        let hasNewDrag = dragPB.changeCount != lastDragChangeCount || (dragPB.types?.isEmpty == false)
        guard hasNewDrag else { return }
        lastDragChangeCount = dragPB.changeCount

        let mouseLoc = NSEvent.mouseLocation
        let now = ProcessInfo.processInfo.systemUptime
        dragSamples.append((now, mouseLoc.x))
        dragSamples.removeAll { now - $0.time > 0.55 }

        // Finch pointer-shake-to-open Tray detector:
        // 3 alternating horizontal direction flips (|dx| > 18 pt) within 0.55s
        var flips = 0
        var lastDir = 0
        for idx in 1..<dragSamples.count {
            let dx = dragSamples[idx].x - dragSamples[idx - 1].x
            if abs(dx) > 18.0 {
                let dir = dx > 0 ? 1 : -1
                if lastDir != 0 && dir != lastDir {
                    flips += 1
                }
                lastDir = dir
            }
        }
        let shakenOpen = appState.shakeToOpenTray && flips >= 3

        let islandCenterX = appState.metrics.cutoutRectInScreen.midX
        let maxY = appState.metrics.screenFrame.maxY
        let nearTopCenter = appState.dragToTopOpensTray && abs(mouseLoc.x - islandCenterX) <= 250 && (maxY - mouseLoc.y) <= 160

        if (nearTopCenter || shakenOpen) && !appState.isFileDragHovering {
            appState.triggerHaptic(.alignment)
            withAnimation(.spring(response: 0.30, dampingFraction: 0.80)) {
                appState.isFileDragHovering = true
            }
            if shakenOpen {
                dragSamples.removeAll()
            }
        }

        dragEndResetTask?.cancel()
        dragEndResetTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(650))
            guard let self, !Task.isCancelled else { return }
            if self.appState.isFileDragHovering && !self.appState.isPointerHoveringIsland {
                withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
                    self.appState.isFileDragHovering = false
                }
            }
        }
    }
}
