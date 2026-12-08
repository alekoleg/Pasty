import AppKit
import PastyCore
import SwiftUI

/// Окно правки текста записи (⌘E).
final class EditPanel: FloatingPanel {}

final class EditController {
    private let panel = EditPanel(level: .popUpMenu)
    var window: NSWindow { panel }
    var isOpen: Bool { panel.isVisible }

    func show(text: String, above shelf: NSRect, on screen: NSScreen,
              save: @escaping (String) -> Void, cancel: @escaping () -> Void) {
        let vf = screen.visibleFrame
        let width: CGFloat = min(620, vf.width - 24)
        let height: CGFloat = max(220, min(380, vf.height * 0.7 - shelf.height - 20))
        let frame = NSRect(x: vf.midX - width / 2, y: shelf.maxY + 10, width: width, height: height)
        panel.setGlassContent(EditSheet(initial: text, save: save, cancel: cancel), cornerRadius: 22)
        panel.setFrame(frame, display: true)
        panel.makeKeyAndOrderFront(nil)
    }

    func close() {
        panel.orderOut(nil)
        panel.contentView = nil
    }
}

struct EditSheet: View {
    let initial: String
    let save: (String) -> Void
    let cancel: () -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Изменить запись")
                .font(.system(size: 13, weight: .semibold))
            TextEditor(text: $text)
                .font(.system(size: 13))
                .scrollContentBackground(.hidden)
                .padding(6)
                .background(.background.opacity(0.6), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .focused($focused)
            HStack {
                Text("⌘↩ сохранить, Esc отменить")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Отмена", action: cancel)
                    .keyboardShortcut(.cancelAction)
                Button("Сохранить") { save(text) }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(16)
        .onAppear {
            text = initial
            DispatchQueue.main.async { focused = true }
        }
    }
}
