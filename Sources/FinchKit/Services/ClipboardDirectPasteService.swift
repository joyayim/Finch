import AppKit
import ApplicationServices
import CoreGraphics
import Foundation
import Observation

@MainActor
@Observable
public final class ClipboardDirectPasteService {
    public static let shared = ClipboardDirectPasteService()

    public enum PasteOutcome: Equatable, Sendable {
        case pasted(appName: String?)
        case copiedNeedsAccessibility
        case copiedNoTargetApp
    }

    public private(set) var lastExternalAppPID: pid_t?
    public var showAccessibilityHint: Bool = false

    @ObservationIgnored private var workspaceObserver: NSObjectProtocol?

    public var isAccessibilityTrusted: Bool {
        AXIsProcessTrusted()
    }

    public init() {
        let myPID = ProcessInfo.processInfo.processIdentifier
        if let front = NSWorkspace.shared.frontmostApplication,
           front.processIdentifier != myPID,
           !front.isTerminated {
            self.lastExternalAppPID = front.processIdentifier
        }

        self.workspaceObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] notification in
            let pid = (notification.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication)?.processIdentifier
            guard let pid, pid != ProcessInfo.processInfo.processIdentifier else { return }
            Task { @MainActor [weak self] in
                self?.lastExternalAppPID = pid
            }
        }
    }

    public func refreshTrustState() {
        if AXIsProcessTrusted() {
            showAccessibilityHint = false
        }
    }

    public func promptForAccessibilityPermission() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        let trusted = AXIsProcessTrustedWithOptions(options)
        if trusted {
            showAccessibilityHint = false
            return
        }
        if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
            NSWorkspace.shared.open(url)
        }
    }

    public func pasteIntoPreviousApp(preparePanelForFocusReturn: () -> Void) async -> PasteOutcome {
        guard AXIsProcessTrusted() else {
            showAccessibilityHint = true
            return .copiedNeedsAccessibility
        }
        showAccessibilityHint = false

        let myPID = ProcessInfo.processInfo.processIdentifier
        let targetApp: NSRunningApplication
        let needsAppSwitch: Bool

        if let front = NSWorkspace.shared.frontmostApplication,
           front.processIdentifier != myPID,
           !front.isTerminated {
            targetApp = front
            needsAppSwitch = false
        } else if let pid = lastExternalAppPID,
                  let prev = NSRunningApplication(processIdentifier: pid),
                  !prev.isTerminated {
            targetApp = prev
            needsAppSwitch = true
        } else {
            return .copiedNoTargetApp
        }

        preparePanelForFocusReturn()
        NSApp.yieldActivation(to: targetApp)
        _ = targetApp.activate()

        try? await Task.sleep(for: .milliseconds(needsAppSwitch ? 70 : 35))

        guard let source = CGEventSource(stateID: .combinedSessionState),
              let keyDown = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: true),
              let keyUp = CGEvent(keyboardEventSource: source, virtualKey: 0x09, keyDown: false) else {
            return .copiedNeedsAccessibility
        }
        keyDown.flags = .maskCommand
        keyUp.flags = .maskCommand
        keyDown.post(tap: .cghidEventTap)
        keyUp.post(tap: .cghidEventTap)

        return .pasted(appName: targetApp.localizedName)
    }
}
