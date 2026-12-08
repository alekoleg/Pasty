import Foundation
import Testing
@testable import PastyCore

@Suite struct FormattingTests {
    let cal: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Moscow")!
        return c
    }()

    var now: Date { cal.date(from: DateComponents(year: 2026, month: 12, day: 8, hour: 15))! }

    @Test func relativeTime() {
        #expect(RelativeTime.string(for: now.addingTimeInterval(-20), now: now, calendar: cal) == "только что")
        #expect(RelativeTime.string(for: now.addingTimeInterval(-120), now: now, calendar: cal) == "2 мин назад")
        #expect(RelativeTime.string(for: now.addingTimeInterval(-3 * 3600), now: now, calendar: cal) == "3 ч назад")
        #expect(RelativeTime.string(for: now.addingTimeInterval(-20 * 3600), now: now, calendar: cal) == "вчера")
        #expect(RelativeTime.string(for: cal.date(from: DateComponents(year: 2026, month: 11, day: 2, hour: 9))!, now: now, calendar: cal) == "2 нояб.")
        let lastYear = RelativeTime.string(for: cal.date(from: DateComponents(year: 2025, month: 3, day: 5, hour: 9))!, now: now, calendar: cal)
        #expect(lastYear.hasPrefix("5 мар"))
        #expect(lastYear.hasSuffix("2025"))
    }

    @Test func hexComponents() {
        let c = HexColor.components("#4F7CFF")
        #expect(c?.red == 79.0 / 255)
        #expect(c?.alpha == 1)
        #expect(HexColor.components("#FFFFFF80")?.alpha == 128.0 / 255)
        #expect(HexColor.components("nope") == nil)
    }

    @Test func isLight() {
        #expect(HexColor.isLight("#FFFFFF"))
        #expect(!HexColor.isLight("#1D3F8F"))
    }

    @Test func byteSize() {
        #expect(ByteSize.string(512) == "512 Б")
        #expect(ByteSize.string(2048) == "2 КБ")
        #expect(ByteSize.string(1_572_864) == "1,5 МБ")
        #expect(ByteSize.string(3 * 1_073_741_824) == "3 ГБ")
    }
}

@Suite struct RussianPluralTests {
    @Test(arguments: [(1, "файл"), (2, "файла"), (4, "файла"), (5, "файлов"), (11, "файлов"),
                      (12, "файлов"), (21, "файл"), (22, "файла"), (25, "файлов"), (111, "файлов")])
    func picksForm(n: Int, expected: String) {
        #expect(RussianPlural.form(n, one: "файл", few: "файла", many: "файлов") == expected)
    }
}
