import AppKit
import VietCore

/// Wires the settings, the menu bar item and the core event tap together.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, MenuActions {
    private let prefs = Preferences()
    private lazy var tapSupervisor = TapSupervisor(
        wantsMouseTap: { [prefs] in prefs.mouseSwitchesSpaces },
        onChange: { [weak self] in self?.statusItem?.refresh() }
    )
    private let frontmost = FrontmostAppObserver()
    private lazy var mode = ModeSwitches.make(prefs: prefs)
    private var statusItem: StatusItemController?

    func applicationDidFinishLaunching(_ notification: Notification) {
        KeyLogSwitch.applyAtLaunch()
        prefs.applyToCore()
        mode.start { [weak self] in self?.statusItem?.refresh() }

        statusItem = StatusItemController(
            prefs: prefs,
            mode: mode,
            makeMenu: { [unowned self] in
                MenuBuilder(prefs: prefs, mode: mode,
                            accessibilityGranted: tapSupervisor.isTrusted,
                            launchAtLogin: LoginItem.isEnabled, actions: self).build()
            },
            onToggle: { [unowned self] in toggleVietnamese() }
        )

        frontmost.start { [unowned self] in
            KeyLogSwitch.noteActiveApp(frontmost.currentBundleID)
            updateAutocompleteFix()
            vk_reset()
        }
        updateAutocompleteFix()

        tapSupervisor.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        tapSupervisor.stop()
        KeyLogSwitch.stop() // writes what is still in memory
    }

    // MARK: MenuActions

    func toggleVietnamese() {
        mode.toggle()
    }

    func preferencesChanged() {
        prefs.applyToCore()
        updateAutocompleteFix()
        tapSupervisor.reconcile() // the mouse tap follows its setting
        statusItem?.refresh()
    }

    func toggleLaunchAtLogin() {
        do {
            try LoginItem.setEnabled(!LoginItem.isEnabled)
        } catch {
            NSApp.activate(ignoringOtherApps: true)
            NSAlert(error: error).runModal()
        }
    }

    func openAccessibilitySettings() {
        tapSupervisor.openSettings()
    }

    func showAbout() {
        let credits = NSAttributedString(
            string: "Bộ gõ tiếng Việt cho macOS, dùng ukengine (x-unikey) của Phạm Kim Long.\n"
                + "Cách gửi phím tham khảo OpenKey. Giấy phép GNU GPL phiên bản 2 trở lên."
        )
        NSApp.activate(ignoringOtherApps: true)
        NSApp.orderFrontStandardAboutPanel(options: [.credits: credits])
    }

    // MARK: Private

    private func updateAutocompleteFix() {
        vk_set_autocomplete_fix(prefs.browserFix ? frontmost.autocompleteFix : VK_AUTOCOMPLETE_NONE)
    }
}
