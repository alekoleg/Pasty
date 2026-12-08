import GRDB

enum AppDatabase {
    static var migrator: DatabaseMigrator {
        var migrator = DatabaseMigrator()
        migrator.registerMigration("v1") { db in
            try db.create(table: "item") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("createdAt", .datetime).notNull()
                t.column("lastCopiedAt", .datetime).notNull().indexed()
                t.column("copyCount", .integer).notNull()
                t.column("kind", .text).notNull()
                t.column("source", .text).notNull()
                t.column("appBundleID", .text)
                t.column("appName", .text)
                t.column("title", .text)
                t.column("previewText", .text).notNull()
                t.column("searchText", .text).notNull()
                t.column("ocrText", .text)
                t.column("linkURL", .text)
                t.column("linkTitle", .text)
                t.column("linkHost", .text)
                t.column("linkIconPath", .text)
                t.column("colorHex", .text)
                t.column("contentHash", .text).notNull().unique()
                t.column("byteSize", .integer).notNull()
                t.column("isEdited", .boolean).notNull()
                t.column("thumbnailPath", .text)
                t.column("imageWidth", .integer)
                t.column("imageHeight", .integer)
                t.column("fileCount", .integer).notNull()
                t.column("placeholder", .text)
            }
            try db.create(table: "representation") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("itemID", .integer).notNull().indexed()
                    .references("item", onDelete: .cascade)
                t.column("itemIndex", .integer).notNull()
                t.column("uti", .text).notNull()
                t.column("inlineData", .blob)
                t.column("blobPath", .text)
                t.column("size", .integer).notNull()
            }
            try db.create(table: "pinboard") { t in
                t.autoIncrementedPrimaryKey("id")
                t.column("name", .text).notNull()
                t.column("colorHex", .text).notNull()
                t.column("sortOrder", .integer).notNull()
            }
            try db.create(table: "pinboardItem") { t in
                t.column("pinboardID", .integer).notNull().references("pinboard", onDelete: .cascade)
                t.column("itemID", .integer).notNull().indexed().references("item", onDelete: .cascade)
                t.column("addedAt", .datetime).notNull()
                t.primaryKey(["pinboardID", "itemID"])
            }
            try db.create(virtualTable: "item_ft", using: FTS5()) { t in
                t.synchronize(withTable: "item")
                t.tokenizer = .unicode61()
                searchColumns.forEach { t.column($0) }
            }
        }
        // Поиск без различия «е» и «ё»: индекс пересобирается с токенизатором PastyTokenizer.
        migrator.registerMigration("v2-yo") { db in
            try db.dropFTS5SynchronizationTriggers(forTable: "item_ft")
            try db.drop(table: "item_ft")
            try db.create(virtualTable: "item_ft", using: FTS5()) { t in
                t.synchronize(withTable: "item")
                t.tokenizer = PastyTokenizer.tokenizerDescriptor()
                searchColumns.forEach { t.column($0) }
            }
        }
        return migrator
    }

    static let searchColumns = ["searchText", "title", "ocrText", "linkTitle", "appName"]

    /// Настройки подключения: свой токенизатор нужен до первого запроса к item_ft.
    static var configuration: Configuration {
        var config = Configuration()
        config.prepareDatabase { db in db.add(tokenizer: PastyTokenizer.self) }
        return config
    }
}
