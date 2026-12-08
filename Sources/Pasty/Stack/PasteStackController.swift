import AppKit
import PastyCore

/// Режим стопки: панель справа сверху, перехват ⌘V, сдвиг очереди после каждой вставки.
final class PasteStackController {
    let session = PasteStackSession()
    private let store: HistoryStore
    private let pasteService: PasteService
    private let toast: ToastPresenter
    private let panel = StackPanel()
    private var tap: CFMachPort?
    private var tapSource: CFRunLoopSource?

    var isActive: Bool { session.isActive }
    var onChange: () -> Void = {}
    /// Сочетания Pasty: их ⌘V не считается вставкой.
    var hotKeys: () -> [HotKeyCombo] = { [] }

    init(store: HistoryStore, pasteService: PasteService, toast: ToastPresenter) {
        self.store = store
        self.pasteService = pasteService
        self.toast = toast
        session.writeHead = { [weak self] id in self?.write(id) }
        session.changeCount = { NSPasteboard.general.changeCount }
        session.isOwnContent = {
            NSPasteboard.general.types?.contains(NSPasteboard.PasteboardType(PasteboardTypes.pastyMarker)) ?? false
        }
        session.onFinish = { [weak self] in
            self?.tearDown()
            self?.toast.show("Стопка вставлена", symbol: "checkmark.circle.fill")
        }
        panel.setGlassContent(StackView(session: session, store: store) { [weak self] in self?.stop() },
                              cornerRadius: 20)
    }

    func toggle() {
        isActive ? stop() : start()
    }

    func start() {
        guard !isActive else { return }
        guard pasteService.isTrusted else {
            toast.show("Для стопки нужен Универсальный доступ", symbol: "hand.raised.fill")
            pasteService.promptForAccess()
            return
        }
        guard installTap() else {
            toast.show("Не удалось включить стопку", symbol: "exclamationmark.triangle.fill")
            return
        }
        session.start()
        showPanel()
        onChange()
    }

    func stop() {
        session.stop()
        tearDown()
    }

    /// «Добавить в стопку» из панели истории: включает режим, если он выключен.
    func add(_ id: Int64) {
        if !isActive { start() }
        session.add(id)
    }

    func handle(_ event: MonitorEvent) {
        session.handle(event)
    }

    private func tearDown() {
        removeTap()
        panel.orderOut(nil)
        onChange()
    }

    private func write(_ id: Int64) {
        guard let item = try? store.item(id: id) else { return }
        pasteService.copy(item)
    }

    private func showPanel() {
        let vf = screenWithMouse().visibleFrame
        let size = StackPanel.size
        panel.setFrame(NSRect(x: vf.maxX - size.width - 12, y: vf.maxY - size.height - 12,
                              width: size.width, height: size.height), display: true)
        panel.orderFrontRegardless()
    }

    /// Отладка: режим стопки без перехвата клавиш (DevScript).
    func debugStartWithoutTap() {
        session.start()
        showPanel()
    }

    var debugWindow: NSWindow { panel }

    // MARK: Перехват ⌘V

    fileprivate func commandVPressed(modifiers: HotKeyCombo.Modifiers) {
        guard PasteKeystroke.counts(keyCode: 9, modifiers: modifiers, hotKeys: hotKeys(),
                                    pastyWindowIsKey: NSApp.keyWindow != nil) else { return }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) { [weak self] in
            self?.session.didPaste()
        }
    }

    fileprivate func reenableTap() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
    }

    private func installTap() -> Bool {
        let mask = CGEventMask(1 << CGEventType.keyDown.rawValue)
        guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap,
                                          options: .defaultTap, eventsOfInterest: mask,
                                          callback: stackTapCallback,
                                          userInfo: Unmanaged.passUnretained(self).toOpaque()) else {
            return false
        }
        let source = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, tap, 0)
        CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        CGEvent.tapEnable(tap: tap, enable: true)
        self.tap = tap
        tapSource = source
        return true
    }

    private func removeTap() {
        if let tap { CGEvent.tapEnable(tap: tap, enable: false) }
        if let tapSource { CFRunLoopRemoveSource(CFRunLoopGetMain(), tapSource, .commonModes) }
        if let tap { CFMachPortInvalidate(tap) }
        tap = nil
        tapSource = nil
    }
}

/// Колбэк перехвата: событие всегда уходит дальше без изменений.
private nonisolated func stackTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent,
                                          refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    guard let refcon else { return Unmanaged.passUnretained(event) }
    let isTimeout = type == .tapDisabledByTimeout || type == .tapDisabledByUserInput
    let isCommandV = type == .keyDown
        && event.getIntegerValueField(.keyboardEventKeycode) == 9
        && event.flags.contains(.maskCommand)
    if isTimeout || isCommandV {
        var modifiers: HotKeyCombo.Modifiers = [.command]
        if event.flags.contains(.maskShift) { modifiers.insert(.shift) }
        if event.flags.contains(.maskAlternate) { modifiers.insert(.option) }
        if event.flags.contains(.maskControl) { modifiers.insert(.control) }
        nonisolated(unsafe) let pointer = refcon
        MainActor.assumeIsolated {
            let controller = Unmanaged<PasteStackController>.fromOpaque(pointer).takeUnretainedValue()
            if isTimeout { controller.reenableTap() } else { controller.commandVPressed(modifiers: modifiers) }
        }
    }
    return Unmanaged.passUnretained(event)
}
