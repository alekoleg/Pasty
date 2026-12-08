import AppKit
import PastyCore

/// Клавиши панели истории (раздел 6.4 спецификации).
final class KeyRouter {
    private weak var controller: ShelfPanelController?
    private var monitor: Any?

    init(controller: ShelfPanelController) {
        self.controller = controller
    }

    func start() {
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            nonisolated(unsafe) let e = event
            let handled = MainActor.assumeIsolated { self?.handle(e) ?? false }
            return handled ? nil : event
        }
    }

    func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private static let digitKeys: [UInt16: Int] = [18: 1, 19: 2, 20: 3, 21: 4, 23: 5, 22: 6, 26: 7, 28: 8, 25: 9]

    func handle(_ event: NSEvent) -> Bool {
        guard let c = controller, c.isVisible else { return false }
        let m = c.model
        if c.isPreviewWindow(event.window) {
            // В окне предпросмотра работают выделение и ⌘C; пробел и Esc закрывают.
            if event.keyCode == 53 || (event.keyCode == 49 && event.modifierFlags.intersection(.deviceIndependentFlagsMask).isEmpty) {
                c.closePreview()
                return true
            }
            return false
        }
        guard event.window is ShelfPanel || event.window == nil else { return false }
        if m.renaming != nil {
            if event.keyCode == 53 { m.renaming = nil; return true }
            return false
        }
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let cmd = flags.contains(.command)
        let shift = flags.contains(.shift)
        let ctrl = flags.contains(.control)
        let inSearch = m.focus == .search

        switch event.keyCode {
        case 53: // Esc
            if c.isPreviewOpen() { c.togglePreview() } else { c.escape() }
            return true
        case 36, 76: // Return
            c.pasteSelected(plain: shift)
            return true
        case 123: // ←
            if cmd { m.previousTab(); return true }
            m.moveSelection(by: -1)
            c.selectionDidChange()
            return true
        case 124: // →
            if cmd { m.nextTab(); return true }
            m.moveSelection(by: 1)
            c.selectionDidChange()
            return true
        case 125: // ↓
            m.focus = .cards
            return true
        case 126: // ↑
            m.focus = .search
            return true
        case 48: // Tab
            m.focus = inSearch ? .cards : .search
            return true
        case 49 where !inSearch && !cmd: // Пробел
            c.togglePreview()
            return true
        case 51, 117: // Delete
            if inSearch { return false }
            m.deleteSelected()
            return true
        default:
            break
        }

        if cmd, let n = Self.digitKeys[event.keyCode] {
            c.quickPaste(n, plain: shift)
            return true
        }

        if cmd && !shift && !ctrl {
            switch event.keyCode {
            case 3: m.focus = .search; return true // F
            case 8: // C
                if inSearch { return false }
                c.copySelected()
                return true
            case 6: // Z
                if inSearch { return false }
                if !m.undo() { NSSound.beep() }
                return true
            case 43: c.openSettings(); return true // ,
            case 31: c.openSelected(); return true // O
            case 14: c.editSelected(); return true // E
            case 15: c.renameSelected(); return true // R
            case 13: c.hide(); return true // W
            default: return false
            }
        }

        // Пока поле поиска не стало first responder, буквы дописывает сам роутер, иначе их получает поле.
        if !c.isEditingSearch, !cmd, !ctrl, let chars = event.characters, !chars.isEmpty,
           chars.unicodeScalars.allSatisfy({ !CharacterSet.controlCharacters.contains($0) && $0.value < 0xF700 }) {
            m.focus = .search
            m.searchText += chars
            return true
        }
        return false
    }
}
