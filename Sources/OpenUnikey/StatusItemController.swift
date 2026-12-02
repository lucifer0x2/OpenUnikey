import AppKit

/// Owns the V/E item in the menu bar. Left click switches V/E (like UniKey's
/// tray icon) when enabled; right click or Control-click opens the menu.
@MainActor
final class StatusItemController: NSObject {
    private let statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let prefs: Preferences
    private let mode: ModeSwitch
    private let makeMenu: () -> NSMenu
    private let onToggle: () -> Void

    init(prefs: Preferences, mode: ModeSwitch,
         makeMenu: @escaping () -> NSMenu, onToggle: @escaping () -> Void) {
        self.prefs = prefs
        self.mode = mode
        self.makeMenu = makeMenu
        self.onToggle = onToggle
        super.init()
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(clicked)
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        refresh()
    }

    func refresh() {
        guard let button = statusItem.button else { return }
        let vietnamese = mode.isVietnamese
        button.image = StatusIcon.image(vietnamese: vietnamese)
        let language = vietnamese ? "Tiếng Việt (\(prefs.inputMethod.title))" : "English"
        button.toolTip = "OpenUnikey: \(language). \(prefs.switchKey.symbol) để chuyển \(mode.switchTarget)."
    }

    @objc private func clicked() {
        let event = NSApp.currentEvent
        let wantsMenu = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        if prefs.clickToToggle && !wantsMenu {
            onToggle()
        } else {
            showMenu()
        }
    }

    private func showMenu() {
        statusItem.menu = makeMenu()
        statusItem.button?.performClick(nil)
        statusItem.menu = nil // keep left click free for toggling
    }
}
