import Carbon
import Foundation
import OpenUnikeyShared

/// Follows the selected macOS input source: whether it is OpenUnikey's input
/// method. What that means for typing is up to the ModeSwitch using it.
@MainActor
final class InputSourceObserver {
    private var token: NSObjectProtocol?
    private(set) var isInputMethodSelected = false

    /// Reads the current source, then calls `onChange` after each change.
    func start(onChange: @escaping @MainActor () -> Void) {
        update()
        token = DistributedNotificationCenter.default().addObserver(
            forName: NSNotification.Name(kTISNotifySelectedKeyboardInputSourceChanged as String),
            object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.update()
                onChange()
            }
        }
    }

    private func update() {
        isInputMethodSelected = InputSources.isVietnameseSelected
    }
}
