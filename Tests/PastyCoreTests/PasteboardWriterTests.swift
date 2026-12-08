import AppKit
import Testing
@testable import PastyCore

@MainActor @Suite struct PasteboardWriterTests {
    let pb = NSPasteboard(name: .init("pasty-test-\(UUID().uuidString)"))

    @Test func writesRepsAndMarker() {
        let rtf = Fixtures.rtf("a")
        PasteboardWriter.write([
            StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.string, data: Data("a".utf8)),
            StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.rtf, data: rtf),
        ], plainTextOnly: false, to: pb)
        #expect(pb.types?.contains(.init(PasteboardTypes.pastyMarker)) == true)
        #expect(pb.data(forType: .rtf) == rtf)
        #expect(pb.string(forType: .string) == "a")
    }

    @Test func plainTextOnly() {
        PasteboardWriter.write([
            StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.string, data: Data("a".utf8)),
            StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.rtf, data: Fixtures.rtf("a")),
        ], plainTextOnly: true, to: pb)
        #expect(pb.data(forType: .rtf) == nil)
        #expect(pb.string(forType: .string) == "a")
        #expect(pb.types?.contains(.init(PasteboardTypes.pastyMarker)) == true)
    }

    @Test func plainTextFromRTFOnly() {
        PasteboardWriter.write([
            StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.rtf, data: Fixtures.rtf("Жирный")),
        ], plainTextOnly: true, to: pb)
        #expect(pb.string(forType: .string) == "Жирный")
    }

    @Test func multipleFiles() {
        PasteboardWriter.write([
            StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.fileURL, data: Fixtures.fileURL("/tmp/a")),
            StoredRepresentation(itemIndex: 1, uti: PasteboardTypes.fileURL, data: Fixtures.fileURL("/tmp/b")),
        ], plainTextOnly: false, to: pb)
        #expect(pb.pasteboardItems?.count == 2)
    }

    @Test func plainTextForFilesIsPaths() {
        PasteboardWriter.write([
            StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.fileURL, data: Fixtures.fileURL("/tmp/a")),
            StoredRepresentation(itemIndex: 1, uti: PasteboardTypes.fileURL, data: Fixtures.fileURL("/tmp/b")),
        ], plainTextOnly: true, to: pb)
        #expect(pb.string(forType: .string) == "/tmp/a\n/tmp/b")
    }

    @Test func systemPasteboardSnapshotRoundTrip() throws {
        PasteboardWriter.write([
            StoredRepresentation(itemIndex: 0, uti: PasteboardTypes.string, data: Data("снимок".utf8)),
        ], plainTextOnly: false, to: pb)
        let access = SystemPasteboard(pasteboard: pb)
        #expect(access.types.contains(PasteboardTypes.pastyMarker))
        let snap = try access.snapshot()
        #expect(snap.items.first?[PasteboardTypes.string] == Data("снимок".utf8))
    }
}
