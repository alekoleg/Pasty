import AppKit
import PastyCore

/// Отладочный сценарий из PASTY_DEBUG_STEPS для ручных проверок без клавиатуры.
/// Команды через «;»: show, key:<код>[:cmd|shift|cmdshift], type:<текст>, wait:<сек>, newboard,
/// snap:<shelf|preview|editor|stack>:<путь>, drop:<номер карточки>:<номер подборки>,
/// stack (режим стопки без перехвата), stackadd:<id>, stackpaste, state (строка поиска и фокус в лог),
/// width:<pt> (ширина панели для скриншота).
enum DevScript {
    /// Дополнительные команды от AppDelegate: settings, onboarding, pause, resume.
    static var extraCommands: [String: () -> Void] = [:]

    static func run(_ script: String, shelf: ShelfPanelController, stack: PasteStackController) {
        var delay = 0.6
        for raw in script.split(separator: ";") {
            let parts = raw.split(separator: ":", maxSplits: 1).map(String.init)
            let command = parts[0]
            let argument = parts.count > 1 ? parts[1] : ""
            if command == "wait" {
                delay += Double(argument) ?? 0.5
                continue
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                perform(command, argument, shelf: shelf, stack: stack)
            }
            delay += 0.4
        }
    }

    private static func perform(_ command: String, _ argument: String, shelf: ShelfPanelController,
                                stack: PasteStackController) {
        NSLog("DevScript: %@ %@ (key window: %@, selected: %d, preview: %d)", command, argument,
              String(describing: NSApp.keyWindow.map { type(of: $0) }), shelf.model.selectedIndex,
              shelf.isPreviewOpen() ? 1 : 0)
        switch command {
        case "show":
            shelf.show()
        case "newboard":
            shelf.newPinboard()
        case "stack":
            stack.debugStartWithoutTap()
        case "stackadd":
            if let id = Int64(argument) { stack.add(id) }
        case "stackpaste":
            stack.session.didPaste()
        case "key":
            let parts = argument.split(separator: ":").map(String.init)
            guard let code = UInt16(parts[0]) else { return }
            var flags: NSEvent.ModifierFlags = []
            if parts.count > 1 {
                if parts[1].contains("cmd") { flags.insert(.command) }
                if parts[1].contains("shift") { flags.insert(.shift) }
            }
            postKey(code, flags: flags, shelf: shelf)
        case "type":
            NSApp.keyWindow?.firstResponder?.insertText(argument)
        case "state":
            NSLog("DevScript state: search=«%@» focus=%@ responder=%@", shelf.model.searchText,
                  String(describing: shelf.model.focus),
                  String(describing: shelf.debugWindow("shelf").map { $0.firstResponder.map { type(of: $0) } }))
        case "snap":
            let parts = argument.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2, let window = parts[0] == "stack" ? stack.debugWindow : shelf.debugWindow(parts[0])
            else { return }
            NSLog("DevScript snap frame %@: %@", parts[0], NSStringFromRect(window.frame))
            snapshot(window, to: URL(fileURLWithPath: parts[1]))
        case "width":
            // Сузить панель для скриншота: левый нижний угол на месте.
            if let width = Double(argument), let window = shelf.debugWindow("shelf") {
                var frame = window.frame
                frame.size.width = width
                window.setFrame(frame, display: true)
            }
        case "drop":
            let parts = argument.split(separator: ":").compactMap { Int($0) }
            guard parts.count == 2 else { return }
            shelf.debugDrop(itemIndex: parts[0], pinboardIndex: parts[1])
        case "snapwin":
            let parts = argument.split(separator: ":", maxSplits: 1).map(String.init)
            guard parts.count == 2,
                  let window = NSApp.windows.first(where: { $0.isVisible && $0.title.contains(parts[0]) }) else {
                NSLog("DevScript: окна %@", NSApp.windows.map { "\($0.title)|\($0.isVisible)" }.joined(separator: ", "))
                return
            }
            snapshot(window, to: URL(fileURLWithPath: parts[1]))
        case "tab":
            // Переключить вкладку TabView в ключевом окне: щелчок по сегменту недоступен, поэтому ищем NSTabView.
            if let index = Int(argument), let tabView = findTabView(in: NSApp.keyWindow?.contentView) {
                tabView.selectTabViewItem(at: index)
            }
        default:
            if let extra = extraCommands[command] {
                extra()
            } else {
                NSLog("DevScript: неизвестная команда %@", command)
            }
        }
    }

    private static func findTabView(in view: NSView?) -> NSTabView? {
        guard let view else { return nil }
        if let tab = view as? NSTabView { return tab }
        for sub in view.subviews { if let found = findTabView(in: sub) { return found } }
        return nil
    }

    private static let characters: [UInt16: String] = [49: " ", 36: "\r", 53: "\u{1b}", 14: "e", 15: "r", 8: "c", 6: "z", 31: "o",
                                                                5: "g", 34: "i", 17: "t", 51: "\u{7f}"]

    private static func postKey(_ code: UInt16, flags: NSEvent.ModifierFlags, shelf: ShelfPanelController) {
        let chars = characters[code] ?? ""
        let windowNumber = NSApp.keyWindow?.windowNumber ?? 0
        for type in [NSEvent.EventType.keyDown, .keyUp] {
            if let event = NSEvent.keyEvent(with: type, location: .zero, modifierFlags: flags,
                                            timestamp: ProcessInfo.processInfo.systemUptime,
                                            windowNumber: windowNumber, context: nil, characters: chars,
                                            charactersIgnoringModifiers: chars, isARepeat: false, keyCode: code) {
                // Локальный монитор не видит синтетические события, поэтому сначала KeyRouter, потом окно.
                if type == .keyDown, shelf.debugRoute(event) { continue }
                NSApp.sendEvent(event)
            }
        }
    }

    /// Снимок своего окна. Своё окно приложение снимает без разрешения на запись экрана.
    static func snapshot(_ window: NSWindow, to url: URL) {
        typealias CreateImage = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard window.isVisible,
              let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return }
        let create = unsafeBitCast(sym, to: CreateImage.self)
        // .optionIncludingWindow = 8, .boundsIgnoreFraming = 1
        guard let image = create(.null, 8, UInt32(window.windowNumber), 1)?.takeRetainedValue() else { return }
        try? NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])?.write(to: url)
    }
}
