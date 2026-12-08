import Foundation
import Testing
@testable import PastyCore

@Suite struct HistoryStoreTests {
    @Test func insertsAndListsNewestFirst() throws {
        let s = try memStore()
        try s.save(text("a"), at: t0)
        try s.save(text("b"), at: t0 + 1)
        #expect(try s.recent(limit: 10, offset: 0).map(\.previewText) == ["b", "a"])
    }

    @Test func storesSourceAndApp() throws {
        let s = try memStore()
        try s.save(text("a"), source: .mac, app: SourceApp(bundleID: "com.apple.Safari", name: "Safari"), at: t0)
        let item = try s.recent(limit: 1, offset: 0)[0]
        #expect(item.appBundleID == "com.apple.Safari")
        #expect(item.appName == "Safari")
        #expect(item.source == .mac)
        #expect(item.copyCount == 1)
    }

    @Test func duplicateBumps() throws {
        let s = try memStore()
        let r1 = try s.save(text("a"), source: .mac, at: t0)
        try s.save(text("b"), at: t0 + 1)
        let r2 = try s.save(text("a"), source: .iphone, app: nil, at: t0 + 2)
        guard case .inserted(let id) = r1 else { Issue.record("not inserted"); return }
        #expect(r2 == .bumped(id))
        let top = try s.recent(limit: 1, offset: 0)[0]
        #expect(top.previewText == "a")
        #expect(top.copyCount == 2)
        #expect(top.source == .iphone)
        #expect(top.appBundleID == nil)
        #expect(try s.count() == 2)
    }

    @Test func paging() throws {
        let s = try memStore()
        for i in 0..<130 { try s.save(text("запись \(i)"), at: t0 + Double(i)) }
        #expect(try s.recent(limit: 60, offset: 0).count == 60)
        #expect(try s.recent(limit: 60, offset: 120).count == 10)
        #expect(try s.recent(limit: 1, offset: 129)[0].previewText == "запись 0")
    }

    @Test func representationsRoundTrip() throws {
        let s = try memStore()
        let c = classify(string: "a", extra: [PasteboardTypes.rtf: Fixtures.rtf("a")])!
        let id = try s.insertedID(c)
        let reps = try s.representations(for: id)
        #expect(reps.map(\.uti).sorted() == [PasteboardTypes.rtf, PasteboardTypes.string].sorted())
        #expect(reps.first { $0.uti == PasteboardTypes.string }?.data == Data("a".utf8))
    }

    @Test func bigRepresentationGoesToBlob() throws {
        let dir = TempDir()
        let s = try memStore(dir)
        let id = try s.insertedID(text(String(repeating: "a", count: 300_000)))
        #expect(dir.fileCount(in: "blobs") == 1)
        #expect(try s.representations(for: id)[0].data.count == 300_000)
    }

    @Test func imageGetsThumbnail() throws {
        let dir = TempDir()
        let s = try memStore(dir)
        let id = try s.insertedID(classify(items: [[PasteboardTypes.png: Fixtures.png(width: 800, height: 600)]])!)
        let item = try #require(try s.item(id: id))
        #expect(item.thumbnailPath != nil)
        #expect(item.imageWidth == 800)
        #expect(item.imageHeight == 600)
        #expect(dir.fileCount(in: "thumbs") == 1)
        #expect(s.thumbnail(for: item) != nil)
    }

    @Test func fileItemCountsFiles() throws {
        let s = try memStore()
        let id = try s.insertedID(classify(items: [
            [PasteboardTypes.fileURL: Fixtures.fileURL("/tmp/a")],
            [PasteboardTypes.fileURL: Fixtures.fileURL("/tmp/b")],
        ])!)
        #expect(try s.item(id: id)?.fileCount == 2)
    }

    @Test func linkAndColorFields() throws {
        let s = try memStore()
        let link = try s.insertedID(text("https://example.com/x"))
        let color = try s.insertedID(text("#4f7cff"))
        #expect(try s.item(id: link)?.linkHost == "example.com")
        #expect(try s.item(id: link)?.linkURL == "https://example.com/x")
        #expect(try s.item(id: color)?.colorHex == "#4F7CFF")
    }

    @Test func placeholderStored() throws {
        let s = try memStore()
        let id = try s.savePlaceholder(.remoteTimeout, source: .iphone, app: nil, at: t0)
        let id2 = try s.savePlaceholder(.remoteTimeout, source: .iphone, app: nil, at: t0 + 1)
        #expect(id != id2)
        #expect(try s.item(id: id)?.placeholder == .remoteTimeout)
        #expect(try s.item(id: id)?.kind == .placeholder)
        #expect(try s.item(id: id)?.previewText == "Не удалось получить с iPhone")
    }

    @Test func persistsToFile() throws {
        let dir = TempDir()
        let dbURL = dir.url.appendingPathComponent("pasty.sqlite")
        do { try HistoryStore(databaseURL: dbURL, blobRoot: dir.url).save(text("a")) }
        #expect(try HistoryStore(databaseURL: dbURL, blobRoot: dir.url).count() == 1)
    }
}

@Suite struct DataRootTests {
    @Test func defaultRootIsApplicationSupportPasty() {
        let root = HistoryStore.dataRoot(environment: [:])
        #expect(root.path.hasSuffix("Library/Application Support/Pasty"))
    }

    @Test func environmentOverridesRoot() {
        let root = HistoryStore.dataRoot(environment: ["PASTY_DATA_DIR": "/private/tmp/pasty-dev"])
        #expect(root.path == "/private/tmp/pasty-dev")
    }
}
