import Foundation
import Testing
@testable import PastyCore

@Suite struct EditDeleteTests {
    @Test func editText() throws {
        let s = try memStore()
        let a = try s.insertedID(classify(string: "старое", extra: [PasteboardTypes.rtf: Fixtures.rtf("старое")])!)
        try s.updateText(id: a, text: "новое")
        let i = try #require(try s.item(id: a))
        #expect(i.previewText == "новое")
        #expect(i.kind == .text)
        #expect(i.isEdited)
        #expect(try s.fetch(HistoryQuery(text: "нов"), limit: 10, offset: 0).count == 1)
        #expect(try s.fetch(HistoryQuery(text: "стар"), limit: 10, offset: 0).isEmpty)
        #expect(try s.representations(for: a) == [StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.string, data: Data("новое".utf8))])
    }

    @Test func editToExistingTextDoesNotCrash() throws {
        let s = try memStore()
        _ = try s.insertedID(text("один"), at: t0)
        let b = try s.insertedID(text("два"), at: t0 + 1)
        try s.updateText(id: b, text: "один")
        #expect(try s.item(id: b)?.previewText == "один")
    }

    @Test func deleteAndRestore() throws {
        let s = try memStore()
        let a = try s.insertedID(classify(string: "a", extra: [PasteboardTypes.rtf: Fixtures.rtf("a")])!)
        let b = try s.createPinboard(name: "Код", colorHex: "#0A84FF").id!
        try s.pin(itemID: a, to: b)
        try s.rename(id: a, title: "Имя")
        let d = try s.delete(id: a)
        #expect(try s.item(id: a) == nil)
        #expect(try s.fetch(HistoryQuery(text: "имя"), limit: 10, offset: 0).isEmpty)
        try s.restore(d)
        #expect(try s.item(id: a)?.previewText == "a")
        #expect(try s.item(id: a)?.title == "Имя")
        #expect(try s.pinboardIDs(for: a) == [b])
        #expect(try s.representations(for: a).count == 2)
        #expect(try s.fetch(HistoryQuery(text: "имя"), limit: 10, offset: 0).count == 1)
    }

    @Test func deleteRemovesBlobAndThumbnail() throws {
        let dir = TempDir()
        let s = try memStore(dir)
        let big = try s.insertedID(text(String(repeating: "x", count: 300_000)))
        let img = try s.insertedID(classify(items: [[PasteboardTypes.png: Fixtures.png(width: 600, height: 600)]])!)
        _ = try s.delete(id: big)
        let d = try s.delete(id: img)
        #expect(dir.fileCount(in: "blobs") == 0)
        #expect(dir.fileCount(in: "thumbs") == 0)
        try s.restore(d)
        let restored = try #require(try s.item(id: img))
        #expect(s.thumbnail(for: restored) != nil)
    }

    @Test func linkMetadata() throws {
        let s = try memStore()
        let a = try s.insertedID(text("https://example.com"))
        try s.setLinkMetadata(id: a, title: "Example Domain", iconPNG: Fixtures.png())
        let i = try #require(try s.item(id: a))
        #expect(i.linkTitle == "Example Domain")
        #expect(s.linkIcon(for: i) != nil)
        #expect(try s.fetch(HistoryQuery(text: "domain"), limit: 10, offset: 0).count == 1)
    }

    @Test func storageBytesCountsBlobs() throws {
        let dir = TempDir()
        let s = try HistoryStore(databaseURL: dir.url.appendingPathComponent("p.sqlite"), blobRoot: dir.url)
        try s.save(text(String(repeating: "x", count: 300_000)))
        #expect(try s.storageBytes() >= 300_000)
    }
}
