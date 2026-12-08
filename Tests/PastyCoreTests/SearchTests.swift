import Foundation
import Testing
@testable import PastyCore

@Suite struct SearchTests {
    let s: HistoryStore

    init() throws { s = try memStore() }

    func fetch(_ q: HistoryQuery, now: Date = t0 + 100) throws -> [ClipItem] {
        try s.fetch(q, limit: 50, offset: 0, now: now)
    }

    @Test func emptyQueryReturnsAllNewestFirst() throws {
        try s.save(text("a"), at: t0)
        try s.save(text("b"), at: t0 + 1)
        #expect(try fetch(HistoryQuery()).map(\.previewText) == ["b", "a"])
    }

    @Test func russianPrefixCaseInsensitive() throws {
        try s.save(text("Привет, мир"))
        #expect(try fetch(HistoryQuery(text: "прив")).count == 1)
        #expect(try fetch(HistoryQuery(text: "МИР")).count == 1)
    }

    @Test func allWordsMustMatch() throws {
        try s.save(text("встреча четверг"), at: t0)
        try s.save(text("встреча пятница"), at: t0 + 1)
        #expect(try fetch(HistoryQuery(text: "встр чет")).map(\.previewText) == ["встреча четверг"])
    }

    @Test func searchesTitleAndOCR() throws {
        let a = try s.insertedID(text("какой-то текст"))
        let img = try s.insertedID(classify(items: [[PasteboardTypes.png: Fixtures.png()]])!, at: t0 + 1)
        try s.rename(id: a, title: "Договор")
        try s.setOCRText(id: img, text: "Счёт 42")
        #expect(try fetch(HistoryQuery(text: "догов")).map(\.id) == [a])
        #expect(try fetch(HistoryQuery(text: "счёт")).map(\.id) == [img])
        #expect(try s.item(id: a)?.title == "Договор")
    }

    @Test func renameToEmptyClearsTitle() throws {
        let a = try s.insertedID(text("x"))
        try s.rename(id: a, title: "Имя")
        try s.rename(id: a, title: "  ")
        #expect(try s.item(id: a)?.title == nil)
    }

    @Test func searchesAppName() throws {
        try s.save(text("x"), app: SourceApp(bundleID: "com.apple.Terminal", name: "Терминал"))
        #expect(try fetch(HistoryQuery(text: "термин")).count == 1)
    }

    @Test func kindFilter() throws {
        try s.save(text("https://example.com"), at: t0)
        try s.save(text("просто текст"), at: t0 + 1)
        let r = try fetch(HistoryQuery(kinds: [.link]))
        #expect(r.count == 1)
        #expect(r.allSatisfy { $0.kind == .link })
    }

    @Test func iphoneFilter() throws {
        try s.save(text("с мака"), source: .mac, at: t0)
        try s.save(text("с телефона"), source: .iphone, at: t0 + 1)
        #expect(try fetch(HistoryQuery(source: .iphone)).map(\.previewText) == ["с телефона"])
    }

    @Test func appFilter() throws {
        try s.save(text("a"), app: SourceApp(bundleID: "com.apple.Safari", name: "Safari"), at: t0)
        try s.save(text("b"), app: SourceApp(bundleID: "com.apple.TextEdit", name: "TextEdit"), at: t0 + 1)
        #expect(try fetch(HistoryQuery(appBundleID: "com.apple.Safari")).map(\.previewText) == ["a"])
        #expect(try s.sourceApps().map(\.bundleID) == ["com.apple.TextEdit", "com.apple.Safari"])
    }

    @Test func dateFilterYesterday() throws {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        let today = cal.date(bySettingHour: 12, minute: 0, second: 0, of: t0)!
        let yesterday = cal.date(byAdding: .day, value: -1, to: today)!
        try s.save(text("вчера"), at: yesterday)
        try s.save(text("сегодня"), at: today)
        #expect(try fetch(HistoryQuery(date: .yesterday), now: today).map(\.previewText) == ["вчера"])
        #expect(try fetch(HistoryQuery(date: .today), now: today).map(\.previewText) == ["сегодня"])
        #expect(try fetch(HistoryQuery(date: .last7Days), now: today).count == 2)
    }

    @Test func filtersCombineWithText() throws {
        try s.save(text("git push"), source: .mac, at: t0)
        try s.save(text("git pull"), source: .iphone, at: t0 + 1)
        try s.save(text("https://git.example.com"), source: .mac, at: t0 + 2)
        #expect(try fetch(HistoryQuery(text: "git", kinds: [.text], source: .mac)).map(\.previewText) == ["git push"])
    }

    @Test func garbageQueryReturnsEmpty() throws {
        try s.save(text("a"))
        #expect(try fetch(HistoryQuery(text: "\"*(^")).isEmpty)
    }

    @Test func paging() throws {
        for i in 0..<30 { try s.save(text("заметка \(i)"), at: t0 + Double(i)) }
        #expect(try s.fetch(HistoryQuery(text: "заметка"), limit: 20, offset: 20).count == 10)
    }

    @Test func dateFilterTitles() {
        #expect(DateFilter.allCases.map(\.title) == ["Сегодня", "Вчера", "7 дней", "30 дней"])
    }
}
