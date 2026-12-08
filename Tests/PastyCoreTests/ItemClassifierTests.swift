import Foundation
import Testing
@testable import PastyCore

@Suite struct ItemClassifierTests {
    @Test func plainText() {
        let c = classify(string: "Привет")
        #expect(c?.kind == .text)
        #expect(c?.previewText == "Привет")
    }

    @Test func whitespaceOnlyIsSkipped() {
        #expect(classify(string: "  \n\t ") == nil)
    }

    @Test func emptySnapshotIsSkipped() {
        #expect(classify(items: []) == nil)
    }

    @Test func singleURLIsLink() {
        let c = classify(string: " https://github.com/anthropics ")
        #expect(c?.kind == .link)
        #expect(c?.linkURL?.host() == "github.com")
    }

    @Test func textWithURLInsideIsText() {
        #expect(classify(string: "см. https://a.com тут")?.kind == .text)
    }

    @Test func hexIsColor() {
        let c = classify(string: "#4f7cff")
        #expect(c?.kind == .color)
        #expect(c?.colorHex == "#4F7CFF")
    }

    @Test func rtfIsRichText() {
        let c = classify(string: "a", extra: [PasteboardTypes.rtf: Fixtures.rtf("a")])
        #expect(c?.kind == .richText)
        #expect(c?.previewText == "a")
    }

    @Test func rtfOnlyGetsPlainTextFromRTF() {
        let c = classify(items: [[PasteboardTypes.rtf: Fixtures.rtf("Жирный")]])
        #expect(c?.kind == .richText)
        #expect(c?.previewText == "Жирный")
    }

    @Test func pngIsImage() {
        let c = classify(items: [[PasteboardTypes.png: Fixtures.png()]])
        #expect(c?.kind == .image)
        #expect(c?.imageData != nil)
    }

    @Test func fileURLsAreFiles() {
        let c = classify(items: [
            [PasteboardTypes.fileURL: Fixtures.fileURL("/tmp/a.txt")],
            [PasteboardTypes.fileURL: Fixtures.fileURL("/tmp/Договор.pdf")],
        ])
        #expect(c?.kind == .file)
        #expect(c?.fileURLs.map(\.lastPathComponent) == ["a.txt", "Договор.pdf"])
        #expect(c?.previewText == "a.txt\nДоговор.pdf")
    }

    @Test func hugeTextIsTruncated() {
        let c = classify(string: String(repeating: "я", count: 10_000_000))
        #expect(c?.previewText.count == 2000)
        #expect(c?.searchText.count == 100_000)
    }

    @Test func sameContentSameHash() {
        #expect(classify(string: "x")?.contentHash == classify(string: "x")?.contentHash)
        #expect(classify(string: "x")?.contentHash != classify(string: "y")?.contentHash)
    }

    @Test func markersNotStored() {
        let c = classify(string: "x", extra: [
            PasteboardTypes.remoteClipboard: Data(),
            PasteboardTypes.pastyMarker: Data(),
        ])
        #expect(c?.representations.contains { $0.uti == PasteboardTypes.remoteClipboard } == false)
        #expect(c?.representations.contains { $0.uti == PasteboardTypes.pastyMarker } == false)
        #expect(c?.representations.map(\.uti) == [PasteboardTypes.string])
    }

    @Test func byteSizeCountsRepresentations() {
        #expect(classify(string: "abc")?.byteSize == 3)
    }

    @Test func codeApps() {
        #expect(CodeApps.isCode("com.apple.Terminal"))
        #expect(!CodeApps.isCode("com.apple.Safari"))
        #expect(!CodeApps.isCode(nil))
    }

    @Test func placeholderMessages() {
        #expect(PlaceholderReason.remoteTimeout.message == "Не удалось получить с iPhone")
        #expect(PlaceholderReason.tooLarge(bytes: 240 * 1_048_576).message == "Слишком большой: 240 МБ")
    }
}
