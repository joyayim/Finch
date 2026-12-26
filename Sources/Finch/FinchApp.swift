import AppKit
import FinchKit
import SwiftUI

@main
@MainActor
final class FinchAppDelegate: NSObject, NSApplicationDelegate {
    private var appState: AppState!
    private var panelController: IslandPanelController!
    private var statusItem: NSStatusItem?
    private var settingsWindow: NSWindow?

    static func main() {
        let app = NSApplication.shared
        let delegate = FinchAppDelegate()
        app.delegate = delegate
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)

        let state = AppState(startServices: true)
        self.appState = state

        state.onOpenSettings = { [weak self] in
            self?.openSettingsWindow()
        }
        state.onQuitApp = {
            NSApp.terminate(nil)
        }

        let rootView = AnyView(DynamicIslandRootView(appState: state))
        let controller = IslandPanelController(appState: state, rootView: rootView)
        self.panelController = controller
        controller.show()

        setupStatusItem()
    }

    func applicationWillTerminate(_ notification: Notification) {
        panelController?.teardown()
        appState?.stopAllServices()
    }

    private func setupStatusItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "capsule.tophalf.filled", accessibilityDescription: "Finch")
            button.image?.isTemplate = true
        }
        let menu = NSMenu()
        menu.addItem(withTitle: "展开 / 收起灵动岛", action: #selector(toggleIsland), keyEquivalent: "i").target = self
        menu.addItem(.separator())

        let themeMenu = NSMenu()
        for theme in MaterialTheme.allCases {
            let entry = NSMenuItem(title: theme.rawValue, action: #selector(selectTheme(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = theme.rawValue
            themeMenu.addItem(entry)
        }
        let themeItem = NSMenuItem(title: "切换视觉材质", action: nil, keyEquivalent: "")
        themeItem.submenu = themeMenu
        menu.addItem(themeItem)

        let demoMenu = NSMenu()
        demoMenu.addItem(withTitle: "模拟 Claude Code 审批", action: #selector(demoApproval), keyEquivalent: "").target = self
        demoMenu.addItem(withTitle: "模拟会议入会提醒", action: #selector(demoMeeting), keyEquivalent: "").target = self
        demoMenu.addItem(withTitle: "模拟文件收纳提醒", action: #selector(demoFileToast), keyEquivalent: "").target = self
        let demoItem = NSMenuItem(title: "触发实时活动演示", action: nil, keyEquivalent: "")
        demoItem.submenu = demoMenu
        menu.addItem(demoItem)

        menu.addItem(.separator())
        menu.addItem(withTitle: "Finch 设置…", action: #selector(openSettingsWindow), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "退出 Finch", action: #selector(quitApp), keyEquivalent: "q").target = self

        item.menu = menu
        self.statusItem = item
    }

    @objc private func toggleIsland() {
        appState.toggleExpand()
    }

    @objc private func selectTheme(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let theme = MaterialTheme(rawValue: raw) {
            appState.materialTheme = theme
        }
    }

    @objc private func demoApproval() {
        appState.triggerDemoApproval()
    }

    @objc private func demoMeeting() {
        appState.triggerDemoMeetingPeek()
    }

    @objc private func demoFileToast() {
        appState.triggerDemoFileToast()
    }

    @objc private func openSettingsWindow() {
        if let window = settingsWindow {
            window.makeKeyAndOrderFront(nil)
            NSApp.activate(ignoringOtherApps: true)
            return
        }
        let hosting = NSHostingController(rootView: SettingsView(appState: appState))
        let window = NSWindow(contentViewController: hosting)
        window.title = "Finch 灵动岛设置"
        window.styleMask = [.titled, .closable, .miniaturizable]
        window.center()
        window.isReleasedWhenClosed = false
        window.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.settingsWindow = window
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
