import Foundation
import GRDB

/// Фильтр по дате.
public enum DateFilter: CaseIterable, Sendable {
    case today, yesterday, last7Days, last30Days

    public func interval(now: Date, calendar: Calendar = .current) -> DateInterval {
        let startOfToday = calendar.startOfDay(for: now)
        switch self {
        case .today:
            return DateInterval(start: startOfToday, end: calendar.date(byAdding: .day, value: 1, to: startOfToday)!)
        case .yesterday:
            return DateInterval(start: calendar.date(byAdding: .day, value: -1, to: startOfToday)!, end: startOfToday)
        case .last7Days:
            return DateInterval(start: now.addingTimeInterval(-7 * 86400), end: now.addingTimeInterval(1))
        case .last30Days:
            return DateInterval(start: now.addingTimeInterval(-30 * 86400), end: now.addingTimeInterval(1))
        }
    }

    public var title: String {
        switch self {
        case .today: "Сегодня"
        case .yesterday: "Вчера"
        case .last7Days: "7 дней"
        case .last30Days: "30 дней"
        }
    }
}

/// Запрос к истории: текст и фильтры. Пустое множество `kinds` означает все типы.
public struct HistoryQuery: Equatable, Sendable {
    public var text: String
    public var kinds: Set<ItemKind>
    public var source: ItemSource?
    public var appBundleID: String?
    public var date: DateFilter?
    public var pinboardID: Int64?

    public init(text: String = "", kinds: Set<ItemKind> = [], source: ItemSource? = nil,
                appBundleID: String? = nil, date: DateFilter? = nil, pinboardID: Int64? = nil) {
        self.text = text
        self.kinds = kinds
        self.source = source
        self.appBundleID = appBundleID
        self.date = date
        self.pinboardID = pinboardID
    }
}

extension HistoryStore {
    public func fetch(_ q: HistoryQuery, limit: Int, offset: Int, now: Date = Date()) throws -> [ClipItem] {
        var sql = "SELECT item.* FROM item"
        var args: [(any DatabaseValueConvertible)?] = []
        var order = "item.lastCopiedAt DESC, item.id DESC"

        let trimmed = q.text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            guard let pattern = FTS5Pattern(matchingAllPrefixesIn: trimmed) else { return [] }
            sql += " JOIN item_ft ON item_ft.rowid = item.id AND item_ft MATCH ?"
            args.append(pattern)
        }
        if let pinboardID = q.pinboardID {
            sql += " JOIN pinboardItem ON pinboardItem.itemID = item.id AND pinboardItem.pinboardID = ?"
            args.append(pinboardID)
            order = "pinboardItem.addedAt DESC, item.id DESC"
        }

        var conditions: [String] = []
        if !q.kinds.isEmpty {
            let kinds = q.kinds.map(\.rawValue).sorted()
            conditions.append("item.kind IN (\(kinds.map { _ in "?" }.joined(separator: ",")))")
            args.append(contentsOf: kinds)
        }
        if let source = q.source {
            conditions.append("item.source = ?")
            args.append(source.rawValue)
        }
        if let app = q.appBundleID {
            conditions.append("item.appBundleID = ?")
            args.append(app)
        }
        if let date = q.date {
            let interval = date.interval(now: now)
            conditions.append("item.lastCopiedAt >= ? AND item.lastCopiedAt < ?")
            args.append(interval.start)
            args.append(interval.end)
        }
        if !conditions.isEmpty {
            sql += " WHERE " + conditions.joined(separator: " AND ")
        }
        sql += " ORDER BY \(order) LIMIT ? OFFSET ?"
        args.append(limit)
        args.append(offset)

        let finalSQL = sql
        let arguments = StatementArguments(args)
        return try dbQueue.read { db in
            try ClipItem.fetchAll(db, sql: finalSQL, arguments: arguments)
        }
    }

    /// Приложения, из которых что-то копировали, свежие первыми.
    public func sourceApps() throws -> [SourceApp] {
        try dbQueue.read { db in
            let rows = try Row.fetchAll(db, sql: """
                SELECT appBundleID, appName, MAX(lastCopiedAt) AS last FROM item
                WHERE appBundleID IS NOT NULL
                GROUP BY appBundleID ORDER BY last DESC
                """)
            return rows.map { SourceApp(bundleID: $0["appBundleID"], name: $0["appName"] ?? $0["appBundleID"]) }
        }
    }

    /// Название записи; пустая строка или nil снимают название.
    public func rename(id: Int64, title: String?) throws {
        let cleaned = title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let value = (cleaned?.isEmpty ?? true) ? nil : cleaned
        try dbQueue.write { db in
            _ = try ClipItem.filter(key: id).updateAll(db, Column("title").set(to: value))
        }
    }

    public func setOCRText(id: Int64, text: String) throws {
        try dbQueue.write { db in
            _ = try ClipItem.filter(key: id).updateAll(db, Column("ocrText").set(to: text))
        }
    }
}
