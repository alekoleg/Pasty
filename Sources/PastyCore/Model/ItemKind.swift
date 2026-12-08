import Foundation

/// Тип записи истории.
public enum ItemKind: String, Codable, CaseIterable, Sendable {
    case text, richText, link, image, file, color, placeholder

    public var title: String {
        switch self {
        case .text: "Текст"
        case .richText: "Текст"
        case .link: "Ссылки"
        case .image: "Картинки"
        case .file: "Файлы"
        case .color: "Цвета"
        case .placeholder: "Пропущено"
        }
    }
}

/// Откуда пришла копия.
public enum ItemSource: String, Codable, Sendable {
    case mac, iphone
}

/// Почему вместо копии сохранена заглушка.
public enum PlaceholderReason: Codable, Equatable, Sendable {
    case remoteTimeout
    case tooLarge(bytes: Int)

    public var message: String {
        switch self {
        case .remoteTimeout:
            return "Не удалось получить с iPhone"
        case .tooLarge(let bytes):
            let mb = Int((Double(bytes) / 1_048_576).rounded())
            return "Слишком большой: \(mb) МБ"
        }
    }
}

/// Одно представление копии: тип UTI и данные.
public struct StoredRepresentation: Equatable, Sendable {
    public var itemIndex: Int
    public var uti: String
    public var data: Data

    public init(itemIndex: Int, uti: String, data: Data) {
        self.itemIndex = itemIndex
        self.uti = uti
        self.data = data
    }
}
