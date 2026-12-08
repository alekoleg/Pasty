import AppKit
import PastyCore
import SwiftUI

/// Кнопка записи сочетания: клик, затем нажатие сочетания. Esc отменяет.
struct HotKeyRecorder: View {
    @Binding var combo: HotKeyCombo
    let other: HotKeyCombo
    /// Пока идёт запись, глобальные сочетания выключены, иначе они перехватят нажатие.
    let onRecordingChange: (Bool) -> Void

    @State private var isRecording = false
    @State private var error: String?
    @State private var monitor: Any?

    var body: some View {
        VStack(alignment: .trailing, spacing: 3) {
            Button {
                isRecording ? stop() : start()
            } label: {
                Text(isRecording ? "Нажмите сочетание…" : combo.displayString)
                    .frame(minWidth: 130)
            }
            if let error {
                Text(error).font(.system(size: 11)).foregroundStyle(.red)
            }
        }
        .onDisappear(perform: stop)
    }

    private func start() {
        error = nil
        isRecording = true
        onRecordingChange(true)
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            nonisolated(unsafe) let e = event
            MainActor.assumeIsolated { handle(e) }
            return nil
        }
    }

    private func handle(_ event: NSEvent) {
        if event.keyCode == 53 { stop(); return }
        let candidate = HotKeyCombo(keyCode: UInt32(event.keyCode),
                                    modifiers: .init(eventFlags: event.modifierFlags))
        if let problem = candidate.validationError(other: other) {
            error = problem
            NSSound.beep()
            return
        }
        combo = candidate
        stop()
    }

    private func stop() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
        if isRecording {
            isRecording = false
            onRecordingChange(false)
        }
    }
}
