import AppKit
import CoreGraphics
import Foundation
import Observation
import SwiftUI

public enum ExpansionMode: String, CaseIterable, Sendable {
    case compact
    case peek
    case expanded
}

public enum IslandTab: String, CaseIterable, Identifiable, Sendable {
    case nook = "Nook"
    case lyrics = "歌词"
    case calendar = "日历"
    case tray = "文件仓"
    case prompter = "提词器"
    case widgets = "小组件"
    case agents = "AI 代理"
    case mirror = "镜子"

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .nook: "sparkles.rectangle.stack"
        case .lyrics: "play.fill"
        case .calendar: "calendar"
        case .tray: "tray.full"
        case .prompter: "text.alignleft"
        case .widgets: "sparkles"
        case .agents: "terminal.fill"
        case .mirror: "camera.aperture"
        }
    }

    /// 7 primary morphing pill tabs on the left of the floating dock divider.
    public var isPrimaryDockTab: Bool {
        self != .mirror
    }

    public var isLeftOfCutout: Bool {
        switch self {
        case .nook, .lyrics, .calendar, .tray: true
        case .prompter, .widgets, .agents, .mirror: false
        }
    }
}

public enum MaterialTheme: String, CaseIterable, Identifiable, Sendable {
    case liquidGlass = "Liquid Glass"
    case clearGlass = "通透玻璃"
    case proledBlack = "原生纯黑"

    public var id: String { rawValue }

    public var description: String {
        switch self {
        case .liquidGlass: "上方深邃纯黑，底部液态玻璃折射壁纸（复刻 NotchNook Pro）"
        case .clearGlass: "高透光学玻璃，轻盈悬浮质感"
        case .proledBlack: "100% 原生纯黑与 0.75pt 细边"
        }
    }
}

public enum CompactStyle: String, CaseIterable, Identifiable, Sendable {
    case companionPill = "双岛伴生"
    case mergedWings = "一体融黑"
    case stealth = "极简隐形"

    public var id: String { rawValue }
}

public enum NookWidgetID: String, CaseIterable, Identifiable, Codable, Sendable {
    case calendar = "calendar"
    case pomodoro = "pomodoro"
    case todos = "todos"
    case notes = "notes"
    case shortcuts = "shortcuts"

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .calendar: "日历与会议"
        case .pomodoro: "番茄钟专注"
        case .todos: "快捷待办"
        case .notes: "随手记"
        case .shortcuts: "快捷指令"
        }
    }

    public var iconName: String {
        switch self {
        case .calendar: "calendar"
        case .pomodoro: "timer"
        case .todos: "checklist"
        case .notes: "note.text"
        case .shortcuts: "command"
        }
    }
}

public enum CompactWingSide: String, Equatable, Sendable {
    case left
    case right
}

public enum PeekContentKind: Equatable, Sendable {
    case agentApproval(UUID)
    case agentSession
    case nowPlaying
    case meeting(String)
    case pomodoro
    case fileTray
    case toast(IslandToast)
}

public struct IslandToast: Equatable, Identifiable, Sendable {
    public let id: UUID
    public let title: String
    public let subtitle: String?
    public let iconName: String
    public let accentHex: String
    public let duration: TimeInterval

    public init(
        id: UUID = UUID(),
        title: String,
        subtitle: String? = nil,
        iconName: String,
        accentHex: String = "#38BDF8",
        duration: TimeInterval = 3.2
    ) {
        self.id = id
        self.title = title
        self.subtitle = subtitle
        self.iconName = iconName
        self.accentHex = accentHex
        self.duration = duration
    }
}

@MainActor
@Observable
public final class AppState {
    public static let canvasSize = CGSize(width: 800, height: 520)

    // Display & hardware calibration
    public var metrics: ScreenIslandMetrics = .fallbackM5Pro14

    // Expansion & navigation state
    public var expansionMode: ExpansionMode = .compact
    public var selectedTab: IslandTab = .nook
    public var isPinnedByTouchOrClick: Bool = false
    public var isLockedOpen: Bool = false
    public var lastInteractionWasDirectTouch: Bool = false
    public var isFileDragHovering: Bool = false
    public var dragStretchOffset: CGSize = .zero
    public var isPointerHoveringIsland: Bool = false
    public var hoveredCompactWing: CompactWingSide?
    public var activePeekContent: PeekContentKind?
    public var activeToast: IslandToast?
    public var showWidgetEditor: Bool = false
    public var showNewPocketSheet: Bool = false
    public var newPocketName: String = ""
    public var copiedHook: Bool = false
    public var lyricsImmersiveMode: Bool = true
    public var traySubMode: Int = 0
    public var agentsAdvancedMode: Bool = true

    // Persisted preferences
    public var materialTheme: MaterialTheme {
        didSet { defaults.set(materialTheme.rawValue, forKey: Keys.materialTheme) }
    }
    public var compactStyle: CompactStyle {
        didSet { defaults.set(compactStyle.rawValue, forKey: Keys.compactStyle) }
    }
    public var topMarginOffset: CGFloat {
        didSet { defaults.set(Double(topMarginOffset), forKey: Keys.topMarginOffset) }
    }
    public var systemIslandClearanceWidth: CGFloat {
        didSet { defaults.set(Double(systemIslandClearanceWidth), forKey: Keys.systemIslandClearanceWidth) }
    }
    public var hoverToOpenEnabled: Bool {
        didSet { defaults.set(hoverToOpenEnabled, forKey: Keys.hoverToOpenEnabled) }
    }
    public var hoverDelayMs: Int {
        didSet { defaults.set(hoverDelayMs, forKey: Keys.hoverDelayMs) }
    }
    public var hapticsEnabled: Bool {
        didSet { defaults.set(hapticsEnabled, forKey: Keys.hapticsEnabled) }
    }
    public var demoModeEnabled: Bool {
        didSet { defaults.set(demoModeEnabled, forKey: Keys.demoModeEnabled) }
    }
    public var enabledWidgets: [NookWidgetID] {
        didSet {
            if let data = try? JSONEncoder().encode(enabledWidgets) {
                defaults.set(data, forKey: Keys.enabledWidgets)
            }
        }
    }

    // Callbacks registered by AppDelegate / PanelController
    public var onOpenSettings: (() -> Void)?
    public var onQuitApp: (() -> Void)?

    // Services (owned cleanly on MainActor)
    public let nowPlaying = NowPlayingService()
    public let calendar = CalendarService()
    public let trayAndClipboard = TrayAndClipboardService()
    public let aiAgents = AIAgentBridgeService()
    public let prompter = PrompterService()
    public let mirror = MirrorCameraService()
    public let systemActivity = SystemLiveActivityService()
    public let widgets = WidgetsAndShortcutsService()
    public let telemetry = SystemTelemetryService()

    private let defaults: UserDefaults
    private var toastDismissTask: Task<Void, Never>?

    private enum Keys {
        static let materialTheme = "finch.materialTheme"
        static let compactStyle = "finch.compactStyle"
        static let topMarginOffset = "finch.topMarginOffset"
        static let systemIslandClearanceWidth = "finch.systemIslandClearanceWidth"
        static let hoverToOpenEnabled = "finch.hoverToOpenEnabled"
        static let hoverDelayMs = "finch.hoverDelayMs"
        static let hapticsEnabled = "finch.hapticsEnabled"
        static let demoModeEnabled = "finch.demoModeEnabled"
        static let realDataMigratedV1 = "finch.realDataMigratedV1"
        static let enabledWidgets = "finch.enabledWidgets"
    }

    public init(defaults: UserDefaults = .standard, startServices: Bool = true) {
        self.defaults = defaults
        self.materialTheme = defaults.string(forKey: Keys.materialTheme)
            .flatMap(MaterialTheme.init(rawValue:)) ?? .liquidGlass
        self.compactStyle = defaults.string(forKey: Keys.compactStyle)
            .flatMap(CompactStyle.init(rawValue:)) ?? .companionPill
        self.topMarginOffset = defaults.object(forKey: Keys.topMarginOffset) != nil
            ? CGFloat(defaults.double(forKey: Keys.topMarginOffset))
            : 0.0
        if defaults.object(forKey: Keys.systemIslandClearanceWidth) != nil {
            let stored = CGFloat(defaults.double(forKey: Keys.systemIslandClearanceWidth))
            self.systemIslandClearanceWidth = (stored == 148.0) ? 144.0 : min(200.0, max(120.0, stored))
        } else {
            self.systemIslandClearanceWidth = 144.0
        }
        self.hoverToOpenEnabled = defaults.object(forKey: Keys.hoverToOpenEnabled) != nil
            ? defaults.bool(forKey: Keys.hoverToOpenEnabled)
            : true
        self.hoverDelayMs = defaults.object(forKey: Keys.hoverDelayMs) != nil
            ? defaults.integer(forKey: Keys.hoverDelayMs)
            : 180
        self.hapticsEnabled = defaults.object(forKey: Keys.hapticsEnabled) != nil
            ? defaults.bool(forKey: Keys.hapticsEnabled)
            : true
        if !defaults.bool(forKey: Keys.realDataMigratedV1) {
            defaults.set(false, forKey: Keys.demoModeEnabled)
            defaults.set(true, forKey: Keys.realDataMigratedV1)
        }
        self.demoModeEnabled = defaults.object(forKey: Keys.demoModeEnabled) != nil
            ? defaults.bool(forKey: Keys.demoModeEnabled)
            : false

        if let data = defaults.data(forKey: Keys.enabledWidgets),
           let raw = try? JSONDecoder().decode([String].self, from: data) {
            let filtered = raw.compactMap(NookWidgetID.init(rawValue:))
            self.enabledWidgets = filtered.isEmpty ? [.calendar, .pomodoro, .todos, .notes, .shortcuts] : filtered
        } else {
            self.enabledWidgets = [.calendar, .pomodoro, .todos, .notes, .shortcuts]
        }

        wireServiceCallbacks()

        if startServices {
            let (_, resolved) = ScreenIslandMetrics.resolvePreferredScreen()
            self.metrics = resolved
            startAllServices()
        }
    }

    /// Top Y offset for the compact companion pill (aligned with MacBook's native Dynamic Island).
    public var effectiveTopMargin: CGFloat {
        max(2.0, min(14.0, metrics.recommendedTopMargin + topMarginOffset))
    }

    /// Top Y offset for Peek & Expanded cards — strictly BELOW the macOS 45pt Menu Bar
    /// so original MacBook menu bar labels, native Dynamic Island, and status icons stay 100% readable!
    public var expandedTopOffset: CGFloat {
        max(metrics.menuBarHeight, 45.0) + 4.0
    }

    public var hasUrgentRightActivity: Bool {
        !aiAgents.pendingApprovals.isEmpty
            || widgets.isPomodoroRunning
            || !aiAgents.activeSessions.isEmpty
            || (calendar.nextMeeting.map { $0.minutesUntil <= 60 } ?? false)
    }

    public var showSecondaryLeftCompanion: Bool {
        guard let meeting = calendar.nextMeeting, meeting.minutesUntil <= 60 else { return false }
        return !aiAgents.pendingApprovals.isEmpty
            || widgets.isPomodoroRunning
            || !aiAgents.activeSessions.isEmpty
    }

    public var rightCompanionWidth: CGFloat {
        if !aiAgents.pendingApprovals.isEmpty { return 84 }
        if widgets.isPomodoroRunning { return 86 }
        if !aiAgents.activeSessions.isEmpty { return 92 }
        if let meeting = calendar.nextMeeting, meeting.minutesUntil <= 60 { return 84 }
        return 36
    }

    public func startAllServices() {
        nowPlaying.setDemoMode(demoModeEnabled)
        calendar.setDemoMode(demoModeEnabled)
        trayAndClipboard.setDemoMode(demoModeEnabled)
        aiAgents.setDemoMode(demoModeEnabled)

        nowPlaying.start()
        calendar.start()
        trayAndClipboard.start()
        aiAgents.startServer()
        systemActivity.start()
        widgets.start()
        telemetry.start()
    }

    public func stopAllServices() {
        nowPlaying.stop()
        calendar.stop()
        trayAndClipboard.stop()
        aiAgents.stopServer()
        prompter.stopVoiceTracking()
        mirror.stop()
        systemActivity.stop()
        widgets.stop()
        telemetry.stop()
    }

    public func applyDemoModeChange() {
        nowPlaying.setDemoMode(demoModeEnabled)
        calendar.setDemoMode(demoModeEnabled)
        trayAndClipboard.setDemoMode(demoModeEnabled)
        aiAgents.setDemoMode(demoModeEnabled)
    }

    private func wireServiceCallbacks() {
        aiAgents.onApprovalRequested = { [weak self] request in
            guard let self else { return }
            self.triggerHaptic(.levelChange)
            self.activePeekContent = .agentApproval(request.id)
            if self.expansionMode != .expanded {
                withAnimation(.spring(response: 0.42, dampingFraction: 0.78)) {
                    self.expansionMode = .peek
                    self.isPinnedByTouchOrClick = true
                }
            }
        }

        aiAgents.onApprovalResolved = { [weak self] requestID, approved in
            guard let self else { return }
            self.triggerHaptic(.alignment)
            if case .agentApproval(let activeID) = self.activePeekContent, activeID == requestID {
                if let next = self.aiAgents.pendingApprovals.first {
                    self.activePeekContent = .agentApproval(next.id)
                } else if self.expansionMode == .peek {
                    self.presentToast(IslandToast(
                        title: approved ? "已批准 AI 操作" : "已拒绝 AI 操作",
                        iconName: approved ? "checkmark.shield.fill" : "xmark.shield.fill",
                        accentHex: approved ? "#34D399" : "#FB7185",
                        duration: 2.2
                    ))
                }
            }
        }

        trayAndClipboard.onToast = { [weak self] toast in
            self?.presentToast(toast)
        }

        widgets.onToast = { [weak self] toast in
            self?.presentToast(toast)
        }

        aiAgents.onUIControl = { [weak self] mode, tabRaw in
            guard let self else { return }
            let targetTab = tabRaw.flatMap { raw in
                IslandTab.allCases.first {
                    $0.rawValue.lowercased() == raw.lowercased() || String(describing: $0).lowercased() == raw.lowercased()
                }
            }
            switch mode.lowercased() {
            case "expanded":
                self.expand(to: targetTab, pinned: true)
            case "peek":
                self.peek(pinned: true)
            case "compact":
                self.collapse(clearPin: true)
            default:
                break
            }
        }
    }

    public func triggerHaptic(_ pattern: NSHapticFeedbackManager.FeedbackPattern = .generic) {
        guard hapticsEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }

    public func expand(to tab: IslandTab? = nil, pinned: Bool = true) {
        if let tab {
            selectedTab = tab
        }
        isPinnedByTouchOrClick = pinned
        hoveredCompactWing = nil
        dragStretchOffset = .zero
        triggerHaptic(.generic)
        withAnimation(.spring(response: 0.40, dampingFraction: 0.84)) {
            expansionMode = .expanded
        }
        updateCameraLifecycle()
    }

    public func resolvedPeekContent(for wing: CompactWingSide? = nil) -> PeekContentKind {
        switch wing {
        case .left:
            if let meeting = calendar.nextMeeting, meeting.minutesUntil <= 60 {
                return .meeting(meeting.id)
            } else if !trayAndClipboard.currentPocketItems.isEmpty {
                return .fileTray
            } else if nowPlaying.hasActiveTrack {
                return .nowPlaying
            } else if let meeting = calendar.nextMeeting {
                return .meeting(meeting.id)
            } else {
                return .fileTray
            }
        case .right:
            if let firstApproval = aiAgents.pendingApprovals.first {
                return .agentApproval(firstApproval.id)
            } else if widgets.isPomodoroRunning {
                return .pomodoro
            } else if !aiAgents.activeSessions.isEmpty {
                return .agentSession
            } else {
                return .pomodoro
            }
        case nil:
            if let firstApproval = aiAgents.pendingApprovals.first {
                return .agentApproval(firstApproval.id)
            } else if widgets.isPomodoroRunning {
                return .pomodoro
            } else if let meeting = calendar.nextMeeting, meeting.minutesUntil <= 60 {
                return .meeting(meeting.id)
            } else if !aiAgents.activeSessions.isEmpty {
                return .agentSession
            } else if nowPlaying.hasActiveTrack {
                return .nowPlaying
            } else if let toast = activeToast {
                return .toast(toast)
            } else if let meeting = calendar.nextMeeting {
                return .meeting(meeting.id)
            } else {
                return .pomodoro
            }
        }
    }

    public func peek(_ content: PeekContentKind? = nil, pinned: Bool = true) {
        activePeekContent = content ?? resolvedPeekContent(for: hoveredCompactWing)
        isPinnedByTouchOrClick = pinned
        dragStretchOffset = .zero
        triggerHaptic(.alignment)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
            expansionMode = .peek
        }
        updateCameraLifecycle()
    }

    public func previewWingOnHover(_ wing: CompactWingSide) {
        let changed = hoveredCompactWing != wing
        hoveredCompactWing = wing
        guard changed, expansionMode == .peek, !isPinnedByTouchOrClick else { return }
        withAnimation(.spring(response: 0.30, dampingFraction: 0.84)) {
            activePeekContent = resolvedPeekContent(for: wing)
        }
    }

    public func activateCompactWing(_ wing: CompactWingSide) {
        switch wing {
        case .left:
            if let meeting = calendar.nextMeeting, meeting.minutesUntil <= 60 {
                expand(to: .calendar, pinned: true)
            } else if !trayAndClipboard.currentPocketItems.isEmpty {
                expand(to: .tray, pinned: true)
            } else if nowPlaying.hasActiveTrack {
                expand(to: .lyrics, pinned: true)
            } else if !calendar.hasFullAccess {
                expand(to: .calendar, pinned: true)
            } else {
                expand(to: .nook, pinned: true)
            }
        case .right:
            if !aiAgents.pendingApprovals.isEmpty || !aiAgents.activeSessions.isEmpty {
                expand(to: .agents, pinned: true)
            } else if widgets.isPomodoroRunning {
                expand(to: .nook, pinned: true)
            } else if compactStyle != .mergedWings, let meeting = calendar.nextMeeting, meeting.minutesUntil <= 60 {
                expand(to: .calendar, pinned: true)
            } else {
                expand(to: .nook, pinned: true)
            }
        }
    }

    public func expandFromActivePeek() {
        switch activePeekContent ?? resolvedPeekContent() {
        case .agentApproval, .agentSession:
            expand(to: .agents, pinned: true)
        case .nowPlaying:
            expand(to: .lyrics, pinned: true)
        case .meeting:
            expand(to: .calendar, pinned: true)
        case .fileTray:
            expand(to: .tray, pinned: true)
        case .pomodoro, .toast:
            expand(to: .nook, pinned: true)
        }
    }

    public func collapse(clearPin: Bool = true) {
        if clearPin {
            isPinnedByTouchOrClick = false
            isLockedOpen = false
        }
        hoveredCompactWing = nil
        showWidgetEditor = false
        dragStretchOffset = .zero
        withAnimation(.spring(response: 0.36, dampingFraction: 0.86)) {
            expansionMode = .compact
        }
        updateCameraLifecycle()
    }

    public func toggleExpand() {
        if expansionMode == .expanded {
            collapse()
        } else {
            expand(pinned: true)
        }
    }

    public func selectTab(_ tab: IslandTab) {
        guard selectedTab != tab else { return }
        triggerHaptic(.alignment)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
            selectedTab = tab
        }
        updateCameraLifecycle()
    }

    public func cycleTab(delta: Int) {
        let tabs = IslandTab.allCases
        guard let idx = tabs.firstIndex(of: selectedTab) else { return }
        let nextIdx = (idx + delta + tabs.count) % tabs.count
        selectTab(tabs[nextIdx])
    }

    public func updateCameraLifecycle() {
        if expansionMode == .expanded && selectedTab == .mirror {
            mirror.start()
        } else {
            mirror.stop()
        }
        if !(expansionMode == .expanded && selectedTab == .prompter) {
            prompter.stopVoiceTracking()
        }
    }

    public func presentToast(_ toast: IslandToast) {
        toastDismissTask?.cancel()
        activeToast = toast
        if expansionMode != .expanded {
            activePeekContent = .toast(toast)
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                expansionMode = .peek
            }
            toastDismissTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(toast.duration))
                guard let self, !Task.isCancelled else { return }
                if case .toast(let current) = self.activePeekContent, current.id == toast.id {
                    self.activeToast = nil
                    if !self.isPointerHoveringIsland && !self.isLockedOpen {
                        self.collapse()
                    }
                }
            }
        } else {
            toastDismissTask = Task { [weak self] in
                try? await Task.sleep(for: .seconds(toast.duration))
                guard let self, !Task.isCancelled else { return }
                if self.activeToast?.id == toast.id {
                    self.activeToast = nil
                }
            }
        }
    }

    public func toggleWidget(_ widget: NookWidgetID) {
        if let idx = enabledWidgets.firstIndex(of: widget) {
            if enabledWidgets.count > 1 {
                enabledWidgets.remove(at: idx)
            }
        } else {
            enabledWidgets.append(widget)
        }
    }

    public func moveWidget(_ widget: NookWidgetID, direction: Int) {
        guard let idx = enabledWidgets.firstIndex(of: widget) else { return }
        let target = idx + direction
        guard target >= 0 && target < enabledWidgets.count else { return }
        enabledWidgets.swapAt(idx, target)
    }

    public func triggerDemoApproval() {
        aiAgents.injectDemoApproval()
    }

    public func triggerDemoMeetingPeek() {
        if let meeting = calendar.nextMeeting {
            peek(.meeting(meeting.id), pinned: true)
        } else {
            calendar.setDemoMode(true)
            if let meeting = calendar.nextMeeting {
                peek(.meeting(meeting.id), pinned: true)
            }
        }
    }

    public func triggerDemoFileToast() {
        trayAndClipboard.seedDemoSampleFile()
    }

    // MARK: Exact Geometry & Below-Menu-Bar Spatial Coexistence

    public func nativeIslandExclusionRect(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        let w = systemIslandClearanceWidth
        let top = effectiveTopMargin
        return CGRect(
            x: (canvasSize.width - w) / 2.0,
            y: max(0, top - 2.0),
            width: w,
            height: 38.0
        )
    }

    public func pullDownSensorRect(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        CGRect(
            x: (canvasSize.width - 136.0) / 2.0,
            y: 41.5,
            width: 136.0,
            height: 7.5
        )
    }

    public func companionRightFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        let centerMaxX = (canvasSize.width + systemIslandClearanceWidth) / 2.0
        return CGRect(
            x: centerMaxX + 8.0,
            y: effectiveTopMargin,
            width: rightCompanionWidth,
            height: 36.0
        )
    }

    public func companionLeftFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect? {
        guard compactStyle == .companionPill, showSecondaryLeftCompanion else { return nil }
        let centerMinX = (canvasSize.width - systemIslandClearanceWidth) / 2.0
        let leftWidth: CGFloat = 84.0
        return CGRect(
            x: centerMinX - 8.0 - leftWidth,
            y: effectiveTopMargin,
            width: leftWidth,
            height: 36.0
        )
    }

    public func mergedCompactFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        let totalWidth = systemIslandClearanceWidth + 236.0
        return CGRect(
            x: (canvasSize.width - totalWidth) / 2.0,
            y: effectiveTopMargin,
            width: totalWidth,
            height: 36.0
        )
    }

    public func mergedLeftWingFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        let merged = mergedCompactFrame(in: canvasSize)
        let wingWidth = max(56.0, (merged.width - systemIslandClearanceWidth) / 2.0)
        return CGRect(x: merged.minX, y: merged.minY, width: wingWidth, height: 36.0)
    }

    public func mergedRightWingFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        let merged = mergedCompactFrame(in: canvasSize)
        let wingWidth = max(56.0, (merged.width - systemIslandClearanceWidth) / 2.0)
        return CGRect(x: merged.maxX - wingWidth, y: merged.minY, width: wingWidth, height: 36.0)
    }

    public func currentIslandSize() -> CGSize {
        if isFileDragHovering && expansionMode == .compact {
            return CGSize(width: 492, height: 120)
        }
        switch expansionMode {
        case .compact:
            switch compactStyle {
            case .companionPill:
                return CGSize(width: systemIslandClearanceWidth + 210, height: 36)
            case .mergedWings:
                return CGSize(width: systemIslandClearanceWidth + 236, height: 36)
            case .stealth:
                return CGSize(width: systemIslandClearanceWidth + 100, height: 36)
            }
        case .peek:
            if case .agentApproval = activePeekContent {
                return CGSize(width: 504, height: 132)
            }
            return CGSize(width: 484, height: 112)
        case .expanded:
            switch selectedTab {
            case .nook:
                return CGSize(width: 736, height: 208)
            case .lyrics:
                return lyricsImmersiveMode ? CGSize(width: 568, height: 206) : CGSize(width: 632, height: 214)
            case .calendar:
                return CGSize(width: 604, height: 242)
            case .tray:
                return CGSize(width: 648, height: 252)
            case .prompter:
                return CGSize(width: 580, height: 242)
            case .widgets:
                return CGSize(width: 620, height: 234)
            case .agents:
                return CGSize(width: 660, height: 258)
            case .mirror:
                return CGSize(width: 520, height: 262)
            }
        }
    }

    public func currentIslandCanvasFrame(in canvasSize: CGSize = AppState.canvasSize, metrics: ScreenIslandMetrics? = nil) -> CGRect {
        let size = currentIslandSize()
        let stretchY = max(0, dragStretchOffset.height * 0.45)
        let originX = (canvasSize.width - size.width) / 2.0 + dragStretchOffset.width * 0.14
        let originY: CGFloat
        if expansionMode == .compact && !isFileDragHovering {
            originY = effectiveTopMargin
        } else {
            // Strictly below macOS Menu Bar so menu labels & native Dynamic Island stay 100% readable
            let menuHeight = metrics.map { max($0.menuBarHeight, 45.0) + 4.0 } ?? expandedTopOffset
            originY = menuHeight
        }
        return CGRect(
            x: originX,
            y: originY,
            width: size.width,
            height: size.height + stretchY
        )
    }

    public func floatingDockCanvasFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect? {
        guard expansionMode == .expanded else { return nil }
        let main = currentIslandCanvasFrame(in: canvasSize)
        let dockWidth: CGFloat = 436.0
        let dockHeight: CGFloat = 42.0
        return CGRect(
            x: (canvasSize.width - dockWidth) / 2.0,
            y: main.maxY + 10.0,
            width: dockWidth,
            height: dockHeight
        )
    }

    public func compactHitRects(in canvasSize: CGSize = AppState.canvasSize) -> [CGRect] {
        switch compactStyle {
        case .companionPill:
            var rects = [companionRightFrame(in: canvasSize), pullDownSensorRect(in: canvasSize)]
            if let left = companionLeftFrame(in: canvasSize) {
                rects.insert(left, at: 0)
            }
            return rects
        case .mergedWings:
            return [mergedCompactFrame(in: canvasSize), pullDownSensorRect(in: canvasSize)]
        case .stealth:
            let centerMaxX = (canvasSize.width + systemIslandClearanceWidth) / 2.0
            return [
                CGRect(
                    x: centerMaxX + 6.0,
                    y: effectiveTopMargin,
                    width: hasUrgentRightActivity ? rightCompanionWidth : 42.0,
                    height: 36.0
                ),
                pullDownSensorRect(in: canvasSize)
            ]
        }
    }

    public func activeHitRects(in canvasSize: CGSize = AppState.canvasSize) -> [CGRect] {
        if isFileDragHovering && expansionMode == .compact {
            return [currentIslandCanvasFrame(in: canvasSize)]
        }
        switch expansionMode {
        case .compact:
            return compactHitRects(in: canvasSize)
        case .peek:
            return compactHitRects(in: canvasSize) + [currentIslandCanvasFrame(in: canvasSize)]
        case .expanded:
            var rects = [currentIslandCanvasFrame(in: canvasSize)]
            if let dock = floatingDockCanvasFrame(in: canvasSize) {
                rects.append(dock)
            }
            return rects
        }
    }

    public func activeHitRect(in canvasSize: CGSize = AppState.canvasSize, metrics: ScreenIslandMetrics? = nil) -> CGRect {
        let rects = activeHitRects(in: canvasSize)
        guard let first = rects.first else { return currentIslandCanvasFrame(in: canvasSize, metrics: metrics) }
        return rects.dropFirst().reduce(first) { $0.union($1) }
    }
}

public extension Color {
    init(hex: String) {
        let cleaned = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: cleaned).scanHexInt64(&int)
        let r, g, b: UInt64
        switch cleaned.count {
        case 6:
            (r, g, b) = ((int >> 16) & 0xFF, (int >> 8) & 0xFF, int & 0xFF)
        default:
            (r, g, b) = (56, 189, 248)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255.0,
            green: Double(g) / 255.0,
            blue: Double(b) / 255.0,
            opacity: 1.0
        )
    }
}
