import Foundation

/// Какое нажатие перехват стопки считает вставкой.
public enum PasteKeystroke {
    /// ⌘V (с ⇧ или ⌥ тоже) в другом приложении. Сочетания самого Pasty и ⌘V в его окнах не считаются.
    public static func counts(keyCode: Int64, modifiers: HotKeyCombo.Modifiers,
                              hotKeys: [HotKeyCombo], pastyWindowIsKey: Bool) -> Bool {
        guard keyCode == 9, modifiers.contains(.command), !modifiers.contains(.control) else { return false }
        guard !pastyWindowIsKey else { return false }
        return !hotKeys.contains(HotKeyCombo(keyCode: 9, modifiers: modifiers))
    }
}
