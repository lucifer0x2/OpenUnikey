/// Owns V/E: where the state lives, how it is flipped and how the core is set
/// up for it. One per typing flow; the build option picks which (see make).
@MainActor
protocol ModeSwitch: AnyObject {
    var isVietnamese: Bool { get }
    /// What the switch key flips, for the menu and tooltip wording.
    var switchTarget: String { get }
    /// Sets the core up for this flow, before the taps start. `onChange` runs
    /// on every V/E change.
    func start(onChange: @escaping @MainActor () -> Void)
    func toggle()
}

@MainActor
enum ModeSwitches {
    /// The event tap types unless the package was built with OPENUNIKEY_IMK=1
    /// (scripts/build-app.sh --imk), which hands typing to the input method.
    static func make(prefs: Preferences) -> ModeSwitch {
        #if OPENUNIKEY_IMK
        InputSourceModeSwitch()
        #else
        TapModeSwitch(prefs: prefs)
        #endif
    }
}
