// Leaves and disables OpenUnikey's input source, so macOS stops offering an
// input method whose bundle is about to be deleted. A standalone script
// (scripts/build-input-method.sh --uninstall runs it), so it works whatever
// version of the input method is installed.
import Carbon

let bundleID = "io.github.openunikey.inputmethod.OpenUnikey"

func bundleID(of source: TISInputSource) -> String? {
    guard let raw = TISGetInputSourceProperty(source, kTISPropertyBundleID) else { return nil }
    return Unmanaged<CFString>.fromOpaque(raw).takeUnretainedValue() as String
}

if let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
   bundleID(of: current) == bundleID,
   let layout = TISCopyCurrentASCIICapableKeyboardLayoutInputSource()?.takeRetainedValue() {
    TISSelectInputSource(layout) // usually ABC
}
let filter = [kTISPropertyBundleID as String: bundleID] as CFDictionary
let sources = TISCreateInputSourceList(filter, true)?.takeRetainedValue() as? [TISInputSource] ?? []
let failed = sources.filter { TISDisableInputSource($0) != noErr }.count
print("Disabled \(sources.count - failed) of \(sources.count) input source(s).")
exit(failed == 0 ? 0 : 1)
