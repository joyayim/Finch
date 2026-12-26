import AppKit
import SwiftUI

@MainActor
public final class SettingsWindowController: NSWindowController {
    public static let defaultWidth: CGFloat = 684

    public let appState: AppState
    private let hostingController: NSHostingController<SettingsView>

    public init(appState: AppState) {
        self.appState = appState
        let initialTab = appState.selectedSettingsTab
        let initialSize = NSSize(width: Self.defaultWidth, height: initialTab.preferredWindowHeight)

        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: initialSize),
            styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.title = initialTab.windowTitle(in: appState.resolvedLanguage)
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        window.toolbarStyle = .preference
        window.contentMinSize = NSSize(width: Self.defaultWidth, height: 420)
        window.contentMaxSize = NSSize(width: Self.defaultWidth, height: 1000)

        let placeholder = SettingsView(appState: appState)
        self.hostingController = NSHostingController(rootView: placeholder)
        super.init(window: window)

        let view = SettingsView(appState: appState) { [weak self] tab in
            self?.animateToTab(tab, animated: true)
        }
        hostingController.rootView = view
        window.contentViewController = hostingController
        window.setContentSize(Self.clampedSize(for: initialTab, on: window.screen ?? NSScreen.main))
        window.center()
    }

    @available(*, unavailable)
    public required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public func show(selecting tab: SettingsTab? = nil) {
        if let tab {
            appState.selectedSettingsTab = tab
        }
        refreshTitle()
        animateToTab(appState.selectedSettingsTab, animated: false)
        showWindow(nil)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    public func refreshTitle() {
        window?.title = appState.selectedSettingsTab.windowTitle(in: appState.resolvedLanguage)
    }

    public func animateToTab(_ tab: SettingsTab, animated: Bool = true) {
        guard let window else { return }
        window.title = tab.windowTitle(in: appState.resolvedLanguage)

        let targetContentSize = Self.clampedSize(for: tab, on: window.screen ?? NSScreen.main)
        let targetFrameSize = window.frameRect(forContentRect: NSRect(origin: .zero, size: targetContentSize)).size
        var frame = window.frame
        let topY = frame.maxY
        frame.size = targetFrameSize
        frame.origin.y = topY - targetFrameSize.height

        if let visible = (window.screen ?? NSScreen.main)?.visibleFrame {
            if frame.minY < visible.minY {
                frame.origin.y = visible.minY
            }
            if frame.maxY > visible.maxY {
                frame.origin.y = visible.maxY - frame.size.height
            }
        }

        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.22
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                window.animator().setFrame(frame, display: true)
            }
        } else {
            window.setFrame(frame, display: true)
        }
    }

    private static func clampedSize(for tab: SettingsTab, on screen: NSScreen?) -> NSSize {
        let maxHeight = (screen?.visibleFrame.height ?? 900) - 48
        let targetHeight = min(tab.preferredWindowHeight, max(420, maxHeight))
        return NSSize(width: defaultWidth, height: targetHeight)
    }
}
