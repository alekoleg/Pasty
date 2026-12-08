import Foundation
import GRDB

extension HistoryStore {
    // MARK: Подборки

    public func pinboards() throws -> [Pinboard] {
        try dbQueue.read { db in
            try Pinboard.order(Column("sortOrder"), Column("id")).fetchAll(db)
        }
    }

    public func createPinboard(name: String, colorHex: String) throws -> Pinboard {
        try dbQueue.write { db in
            let maxOrder = try Int.fetchOne(db, sql: "SELECT MAX(sortOrder) FROM pinboard") ?? -1
            var board = Pinboard(name: name, colorHex: colorHex, sortOrder: maxOrder + 1)
            try board.insert(db)
            return board
        }
    }

    public func updatePinboard(_ board: Pinboard) throws {
        try dbQueue.write { db in try board.update(db) }
    }

    public func deletePinboard(id: Int64) throws {
        try dbQueue.write { db in _ = try Pinboard.deleteOne(db, key: id) }
    }

    public func pin(itemID: Int64, to pinboardID: Int64, at date: Date = Date()) throws {
        try dbQueue.write { db in
            try PinboardItemRecord(pinboardID: pinboardID, itemID: itemID, addedAt: date)
                .insert(db, onConflict: .ignore)
        }
    }

    public func unpin(itemID: Int64, from pinboardID: Int64) throws {
        try dbQueue.write { db in
            try db.execute(sql: "DELETE FROM pinboardItem WHERE itemID = ? AND pinboardID = ?",
                           arguments: [itemID, pinboardID])
        }
    }

    public func pinboardIDs(for itemID: Int64) throws -> Set<Int64> {
        try dbQueue.read { db in
            Set(try Int64.fetchAll(db, sql: "SELECT pinboardID FROM pinboardItem WHERE itemID = ?",
                                   arguments: [itemID]))
        }
    }

    // MARK: Правка

    /// Заменяет содержимое записи обычным текстом.
    public func updateText(id: Int64, text: String) throws {
        try dbQueue.write { db in
            guard var item = try ClipItem.fetchOne(db, key: id) else { return }
            let oldPaths = try blobPaths(itemIDs: [id], db).filter { $0 != item.thumbnailPath && $0 != item.linkIconPath }
            var hash = ItemClassifier.hash(.text, Data(text.utf8))
            if try ClipItem.filter(ClipItem.Columns.contentHash == hash && ClipItem.Columns.id != id).fetchCount(db) > 0 {
                hash = "edited-\(UUID().uuidString)"
            }
            item.kind = .text
            item.previewText = String(text.prefix(ItemClassifier.previewLimit))
            item.searchText = String(text.prefix(ItemClassifier.searchLimit))
            item.isEdited = true
            item.contentHash = hash
            item.linkURL = nil
            item.linkHost = nil
            item.linkTitle = nil
            item.colorHex = nil
            item.byteSize = text.utf8.count
            try item.update(db)
            try RepresentationRecord.filter(Column("itemID") == id).deleteAll(db)
            try insert(StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.string, data: Data(text.utf8)),
                       itemID: id, db)
            oldPaths.forEach(blobs.delete)
        }
    }

    public func setLinkMetadata(id: Int64, title: String?, iconPNG: Data?) throws {
        let iconPath = try iconPNG.map { try blobs.write($0, folder: "thumbs") }
        try dbQueue.write { db in
            var assignments = [Column("linkTitle").set(to: title)]
            if let iconPath { assignments.append(Column("linkIconPath").set(to: iconPath)) }
            _ = try ClipItem.filter(key: id).updateAll(db, assignments)
        }
    }

    public func linkIcon(for item: ClipItem) -> Data? {
        item.linkIconPath.flatMap { try? blobs.read($0) }
    }

    // MARK: Удаление

    @discardableResult
    public func delete(id: Int64) throws -> DeletedItem {
        let deleted = try snapshot(id: id)
        try deleteItems(sqlCondition: "id = ?", arguments: [id])
        return deleted
    }

    /// Запись со всеми данными: для отмены удаления или правки.
    public func snapshot(id: Int64) throws -> DeletedItem {
        guard let item = try item(id: id) else { throw HistoryError.notFound(id) }
        let reps = try representations(for: id)
        let links = try dbQueue.read { db in
            try PinboardItemRecord.filter(Column("itemID") == id).fetchAll(db)
        }
        return DeletedItem(item: item, representations: reps, links: links,
                           thumbnail: thumbnail(for: item), linkIcon: linkIcon(for: item))
    }

    /// Возвращает запись к снимку: текущая версия заменяется целиком в одной транзакции.
    public func revert(to snapshot: DeletedItem) throws {
        guard let id = snapshot.item.id else { return }
        var item = snapshot.item
        item.thumbnailPath = try snapshot.thumbnail.map { try blobs.write($0, folder: "thumbs") }
        item.linkIconPath = try snapshot.linkIcon.map { try blobs.write($0, folder: "thumbs") }
        let oldPaths = try dbQueue.write { db -> [String] in
            let paths = try blobPaths(itemIDs: [id], db)
            try ClipItem.filter(key: id).deleteAll(db)
            try item.insert(db)
            for rep in snapshot.representations { try insert(rep, itemID: id, db) }
            for link in snapshot.links { try link.insert(db, onConflict: .ignore) }
            return paths
        }
        oldPaths.forEach(blobs.delete)
    }

    public func restore(_ d: DeletedItem) throws {
        var item = d.item
        item.thumbnailPath = try d.thumbnail.map { try blobs.write($0, folder: "thumbs") }
        item.linkIconPath = try d.linkIcon.map { try blobs.write($0, folder: "thumbs") }
        try dbQueue.write { db in
            try item.insert(db)
            for rep in d.representations { try insert(rep, itemID: item.id!, db) }
            for link in d.links { try link.insert(db, onConflict: .ignore) }
        }
    }

    /// Удаляет всё незакреплённое.
    public func clearHistory() throws {
        try deleteItems(sqlCondition: "id NOT IN (SELECT itemID FROM pinboardItem)", arguments: [])
    }

    /// Удаляет незакреплённые записи старше даты. Возвращает число удалённых.
    @discardableResult
    public func prune(olderThan cutoff: Date) throws -> Int {
        try deleteItems(sqlCondition: "lastCopiedAt < ? AND id NOT IN (SELECT itemID FROM pinboardItem)",
                        arguments: [cutoff])
    }

    /// Размер базы и файлов на диске в байтах.
    public func storageBytes() throws -> Int64 {
        var total = blobs.totalBytes()
        if let databaseURL {
            for suffix in ["", "-wal", "-shm"] {
                let path = databaseURL.path + suffix
                let size = (try? FileManager.default.attributesOfItem(atPath: path)[.size] as? NSNumber)??.int64Value
                total += size ?? 0
            }
        }
        return total
    }

    @discardableResult
    private func deleteItems(sqlCondition: String, arguments: StatementArguments) throws -> Int {
        let paths = try dbQueue.write { db -> (count: Int, paths: [String]) in
            let ids = try Int64.fetchAll(db, sql: "SELECT id FROM item WHERE \(sqlCondition)", arguments: arguments)
            guard !ids.isEmpty else { return (0, []) }
            let paths = try blobPaths(itemIDs: ids, db)
            try ClipItem.filter(keys: ids).deleteAll(db)
            return (ids.count, paths)
        }
        paths.paths.forEach(blobs.delete)
        return paths.count
    }

    private func blobPaths(itemIDs: [Int64], _ db: Database) throws -> [String] {
        let marks = itemIDs.map { _ in "?" }.joined(separator: ",")
        let args = StatementArguments(itemIDs)
        let reps = try String.fetchAll(db, sql: "SELECT blobPath FROM representation WHERE blobPath IS NOT NULL AND itemID IN (\(marks))", arguments: args)
        let thumbs = try String.fetchAll(db, sql: "SELECT thumbnailPath FROM item WHERE thumbnailPath IS NOT NULL AND id IN (\(marks))", arguments: args)
        let icons = try String.fetchAll(db, sql: "SELECT linkIconPath FROM item WHERE linkIconPath IS NOT NULL AND id IN (\(marks))", arguments: args)
        return reps + thumbs + icons
    }
}

public enum HistoryError: Error, Equatable {
    case notFound(Int64)
}

/// Удалённая запись со всеми данными, чтобы её можно было вернуть.
public struct DeletedItem: Sendable {
    public let item: ClipItem
    let representations: [StoredRepresentation]
    let links: [PinboardItemRecord]
    let thumbnail: Data?
    let linkIcon: Data?
}
