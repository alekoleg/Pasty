import Foundation
import GRDB

/// Источник копии на Mac: приложение.
public struct SourceApp: Equatable, Sendable {
    public var bundleID: String
    public var name: String

    public init(bundleID: String, name: String) {
        self.bundleID = bundleID
        self.name = name
    }
}

/// Запись истории (таблица `item`).
public struct ClipItem: Codable, FetchableRecord, MutablePersistableRecord, Identifiable, Equatable, Sendable {
    public static let databaseTableName = "item"

    public var id: Int64?
    public var createdAt: Date
    public var lastCopiedAt: Date
    public var copyCount: Int
    public var kind: ItemKind
    public var source: ItemSource
    public var appBundleID: String?
    public var appName: String?
    public var title: String?
    public var previewText: String
    public var searchText: String
    public var ocrText: String?
    public var linkURL: String?
    public var linkTitle: String?
    public var linkHost: String?
    public var linkIconPath: String?
    public var colorHex: String?
    public var contentHash: String
    public var byteSize: Int
    public var isEdited: Bool
    public var thumbnailPath: String?
    public var imageWidth: Int?
    public var imageHeight: Int?
    public var fileCount: Int
    public var placeholder: PlaceholderReason?

    public mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }

    public enum Columns {
        static let id = Column("id")
        static let lastCopiedAt = Column("lastCopiedAt")
        static let contentHash = Column("contentHash")
        static let kind = Column("kind")
        static let source = Column("source")
        static let appBundleID = Column("appBundleID")
    }
}

/// Представление записи (таблица `representation`): данные в базе или путь к файлу.
struct RepresentationRecord: Codable, FetchableRecord, MutablePersistableRecord, Sendable {
    static let databaseTableName = "representation"

    var id: Int64?
    var itemID: Int64
    var itemIndex: Int
    var uti: String
    var inlineData: Data?
    var blobPath: String?
    var size: Int

    mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}
