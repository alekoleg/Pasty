import Foundation
import Testing
@testable import PastyCore

/// Счётчик вызовов, безопасный для замыканий с @Sendable.
final class CallLog: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [String] = []
    func add(_ v: String) { lock.withLock { values.append(v) } }
    var all: [String] { lock.withLock { values } }
}

@MainActor @Suite struct EnricherTests {
    let store: HistoryStore
    let calls = CallLog()

    init() throws {
        store = try memStore()
    }

    func image() throws -> Int64 {
        let c = try #require(classify(items: [[PasteboardTypes.png: Fixtures.png()]]))
        return try store.insertedID(c)
    }

    func makeEnricher(fetchLinks: Bool = true, ocrFails: Bool = false, updates: CallLog) -> Enricher {
        let calls = self.calls
        return Enricher(
            store: store,
            fetchLinkMetadata: { fetchLinks },
            recognize: { _ in
                calls.add("ocr")
                if ocrFails { throw CancellationError() }
                return "Счёт 4521 от поставщика"
            },
            fetchLink: { url in
                calls.add("link \(url.absoluteString)")
                return (title: "Пример страницы", iconPNG: Fixtures.png())
            },
            onUpdate: { id in updates.add("update \(id)") })
    }

    @Test func insertedImageGetsSearchableOCRText() async throws {
        let id = try image()
        let updates = CallLog()
        let enricher = makeEnricher(updates: updates)
        await enricher.handle(.saved(id: id, result: .inserted(id), kind: .image))?.value
        #expect(try store.item(id: id)?.ocrText == "Счёт 4521 от поставщика")
        #expect(try store.fetch(HistoryQuery(text: "поставщика"), limit: 10, offset: 0).map(\.id) == [id])
        #expect(updates.all == ["update \(id)"])
    }

    @Test func bumpedImageIsNotRecognizedAgain() async throws {
        let id = try image()
        let enricher = makeEnricher(updates: CallLog())
        let task = enricher.handle(.saved(id: id, result: .bumped(id), kind: .image))
        #expect(task == nil)
        #expect(calls.all.isEmpty)
    }

    @Test func ocrFailureLeavesItemUntouched() async throws {
        let id = try image()
        let updates = CallLog()
        let enricher = makeEnricher(ocrFails: true, updates: updates)
        await enricher.handle(.saved(id: id, result: .inserted(id), kind: .image))?.value
        #expect(try store.item(id: id)?.ocrText == nil)
        #expect(updates.all.isEmpty)
    }

    @Test func insertedLinkGetsTitleAndIcon() async throws {
        let id = try store.insertedID(text("https://example.com/page"))
        let updates = CallLog()
        let enricher = makeEnricher(updates: updates)
        await enricher.handle(.saved(id: id, result: .inserted(id), kind: .link))?.value
        let item = try #require(try store.item(id: id))
        #expect(item.linkTitle == "Пример страницы")
        #expect(store.linkIcon(for: item) != nil)
        #expect(calls.all == ["link https://example.com/page"])
        #expect(updates.all == ["update \(id)"])
    }

    @Test func linkMetadataRespectsSetting() async throws {
        let id = try store.insertedID(text("https://example.com/page"))
        let enricher = makeEnricher(fetchLinks: false, updates: CallLog())
        #expect(enricher.handle(.saved(id: id, result: .inserted(id), kind: .link)) == nil)
        #expect(calls.all.isEmpty)
    }

    @Test func textIsIgnored() throws {
        let id = try store.insertedID(text("обычный текст"))
        let enricher = makeEnricher(updates: CallLog())
        #expect(enricher.handle(.saved(id: id, result: .inserted(id), kind: .text)) == nil)
    }
}
