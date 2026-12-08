import AppKit
import PastyCore
import Quartz
import SwiftUI

/// Окно предпросмотра над панелью истории (пробел).
final class PreviewPanel: FloatingPanel {}

/// Что показывать в предпросмотре.
enum PreviewContent {
    case text(String)
    case rich(NSAttributedString)
    case image(NSImage)
    case link(title: String?, url: String)
    case files([URL])
    case color(String)
    case message(String)

    /// Желаемая высота содержимого при данной ширине. nil — сколько дадут.
    func preferredHeight(width: CGFloat) -> CGFloat? {
        func measure(_ string: NSAttributedString) -> CGFloat {
            TextPreview.measurable(string).boundingRect(with: NSSize(width: width - 12, height: .greatestFiniteMagnitude),
                                options: [.usesLineFragmentOrigin, .usesFontLeading]).height + 16
        }
        switch self {
        case .text(let text): return measure(NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 13)]))
        case .rich(let attributed): return measure(attributed)
        case .link: return 130
        case .color: return 240
        case .message: return 60
        case .image, .files: return nil
        }
    }

    static func load(_ item: ClipItem, store: HistoryStore) -> PreviewContent {
        guard let id = item.id else { return .message("Запись не найдена") }
        let reps = (try? store.representations(for: id)) ?? []
        switch item.kind {
        case .placeholder:
            return .message(item.previewText.isEmpty ? "Нет данных" : item.previewText)
        case .image:
            for uti in PasteboardTypes.imageTypes {
                if let rep = reps.first(where: { $0.uti == uti }), let image = NSImage(data: rep.data) {
                    return .image(image)
                }
            }
            return .message("Не удалось открыть картинку")
        case .file:
            let urls = reps.filter { $0.uti == PasteboardTypes.fileURL }
                .compactMap { String(data: $0.data, encoding: .utf8) }
                .compactMap(URL.init(string:))
                .filter(\.isFileURL)
            return urls.isEmpty ? .message("Файл не найден") : .files(urls)
        case .link:
            return .link(title: item.linkTitle, url: item.linkURL ?? item.previewText)
        case .color:
            return .color(item.colorHex ?? item.previewText)
        case .richText:
            if let rtf = reps.first(where: { $0.uti == PasteboardTypes.rtf }),
               let attributed = NSAttributedString(rtf: rtf.data, documentAttributes: nil) {
                return .rich(TextPreview.display(attributed))
            }
            return .text(TextPreview.display(PasteboardWriter.plainText(from: reps)))
        case .text:
            let text = PasteboardWriter.plainText(from: reps)
            return .text(TextPreview.display(text.isEmpty ? item.searchText : text))
        }
    }
}

/// Показывает и прячет предпросмотр.
final class PreviewController {
    private let panel = PreviewPanel()
    private let store: HistoryStore
    private(set) var itemID: Int64?
    var isOpen: Bool { panel.isVisible }
    var window: NSWindow { panel }

    init(store: HistoryStore) {
        self.store = store
    }

    func show(_ item: ClipItem, above shelf: NSRect, on screen: NSScreen, onClose: @escaping () -> Void) {
        itemID = item.id
        let content = PreviewContent.load(item, store: store)
        let vf = screen.visibleFrame
        let width = min(vf.width - 24, 820)
        let maxHeight = max(220, min(vf.height * 0.7 - shelf.height - 20, 560))
        let height = content.preferredHeight(width: width - 32).map { min(maxHeight, max(150, $0 + 64)) } ?? maxHeight
        let frame = NSRect(x: vf.midX - width / 2, y: shelf.maxY + 10, width: width, height: height)
        panel.setGlassContent(PreviewOverlay(item: item, content: content, close: onClose), cornerRadius: 22)
        panel.setFrame(frame, display: true)
        panel.orderFront(nil)
    }

    func close() {
        itemID = nil
        panel.orderOut(nil)
        panel.contentView = nil
    }
}

struct PreviewOverlay: View {
    let item: ClipItem
    let content: PreviewContent
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(item.title ?? defaultTitle)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Text("Пробел или Esc закрывают")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                Button(action: close) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 15))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
            }
            body(for: content)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .padding(16)
    }

    private var defaultTitle: String {
        switch item.kind {
        case .text: "Текст"
        case .richText: "Текст с форматированием"
        case .link: item.linkHost ?? "Ссылка"
        case .image: "Картинка"
        case .file: "Файлы"
        case .color: "Цвет"
        case .placeholder: "Нет данных"
        }
    }

    @ViewBuilder private func body(for content: PreviewContent) -> some View {
        switch content {
        case .text(let text):
            ReadOnlyTextView(attributed: NSAttributedString(string: text, attributes: [
                .font: NSFont.systemFont(ofSize: 13),
                .foregroundColor: NSColor.labelColor,
            ]))
        case .rich(let attributed):
            ReadOnlyTextView(attributed: attributed)
        case .image(let image):
            VStack(spacing: 6) {
                Image(nsImage: image).resizable().scaledToFit()
                    .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                Text(verbatim: "\(Int(image.size.width))×\(Int(image.size.height))")
                    .font(.system(size: 11)).foregroundStyle(.secondary)
            }
        case .link(let title, let url):
            VStack(alignment: .leading, spacing: 10) {
                if let title { Text(title).font(.system(size: 18, weight: .semibold)) }
                Text(url).font(.system(size: 13)).foregroundStyle(.blue).textSelection(.enabled)
                Button("Открыть в браузере") {
                    if let u = URL(string: url) { NSWorkspace.shared.open(u) }
                    close()
                }
                Spacer()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        case .files(let urls):
            VStack(alignment: .leading, spacing: 6) {
                if urls.count > 1 {
                    Text(urls.map(\.lastPathComponent).joined(separator: ", "))
                        .font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(2)
                }
                QuickLookView(url: urls[0])
            }
        case .color(let hex):
            VStack(spacing: 10) {
                RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color(hex: hex))
                Text(hex).font(.system(size: 15, weight: .semibold, design: .monospaced)).textSelection(.enabled)
            }
        case .message(let text):
            Text(text).foregroundStyle(.secondary)
        }
    }
}

/// Текст только для чтения: прокрутка и выделение.
private struct ReadOnlyTextView: NSViewRepresentable {
    let attributed: NSAttributedString

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.hasVerticalScroller = true
        if let text = scroll.documentView as? NSTextView {
            text.isEditable = false
            text.isSelectable = true
            text.drawsBackground = false
            text.textContainerInset = NSSize(width: 2, height: 4)
            text.textStorage?.setAttributedString(attributed)
        }
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        (scroll.documentView as? NSTextView)?.textStorage?.setAttributedString(attributed)
    }
}

/// Быстрый просмотр файла внутри окна предпросмотра.
private struct QuickLookView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> QLPreviewView {
        let view = QLPreviewView(frame: .zero, style: .normal)!
        view.shouldCloseWithWindow = true
        view.previewItem = url as NSURL
        return view
    }

    func updateNSView(_ view: QLPreviewView, context: Context) {
        if (view.previewItem as? NSURL) as URL? != url { view.previewItem = url as NSURL }
    }
}
