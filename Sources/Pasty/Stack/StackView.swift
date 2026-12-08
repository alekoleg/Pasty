import PastyCore
import SwiftUI

/// Список стопки: первая запись уйдёт в следующий ⌘V.
struct StackView: View {
    let session: PasteStackSession
    let store: HistoryStore
    let close: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Image(systemName: "square.stack.3d.up.fill")
                    .foregroundStyle(.tint)
                Text("Стопка")
                    .font(.system(size: 13, weight: .semibold))
                if !session.stack.isEmpty {
                    Text(verbatim: "\(session.stack.ids.count)")
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 6).padding(.vertical, 1)
                        .background(Capsule().fill(Color.primary.opacity(0.1)))
                }
                Spacer()
                Button(action: close) {
                    Image(systemName: "xmark.circle.fill").font(.system(size: 15))
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .keyboardShortcut(.cancelAction)
                .help("Выйти из стопки")
            }

            if session.stack.isEmpty {
                Spacer()
                Text("Копируйте записи одну за другой. ⌘V вставит их в том же порядке.")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                Spacer()
            } else {
                ScrollView {
                    VStack(spacing: 6) {
                        ForEach(Array(session.stack.ids.enumerated()), id: \.element) { index, id in
                            StackRow(index: index, item: try? store.item(id: id), isNext: index == 0)
                        }
                    }
                }
            }

            Text("⌘V вставляет по очереди · Esc выйти")
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
        }
        .padding(14)
    }
}

private struct StackRow: View {
    let index: Int
    let item: ClipItem?
    let isNext: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text(verbatim: "\(index + 1)")
                .font(.system(size: 11, weight: .semibold, design: .rounded))
                .frame(width: 18, height: 18)
                .background(Circle().fill(isNext ? Color.accentColor : Color.primary.opacity(0.1)))
                .foregroundStyle(isNext ? Color.white : Color.primary)
            Image(systemName: symbol)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text(text)
                .font(.system(size: 12))
                .lineLimit(2)
            Spacer(minLength: 0)
        }
        .padding(8)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(isNext ? Color.accentColor.opacity(0.16) : Color.primary.opacity(0.05))
        )
    }

    private var text: String {
        guard let item else { return "Запись удалена" }
        if let title = item.title { return title }
        switch item.kind {
        case .image: return "Картинка"
        case .file, .text, .richText, .link, .color, .placeholder:
            return item.previewText.isEmpty ? "Без текста" : item.previewText
        }
    }

    private var symbol: String {
        switch item?.kind {
        case .image: "photo"
        case .file: "doc"
        case .link: "link"
        case .color: "paintpalette"
        case .richText: "textformat"
        default: "text.alignleft"
        }
    }
}
