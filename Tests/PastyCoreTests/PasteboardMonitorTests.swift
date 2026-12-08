import Foundation
import Testing
@testable import PastyCore

@MainActor @Suite struct PasteboardMonitorTests {
    let fake = FakePasteboard()
    let store: HistoryStore
    var rules = PrivacyRules(ignoredBundleIDs: ["com.apple.Passwords"])
    var app: SourceApp? = SourceApp(bundleID: "com.apple.Safari", name: "Safari")

    init() throws { store = try memStore() }

    func monitor(readTimeout: Duration = .seconds(30), maxBytes: Int = 104_857_600,
                 events: EventBox? = nil) -> PasteboardMonitor {
        let rules = rules
        let app = app
        let m = PasteboardMonitor(pasteboard: fake, store: store, rules: { rules }, frontmostApp: { app },
                                  readTimeout: readTimeout, maxBytes: maxBytes)
        if let events { m.onEvent = { events.events.append($0) } }
        return m
    }

    func top() throws -> ClipItem { try store.recent(limit: 1, offset: 0)[0] }

    @Test func savesNewCopy() async throws {
        let m = monitor()
        fake.set(string: "a")
        await m.checkNow()
        #expect(try store.count() == 1)
        #expect(try top().previewText == "a")
    }

    @Test func ignoresUnchangedCount() async throws {
        let m = monitor()
        fake.set(string: "a")
        await m.checkNow()
        try store.clearHistory()
        await m.checkNow()
        #expect(try store.count() == 0)
    }

    @Test func doesNotCaptureContentPresentAtStart() async throws {
        fake.set(string: "было до запуска")
        let m = monitor()
        m.markCurrentAsSeen()
        await m.checkNow()
        #expect(try store.count() == 0)
    }

    @Test func ignoresOwnWrites() async throws {
        let m = monitor()
        fake.set(string: "a", extraTypes: [PasteboardTypes.pastyMarker])
        await m.checkNow()
        #expect(try store.count() == 0)
    }

    @Test func remoteIsIPhone() async throws {
        let m = monitor()
        fake.set(string: "с телефона", extraTypes: [PasteboardTypes.remoteClipboard])
        await m.checkNow()
        #expect(try top().source == .iphone)
        #expect(try top().appBundleID == nil)
    }

    @Test func macCopyHasApp() async throws {
        let m = monitor()
        fake.set(string: "a")
        await m.checkNow()
        #expect(try top().source == .mac)
        #expect(try top().appBundleID == "com.apple.Safari")
    }

    @Test func concealedSkipped() async throws {
        let box = EventBox()
        let m = monitor(events: box)
        fake.set(string: "пароль", extraTypes: [PasteboardTypes.concealed])
        await m.checkNow()
        #expect(box.events == [.skipped(.concealed)])
        #expect(try store.count() == 0)
    }

    @Test mutating func ignoredAppSkipped() async throws {
        app = SourceApp(bundleID: "com.apple.Passwords", name: "Пароли")
        let m = monitor()
        fake.set(string: "секрет")
        await m.checkNow()
        #expect(try store.count() == 0)
    }

    @Test func savedEventCarriesKind() async throws {
        let box = EventBox()
        let m = monitor(events: box)
        fake.set(string: "https://example.com")
        await m.checkNow()
        guard case .saved(let id, .inserted, .link) = box.events.first else { Issue.record("\(box.events)"); return }
        #expect(try store.item(id: id) != nil)
    }

    @Test func remoteTimeoutMakesPlaceholder() async throws {
        fake.snapshotDelay = .milliseconds(800)
        let m = monitor(readTimeout: .milliseconds(100))
        fake.set(string: "a", extraTypes: [PasteboardTypes.remoteClipboard])
        await m.checkNow()
        #expect(try top().placeholder == .remoteTimeout)
        #expect(try top().source == .iphone)
    }

    @Test func remoteCopyWithoutDataMakesPlaceholder() async throws {
        let m = monitor()
        fake.set(items: [[:]], extraTypes: [PasteboardTypes.remoteClipboard])
        await m.checkNow()
        try #require(try store.count() == 1)
        #expect(try top().placeholder == .remoteTimeout)
        #expect(try top().source == .iphone)
    }

    @Test func remoteWhitespaceIsIgnoredLikeMac() async throws {
        let m = monitor()
        fake.set(string: "   ", extraTypes: [PasteboardTypes.remoteClipboard])
        await m.checkNow()
        #expect(try store.count() == 0)
    }

    @Test func tooLargeMakesPlaceholder() async throws {
        let m = monitor(maxBytes: 10)
        fake.set(string: String(repeating: "x", count: 100))
        await m.checkNow()
        #expect(try top().placeholder == .tooLarge(bytes: 100))
    }

    @Test func emptyCopyIgnored() async throws {
        let m = monitor()
        fake.set(string: "   ")
        await m.checkNow()
        #expect(try store.count() == 0)
    }
}

@MainActor final class EventBox {
    var events: [MonitorEvent] = []
}
