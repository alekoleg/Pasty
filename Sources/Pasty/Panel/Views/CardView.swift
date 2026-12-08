import PastyCore
import SwiftUI

/// Карточка записи 148×172 в стиле «Стекло».
struct CardView: View {
    static let size = CGSize(width: 148, height: 172)

    let item: ClipItem
    let index: Int
    let isSelected: Bool
    var isRenaming = false
    let images: ImageCache
    let pinboards: [Pinboard]
    let actions: ShelfActions
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            if isRenaming, let id = item.id {
                InlineRenameField(initial: item.title ?? "", placeholder: "Название") {
                    actions.commitRename(.item(id), $0)
                }
                .font(.system(size: 12, weight: .semibold))
                .padding(.horizontal, 10)
                .padding(.bottom, 2)
            } else if let title = item.title {
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 2)
            }
            CardBody(item: item, images: images)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            footer
        }
        .frame(width: Self.size.width, height: Self.size.height)
        .background(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .fill(scheme == .dark ? Color(white: 0.17).opacity(0.92) : Color.white.opacity(0.9))
        )
        .clipShape(RoundedRectangle(cornerRadius: 13, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 13, style: .continuous)
                .strokeBorder(isSelected ? Color.accentColor : Color.primary.opacity(0.06), lineWidth: isSelected ? 3 : 0.5)
        )
        .shadow(color: .black.opacity(isSelected ? 0.22 : 0.12), radius: isSelected ? 9 : 6, y: 3)
        .scaleEffect(isSelected ? 1.0 : 0.985)
        .animation(.easeOut(duration: 0.12), value: isSelected)
        .contentShape(RoundedRectangle(cornerRadius: 13))
        .gesture(TapGesture(count: 2).onEnded { actions.paste(item, false) }
            .exclusively(before: TapGesture().onEnded { actions.select(index) }))
        .draggable(String(item.id ?? -1))
        .contextMenu { contextMenu }
    }

    private var header: some View {
        HStack(spacing: 6) {
            sourceIcon
            Text(sourceName)
                .font(.system(size: 10.5, weight: .medium))
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 2)
            if item.source == .iphone {
                Text("iPhone")
                    .font(.system(size: 9.5, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .foregroundStyle(Color(hex: "#0A64D6"))
                    .background(Capsule().fill(Color(hex: "#0A84FF").opacity(scheme == .dark ? 0.25 : 0.12)))
            }
        }
        .padding(.horizontal, 9)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    @ViewBuilder private var sourceIcon: some View {
        if item.source == .iphone {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Color(white: 0.12))
                .frame(width: 18, height: 18)
                .overlay(Image(systemName: "iphone").font(.system(size: 10, weight: .semibold)).foregroundStyle(.white))
        } else if let icon = images.appIcon(bundleID: item.appBundleID) {
            Image(nsImage: icon).resizable().frame(width: 18, height: 18)
        } else {
            RoundedRectangle(cornerRadius: 5, style: .continuous)
                .fill(Color.secondary.opacity(0.3))
                .frame(width: 18, height: 18)
        }
    }

    private var sourceName: String {
        if item.source == .iphone { return kindTitle }
        return item.appName ?? kindTitle
    }

    private var kindTitle: String {
        switch item.kind {
        case .text, .richText: "Текст"
        case .link: "Ссылка"
        case .image: "Картинка"
        case .file: "Файл"
        case .color: "Цвет"
        case .placeholder: "Пропущено"
        }
    }

    private var footer: some View {
        HStack(spacing: 4) {
            Text(RelativeTime.string(for: item.lastCopiedAt)).lineLimit(1)
            if let detail { Text("·"); Text(detail).lineLimit(1).truncationMode(.middle) }
            Spacer(minLength: 0)
            if index < 9 {
                Text("⌘\(index + 1)").opacity(0.7)
            }
        }
        .font(.system(size: 9.5))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 10)
        .padding(.bottom, 7)
        .padding(.top, 4)
    }

    private var detail: String? {
        switch item.kind {
        case .file:
            guard item.fileCount > 1 else { return nil }
            return "\(item.fileCount) " + RussianPlural.form(item.fileCount, one: "файл", few: "файла", many: "файлов")
        case .text, .richText:
            return item.byteSize > 2000 ? ByteSize.string(item.byteSize) : nil
        default:
            return nil
        }
    }

    @ViewBuilder private var contextMenu: some View {
        Button("Вставить") { actions.paste(item, false) }
        Button("Вставить без форматирования") { actions.paste(item, true) }
        Button("Копировать") { actions.contextMenu.copy(item) }
        if item.linkURL != nil || item.kind == .file {
            Button("Открыть") { actions.contextMenu.open(item) }
        }
        Divider()
        if [.text, .richText, .link, .color].contains(item.kind) {
            Button("Изменить…") { actions.contextMenu.edit(item) }
        }
        Button("Переименовать…") { actions.contextMenu.rename(item) }
        if !pinboards.isEmpty {
            let pinned = actions.contextMenu.pinboardIDs(item)
            Menu("Закрепить в подборке") {
                ForEach(pinboards) { board in
                    Button {
                        actions.contextMenu.togglePin(item, board)
                    } label: {
                        if pinned.contains(board.id ?? -1) { Label(board.name, systemImage: "checkmark") } else { Text(board.name) }
                    }
                }
            }
        }
        Button("Добавить в стопку") { actions.contextMenu.addToStack(item) }
        Divider()
        Button("Удалить", role: .destructive) { actions.contextMenu.delete(item) }
    }
}


/// Поле переименования прямо на карточке или вкладке. Enter или потеря фокуса сохраняют.
struct InlineRenameField: View {
    let initial: String
    let placeholder: String
    let commit: (String) -> Void
    @State private var text = ""
    @FocusState private var focused: Bool

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.plain)
            .focused($focused)
            .onSubmit { commit(text) }
            .onChange(of: focused) { _, isFocused in if !isFocused { commit(text) } }
            .onAppear {
                text = initial
                DispatchQueue.main.async { focused = true }
            }
    }
}
