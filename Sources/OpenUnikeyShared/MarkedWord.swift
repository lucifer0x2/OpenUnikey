// Native IMK preedit for clients that cannot replace text already delivered.
import CoreGraphics
import Foundation
import VietCore

public final class MarkedWord {
    private var units: [UInt16] = []
    public var isActive: Bool { !units.isEmpty }

    public init() {}

    /// nil leaves the key for the ordinary hotkey/document path. Otherwise
    /// the result is IMK's consumed flag (Return and Tab still act natively).
    public func handle(_ key: CGEvent, ascii: UInt8?, mark: (String) -> Void,
                       commit: (String) -> Void) -> Bool? {
        let code = key.getIntegerValueField(.keyboardEventKeycode)
        guard key.flags.intersection([.maskCommand, .maskControl, .maskAlternate]).isEmpty else {
            finish(commit)
            return nil
        }
        let backspace = code == 51
        let wordEnd = code == 36 || code == 48 || code == 76
        let wordKey: Bool
        switch ascii ?? 0 {
        case 65...90, 97...122, 48...57, 91, 93, 123, 125: wordKey = true
        default: wordKey = false
        }
        guard isActive || wordKey else { return nil }
        guard ascii != nil || backspace || wordEnd else {
            finish(commit)
            return nil
        }
        if !isActive { vk_im_reset() }
        let rewritten = vk_im_handle_event_with_replacer(key, { backs, chars, count, context in
            guard let context, let chars else { return false }
            let word = Unmanaged<MarkedWord>.fromOpaque(context).takeUnretainedValue()
            guard backs >= 0, backs <= word.units.count, count >= 0 else { return false }
            word.units.removeLast(Int(backs))
            word.units.append(contentsOf: UnsafeBufferPointer(start: chars, count: Int(count)))
            return true
        }, Unmanaged.passUnretained(self).toOpaque())

        if !rewritten, !wordEnd {
            if backspace { units.removeLast() }
            else if let ascii { units.append(UInt16(ascii)) }
        }
        if units.isEmpty {
            // Delete the last marked character without deleting shell input.
            vk_im_reset()
            commit("")
        } else if wordEnd || (!wordKey && !backspace) {
            finish(commit)
        } else {
            mark(String(decoding: units, as: UTF16.self))
        }
        return !wordEnd
    }

    public func finish(_ commit: (String) -> Void) {
        guard isActive else { return }
        let text = String(decoding: units, as: UTF16.self)
        units.removeAll(keepingCapacity: true)
        vk_im_reset()
        commit(text)
    }
}
