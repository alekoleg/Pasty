import Foundation
import GRDB

public enum SaveResult: Equatable, Sendable {
    case inserted(Int64)
    case bumped(Int64)

    public var id: Int64 {
        switch self {
        case .inserted(let id), .bumped(let id): id
        }
    }
}

/// История копий в SQLite. Все методы синхронные и потокобезопасные.
public final class HistoryStore: Sendable {
    /// Представления больше этого размера лежат файлами.
    public static let inlineLimit = 262_144

    let dbQueue: DatabaseQueue
    public let blobs: BlobStore
    let databaseURL: URL?

    public init(databaseURL: URL?, blobRoot: URL) throws {
        blobs = BlobStore(root: blobRoot)
        self.databaseURL = databaseURL
        if let databaseURL {
            try FileManager.default.createDirectory(at: databaseURL.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            dbQueue = try DatabaseQueue(path: databaseURL.path, configuration: AppDatabase.configuration)
        } else {
            dbQueue = try DatabaseQueue(configuration: AppDatabase.configuration)
        }
        try AppDatabase.migrator.migrate(dbQueue)
    }

    /// Хранилище в ~/Library/Application Support/Pasty.
    /// Папка данных. PASTY_DATA_DIR переопределяет её для ручных проверок.
    public static func dataRoot(environment: [String: String] = ProcessInfo.processInfo.environment) -> URL {
        if let custom = environment["PASTY_DATA_DIR"], !custom.isEmpty {
            return URL(fileURLWithPath: custom, isDirectory: true)
        }
        return FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Pasty", isDirectory: true)
    }

    public static func live() throws -> HistoryStore {
        let root = dataRoot()
        return try HistoryStore(databaseURL: root.appendingPathComponent("pasty.sqlite"), blobRoot: root)
    }

    @discardableResult
    public func save(_ c: ClassifiedItem, source: ItemSource = .mac, app: SourceApp? = nil,
                     at date: Date = Date()) throws -> SaveResult {
        try dbQueue.write { db in
            if var existing = try ClipItem.filter(ClipItem.Columns.contentHash == c.contentHash).fetchOne(db) {
                existing.lastCopiedAt = date
                existing.copyCount += 1
                existing.source = source
                existing.appBundleID = app?.bundleID
                existing.appName = app?.name
                try existing.update(db)
                return .bumped(existing.id!)
            }

            var thumbPath: String?
            var width: Int?
            var height: Int?
            if c.kind == .image, let data = c.imageData, let t = Thumbnailer.thumbnail(from: data) {
                thumbPath = try blobs.write(t.png, folder: "thumbs")
                width = t.width
                height = t.height
            }
            var item = ClipItem(
                id: nil, createdAt: date, lastCopiedAt: date, copyCount: 1, kind: c.kind, source: source,
                appBundleID: app?.bundleID, appName: app?.name, title: nil,
                previewText: c.previewText, searchText: c.searchText, ocrText: nil,
                linkURL: c.linkURL?.absoluteString, linkTitle: nil, linkHost: c.linkURL?.host(), linkIconPath: nil,
                colorHex: c.colorHex, contentHash: c.contentHash, byteSize: c.byteSize, isEdited: false,
                thumbnailPath: thumbPath, imageWidth: width, imageHeight: height,
                fileCount: c.fileURLs.count, placeholder: nil)
            try item.insert(db)
            let id = item.id!
            for rep in c.representations {
                try insert(rep, itemID: id, db)
            }
            return .inserted(id)
        }
    }

    public func savePlaceholder(_ reason: PlaceholderReason, source: ItemSource, app: SourceApp?,
                                at date: Date = Date()) throws -> Int64 {
        try dbQueue.write { db in
            var item = ClipItem(
                id: nil, createdAt: date, lastCopiedAt: date, copyCount: 1, kind: .placeholder, source: source,
                appBundleID: app?.bundleID, appName: app?.name, title: nil,
                previewText: reason.message, searchText: reason.message, ocrText: nil,
                linkURL: nil, linkTitle: nil, linkHost: nil, linkIconPath: nil, colorHex: nil,
                contentHash: "placeholder-\(UUID().uuidString)", byteSize: 0, isEdited: false,
                thumbnailPath: nil, imageWidth: nil, imageHeight: nil, fileCount: 0, placeholder: reason)
            try item.insert(db)
            return item.id!
        }
    }

    public func recent(limit: Int, offset: Int) throws -> [ClipItem] {
        try dbQueue.read { db in
            try ClipItem.order(ClipItem.Columns.lastCopiedAt.desc, ClipItem.Columns.id.desc)
                .limit(limit, offset: offset)
                .fetchAll(db)
        }
    }

    public func item(id: Int64) throws -> ClipItem? {
        try dbQueue.read { db in try ClipItem.fetchOne(db, key: id) }
    }

    public func count() throws -> Int {
        try dbQueue.read { db in try ClipItem.fetchCount(db) }
    }

    public func representations(for id: Int64) throws -> [StoredRepresentation] {
        let records = try dbQueue.read { db in
            try RepresentationRecord.filter(Column("itemID") == id)
                .order(Column("itemIndex"), Column("id"))
                .fetchAll(db)
        }
        return try records.map { r in
            let data = try r.inlineData ?? blobs.read(r.blobPath ?? "")
            return StoredRepresentation(itemIndex: r.itemIndex, uti: r.uti, data: data)
        }
    }

    public func thumbnail(for item: ClipItem) -> Data? {
        item.thumbnailPath.flatMap { try? blobs.read($0) }
    }

    func insert(_ rep: StoredRepresentation, itemID: Int64, _ db: Database) throws {
        var record = RepresentationRecord(id: nil, itemID: itemID, itemIndex: rep.itemIndex, uti: rep.uti,
                                          inlineData: nil, blobPath: nil, size: rep.data.count)
        if rep.data.count > Self.inlineLimit {
            record.blobPath = try blobs.write(rep.data)
        } else {
            record.inlineData = rep.data
        }
        try record.insert(db)
    }
}
