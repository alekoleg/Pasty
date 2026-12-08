import Foundation
import GRDB

/// Подборка закреплённых записей.
public struct Pinboard: Codable, FetchableRecord, MutablePersistableRecord, Identifiable, Equatable, Hashable, Sendable {
    public static let databaseTableName = "pinboard"
    public static let palette = ["#0A84FF", "#30D158", "#FF9F0A", "#FF375F", "#BF5AF2", "#64D2FF"]

    public var id: Int64?
    public var name: String
    public var colorHex: String
    public var sortOrder: Int

    public init(id: Int64? = nil, name: String, colorHex: String, sortOrder: Int) {
        self.id = id
        self.name = name
        self.colorHex = colorHex
        self.sortOrder = sortOrder
    }

    public mutating func didInsert(_ inserted: InsertionSuccess) {
        id = inserted.rowID
    }
}

struct PinboardItemRecord: Codable, FetchableRecord, PersistableRecord, Sendable {
    static let databaseTableName = "pinboardItem"
    var pinboardID: Int64
    var itemID: Int64
    var addedAt: Date
}
