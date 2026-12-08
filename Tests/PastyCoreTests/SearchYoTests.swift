import Foundation
import GRDB
import Testing
@testable import PastyCore

/// Поиск не различает «е» и «ё».
@Suite struct SearchYoTests {
    func ids(_ store: HistoryStore, _ text: String) throws -> [Int64?] {
        try store.fetch(HistoryQuery(text: text), limit: 10, offset: 0).map(\.id)
    }

    @Test func eAndYoMatchEachOther() throws {
        let store = try memStore()
        let bill = try store.insertedID(text("Счёт на оплату"), at: t0)
        let tree = try store.insertedID(text("Елка во дворе"), at: t0 + 1)
        #expect(try ids(store, "счет") == [bill])
        #expect(try ids(store, "ёлка") == [tree])
        #expect(try ids(store, "СЧЁТ") == [bill])
    }

    @Test func migrationReindexesExistingHistory() throws {
        let dir = TempDir()
        let url = dir.url.appendingPathComponent("history.sqlite")
        do {
            let queue = try DatabaseQueue(path: url.path)
            try AppDatabase.migrator.migrate(queue, upTo: "v1")
            try queue.write { db in
                try db.execute(sql: """
                    INSERT INTO item (createdAt, lastCopiedAt, copyCount, kind, source, previewText, searchText,
                                      contentHash, byteSize, isEdited, fileCount)
                    VALUES (?, ?, 1, 'text', 'mac', 'Ёлка', 'Ёлка', 'h1', 8, 0, 0)
                    """, arguments: [t0, t0])
            }
        }
        let store = try HistoryStore(databaseURL: url, blobRoot: dir.url)
        #expect(try ids(store, "елка").count == 1)
        #expect(try ids(store, "ёлка").count == 1)
    }
}
