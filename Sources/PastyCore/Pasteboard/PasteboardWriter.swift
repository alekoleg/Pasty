import AppKit

/// Кладёт запись в буфер с меткой Pasty, чтобы монитор не принял её за новую копию.
public enum PasteboardWriter {
    public static func write(_ reps: [StoredRepresentation], plainTextOnly: Bool, to pb: NSPasteboard) {
        let marker = NSPasteboard.PasteboardType(PasteboardTypes.pastyMarker)
        pb.clearContents()
        if plainTextOnly {
            let item = NSPasteboardItem()
            item.setString(plainText(from: reps), forType: .string)
            item.setData(Data(), forType: marker)
            pb.writeObjects([item])
            return
        }
        let groups = Dictionary(grouping: reps, by: \.itemIndex).sorted { $0.key < $1.key }
        let items = groups.enumerated().map { position, group in
            let item = NSPasteboardItem()
            for rep in group.value {
                item.setData(rep.data, forType: .init(rep.uti))
            }
            if position == 0 { item.setData(Data(), forType: marker) }
            return item
        }
        pb.writeObjects(items)
    }

    /// Текст без форматирования: пути файлов, строка или текст из RTF.
    public static func plainText(from reps: [StoredRepresentation]) -> String {
        let files = reps.filter { $0.uti == PasteboardTypes.fileURL }
            .compactMap { String(data: $0.data, encoding: .utf8) }
            .compactMap { URL(string: $0) }
            .filter(\.isFileURL)
        if !files.isEmpty { return files.map(\.path).joined(separator: "\n") }
        if let s = reps.first(where: { $0.uti == PasteboardTypes.string }).flatMap({ String(data: $0.data, encoding: .utf8) }) {
            return s
        }
        if let rtf = reps.first(where: { $0.uti == PasteboardTypes.rtf }),
           let a = NSAttributedString(rtf: rtf.data, documentAttributes: nil) {
            return a.string
        }
        if let html = reps.first(where: { $0.uti == PasteboardTypes.html }),
           let a = NSAttributedString(html: html.data, documentAttributes: nil) {
            return a.string
        }
        return ""
    }
}
