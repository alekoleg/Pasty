import AppKit

/// Сочетание клавиш: виртуальный код клавиши и модификаторы.
public struct HotKeyCombo: Codable, Equatable, Sendable {
    public struct Modifiers: OptionSet, Codable, Hashable, Sendable {
        public let rawValue: UInt
        public init(rawValue: UInt) { self.rawValue = rawValue }

        public static let command = Modifiers(rawValue: 1 << 0)
        public static let shift = Modifiers(rawValue: 1 << 1)
        public static let option = Modifiers(rawValue: 1 << 2)
        public static let control = Modifiers(rawValue: 1 << 3)

        public init(eventFlags: NSEvent.ModifierFlags) {
            var m: Modifiers = []
            if eventFlags.contains(.command) { m.insert(.command) }
            if eventFlags.contains(.shift) { m.insert(.shift) }
            if eventFlags.contains(.option) { m.insert(.option) }
            if eventFlags.contains(.control) { m.insert(.control) }
            self = m
        }
    }

    public var keyCode: UInt32
    public var modifiers: Modifiers

    public init(keyCode: UInt32, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    public static let defaultPanel = HotKeyCombo(keyCode: 9, modifiers: [.command, .shift])
    public static let defaultStack = HotKeyCombo(keyCode: 8, modifiers: [.command, .shift])

    public var displayString: String {
        var s = ""
        if modifiers.contains(.control) { s += "⌃" }
        if modifiers.contains(.option) { s += "⌥" }
        if modifiers.contains(.shift) { s += "⇧" }
        if modifiers.contains(.command) { s += "⌘" }
        return s + (Self.keyNames[keyCode] ?? "#\(keyCode)")
    }

    /// Модификаторы в формате Carbon (cmdKey, shiftKey, optionKey, controlKey).
    public var carbonModifiers: UInt32 {
        var m: UInt32 = 0
        if modifiers.contains(.command) { m |= 256 }
        if modifiers.contains(.shift) { m |= 512 }
        if modifiers.contains(.option) { m |= 2048 }
        if modifiers.contains(.control) { m |= 4096 }
        return m
    }

    /// Названия клавиш по виртуальным кодам раскладки ANSI.
    static let keyNames: [UInt32: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B",
        12: "Q", 13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4",
        22: "6", 23: "5", 24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O",
        32: "U", 33: "[", 34: "I", 35: "P", 36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";",
        42: "\\", 43: ",", 44: "/", 45: "N", 46: "M", 47: ".", 48: "⇥", 49: "Пробел", 50: "`",
        51: "⌫", 53: "⎋", 96: "F5", 97: "F6", 98: "F7", 99: "F3", 100: "F8", 101: "F9", 103: "F11",
        109: "F10", 111: "F12", 118: "F4", 120: "F2", 122: "F1", 123: "←", 124: "→", 125: "↓", 126: "↑",
    ]
}

extension HotKeyCombo {
    /// Почему сочетание нельзя назначить. nil — можно.
    public func validationError(other: HotKeyCombo) -> String? {
        guard !modifiers.intersection([.command, .option, .control]).isEmpty else { return "Добавьте ⌘, ⌥ или ⌃" }
        guard self != other else { return "Это сочетание уже занято" }
        return nil
    }
}

extension HotKeyCombo {
    /// Символ для keyEquivalent пункта меню. Пустая строка — клавиши нет в таблице.
    public var keyEquivalent: String {
        if keyCode == 49 { return " " }
        guard let name = Self.keyNames[keyCode], name.count == 1 else { return "" }
        return name.lowercased()
    }

    public var eventFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if modifiers.contains(.command) { flags.insert(.command) }
        if modifiers.contains(.shift) { flags.insert(.shift) }
        if modifiers.contains(.option) { flags.insert(.option) }
        if modifiers.contains(.control) { flags.insert(.control) }
        return flags
    }
}
