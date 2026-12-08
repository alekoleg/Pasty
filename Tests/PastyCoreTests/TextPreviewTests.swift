import Foundation
import Testing
@testable import PastyCore

@Suite struct TextPreviewTests {
    @Test func shortTextIsUntouched() {
        #expect(TextPreview.display("абв") == "абв")
        #expect(TextPreview.display(NSAttributedString(string: "абв")).string == "абв")
    }

    @Test func longTextIsCutWithNotice() {
        let long = String(repeating: "я", count: TextPreview.displayLimit + 10)
        let shown = TextPreview.display(long)
        #expect(shown.hasPrefix(String(repeating: "я", count: TextPreview.displayLimit)))
        #expect(shown.hasSuffix(TextPreview.notice))
        #expect(shown.count == TextPreview.displayLimit + TextPreview.notice.count)
    }

    @Test func longRichTextIsCutWithNotice() {
        let long = NSAttributedString(string: String(repeating: "x", count: TextPreview.displayLimit * 2))
        let shown = TextPreview.display(long)
        #expect(shown.length == TextPreview.displayLimit + (TextPreview.notice as NSString).length)
        #expect(shown.string.hasSuffix(TextPreview.notice))
    }

    @Test func measuredPartIsBounded() {
        let long = NSAttributedString(string: String(repeating: "x", count: 1_000_000))
        #expect(TextPreview.measurable(long).length == TextPreview.measureLimit)
        #expect(TextPreview.measurable(NSAttributedString(string: "abc")).length == 3)
    }
}
