import Foundation
import OpenUnikeyShared
import VietCore

/// Event tap flow (the default): V/E is the app's own setting, and the
/// keyboard tap types Vietnamese while it is V.
@MainActor
final class TapModeSwitch: ModeSwitch {
    private let prefs: Preferences
    private let inputSource = InputSourceObserver()
    private var onChange: @MainActor () -> Void = {}

    let switchTarget = "V/E"
    var isVietnamese: Bool { prefs.vietnamese }

    init(prefs: Preferences) {
        self.prefs = prefs
    }

    func start(onChange: @escaping @MainActor () -> Void) {
        self.onChange = onChange
        vk_set_vietnamese(prefs.vietnamese)
        ModeBridge.install { [weak self] vietnamese in self?.switchedByHotkey(vietnamese) }
        // An input method left over from an IMK build would rewrite the same
        // word as the tap, so its input source never stays selected here.
        inputSource.start { [weak self] in self?.leaveInputMethod() }
        leaveInputMethod()
    }

    func toggle() {
        prefs.vietnamese.toggle()
        vk_set_vietnamese(prefs.vietnamese)
        onChange()
    }

    /// The tap has already flipped the core.
    private func switchedByHotkey(_ vietnamese: Bool) {
        prefs.vietnamese = vietnamese
        onChange()
    }

    private func leaveInputMethod() {
        if inputSource.isInputMethodSelected { InputSources.selectEnglish() }
    }
}

/// Routes the core's C mode callback (event tap thread) to the main actor.
@MainActor
private enum ModeBridge {
    fileprivate static var handler: ((Bool) -> Void)?

    static func install(_ handler: @escaping (Bool) -> Void) {
        self.handler = handler
        vk_set_mode_callback(modeChangedOnTapThread, nil)
    }
}

/// Called by the core on the event tap thread. It must stay nonisolated: a
/// closure written inside the @MainActor ModeBridge inherits main-actor
/// isolation, and Swift 6 traps when it runs on another thread.
private func modeChangedOnTapThread(_ vietnamese: Bool, _ context: UnsafeMutableRawPointer?) {
    DispatchQueue.main.async {
        MainActor.assumeIsolated { ModeBridge.handler?(vietnamese) }
    }
}
