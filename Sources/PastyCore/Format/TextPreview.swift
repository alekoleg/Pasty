import Foundation

/// Сколько текста показывать в предпросмотре и сколько мерить для его высоты.
/// Вставка всегда берёт запись целиком, обрезка касается только показа.
public enum TextPreview {
    public static let displayLimit = 200_000
    public static let measureLimit = 10_000
    public static let notice = "\n\n… Показаны первые 200 000 символов. Вставится весь текст."

    public static func display(_ text: String) -> String {
        guard text.utf8.count > displayLimit else { return text }
        let end = text.index(text.startIndex, offsetBy: displayLimit, limitedBy: text.endIndex) ?? text.endIndex
        guard end < text.endIndex else { return text }
        return String(text[..<end]) + notice
    }

    public static func display(_ text: NSAttributedString) -> NSAttributedString {
        guard text.length > displayLimit else { return text }
        // Граница символа: эмодзи и составные буквы не рвутся пополам.
        let end = (text.string as NSString).rangeOfComposedCharacterSequence(at: displayLimit).location
        let cut = NSMutableAttributedString(attributedString: text.attributedSubstring(from: NSRange(location: 0, length: end)))
        let attributes = cut.attributes(at: max(cut.length - 1, 0), effectiveRange: nil)
        cut.append(NSAttributedString(string: notice, attributes: attributes))
        return cut
    }

    /// Начало текста, по которому считается высота окна.
    public static func measurable(_ text: NSAttributedString) -> NSAttributedString {
        guard text.length > measureLimit else { return text }
        return text.attributedSubstring(from: NSRange(location: 0, length: measureLimit))
    }
}
