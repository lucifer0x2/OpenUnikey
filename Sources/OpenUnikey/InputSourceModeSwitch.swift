import AppKit
import OpenUnikeyShared
import VietCore

/// InputMethodKit flow (build option OPENUNIKEY_IMK): V/E is the selected
/// macOS input source. OpenUnikey's input method types Vietnamese; the taps
/// stand down while it is selected (the input method sees the switch key
/// itself) and otherwise only watch for the switch key to select it again.
@MainActor
final class InputSourceModeSwitch: ModeSwitch {
    private let inputSource = InputSourceObserver()

    let switchTarget = "nguồn nhập"
    var isVietnamese: Bool { inputSource.isInputMethodSelected }

    func start(onChange: @escaping @MainActor () -> Void) {
        vk_set_vietnamese(false) // the taps never type in this flow
        SwitchBridge.install { [weak self] in self?.toggle() }
        inputSource.start { [weak self] in
            self?.standDownIfSelected()
            onChange()
        }
        standDownIfSelected()
    }

    /// The input source change comes back through InputSourceObserver.
    func toggle() {
        if !InputSources.toggle() { NSSound.beep() } // input method not installed
    }

    private func standDownIfSelected() {
        vk_set_input_method_active(inputSource.isInputMethodSelected)
    }
}

/// Routes the core's C switch callback (event tap thread) to the main actor.
@MainActor
private enum SwitchBridge {
    fileprivate static var handler: (() -> Void)?

    static func install(_ handler: @escaping () -> Void) {
        self.handler = handler
        vk_set_switch_callback(switchKeyOnTapThread, nil)
    }
}

/// Called by the core on the event tap thread. It must stay nonisolated: a
/// closure written inside the @MainActor SwitchBridge inherits main-actor
/// isolation, and Swift 6 traps when it runs on another thread.
private func switchKeyOnTapThread(_ context: UnsafeMutableRawPointer?) {
    DispatchQueue.main.async {
        MainActor.assumeIsolated { SwitchBridge.handler?() }
    }
}
