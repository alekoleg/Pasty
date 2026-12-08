import Foundation

/// Время для подвала карточки: «только что», «2 мин назад», «3 ч назад», «вчера», «2 нояб.».
public enum RelativeTime {
    public static func string(for date: Date, now: Date = Date(), calendar: Calendar = .current) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return "только что" }
        if seconds < 3600 { return "\(Int(seconds / 60)) мин назад" }
        if calendar.isDate(date, inSameDayAs: now) { return "\(Int(seconds / 3600)) ч назад" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return "вчера" }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "ru_RU")
        formatter.calendar = calendar
        formatter.timeZone = calendar.timeZone
        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        formatter.dateFormat = sameYear ? "d MMM" : "d MMM yyyy"
        return formatter.string(from: date)
    }
}

/// Цвет из строки #RRGGBB или #RRGGBBAA.
public enum HexColor {
    public struct Components: Equatable, Sendable {
        public var red, green, blue, alpha: Double

        public init(red: Double, green: Double, blue: Double, alpha: Double) {
            self.red = red
            self.green = green
            self.blue = blue
            self.alpha = alpha
        }
    }

    public static func components(_ hex: String) -> Components? {
        var h = hex.trimmingCharacters(in: .whitespaces)
        guard h.hasPrefix("#") else { return nil }
        h.removeFirst()
        guard h.count == 6 || h.count == 8, let value = UInt64(h, radix: 16) else { return nil }
        let hasAlpha = h.count == 8
        let r = Double((value >> (hasAlpha ? 24 : 16)) & 0xFF) / 255
        let g = Double((value >> (hasAlpha ? 16 : 8)) & 0xFF) / 255
        let b = Double((value >> (hasAlpha ? 8 : 0)) & 0xFF) / 255
        let a = hasAlpha ? Double(value & 0xFF) / 255 : 1
        return Components(red: r, green: g, blue: b, alpha: a)
    }

    /// Светлый ли цвет (для выбора цвета подписи поверх него).
    public static func isLight(_ hex: String) -> Bool {
        guard let c = components(hex) else { return false }
        return 0.299 * c.red + 0.587 * c.green + 0.114 * c.blue > 0.6
    }
}

/// Размер по-русски: «512 Б», «2 КБ», «1,5 МБ».
public enum ByteSize {
    public static func string(_ bytes: Int) -> String {
        let units = ["Б", "КБ", "МБ", "ГБ", "ТБ"]
        var value = Double(bytes)
        var unit = 0
        while value >= 1024, unit < units.count - 1 {
            value /= 1024
            unit += 1
        }
        let rounded = (value * 10).rounded() / 10
        let number = rounded == rounded.rounded() ? String(Int(rounded)) : String(rounded).replacingOccurrences(of: ".", with: ",")
        return "\(number) \(units[unit])"
    }
}

/// Русские формы множественного числа: 1 файл, 2 файла, 5 файлов.
public enum RussianPlural {
    public static func form(_ n: Int, one: String, few: String, many: String) -> String {
        let n100 = abs(n) % 100, n10 = abs(n) % 10
        if (11...14).contains(n100) { return many }
        switch n10 {
        case 1: return one
        case 2...4: return few
        default: return many
        }
    }
}
