import AppKit
@testable import PastyCore

enum Fixtures {
    static func snapshot(_ items: [[String: Data]]) -> PasteboardSnapshot {
        PasteboardSnapshot(items: items)
    }

    static func stringItem(_ s: String, extra: [String: Data] = [:]) -> [String: Data] {
        var item = extra
        item[PasteboardTypes.string] = Data(s.utf8)
        return item
    }

    static func rtf(_ s: String) -> Data {
        let a = NSAttributedString(string: s, attributes: [.font: NSFont.boldSystemFont(ofSize: 14)])
        return a.rtf(from: NSRange(location: 0, length: a.length), documentAttributes: [:])!
    }

    static func png(width: Int = 8, height: Int = 8) -> Data {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height,
                                   bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                                   colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        NSColor.systemBlue.setFill()
        NSRect(x: 0, y: 0, width: width, height: height).fill()
        NSGraphicsContext.restoreGraphicsState()
        return rep.representation(using: .png, properties: [:])!
    }

    static func fileURL(_ path: String) -> Data {
        Data(URL(fileURLWithPath: path).absoluteString.utf8)
    }
}

func classify(string: String, extra: [String: Data] = [:]) -> ClassifiedItem? {
    ItemClassifier.classify(Fixtures.snapshot([Fixtures.stringItem(string, extra: extra)]))
}

func classify(items: [[String: Data]]) -> ClassifiedItem? {
    ItemClassifier.classify(Fixtures.snapshot(items))
}
