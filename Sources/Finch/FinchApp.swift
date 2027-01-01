import AppKit
import FinchKit
import SwiftUI

@main
@MainActor
final class FinchAppDelegate: NSObject, NSApplicationDelegate {
    private var appState: AppState!
    private var panelController: IslandPanelController!
    private var statusItem: NSStatusItem?
    private var settingsWindowController: SettingsWindowController?

    static func main() {
        let app = NSApplication.shared
        let delegate = FinchAppDelegate()
        app.delegate = delegate
        app.run()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        FinchEditMenu.install()

        let state = AppState(startServices: true)
        self.appState = state

        state.onOpenSettings = { [weak self] in
            self?.openSettingsWindow()
        }
        state.onQuitApp = {
            NSApp.terminate(nil)
        }
        state.onLanguageChanged = { [weak self] in
            self?.rebuildStatusItemMenu()
            self?.settingsWindowController?.refreshTitle()
        }
        state.onMenuBarVisibilityChanged = { [weak self] in
            guard let self else { return }
            self.statusItem?.isVisible = self.appState.showMenuBarIcon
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
        item.isVisible = appState.showMenuBarIcon
        self.statusItem = item
        rebuildStatusItemMenu()
    }

    private func rebuildStatusItemMenu() {
        guard let item = statusItem else { return }
        let lang = appState.resolvedLanguage
        let menu = NSMenu()

        let launcherItem = menu.addItem(
            withTitle: L10n.launcherTitle(lang),
            action: #selector(toggleLauncher),
            keyEquivalent: panelController.isLauncherHotKeyRegistered ? " " : ""
        )
        launcherItem.target = self
        launcherItem.keyEquivalentModifierMask = [.command, .shift]

        menu.addItem(withTitle: L10n.menuToggleIsland(lang), action: #selector(toggleIsland), keyEquivalent: "i").target = self
        menu.addItem(.separator())

        let themeMenu = NSMenu()
        for theme in MaterialTheme.allCases {
            let entry = NSMenuItem(title: theme.localizedTitle(in: lang), action: #selector(selectTheme(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = theme.rawValue
            entry.state = (appState.materialTheme == theme) ? .on : .off
            themeMenu.addItem(entry)
        }
        let themeItem = NSMenuItem(title: L10n.menuMaterialTheme(lang), action: nil, keyEquivalent: "")
        themeItem.submenu = themeMenu
        menu.addItem(themeItem)

        let langMenu = NSMenu()
        for option in AppLanguage.allCases {
            let entry = NSMenuItem(title: option.displayName(in: lang), action: #selector(selectLanguage(_:)), keyEquivalent: "")
            entry.target = self
            entry.representedObject = option.rawValue
            entry.state = (appState.appLanguage == option) ? .on : .off
            langMenu.addItem(entry)
        }
        let langItem = NSMenuItem(title: L10n.languageLabel(lang), action: nil, keyEquivalent: "")
        langItem.submenu = langMenu
        menu.addItem(langItem)

        let demoMenu = NSMenu()
        demoMenu.addItem(withTitle: L10n.menuDemoApproval(lang), action: #selector(demoApproval), keyEquivalent: "").target = self
        demoMenu.addItem(withTitle: L10n.menuDemoMeeting(lang), action: #selector(demoMeeting), keyEquivalent: "").target = self
        demoMenu.addItem(withTitle: L10n.menuDemoFile(lang), action: #selector(demoFileToast), keyEquivalent: "").target = self
        let demoItem = NSMenuItem(title: L10n.menuDemoActivities(lang), action: nil, keyEquivalent: "")
        demoItem.submenu = demoMenu
        menu.addItem(demoItem)

        menu.addItem(.separator())
        menu.addItem(withTitle: L10n.menuSettings(lang), action: #selector(openSettingsWindow), keyEquivalent: ",").target = self
        menu.addItem(withTitle: L10n.menuQuit(lang), action: #selector(quitApp), keyEquivalent: "q").target = self

        item.menu = menu
    }

    @objc private func toggleLauncher() {
        appState.toggleLauncher()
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

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        if let raw = sender.representedObject as? String,
           let language = AppLanguage(rawValue: raw) {
            appState.appLanguage = language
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
        if settingsWindowController == nil {
            settingsWindowController = SettingsWindowController(appState: appState)
        }
        settingsWindowController?.show()
    }

    @objc private func quitApp() {
        NSApp.terminate(nil)
    }
}
