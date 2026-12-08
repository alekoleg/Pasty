import Foundation

/// Подпись паузы для меню.
public enum PauseStatus {
    public static func title(pausedUntil: Date?, now: Date = Date(), calendar: Calendar = .current) -> String? {
        guard let pausedUntil, pausedUntil > now else { return nil }
        if pausedUntil.timeIntervalSince(now) > 60 * 60 * 24 * 365 { return "Пауза до возобновления" }
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.dateFormat = calendar.isDate(pausedUntil, inSameDayAs: now) ? "HH:mm" : "d MMM HH:mm"
        return "Пауза до " + formatter.string(from: pausedUntil)
    }
}
