import PastyCore
import SwiftUI

/// Верхняя строка: поиск, фильтры, вкладки подборок.
struct HeaderBar: View {
    @Bindable var model: ShelfModel
    let actions: ShelfActions

    var body: some View {
        HStack(spacing: 10) {
            searchField
            chips
            filterMenu
            Spacer(minLength: 12)
            tabs
        }
        .frame(height: 28)
    }

    private var searchField: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            SearchField(text: $model.searchText, isFocused: model.focus == .search) { focused in
                if focused {
                    model.focus = .search
                } else if model.focus == .search {
                    model.focus = .cards
                }
            }
            if !model.searchText.isEmpty {
                Button {
                    model.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill").foregroundStyle(.secondary)
                }
                .buttonStyle(.plain)
            }
        }
        .font(.system(size: 13))
        .padding(.horizontal, 10)
        .frame(width: 220, height: 28)
        .background(.background.opacity(0.55), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(model.focus == .search ? 0.8 : 0), lineWidth: 1.5)
        )
    }

    private var chips: some View {
        HStack(spacing: 6) {
            Chip(title: "Все", isOn: !model.hasActiveFilters) { model.clearFilters() }
            Chip(title: "iPhone", symbol: "iphone", isOn: model.source == .iphone) {
                model.source = model.source == .iphone ? nil : .iphone
            }
            Chip(title: "Текст", isOn: model.kinds.contains(.text)) { model.toggleKind(.text) }
            Chip(title: "Ссылки", isOn: model.kinds == [.link]) { model.toggleKind(.link) }
            Chip(title: "Картинки", isOn: model.kinds == [.image]) { model.toggleKind(.image) }
            Chip(title: "Файлы", isOn: model.kinds == [.file]) { model.toggleKind(.file) }
            Chip(title: "Цвета", isOn: model.kinds == [.color]) { model.toggleKind(.color) }
        }
    }

    private var filterMenu: some View {
        Menu {
            Section("Приложение") {
                ForEach((try? model.store.sourceApps()) ?? [], id: \.bundleID) { app in
                    Button {
                        model.appBundleID = model.appBundleID == app.bundleID ? nil : app.bundleID
                    } label: {
                        if model.appBundleID == app.bundleID { Label(app.name, systemImage: "checkmark") } else { Text(app.name) }
                    }
                }
            }
            Section("Дата") {
                ForEach(DateFilter.allCases, id: \.self) { filter in
                    Button {
                        model.date = model.date == filter ? nil : filter
                    } label: {
                        if model.date == filter { Label(filter.title, systemImage: "checkmark") } else { Text(filter.title) }
                    }
                }
            }
            if model.hasActiveFilters {
                Divider()
                Button("Сбросить фильтры") { model.clearFilters() }
            }
        } label: {
            Image(systemName: model.appBundleID != nil || model.date != nil
                  ? "line.3.horizontal.decrease.circle.fill" : "line.3.horizontal.decrease.circle")
                .font(.system(size: 15))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .help("Приложение и дата")
    }

    private var tabs: some View {
        HStack(spacing: 4) {
            TabLabel(title: "История", color: nil, isOn: model.tab == .history) { model.tab = .history }
            ForEach(model.pinboards) { board in
                if let id = board.id, model.renaming == .pinboard(id) {
                    HStack(spacing: 5) {
                        Circle().fill(Color(hex: board.colorHex)).frame(width: 7, height: 7)
                        InlineRenameField(initial: board.name, placeholder: "Название") {
                            actions.commitRename(.pinboard(id), $0)
                        }
                        .font(.system(size: 12, weight: .semibold))
                        .frame(width: 120)
                    }
                    .padding(.horizontal, 8)
                    .frame(height: 24)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
                } else {
                TabLabel(title: board.name, color: Color(hex: board.colorHex), isOn: model.tab == .pinboard(board.id ?? -1)) {
                    model.tab = .pinboard(board.id ?? -1)
                }
                .dropDestination(for: String.self) { ids, _ in
                    for id in ids.compactMap(Int64.init) { actions.contextMenu.dropOnPinboard(id, board) }
                    return true
                }
                .contextMenu {
                    Button("Переименовать") { actions.contextMenu.renamePinboard(board) }
                    Menu("Цвет") {
                        ForEach(Pinboard.palette, id: \.self) { hex in
                            Button {
                                actions.contextMenu.recolorPinboard(board, hex)
                            } label: {
                                Label(hex, systemImage: board.colorHex == hex ? "checkmark.circle.fill" : "circle.fill")
                            }
                        }
                    }
                    Divider()
                    Button("Удалить подборку", role: .destructive) { actions.contextMenu.deletePinboard(board) }
                }
                }
            }
            Button {
                actions.newPinboard()
            } label: {
                Image(systemName: "plus")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: 24, height: 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Новая подборка")
        }
    }
}

private struct Chip: View {
    let title: String
    var symbol: String?
    let isOn: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        Button(action: action) {
            HStack(spacing: 4) {
                if let symbol { Image(systemName: symbol).font(.system(size: 10.5)) }
                Text(title)
            }
            .font(.system(size: 11.5, weight: .medium))
            .padding(.horizontal, 10)
            .frame(height: 24)
            .foregroundStyle(isOn ? (scheme == .dark ? Color.black : Color.white) : Color.primary)
            .background(
                Capsule().fill(isOn ? (scheme == .dark ? Color.white : Color.black.opacity(0.85))
                                    : Color.primary.opacity(0.07))
            )
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

private struct TabLabel: View {
    let title: String
    let color: Color?
    let isOn: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                if let color { Circle().fill(color).frame(width: 7, height: 7) }
                Text(title).lineLimit(1)
            }
            .font(.system(size: 12, weight: isOn ? .semibold : .regular))
            .foregroundStyle(isOn ? Color.primary : Color.secondary)
            .padding(.horizontal, 8)
            .frame(height: 24)
            .background(Capsule().fill(Color.primary.opacity(isOn ? 0.08 : 0)))
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
    }
}

extension Color {
    init(hex: String) {
        let c = HexColor.components(hex) ?? .init(red: 0.5, green: 0.5, blue: 0.5, alpha: 1)
        self.init(.sRGB, red: c.red, green: c.green, blue: c.blue, opacity: c.alpha)
    }
}
