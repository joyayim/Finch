import AppKit
import Observation
import SwiftUI

struct AgentWorkbenchFocus: Equatable {
    let id = UUID()
    let traceID: UUID
    let observationID: UUID
}

@MainActor
@Observable
final class AgentWorkbenchNavigation {
    var focus: AgentWorkbenchFocus?
}

@MainActor
final class AgentObservabilityWindowController {
    static let shared = AgentObservabilityWindowController()

    private static let preferredSize = NSSize(width: 780, height: 590)
    private static let minimumSize = NSSize(width: 680, height: 510)
    private let navigation = AgentWorkbenchNavigation()
    private var window: NSWindow?

    func show(appState: AppState, focus: AgentWorkbenchFocus? = nil) {
        if let focus { navigation.focus = focus }
        let isFirstPresentation = window == nil
        let window = window ?? makeWindow(appState: appState)
        window.title = AgentObservabilityCopy.workbenchTitle(appState.resolvedLanguage)
        if window.isMiniaturized {
            window.deminiaturize(nil)
        } else if !window.isVisible {
            positionForPresentation(window, center: isFirstPresentation)
        }
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }

    private func makeWindow(appState: AppState) -> NSWindow {
        let window = NSWindow(
            contentRect: NSRect(origin: .zero, size: Self.preferredSize),
            styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .visible
        window.toolbarStyle = .preference
        window.isMovableByWindowBackground = true
        window.isReleasedWhenClosed = false
        let host = NSHostingController(rootView: AgentObservabilityView(appState: appState, navigation: navigation))
        // Keep the window frame independent of the current SwiftUI page's ideal size.
        host.sizingOptions = []
        window.contentViewController = host
        self.window = window
        return window
    }

    private func positionForPresentation(_ window: NSWindow, center: Bool) {
        let pointer = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? window.screen ?? NSScreen.main
        guard let screen else { return }
        let available = screen.visibleFrame.insetBy(dx: 12, dy: 12)
        let availableContent = window.contentRect(forFrameRect: available).size
        window.contentMinSize = NSSize(
            width: min(Self.minimumSize.width, availableContent.width),
            height: min(Self.minimumSize.height, availableContent.height)
        )

        var frame = window.frame
        if center {
            frame.size = window.frameRect(forContentRect: NSRect(origin: .zero, size: Self.preferredSize)).size
        }
        frame.size.width = min(frame.width, available.width)
        frame.size.height = min(frame.height, available.height)
        if center || !available.intersects(window.frame) {
            frame.origin.x = available.midX - frame.width / 2
            frame.origin.y = available.midY - frame.height / 2
        }
        frame.origin.x = max(available.minX, min(frame.minX, available.maxX - frame.width))
        frame.origin.y = max(available.minY, min(frame.minY, available.maxY - frame.height))
        window.setFrame(frame, display: false)
    }
}
