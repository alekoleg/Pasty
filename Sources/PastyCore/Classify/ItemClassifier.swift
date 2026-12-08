import AppKit
import CryptoKit

/// Результат разбора копии: тип, тексты для показа и поиска, данные.
public struct ClassifiedItem: Equatable, Sendable {
    public var kind: ItemKind
    public var previewText: String
    public var searchText: String
    public var contentHash: String
    public var colorHex: String?
    public var linkURL: URL?
    public var fileURLs: [URL]
    public var imageData: Data?
    public var byteSize: Int
    public var representations: [StoredRepresentation]
}

public enum ItemClassifier {
    public static let previewLimit = 2000
    public static let searchLimit = 100_000

    public static func classify(_ snapshot: PasteboardSnapshot) -> ClassifiedItem? {
        let reps = snapshot.items.enumerated().flatMap { index, item in
            item.filter { !PasteboardTypes.markerTypes.contains($0.key) }
                .sorted { $0.key < $1.key }
                .map { StoredRepresentation(itemIndex: index, uti: $0.key, data: $0.value) }
        }
        guard !reps.isEmpty else { return nil }
        let byteSize = reps.reduce(0) { $0 + $1.data.count }

        func make(_ kind: ItemKind, preview: String, search: String, hashData: Data,
                  colorHex: String? = nil, linkURL: URL? = nil, fileURLs: [URL] = [], imageData: Data? = nil) -> ClassifiedItem {
            ClassifiedItem(kind: kind,
                           previewText: String(preview.prefix(previewLimit)),
                           searchText: String(search.prefix(searchLimit)),
                           contentHash: hash(kind, hashData),
                           colorHex: colorHex, linkURL: linkURL, fileURLs: fileURLs, imageData: imageData,
                           byteSize: byteSize, representations: reps)
        }

        // 1. Файлы.
        let files = snapshot.items.compactMap { $0[PasteboardTypes.fileURL] }
            .compactMap { String(data: $0, encoding: .utf8) }
            .compactMap { URL(string: $0) }
            .filter(\.isFileURL)
        if !files.isEmpty {
            let names = files.map(\.lastPathComponent).joined(separator: "\n")
            let paths = files.map(\.path).joined(separator: "\n")
            return make(.file, preview: names, search: paths, hashData: Data(paths.utf8), fileURLs: files)
        }

        // 2. Картинка.
        for item in snapshot.items {
            for type in PasteboardTypes.imageTypes {
                if let data = item[type] {
                    return make(.image, preview: "", search: "", hashData: data, imageData: data)
                }
            }
        }

        let first = snapshot.items.first ?? [:]
        let string = snapshot.items.lazy.compactMap { $0[PasteboardTypes.string] }.first
            .flatMap { String(data: $0, encoding: .utf8) }
        let hasRich = first[PasteboardTypes.rtf] != nil || first[PasteboardTypes.html] != nil

        // 3. Цвет из NSColor без строки.
        if string == nil, let colorData = first[PasteboardTypes.color] {
            let hex = (try? NSKeyedUnarchiver.unarchivedObject(ofClass: NSColor.self, from: colorData))
                .flatMap(hexString(of:))
            return make(.color, preview: hex ?? "Цвет", search: hex ?? "", hashData: colorData, colorHex: hex)
        }

        // 4. Текст.
        var text = string
        if text == nil, let rtf = first[PasteboardTypes.rtf] {
            text = NSAttributedString(rtf: rtf, documentAttributes: nil)?.string
        }
        guard let text else { return nil }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        if let url = linkURL(from: trimmed) {
            return make(.link, preview: url.absoluteString, search: url.absoluteString,
                        hashData: Data(url.absoluteString.utf8), linkURL: url)
        }
        if let hex = ColorParser.hex(from: trimmed) {
            return make(.color, preview: trimmed, search: trimmed + " " + hex, hashData: Data(hex.utf8), colorHex: hex)
        }
        return make(hasRich ? .richText : .text, preview: text, search: text, hashData: Data(text.utf8))
    }

    static func linkURL(from s: String) -> URL? {
        guard s.count < 4096, !s.contains(where: \.isWhitespace),
              let url = URL(string: s), let scheme = url.scheme?.lowercased(),
              scheme == "http" || scheme == "https", url.host() != nil else { return nil }
        return url
    }

    static func hexString(of color: NSColor) -> String? {
        guard let c = color.usingColorSpace(.sRGB) else { return nil }
        let comps = [c.redComponent, c.greenComponent, c.blueComponent].map { Int(($0 * 255).rounded()) }
        return "#" + comps.map { String(format: "%02X", min(255, max(0, $0))) }.joined()
    }

    static func hash(_ kind: ItemKind, _ data: Data) -> String {
        var hasher = SHA256()
        hasher.update(data: Data(kind.rawValue.utf8))
        hasher.update(data: data)
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }
}
