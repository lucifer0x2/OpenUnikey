import AppKit
import InputMethodKit
import VietCore

// `OpenUnikeyIM --install` registers and enables the bundle it runs from
// (scripts/build-input-method.sh calls it after copying the bundle).
if CommandLine.arguments.contains("--install") {
    exit(InputSourceInstaller.install(bundleURL: Bundle.main.bundleURL) ? 0 : 1)
}

let connectionName = Bundle.main.object(forInfoDictionaryKey: "InputMethodConnectionName") as? String
guard let connectionName,
      let server = IMKServer(name: connectionName, bundleIdentifier: Bundle.main.bundleIdentifier)
else {
    fatalError("OpenUnikeyIM: cannot start the input method server")
}

ImSettings.startAtLaunch()
// InputController handles clicks and caret movement in the focused client.
// A second, asynchronous global click reset can split the first word typed.
withExtendedLifetime(server) {
    NSApplication.shared.run()
}
