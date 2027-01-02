import AppKit
import CoreGraphics
import Foundation
import Observation
import ServiceManagement
import SwiftUI

public enum ExpansionMode: String, CaseIterable, Sendable {
    case compact
    case peek
    case expanded
}

public enum IslandTab: String, CaseIterable, Identifiable, Sendable {
    case finch = "Finch"
    case lyrics = "歌词"
    case calendar = "日历"
    case tray = "文件仓"
    case prompter = "提词器"
    case widgets = "小组件"
    case agents = "AI 代理"
    case mirror = "镜子"

    public var id: String { rawValue }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .finch: L10n.tabFinch(lang)
        case .lyrics: L10n.tabLyrics(lang)
        case .calendar: L10n.tabCalendar(lang)
        case .tray: L10n.tabTray(lang)
        case .prompter: L10n.tabPrompter(lang)
        case .widgets: L10n.tabWidgets(lang)
        case .agents: L10n.tabAgents(lang)
        case .mirror: L10n.tabMirror(lang)
        }
    }

    public var iconName: String {
        switch self {
        case .finch: "sparkles.rectangle.stack"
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
        case .finch, .lyrics, .calendar, .tray: true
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
        localizedDescription(in: L10n.currentLanguage)
    }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .liquidGlass: L10n.themeLiquidGlass(lang)
        case .clearGlass: L10n.themeClearGlass(lang)
        case .proledBlack: L10n.themeProledBlack(lang)
        }
    }

    public func localizedDescription(in lang: ResolvedLanguage) -> String {
        switch self {
        case .liquidGlass: L10n.themeLiquidGlassDesc(lang)
        case .clearGlass: L10n.themeClearGlassDesc(lang)
        case .proledBlack: L10n.themeProledBlackDesc(lang)
        }
    }
}

public enum CompactStyle: String, CaseIterable, Identifiable, Sendable {
    case companionPill = "双岛伴生"
    case mergedWings = "一体融黑"
    case stealth = "极简隐形"

    public var id: String { rawValue }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .companionPill: L10n.compactCompanionPill(lang)
        case .mergedWings: L10n.compactMergedWings(lang)
        case .stealth: L10n.compactStealth(lang)
        }
    }

    public func localizedDescription(in lang: ResolvedLanguage) -> String {
        switch self {
        case .companionPill: L10n.compactCompanionDesc(lang)
        case .mergedWings: L10n.compactMergedDesc(lang)
        case .stealth: L10n.compactStealthDesc(lang)
        }
    }
}

public enum FullscreenDisplayBehavior: String, CaseIterable, Identifiable, Codable, Sendable {
    case notchedScreensOnly = "notched"
    case allScreens = "all"
    case never = "never"

    public var id: String { rawValue }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .notchedScreensOnly: L10n.fullscreenNotched(lang)
        case .allScreens: L10n.fullscreenAll(lang)
        case .never: L10n.fullscreenNever(lang)
        }
    }
}

public enum MediaSourcePreference: String, CaseIterable, Identifiable, Codable, Sendable {
    case system = "system"
    case spotify = "spotify"
    case appleMusic = "appleMusic"

    public var id: String { rawValue }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .system: L10n.mediaSourceSystem(lang)
        case .spotify: L10n.mediaSourceSpotify(lang)
        case .appleMusic: L10n.mediaSourceAppleMusic(lang)
        }
    }
}

public enum SettingsTab: String, CaseIterable, Identifiable, Sendable {
    case general
    case liquid
    case gestures
    case liveActivities
    case finch
    case tray
    case dropZone
    case aiAgents
    case permissions
    case about

    public var id: String { rawValue }

    public var iconName: String {
        switch self {
        case .general: "gearshape.fill"
        case .liquid: "drop.fill"
        case .gestures: "rectangle.and.hand.point.up.left.fill"
        case .liveActivities: "clock.fill"
        case .finch: "lamp.desk.fill"
        case .tray: "rectangle.dashed"
        case .dropZone: "cursorarrow.and.square.on.square.dashed"
        case .aiAgents: "terminal.fill"
        case .permissions: "key.fill"
        case .about: "ellipsis.circle.fill"
        }
    }

    public func toolbarTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .general: L10n.settingsTabGeneralShort(lang)
        case .liquid: L10n.settingsTabLiquidShort(lang)
        case .gestures: L10n.settingsTabGesturesShort(lang)
        case .liveActivities: L10n.settingsTabLiveShort(lang)
        case .finch: L10n.settingsTabFinchShort(lang)
        case .tray: L10n.settingsTabTrayShort(lang)
        case .dropZone: L10n.settingsTabDropZoneShort(lang)
        case .aiAgents: L10n.settingsTabAgentsShort(lang)
        case .permissions: L10n.settingsTabPermissionsShort(lang)
        case .about: L10n.settingsTabAboutShort(lang)
        }
    }

    public func windowTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .general: L10n.settingsTabGeneralTitle(lang)
        case .liquid: L10n.settingsTabLiquidTitle(lang)
        case .gestures: L10n.settingsTabGesturesTitle(lang)
        case .liveActivities: L10n.settingsTabLiveTitle(lang)
        case .finch: L10n.settingsTabFinchTitle(lang)
        case .tray: L10n.settingsTabTrayTitle(lang)
        case .dropZone: L10n.settingsTabDropZoneTitle(lang)
        case .aiAgents: L10n.settingsTabAgentsTitle(lang)
        case .permissions: L10n.settingsTabPermissionsTitle(lang)
        case .about: L10n.settingsTabAboutTitle(lang)
        }
    }

    public var preferredWindowHeight: CGFloat {
        switch self {
        case .general: 780
        case .liquid: 740
        case .gestures: 520
        case .liveActivities: 500
        case .finch: 560
        case .tray: 480
        case .dropZone: 460
        case .aiAgents: 560
        case .permissions: 540
        case .about: 480
        }
    }
}

public enum FinchWidgetID: String, CaseIterable, Identifiable, Codable, Sendable {
    case calendar = "calendar"
    case pomodoro = "pomodoro"
    case todos = "todos"
    case notes = "notes"
    case shortcuts = "shortcuts"

    public var id: String { rawValue }

    public var title: String {
        localizedTitle(in: L10n.currentLanguage)
    }

    public func localizedTitle(in lang: ResolvedLanguage) -> String {
        switch self {
        case .calendar: L10n.widgetCalendar(lang)
        case .pomodoro: L10n.widgetPomodoro(lang)
        case .todos: L10n.widgetTodos(lang)
        case .notes: L10n.widgetNotes(lang)
        case .shortcuts: L10n.widgetShortcuts(lang)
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

public enum WingCompactness: String, Equatable, Sendable {
    case expandedWings   // Native Dynamic Island idle: full symmetrical Left + Right wings (icon + text)
    case compactIcons    // Native Dynamic Island active (e.g. music/mic): wider center gap + compact shrunk Left + Right wings
    case yieldedMicro    // User hovering/controlling Native Dynamic Island: maximum center gap + minimal 40pt Left + Right micro-icons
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
    public static let defaultDockTabs: [IslandTab] = [.finch, .lyrics, .calendar, .tray, .prompter, .widgets, .agents]

    // Display & hardware calibration
    public var metrics: ScreenIslandMetrics = .fallbackM5Pro14

    // Expansion & navigation state
    public var expansionMode: ExpansionMode = .compact
    public var selectedTab: IslandTab = .finch
    public private(set) var isLauncherPresented = false {
        didSet {
            if oldValue != isLauncherPresented {
                onLauncherPresentationChanged?(isLauncherPresented)
            }
        }
    }
    var launcherAIResponseLayout: LauncherAIResponseLayout?
    private(set) var launcherInitialScope: LauncherSearchScope = .all
    var isLauncherAgentProcessing = false
    private var launcherReturnsToWorkspace = false
    @ObservationIgnored var isLauncherReadingLocalContext = false
    @ObservationIgnored private var launcherServices: [ResolvedLanguage: LauncherSearchService] = [:]
    public var isPinnedByTouchOrClick: Bool = false
    public var isLockedOpen: Bool = false
    public var lastInteractionWasDirectTouch: Bool = false
    public var isFileDragHovering: Bool = false
    public var dragStretchOffset: CGSize = .zero
    public var isPointerHoveringIsland: Bool = false
    public var isPointerHoveringPullSensor: Bool = false
    public var isInteractingWithNativeIsland: Bool = false
    public var hoverParallaxOffset: CGSize = .zero
    public var lastExpansionAnchorSide: CompactWingSide? = nil
    public var hoveredCompactWing: CompactWingSide?
    public var activePeekContent: PeekContentKind?
    public var activeToast: IslandToast?
    public var showWidgetEditor: Bool = false
    public var isEditingNookWorkspace: Bool = false
    public var showNewPocketSheet: Bool = false
    public var newPocketName: String = ""
    public var copiedHook: Bool = false
    public var lyricsImmersiveMode: Bool = true
    public var traySubMode: Int = 0
    public var agentsAdvancedMode: Bool = true
    public var selectedSettingsTab: SettingsTab = .general
    public var showResetSettingsAlert: Bool = false
    public var hoveredSettingsTab: SettingsTab? = nil
    public var isCustomizingDock: Bool = false
    public var hoveredDockSlotIndex: Int? = nil
    public var isPointerHoveringDockZone: Bool = false
    public var draggingDockTab: IslandTab? = nil
    public var draggingDockAnchorX: CGFloat = 0.0
    public var draggingDockVisualOffsetX: CGFloat = 0.0

    // Persisted preferences
    public var appLanguage: AppLanguage {
        didSet {
            defaults.set(appLanguage.rawValue, forKey: Keys.appLanguage)
            let resolved = resolvedLanguage
            L10n.setCurrentLanguage(resolved)
            telemetry.refreshLanguage()
            onLanguageChanged?()
        }
    }
    public var resolvedLanguage: ResolvedLanguage {
        ResolvedLanguage.resolve(preference: appLanguage)
    }
    public var launchAtLogin: Bool {
        didSet { defaults.set(launchAtLogin, forKey: Keys.launchAtLogin) }
    }
    public var showMenuBarIcon: Bool {
        didSet {
            defaults.set(showMenuBarIcon, forKey: Keys.showMenuBarIcon)
            onMenuBarVisibilityChanged?()
        }
    }
    public var fullscreenBehavior: FullscreenDisplayBehavior {
        didSet {
            defaults.set(fullscreenBehavior.rawValue, forKey: Keys.fullscreenBehavior)
            onWindowBehaviorChanged?()
        }
    }
    public var mediaSourcePreference: MediaSourcePreference {
        didSet {
            defaults.set(mediaSourcePreference.rawValue, forKey: Keys.mediaSourcePreference)
            nowPlaying.mediaSourcePreference = mediaSourcePreference
            telemetry.mediaSourcePreference = mediaSourcePreference
            nowPlaying.pollExternalPlayers()
            telemetry.refreshSystemVolume()
        }
    }
    public var preferRoundButtons: Bool {
        didSet { defaults.set(preferRoundButtons, forKey: Keys.preferRoundButtons) }
    }
    public var preventCloseOnMouseLeaveWhileTyping: Bool {
        didSet { defaults.set(preventCloseOnMouseLeaveWhileTyping, forKey: Keys.preventCloseOnMouseLeaveWhileTyping) }
    }
    public var lockWhileTyping: Bool {
        didSet { defaults.set(lockWhileTyping, forKey: Keys.lockWhileTyping) }
    }
    public var widgetPadding: CGFloat {
        didSet {
            let clamped = min(18.0, max(6.0, widgetPadding))
            if clamped != widgetPadding {
                widgetPadding = clamped
                return
            }
            defaults.set(Double(widgetPadding), forKey: Keys.widgetPadding)
        }
    }
    public var virtualIslandEnabled: Bool {
        didSet {
            defaults.set(virtualIslandEnabled, forKey: Keys.virtualIslandEnabled)
            onWindowBehaviorChanged?()
        }
    }
    public var virtualIslandWidth: CGFloat {
        didSet {
            let clamped = min(260.0, max(120.0, virtualIslandWidth))
            if clamped != virtualIslandWidth {
                virtualIslandWidth = clamped
                return
            }
            defaults.set(Double(virtualIslandWidth), forKey: Keys.virtualIslandWidth)
        }
    }
    public var virtualIslandHeightOffset: CGFloat {
        didSet {
            let clamped = min(24.0, max(2.0, virtualIslandHeightOffset))
            if clamped != virtualIslandHeightOffset {
                virtualIslandHeightOffset = clamped
                return
            }
            defaults.set(Double(virtualIslandHeightOffset), forKey: Keys.virtualIslandHeightOffset)
        }
    }
    public var transparentVirtualIsland: Bool {
        didSet { defaults.set(transparentVirtualIsland, forKey: Keys.transparentVirtualIsland) }
    }
    public var pullDownToExpandEnabled: Bool {
        didSet { defaults.set(pullDownToExpandEnabled, forKey: Keys.pullDownToExpandEnabled) }
    }
    public var swipeUpToCollapseEnabled: Bool {
        didSet { defaults.set(swipeUpToCollapseEnabled, forKey: Keys.swipeUpToCollapseEnabled) }
    }
    public var horizontalSwipeTabsEnabled: Bool {
        didSet { defaults.set(horizontalSwipeTabsEnabled, forKey: Keys.horizontalSwipeTabsEnabled) }
    }
    public var showMirrorInDock: Bool {
        didSet { defaults.set(showMirrorInDock, forKey: Keys.showMirrorInDock) }
    }
    public var showSettingsInDock: Bool {
        didSet { defaults.set(showSettingsInDock, forKey: Keys.showSettingsInDock) }
    }
    public var dockMagnificationEnabled: Bool {
        didSet { defaults.set(dockMagnificationEnabled, forKey: Keys.dockMagnificationEnabled) }
    }
    public var dockScale: CGFloat {
        didSet {
            let clamped = min(1.18, max(0.85, dockScale))
            if clamped != dockScale {
                dockScale = clamped
                return
            }
            defaults.set(Double(dockScale), forKey: Keys.dockScale)
        }
    }
    public var dockAutoHideEnabled: Bool {
        didSet { defaults.set(dockAutoHideEnabled, forKey: Keys.dockAutoHideEnabled) }
    }
    public var dockTabs: [IslandTab] {
        didSet {
            var unique: [IslandTab] = []
            for tab in dockTabs where !unique.contains(tab) {
                unique.append(tab)
            }
            if unique.isEmpty {
                unique = [Self.defaultDockTabs[0]]
            }
            if unique != dockTabs {
                dockTabs = unique
                return
            }
            if let data = try? JSONEncoder().encode(unique.map(\.rawValue)) {
                defaults.set(data, forKey: Keys.dockTabs)
            }
        }
    }
    public var meetingAlertLeadMinutes: Int {
        didSet {
            let clamped = min(120, max(15, meetingAlertLeadMinutes))
            if clamped != meetingAlertLeadMinutes {
                meetingAlertLeadMinutes = clamped
                return
            }
            defaults.set(meetingAlertLeadMinutes, forKey: Keys.meetingAlertLeadMinutes)
        }
    }
    public var clipboardMonitoringEnabled: Bool {
        didSet {
            defaults.set(clipboardMonitoringEnabled, forKey: Keys.clipboardMonitoringEnabled)
            trayAndClipboard.monitoringEnabled = clipboardMonitoringEnabled
        }
    }
    public var dragToTopOpensTray: Bool {
        didSet { defaults.set(dragToTopOpensTray, forKey: Keys.dragToTopOpensTray) }
    }
    public var shakeToOpenTray: Bool {
        didSet { defaults.set(shakeToOpenTray, forKey: Keys.shakeToOpenTray) }
    }
    public var materialTheme: MaterialTheme {
        didSet {
            defaults.set(materialTheme.rawValue, forKey: Keys.materialTheme)
            onLanguageChanged?()
        }
    }
    public var compactStyle: CompactStyle {
        didSet { defaults.set(compactStyle.rawValue, forKey: Keys.compactStyle) }
    }
    public var dynamicWingShrinkEnabled: Bool {
        didSet { defaults.set(dynamicWingShrinkEnabled, forKey: Keys.dynamicWingShrinkEnabled) }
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
    public var hoverOpensWorkspace: Bool {
        didSet { defaults.set(hoverOpensWorkspace, forKey: Keys.hoverOpensWorkspace) }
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
    public var enabledWidgets: [FinchWidgetID] {
        didSet {
            if let data = try? JSONEncoder().encode(enabledWidgets) {
                defaults.set(data, forKey: Keys.enabledWidgets)
            }
        }
    }
    public var nookWidgetLayout: NookWidgetLayout {
        didSet {
            nookWidgetLayout.save(to: defaults)
        }
    }

    // Callbacks registered by AppDelegate / PanelController
    public var onOpenSettings: (() -> Void)?
    public var onQuitApp: (() -> Void)?
    public var onLanguageChanged: (() -> Void)?
    public var onMenuBarVisibilityChanged: (() -> Void)?
    public var onWindowBehaviorChanged: (() -> Void)?
    var onLauncherPresentationChanged: ((Bool) -> Void)?

    // Services (owned cleanly on MainActor)
    public let nowPlaying = NowPlayingService()
    public let calendar = CalendarService()
    public let trayAndClipboard = TrayAndClipboardService()
    public let aiAgents: AIAgentBridgeService
    public let agentSubscription: AgentSubscriptionService
    public let agentObservability: AgentObservabilityService
    public var agentTracePayloadCaptureEnabled: Bool {
        didSet {
            defaults.set(agentTracePayloadCaptureEnabled, forKey: Keys.agentTracePayloadCaptureEnabled)
            agentObservability.setPayloadCaptureEnabled(agentTracePayloadCaptureEnabled)
        }
    }
    public let prompter = PrompterService()
    public let mirror = MirrorCameraService()
    public let systemActivity = SystemLiveActivityService()
    public let widgets = WidgetsAndShortcutsService()
    public let telemetry = SystemTelemetryService()
    public let miniTerminal: NookMiniTerminalModel

    private let defaults: UserDefaults
    private var toastDismissTask: Task<Void, Never>?

    private enum Keys {
        static let appLanguage = "finch.appLanguage"
        static let launchAtLogin = "finch.launchAtLogin"
        static let showMenuBarIcon = "finch.showMenuBarIcon"
        static let fullscreenBehavior = "finch.fullscreenBehavior"
        static let mediaSourcePreference = "finch.mediaSourcePreference"
        static let preferRoundButtons = "finch.preferRoundButtons"
        static let preventCloseOnMouseLeaveWhileTyping = "finch.preventCloseOnMouseLeaveWhileTyping"
        static let lockWhileTyping = "finch.lockWhileTyping"
        static let widgetPadding = "finch.widgetPadding"
        static let virtualIslandEnabled = "finch.virtualIslandEnabled"
        static let virtualIslandWidth = "finch.virtualIslandWidth"
        static let virtualIslandHeightOffset = "finch.virtualIslandHeightOffset"
        static let transparentVirtualIsland = "finch.transparentVirtualIsland"
        static let pullDownToExpandEnabled = "finch.pullDownToExpandEnabled"
        static let swipeUpToCollapseEnabled = "finch.swipeUpToCollapseEnabled"
        static let horizontalSwipeTabsEnabled = "finch.horizontalSwipeTabsEnabled"
        static let showMirrorInDock = "finch.showMirrorInDock"
        static let showSettingsInDock = "finch.showSettingsInDock"
        static let dockMagnificationEnabled = "finch.dockMagnificationEnabled"
        static let dockScale = "finch.dockScale"
        static let dockAutoHideEnabled = "finch.dockAutoHideEnabled"
        static let dockTabs = "finch.dockTabs"
        static let meetingAlertLeadMinutes = "finch.meetingAlertLeadMinutes"
        static let clipboardMonitoringEnabled = "finch.clipboardMonitoringEnabled"
        static let dragToTopOpensTray = "finch.dragToTopOpensTray"
        static let shakeToOpenTray = "finch.shakeToOpenTray"
        static let materialTheme = "finch.materialTheme"
        static let compactStyle = "finch.compactStyle"
        static let dynamicWingShrinkEnabled = "finch.dynamicWingShrinkEnabled"
        static let dualWingsMigratedV2 = "finch.dualWingsMigratedV2"
        static let topMarginOffset = "finch.topMarginOffset"
        static let systemIslandClearanceWidth = "finch.systemIslandClearanceWidth"
        static let hoverToOpenEnabled = "finch.hoverToOpenEnabled"
        static let hoverOpensWorkspace = "finch.hoverOpensWorkspace"
        static let hoverDelayMs = "finch.hoverDelayMs"
        static let hapticsEnabled = "finch.hapticsEnabled"
        static let demoModeEnabled = "finch.demoModeEnabled"
        static let realDataMigratedV1 = "finch.realDataMigratedV1"
        static let enabledWidgets = "finch.enabledWidgets"
        static let agentTracePayloadCaptureEnabled = "finch.agentTracePayloadCaptureEnabled"
    }

    public init(defaults: UserDefaults = .standard, startServices: Bool = true) {
        self.defaults = defaults
        self.miniTerminal = NookMiniTerminalModel(defaults: defaults)
        let subscription = AgentSubscriptionService(defaults: defaults)
        let observability = AgentObservabilityService(subscription: subscription)
        let capturePayloads = defaults.bool(forKey: Keys.agentTracePayloadCaptureEnabled)
        self.agentSubscription = subscription
        self.agentObservability = observability
        self.aiAgents = AIAgentBridgeService(observability: observability)
        self.agentTracePayloadCaptureEnabled = capturePayloads
        observability.setPayloadCaptureEnabled(capturePayloads)
        let storedLang = defaults.string(forKey: Keys.appLanguage)
            .flatMap(AppLanguage.init(rawValue:)) ?? .system
        self.appLanguage = storedLang
        self.launchAtLogin = defaults.object(forKey: Keys.launchAtLogin) != nil
            ? defaults.bool(forKey: Keys.launchAtLogin)
            : false
        self.showMenuBarIcon = defaults.object(forKey: Keys.showMenuBarIcon) != nil
            ? defaults.bool(forKey: Keys.showMenuBarIcon)
            : true
        self.fullscreenBehavior = defaults.string(forKey: Keys.fullscreenBehavior)
            .flatMap(FullscreenDisplayBehavior.init(rawValue:)) ?? .notchedScreensOnly
        self.mediaSourcePreference = defaults.string(forKey: Keys.mediaSourcePreference)
            .flatMap(MediaSourcePreference.init(rawValue:)) ?? .system
        self.preferRoundButtons = defaults.object(forKey: Keys.preferRoundButtons) != nil
            ? defaults.bool(forKey: Keys.preferRoundButtons)
            : true
        self.preventCloseOnMouseLeaveWhileTyping = defaults.object(forKey: Keys.preventCloseOnMouseLeaveWhileTyping) != nil
            ? defaults.bool(forKey: Keys.preventCloseOnMouseLeaveWhileTyping)
            : true
        self.lockWhileTyping = defaults.object(forKey: Keys.lockWhileTyping) != nil
            ? defaults.bool(forKey: Keys.lockWhileTyping)
            : false
        self.widgetPadding = defaults.object(forKey: Keys.widgetPadding) != nil
            ? min(18.0, max(6.0, CGFloat(defaults.double(forKey: Keys.widgetPadding))))
            : 12.0
        self.virtualIslandEnabled = defaults.object(forKey: Keys.virtualIslandEnabled) != nil
            ? defaults.bool(forKey: Keys.virtualIslandEnabled)
            : false
        self.virtualIslandWidth = defaults.object(forKey: Keys.virtualIslandWidth) != nil
            ? min(260.0, max(120.0, CGFloat(defaults.double(forKey: Keys.virtualIslandWidth))))
            : 184.0
        self.virtualIslandHeightOffset = defaults.object(forKey: Keys.virtualIslandHeightOffset) != nil
            ? min(24.0, max(2.0, CGFloat(defaults.double(forKey: Keys.virtualIslandHeightOffset))))
            : 8.0
        self.transparentVirtualIsland = defaults.object(forKey: Keys.transparentVirtualIsland) != nil
            ? defaults.bool(forKey: Keys.transparentVirtualIsland)
            : false
        self.pullDownToExpandEnabled = defaults.object(forKey: Keys.pullDownToExpandEnabled) != nil
            ? defaults.bool(forKey: Keys.pullDownToExpandEnabled)
            : true
        self.swipeUpToCollapseEnabled = defaults.object(forKey: Keys.swipeUpToCollapseEnabled) != nil
            ? defaults.bool(forKey: Keys.swipeUpToCollapseEnabled)
            : true
        self.horizontalSwipeTabsEnabled = defaults.object(forKey: Keys.horizontalSwipeTabsEnabled) != nil
            ? defaults.bool(forKey: Keys.horizontalSwipeTabsEnabled)
            : true
        self.showMirrorInDock = defaults.object(forKey: Keys.showMirrorInDock) != nil
            ? defaults.bool(forKey: Keys.showMirrorInDock)
            : true
        self.showSettingsInDock = defaults.object(forKey: Keys.showSettingsInDock) != nil
            ? defaults.bool(forKey: Keys.showSettingsInDock)
            : true
        self.dockMagnificationEnabled = defaults.object(forKey: Keys.dockMagnificationEnabled) != nil
            ? defaults.bool(forKey: Keys.dockMagnificationEnabled)
            : true
        self.dockScale = defaults.object(forKey: Keys.dockScale) != nil
            ? min(1.18, max(0.85, CGFloat(defaults.double(forKey: Keys.dockScale))))
            : 1.0
        self.dockAutoHideEnabled = defaults.object(forKey: Keys.dockAutoHideEnabled) != nil
            ? defaults.bool(forKey: Keys.dockAutoHideEnabled)
            : false
        if let data = defaults.data(forKey: Keys.dockTabs),
           let raw = try? JSONDecoder().decode([String].self, from: data) {
            var unique: [IslandTab] = []
            for tab in raw.compactMap(IslandTab.init(rawValue:)) where !unique.contains(tab) {
                unique.append(tab)
            }
            self.dockTabs = unique.isEmpty ? Self.defaultDockTabs : unique
        } else {
            self.dockTabs = Self.defaultDockTabs
        }
        self.meetingAlertLeadMinutes = defaults.object(forKey: Keys.meetingAlertLeadMinutes) != nil
            ? min(120, max(15, defaults.integer(forKey: Keys.meetingAlertLeadMinutes)))
            : 60
        self.clipboardMonitoringEnabled = defaults.object(forKey: Keys.clipboardMonitoringEnabled) != nil
            ? defaults.bool(forKey: Keys.clipboardMonitoringEnabled)
            : true
        self.dragToTopOpensTray = defaults.object(forKey: Keys.dragToTopOpensTray) != nil
            ? defaults.bool(forKey: Keys.dragToTopOpensTray)
            : true
        self.shakeToOpenTray = defaults.object(forKey: Keys.shakeToOpenTray) != nil
            ? defaults.bool(forKey: Keys.shakeToOpenTray)
            : true
        self.materialTheme = defaults.string(forKey: Keys.materialTheme)
            .flatMap(MaterialTheme.init(rawValue:)) ?? .liquidGlass
        self.compactStyle = defaults.string(forKey: Keys.compactStyle)
            .flatMap(CompactStyle.init(rawValue:)) ?? .mergedWings
        self.dynamicWingShrinkEnabled = defaults.object(forKey: Keys.dynamicWingShrinkEnabled) != nil
            ? defaults.bool(forKey: Keys.dynamicWingShrinkEnabled)
            : true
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
        self.hoverOpensWorkspace = defaults.object(forKey: Keys.hoverOpensWorkspace) != nil
            ? defaults.bool(forKey: Keys.hoverOpensWorkspace)
            : true
        self.hoverDelayMs = defaults.object(forKey: Keys.hoverDelayMs) != nil
            ? defaults.integer(forKey: Keys.hoverDelayMs)
            : 135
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
            let filtered = raw.compactMap(FinchWidgetID.init(rawValue:))
            self.enabledWidgets = filtered.isEmpty ? [.calendar, .pomodoro, .todos, .notes, .shortcuts] : filtered
        } else {
            self.enabledWidgets = [.calendar, .pomodoro, .todos, .notes, .shortcuts]
        }
        self.nookWidgetLayout = NookWidgetLayout.load(from: defaults)

        wireServiceCallbacks()
        if startServices && !defaults.bool(forKey: Keys.dualWingsMigratedV2) {
            self.compactStyle = .mergedWings
            defaults.set(CompactStyle.mergedWings.rawValue, forKey: Keys.compactStyle)
            if self.hoverDelayMs > 220 {
                self.hoverDelayMs = 135
                defaults.set(135, forKey: Keys.hoverDelayMs)
            }
            defaults.set(true, forKey: Keys.dualWingsMigratedV2)
        }
        if startServices {
            L10n.setCurrentLanguage(ResolvedLanguage.resolve(preference: storedLang))
        }
        nowPlaying.mediaSourcePreference = mediaSourcePreference
        telemetry.mediaSourcePreference = mediaSourcePreference
        trayAndClipboard.monitoringEnabled = clipboardMonitoringEnabled

        if startServices {
            let (_, resolved) = ScreenIslandMetrics.resolvePreferredScreen()
            self.metrics = resolved
            startAllServices()
        }
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        launchAtLogin = enabled
        guard Bundle.main.bundlePath.hasSuffix(".app") else { return }
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // Best-effort under ad-hoc / unpackaged development runs.
        }
    }

    public func resetAllSettings() {
        LauncherAIPreferences.resetSettings(in: defaults)
        appLanguage = .system
        materialTheme = .liquidGlass
        compactStyle = .mergedWings
        dynamicWingShrinkEnabled = true
        fullscreenBehavior = .notchedScreensOnly
        mediaSourcePreference = .system
        showMenuBarIcon = true
        preferRoundButtons = true
        preventCloseOnMouseLeaveWhileTyping = true
        lockWhileTyping = false
        widgetPadding = 12.0
        topMarginOffset = 0.0
        systemIslandClearanceWidth = 144.0
        virtualIslandEnabled = false
        virtualIslandWidth = 184.0
        virtualIslandHeightOffset = 8.0
        transparentVirtualIsland = false
        hoverToOpenEnabled = true
        hoverOpensWorkspace = true
        hoverDelayMs = 135
        hapticsEnabled = true
        pullDownToExpandEnabled = true
        swipeUpToCollapseEnabled = true
        horizontalSwipeTabsEnabled = true
        showMirrorInDock = true
        showSettingsInDock = true
        dockMagnificationEnabled = true
        dockScale = 1.0
        dockAutoHideEnabled = false
        dockTabs = Self.defaultDockTabs
        isCustomizingDock = false
        meetingAlertLeadMinutes = 60
        clipboardMonitoringEnabled = true
        dragToTopOpensTray = true
        shakeToOpenTray = true
        demoModeEnabled = false
        applyDemoModeChange()
        enabledWidgets = [.calendar, .pomodoro, .todos, .notes, .shortcuts]
        nookWidgetLayout = .defaultLayout
        isEditingNookWorkspace = false
        lyricsImmersiveMode = true
        traySubMode = 0
        agentsAdvancedMode = true
        agentTracePayloadCaptureEnabled = false
        prompter.useThreeSecondCountdown = true
        prompter.fontSize = 19.0
        mirror.ringLightMode = .natural
        setLaunchAtLogin(false)

        let lang = resolvedLanguage
        presentToast(IslandToast(
            title: L10n.settingsResetDoneTitle(lang),
            subtitle: L10n.settingsResetDoneSubtitle(lang),
            iconName: "arrow.counterclockwise.circle.fill",
            accentHex: "#38BDF8",
            duration: 2.4
        ))
    }

    public var isUsingVirtualIsland: Bool {
        !metrics.isDynamicIslandCutout && virtualIslandEnabled
    }

    public var nativeIslandHasLiveActivity: Bool {
        nowPlaying.hasActiveTrack
            || systemActivity.isSystemAudioOutputActive
            || systemActivity.isSystemAudioInputActive
            || mirror.isRunning
            || prompter.voiceFollowEnabled
            || systemActivity.recentlyChangedPowerState
    }

    public var wingCompactness: WingCompactness {
        guard dynamicWingShrinkEnabled else { return .expandedWings }
        if isInteractingWithNativeIsland {
            return .yieldedMicro
        }
        if nativeIslandHasLiveActivity {
            return .compactIcons
        }
        return .expandedWings
    }

    public var effectiveClearanceWidth: CGFloat {
        if isUsingVirtualIsland {
            return virtualIslandWidth
        }
        let base = systemIslandClearanceWidth
        switch wingCompactness {
        case .expandedWings:
            return base
        case .compactIcons:
            let extraMic: CGFloat = (systemActivity.isSystemAudioInputActive || mirror.isRunning || prompter.voiceFollowEnabled) ? 18.0 : 0.0
            return max(base + 26.0, 170.0) + extraMic
        case .yieldedMicro:
            return max(base + 60.0, 204.0)
        }
    }

    public var mergedSingleWingWidth: CGFloat {
        switch wingCompactness {
        case .expandedWings: return 118.0
        case .compactIcons: return 58.0
        case .yieldedMicro: return 40.0
        }
    }

    public var leftCompanionWidth: CGFloat {
        switch wingCompactness {
        case .yieldedMicro: return 38.0
        case .compactIcons: return 52.0
        case .expandedWings:
            if let meeting = calendar.nextMeeting, meeting.minutesUntil <= meetingAlertLeadMinutes { return 88.0 }
            if !trayAndClipboard.currentPocketItems.isEmpty { return 84.0 }
            return 84.0
        }
    }

    /// Top Y offset for the compact companion pill (aligned with MacBook's native Dynamic Island).
    public var effectiveTopMargin: CGFloat {
        if isUsingVirtualIsland {
            return max(2.0, min(24.0, virtualIslandHeightOffset))
        }
        return max(2.0, min(14.0, metrics.recommendedTopMargin + topMarginOffset))
    }

    /// Top Y offset for Peek & Expanded cards — strictly BELOW the macOS 45pt Menu Bar
    /// so original MacBook menu bar labels, native Dynamic Island, and status icons stay 100% readable!
    public var expandedTopOffset: CGFloat {
        max(metrics.menuBarHeight, 45.0) + 4.0
    }

    var hasProcessingAgent: Bool {
        aiAgents.activeSessions.contains { $0.runPhase == .working }
    }

    public var hasUrgentRightActivity: Bool {
        !aiAgents.pendingApprovals.isEmpty
            || widgets.isPomodoroRunning
            || !aiAgents.activeSessions.isEmpty
            || (calendar.nextMeeting.map { $0.minutesUntil <= meetingAlertLeadMinutes } ?? false)
    }

    public var showSecondaryLeftCompanion: Bool {
        guard let meeting = calendar.nextMeeting, meeting.minutesUntil <= meetingAlertLeadMinutes else { return false }
        return !aiAgents.pendingApprovals.isEmpty
            || widgets.isPomodoroRunning
            || !aiAgents.activeSessions.isEmpty
    }

    public var rightCompanionWidth: CGFloat {
        switch wingCompactness {
        case .yieldedMicro: return 38.0
        case .compactIcons: return 52.0
        case .expandedWings:
            if !aiAgents.pendingApprovals.isEmpty { return 84 }
            if widgets.isPomodoroRunning { return 86 }
            if !aiAgents.activeSessions.isEmpty { return 92 }
            if let meeting = calendar.nextMeeting, meeting.minutesUntil <= meetingAlertLeadMinutes { return 84 }
            return 84
        }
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
                    let lang = self.resolvedLanguage
                    self.presentToast(IslandToast(
                        title: approved ? L10n.agentsApprovalApproved(lang) : L10n.agentsApprovalDenied(lang),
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

        systemActivity.onActivityChanged = { [weak self] in
            guard let self else { return }
            withAnimation(.spring(response: 0.36, dampingFraction: 0.82)) {
                self.objectWillChangeTrigger()
            }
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

    private func objectWillChangeTrigger() {
        // Explicit touch of observation-tracked state to kick SwiftUI spring layouts on CoreAudio changes
        let current = isInteractingWithNativeIsland
        isInteractingWithNativeIsland = current
    }

    public func triggerHaptic(_ pattern: NSHapticFeedbackManager.FeedbackPattern = .generic) {
        guard hapticsEnabled else { return }
        NSHapticFeedbackManager.defaultPerformer.perform(pattern, performanceTime: .now)
    }

    var launcherSearchService: LauncherSearchService {
        let language = resolvedLanguage
        if let service = launcherServices[language] { return service }
        let tabs = IslandTab.allCases.map { tab in
            LauncherSearchResult(command: .tab(tab), title: tab.localizedTitle(in: language), iconName: tab.iconName,
                                 keywords: [tab.rawValue, tab.localizedTitle(in: .en), tab.localizedTitle(in: .zhHans)])
        }
        let settings = LauncherSearchResult(command: .settings, title: L10n.menuSettings(language), iconName: "gearshape",
                                            keywords: ["preferences", "settings", "设置", "設定"])
        let service = LauncherSearchService(commands: [settings] + tabs)
        launcherServices[language] = service
        return service
    }

    func runLauncherCommand(_ command: LauncherCommand) {
        switch command {
        case .tab(let tab): expand(to: tab, pinned: true)
        case .settings: openSettingsFromDock()
        case .agentWorkbench:
            collapse()
            AgentObservabilityWindowController.shared.show(appState: self)
        }
    }

    public func toggleLauncher() {
        if isLauncherPresented {
            dismissLauncher()
            return
        }
        presentLauncher(in: .all)
    }

    func openDesktopAgent() {
        guard !isLauncherPresented else { return }
        presentLauncher(in: .desktopAgent)
    }

    private func presentLauncher(in scope: LauncherSearchScope) {
        launcherInitialScope = scope
        launcherReturnsToWorkspace = expansionMode == .expanded
        isFileDragHovering = false
        isCustomizingDock = false
        isPointerHoveringDockZone = false
        hoveredDockSlotIndex = nil
        hoverParallaxOffset = .zero
        withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
            if !launcherReturnsToWorkspace {
                isPinnedByTouchOrClick = true
                triggerHaptic(.generic)
                expansionMode = .expanded
            }
            isLauncherPresented = true
        }
        updateCameraLifecycle()
    }

    public func dismissLauncher() {
        guard isLauncherPresented else { return }
        if launcherReturnsToWorkspace {
            withAnimation(.spring(response: 0.34, dampingFraction: 0.84)) {
                endLauncherPresentation()
            }
            updateCameraLifecycle()
        } else {
            collapse()
        }
    }

    private func endLauncherPresentation() {
        isLauncherPresented = false
        launcherAIResponseLayout = nil
        isLauncherAgentProcessing = false
        launcherReturnsToWorkspace = false
        isLauncherReadingLocalContext = false
    }

    public func expand(to tab: IslandTab? = nil, pinned: Bool = true) {
        let wasExpanded = expansionMode == .expanded
        if let tab {
            endLauncherPresentation()
            selectedTab = tab
        }
        isPinnedByTouchOrClick = pinned
        lastExpansionAnchorSide = hoveredCompactWing ?? lastExpansionAnchorSide
        hoveredCompactWing = nil
        isPointerHoveringPullSensor = false
        dragStretchOffset = .zero
        if !wasExpanded {
            triggerHaptic(.generic)
        }
        withAnimation(.spring(response: 0.38, dampingFraction: 0.80, blendDuration: 0.14)) {
            expansionMode = .expanded
        }
        updateCameraLifecycle()
    }

    public func preferredTabForHover(wing: CompactWingSide?) -> IslandTab {
        switch wing {
        case .left:
            if let meeting = calendar.nextMeeting, meeting.minutesUntil <= meetingAlertLeadMinutes {
                return .calendar
            } else if !trayAndClipboard.currentPocketItems.isEmpty {
                return .tray
            } else if nowPlaying.hasActiveTrack {
                return .lyrics
            } else {
                return selectedTab
            }
        case .right:
            if !aiAgents.pendingApprovals.isEmpty || !aiAgents.activeSessions.isEmpty {
                return .agents
            } else if widgets.isPomodoroRunning {
                return .finch
            } else {
                return selectedTab
            }
        case nil:
            if !aiAgents.pendingApprovals.isEmpty {
                return .agents
            }
            return selectedTab
        }
    }

    public func resolvedPeekContent(for wing: CompactWingSide? = nil) -> PeekContentKind {
        switch wing {
        case .left:
            if let meeting = calendar.nextMeeting, meeting.minutesUntil <= meetingAlertLeadMinutes {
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
            } else if let meeting = calendar.nextMeeting, meeting.minutesUntil <= meetingAlertLeadMinutes {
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
        lastExpansionAnchorSide = hoveredCompactWing ?? lastExpansionAnchorSide
        dragStretchOffset = .zero
        triggerHaptic(.alignment)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.80, blendDuration: 0.12)) {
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
            if let meeting = calendar.nextMeeting, meeting.minutesUntil <= meetingAlertLeadMinutes {
                expand(to: .calendar, pinned: true)
            } else if !trayAndClipboard.currentPocketItems.isEmpty {
                expand(to: .tray, pinned: true)
            } else if nowPlaying.hasActiveTrack {
                expand(to: .lyrics, pinned: true)
            } else if !calendar.hasFullAccess {
                expand(to: .calendar, pinned: true)
            } else {
                expand(to: .finch, pinned: true)
            }
        case .right:
            if !aiAgents.pendingApprovals.isEmpty || !aiAgents.activeSessions.isEmpty {
                expand(to: .agents, pinned: true)
            } else if widgets.isPomodoroRunning {
                expand(to: .finch, pinned: true)
            } else if compactStyle != .mergedWings, let meeting = calendar.nextMeeting, meeting.minutesUntil <= meetingAlertLeadMinutes {
                expand(to: .calendar, pinned: true)
            } else {
                expand(to: .finch, pinned: true)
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
            expand(to: .finch, pinned: true)
        }
    }

    public func collapse(clearPin: Bool = true) {
        if clearPin {
            isPinnedByTouchOrClick = false
            isLockedOpen = false
        }
        hoveredCompactWing = nil
        isPointerHoveringPullSensor = false
        hoverParallaxOffset = .zero
        showWidgetEditor = false
        isCustomizingDock = false
        hoveredDockSlotIndex = nil
        isPointerHoveringDockZone = false
        draggingDockTab = nil
        draggingDockVisualOffsetX = 0
        dragStretchOffset = .zero
        withAnimation(.spring(response: 0.34, dampingFraction: 0.84, blendDuration: 0.12)) {
            expansionMode = .compact
            endLauncherPresentation()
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
        let wasShowingLauncher = isLauncherPresented
        guard selectedTab != tab || wasShowingLauncher else { return }
        endLauncherPresentation()
        triggerHaptic(.alignment)
        withAnimation(.spring(response: 0.36, dampingFraction: 0.84)) {
            selectedTab = tab
        }
        updateCameraLifecycle()
    }

    public var orderedCustomizeDockTabs: [IslandTab] {
        dockTabs + IslandTab.allCases.filter { !dockTabs.contains($0) }
    }

    public var effectiveNavigableTabs: [IslandTab] {
        var tabs = dockTabs
        if showMirrorInDock && !tabs.contains(.mirror) {
            tabs.append(.mirror)
        }
        return tabs
    }

    public func toggleDockTab(_ tab: IslandTab) {
        if let idx = dockTabs.firstIndex(of: tab) {
            guard dockTabs.count > 1 else { return }
            dockTabs.remove(at: idx)
            if selectedTab == tab && !(tab == .mirror && showMirrorInDock) {
                selectedTab = dockTabs[0]
                updateCameraLifecycle()
            }
        } else {
            dockTabs.append(tab)
        }
        triggerHaptic(.alignment)
    }

    public func moveDockTab(_ tab: IslandTab, direction: Int) {
        guard let idx = dockTabs.firstIndex(of: tab) else { return }
        let target = idx + direction
        guard target >= 0 && target < dockTabs.count else { return }
        dockTabs.swapAt(idx, target)
        triggerHaptic(.alignment)
    }

    public func moveDockTab(from sourceIndex: Int, to targetIndex: Int) {
        guard dockTabs.indices.contains(sourceIndex) else { return }
        let clampedTarget = min(max(0, targetIndex), dockTabs.count - 1)
        guard sourceIndex != clampedTarget else { return }
        let tab = dockTabs.remove(at: sourceIndex)
        dockTabs.insert(tab, at: clampedTarget)
        triggerHaptic(.alignment)
    }

    public func resetDockToDefault() {
        dockTabs = Self.defaultDockTabs
        showMirrorInDock = true
        showSettingsInDock = true
        dockMagnificationEnabled = true
        dockScale = 1.0
        dockAutoHideEnabled = false
        if !effectiveNavigableTabs.contains(selectedTab) {
            selectedTab = .finch
            updateCameraLifecycle()
        }
        triggerHaptic(.generic)
    }

    public func openSettingsFromDock(selecting tab: SettingsTab? = nil) {
        if let tab {
            selectedSettingsTab = tab
        }
        triggerHaptic(.generic)
        collapse(clearPin: true)
        onOpenSettings?()
    }

    public func cycleTab(delta: Int) {
        let tabs = effectiveNavigableTabs
        guard !tabs.isEmpty else { return }
        guard let idx = tabs.firstIndex(of: selectedTab) else {
            selectTab(tabs[0])
            return
        }
        let nextIdx = (idx + delta + tabs.count) % tabs.count
        selectTab(tabs[nextIdx])
    }

    public func updateCameraLifecycle() {
        if expansionMode == .expanded && selectedTab == .mirror && !isLauncherPresented {
            mirror.start()
        } else {
            mirror.stop()
        }
        if !(expansionMode == .expanded && selectedTab == .prompter && !isLauncherPresented) {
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

    public func toggleWidget(_ widget: FinchWidgetID) {
        if let idx = enabledWidgets.firstIndex(of: widget) {
            if enabledWidgets.count > 1 {
                enabledWidgets.remove(at: idx)
            }
        } else {
            enabledWidgets.append(widget)
        }
    }

    public func moveWidget(_ widget: FinchWidgetID, direction: Int) {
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
        let w = effectiveClearanceWidth
        let top = effectiveTopMargin
        return CGRect(
            x: (canvasSize.width - w) / 2.0,
            y: max(0, top - 2.0),
            width: w,
            height: 38.0
        )
    }

    public func isCanvasPointInNativeIsland(_ topDownPoint: CGPoint, in canvasSize: CGSize = AppState.canvasSize) -> Bool {
        nativeIslandExclusionRect(in: canvasSize).contains(topDownPoint)
    }

    public func isCanvasPointInHoverKeepAliveZone(_ topDownPoint: CGPoint, in canvasSize: CGSize = AppState.canvasSize) -> Bool {
        // Always yield Apple's native Dynamic Island band so macOS system hover/click takes priority.
        if isCanvasPointInNativeIsland(topDownPoint, in: canvasSize) {
            return false
        }

        if expansionMode == .compact && !isFileDragHovering {
            return compactHitRects(in: canvasSize).contains { $0.insetBy(dx: -8, dy: -6).contains(topDownPoint) }
        }

        if compactHitRects(in: canvasSize).contains(where: { $0.insetBy(dx: -10, dy: -6).contains(topDownPoint) }) {
            return true
        }

        let card = currentIslandCanvasFrame(in: canvasSize)
        if card.insetBy(dx: -14, dy: -12).contains(topDownPoint) {
            return true
        }

        if let dock = floatingDockCanvasFrame(in: canvasSize),
           dock.insetBy(dx: -14, dy: -14).contains(topDownPoint) {
            return true
        }

        if let palette = dockCustomizationCanvasFrame(in: canvasSize),
           palette.insetBy(dx: -16, dy: -14).contains(topDownPoint) {
            return true
        }

        // Seamless hover bridge corridor strictly below the menu bar connecting top wings to the expanded card
        let bridge = CGRect(
            x: card.minX - 8,
            y: 39.0,
            width: card.width + 16,
            height: max(12.0, card.minY - 37.0)
        )
        return bridge.contains(topDownPoint)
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
        let centerMaxX = (canvasSize.width + effectiveClearanceWidth) / 2.0
        return CGRect(
            x: centerMaxX + 8.0,
            y: effectiveTopMargin,
            width: rightCompanionWidth,
            height: 36.0
        )
    }

    public func companionLeftFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect? {
        guard compactStyle == .companionPill else { return nil }
        let centerMinX = (canvasSize.width - effectiveClearanceWidth) / 2.0
        let leftWidth = leftCompanionWidth
        return CGRect(
            x: centerMinX - 8.0 - leftWidth,
            y: effectiveTopMargin,
            width: leftWidth,
            height: 36.0
        )
    }

    public func mergedCompactFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        let totalWidth = effectiveClearanceWidth + mergedSingleWingWidth * 2.0
        return CGRect(
            x: (canvasSize.width - totalWidth) / 2.0,
            y: effectiveTopMargin,
            width: totalWidth,
            height: 36.0
        )
    }

    public func mergedLeftWingFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        let merged = mergedCompactFrame(in: canvasSize)
        let wingWidth = mergedSingleWingWidth
        return CGRect(x: merged.minX, y: merged.minY, width: wingWidth, height: 36.0)
    }

    public func mergedRightWingFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect {
        let merged = mergedCompactFrame(in: canvasSize)
        let wingWidth = mergedSingleWingWidth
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
                return CGSize(width: effectiveClearanceWidth + max(leftCompanionWidth, rightCompanionWidth) * 2.0 + 24.0, height: 36)
            case .mergedWings:
                return CGSize(width: effectiveClearanceWidth + mergedSingleWingWidth * 2.0, height: 36)
            case .stealth:
                return CGSize(width: effectiveClearanceWidth + 100, height: 36)
            }
        case .peek:
            if case .agentApproval = activePeekContent {
                return CGSize(width: 504, height: 132)
            }
            return CGSize(width: 484, height: 112)
        case .expanded:
            if isLauncherPresented { return launcherAIResponseLayout?.size ?? CGSize(width: 600, height: 350) }
            switch selectedTab {
            case .finch:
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

    public func computedFloatingDockSize() -> CGSize {
        if dockAutoHideEnabled && !isPointerHoveringDockZone && !isCustomizingDock {
            return CGSize(width: 140.0, height: 22.0)
        }
        let scale = dockScale
        let lang = resolvedLanguage
        var tabsWidth: CGFloat = 0.0
        for tab in dockTabs {
            if tab == selectedTab {
                let titleLen = CGFloat(tab.localizedTitle(in: lang).count)
                tabsWidth += min(116.0, max(68.0, 38.0 + titleLen * 9.0)) * scale
            } else {
                tabsWidth += 30.0 * scale
            }
        }
        tabsWidth += CGFloat(max(0, dockTabs.count - 1)) * 4.0 * scale

        tabsWidth += 34.0 * scale // Search button and its spacing.
        let dividerWidth = 17.0 * scale
        let mirrorVisible = showMirrorInDock && !dockTabs.contains(.mirror)
        let rightCount = 1 + (mirrorVisible ? 1 : 0) + (showSettingsInDock ? 1 : 0)
        let rightWidth = CGFloat(rightCount) * 30.0 * scale + CGFloat(max(0, rightCount - 1)) * 4.0 * scale

        let outerPadding = 20.0 * scale
        let rawWidth = tabsWidth + dividerWidth + rightWidth + outerPadding + 14.0
        let width = min(740.0, max(180.0, rawWidth))
        return CGSize(width: width, height: 42.0 * scale)
    }

    public func floatingDockCanvasFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect? {
        guard expansionMode == .expanded, !isLauncherPresented else { return nil }
        let main = currentIslandCanvasFrame(in: canvasSize)
        let size = computedFloatingDockSize()
        return CGRect(
            x: (canvasSize.width - size.width) / 2.0,
            y: main.maxY + 10.0,
            width: size.width,
            height: size.height
        )
    }

    public func dockCustomizationCanvasFrame(in canvasSize: CGSize = AppState.canvasSize) -> CGRect? {
        guard expansionMode == .expanded, isCustomizingDock, let dock = floatingDockCanvasFrame(in: canvasSize) else {
            return nil
        }
        let width: CGFloat = 520.0
        let height: CGFloat = 104.0
        return CGRect(
            x: (canvasSize.width - width) / 2.0,
            y: dock.maxY + 8.0,
            width: width,
            height: height
        )
    }

    public func compactHitRects(in canvasSize: CGSize = AppState.canvasSize) -> [CGRect] {
        var rects: [CGRect]
        switch compactStyle {
        case .companionPill:
            rects = [companionRightFrame(in: canvasSize)]
            if let left = companionLeftFrame(in: canvasSize) {
                rects.insert(left, at: 0)
            }
        case .mergedWings:
            rects = [mergedLeftWingFrame(in: canvasSize), mergedRightWingFrame(in: canvasSize)]
        case .stealth:
            let centerMinX = (canvasSize.width - effectiveClearanceWidth) / 2.0
            let centerMaxX = (canvasSize.width + effectiveClearanceWidth) / 2.0
            rects = [
                CGRect(
                    x: centerMinX - 6.0 - 42.0,
                    y: effectiveTopMargin,
                    width: 42.0,
                    height: 36.0
                ),
                CGRect(
                    x: centerMaxX + 6.0,
                    y: effectiveTopMargin,
                    width: 42.0,
                    height: 36.0
                )
            ]
        }
        // Only add the center pull-down sensor when using a virtual island (no native Dynamic Island beneath it)
        if isUsingVirtualIsland {
            rects.append(pullDownSensorRect(in: canvasSize))
        }
        return rects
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
            if let palette = dockCustomizationCanvasFrame(in: canvasSize) {
                rects.append(palette)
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
