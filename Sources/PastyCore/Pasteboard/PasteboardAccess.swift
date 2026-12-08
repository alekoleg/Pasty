import AppKit

/// Доступ к буферу обмена. Позволяет подставить поддельный буфер в тестах.
public protocol PasteboardAccess: Sendable {
    var changeCount: Int { get }
    var types: Set<String> { get }
    /// Читает все данные. Для записи с iPhone может блокироваться, пока macOS тянет данные с телефона.
    func snapshot() throws -> PasteboardSnapshot
}

/// Системный буфер обмена.
public struct SystemPasteboard: PasteboardAccess, @unchecked Sendable {
    public let pasteboard: NSPasteboard

    public init(pasteboard: NSPasteboard = .general) {
        self.pasteboard = pasteboard
    }

    public var changeCount: Int { pasteboard.changeCount }

    public var types: Set<String> {
        Set(pasteboard.types?.map(\.rawValue) ?? [])
    }

    public func snapshot() throws -> PasteboardSnapshot {
        let declared = types
        let items: [[String: Data]] = (pasteboard.pasteboardItems ?? []).map { item in
            var dict: [String: Data] = [:]
            for type in item.types where !PasteboardTypes.markerTypes.contains(type.rawValue) {
                if let data = item.data(forType: type) { dict[type.rawValue] = data }
            }
            return dict
        }
        return PasteboardSnapshot(items: items, extraTypes: declared)
    }
}
