import AppKit
import ApplicationServices
import PastyCore

enum PasteOutcome {
    case pasted, copiedOnly, nothing
}

/// Кладёт запись в буфер и, если есть Универсальный доступ, нажимает ⌘V в активном приложении.
final class PasteService {
    let store: HistoryStore

    init(store: HistoryStore) {
        self.store = store
    }

    var isTrusted: Bool { AXIsProcessTrusted() }

    func promptForAccess() {
        let options = ["AXTrustedCheckOptionPrompt": true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    @discardableResult
    func copy(_ item: ClipItem, plainText: Bool = false) -> Bool {
        guard let id = item.id, let reps = try? store.representations(for: id), !reps.isEmpty else { return false }
        PasteboardWriter.write(reps, plainTextOnly: plainText, to: .general)
        return true
    }

    func paste(_ item: ClipItem, plainText: Bool) -> PasteOutcome {
        guard copy(item, plainText: plainText) else { return .nothing }
        guard isTrusted else { return .copiedOnly }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.06) {
            Self.sendCommandV()
        }
        return .pasted
    }

    static func sendCommandV() {
        let source = CGEventSource(stateID: .combinedSessionState)
        let down = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: true)
        let up = CGEvent(keyboardEventSource: source, virtualKey: 9, keyDown: false)
        down?.flags = .maskCommand
        up?.flags = .maskCommand
        down?.post(tap: .cghidEventTap)
        up?.post(tap: .cghidEventTap)
    }
}
