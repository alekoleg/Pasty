import AppKit
import Foundation
import Testing
@testable import PastyCore

/// Рисует чёрный текст на белом фоне и возвращает PNG.
func renderPNG(_ text: String, size: CGSize, fontSize: CGFloat) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width), pixelsHigh: Int(size.height),
                               bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                               colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSColor.white.setFill()
    NSRect(origin: .zero, size: size).fill()
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: fontSize, weight: .medium),
        .foregroundColor: NSColor.black,
    ]
    (text as NSString).draw(at: NSPoint(x: 30, y: (size.height - fontSize * 1.2) / 2), withAttributes: attributes)
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

@Suite struct OCRServiceTests {
    @Test func recognizesRenderedText() async throws {
        let png = renderPNG("Pasty 2026 Привет", size: .init(width: 800, height: 200), fontSize: 64)
        let text = try await OCRService.recognizeText(in: png)
        #expect(text.contains("Pasty"))
        #expect(text.contains("2026"))
    }

    @Test func blankImageGivesEmptyText() async throws {
        let png = renderPNG("", size: .init(width: 200, height: 100), fontSize: 20)
        let text = try await OCRService.recognizeText(in: png)
        #expect(text.isEmpty)
    }
}
