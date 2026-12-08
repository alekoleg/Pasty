import AppKit
import SwiftUI

/// Поле поиска панели. Получив фокус, ставит курсор в конец и ничего не выделяет:
/// буква, набранная на ленте карточек, остаётся в строке, а следующая встаёт за ней.
struct SearchField: NSViewRepresentable {
    @Binding var text: String
    var isFocused: Bool
    var onFocusChange: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> CaretTextField {
        let field = CaretTextField()
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.placeholderString = "Поиск"
        field.font = .systemFont(ofSize: 13)
        field.lineBreakMode = .byTruncatingTail
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.delegate = context.coordinator
        let coordinator = context.coordinator
        field.onBecomeFirstResponder = { [weak coordinator] in coordinator?.focusChanged(true) }
        return field
    }

    func updateNSView(_ field: CaretTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text {
            field.stringValue = text
            field.moveCaretToEnd()
        }
        let wantsFocus = isFocused
        guard wantsFocus != field.isEditing else { return }
        // Фокус меняем после обновления SwiftUI: смена first responder сама пишет в модель.
        DispatchQueue.main.async { [weak field] in
            guard let field, let window = field.window, wantsFocus != field.isEditing else { return }
            window.makeFirstResponder(wantsFocus ? field : nil)
        }
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: SearchField

        init(_ parent: SearchField) {
            self.parent = parent
        }

        func controlTextDidChange(_ note: Notification) {
            guard let field = note.object as? NSTextField, parent.text != field.stringValue else { return }
            parent.text = field.stringValue
        }

        func controlTextDidEndEditing(_ note: Notification) {
            focusChanged(false)
        }

        func focusChanged(_ focused: Bool) {
            guard parent.isFocused != focused else { return }
            parent.onFocusChange(focused)
        }
    }
}

/// NSTextField, который при фокусе не выделяет весь текст.
final class CaretTextField: NSTextField {
    var onBecomeFirstResponder: () -> Void = {}

    var isEditing: Bool { currentEditor() != nil }

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        moveCaretToEnd()
        onBecomeFirstResponder()
        return true
    }

    func moveCaretToEnd() {
        guard let editor = currentEditor() else { return }
        editor.selectedRange = NSRange(location: (stringValue as NSString).length, length: 0)
    }
}
