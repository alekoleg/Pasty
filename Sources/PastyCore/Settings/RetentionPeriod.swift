import Foundation

/// Сколько хранить незакреплённые записи.
public enum RetentionPeriod: String, CaseIterable, Codable, Sendable {
    case day, week, month, year, forever

    public func cutoff(now: Date) -> Date? {
        let days: Double? = switch self {
        case .day: 1
        case .week: 7
        case .month: 30
        case .year: 365
        case .forever: nil
        }
        return days.map { now.addingTimeInterval(-$0 * 86400) }
    }

    public var title: String {
        switch self {
        case .day: "1 день"
        case .week: "1 неделя"
        case .month: "1 месяц"
        case .year: "1 год"
        case .forever: "Без ограничений"
        }
    }
}

/// Тема панели.
public enum AppTheme: String, CaseIterable, Codable, Sendable {
    case system, light, dark

    public var title: String {
        switch self {
        case .system: "Как в системе"
        case .light: "Светлая"
        case .dark: "Тёмная"
        }
    }
}
