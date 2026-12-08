import PastyCore
import SwiftUI

/// Содержимое панели истории: заголовок и лента карточек.
struct ShelfView: View {
    @Bindable var model: ShelfModel
    let images: ImageCache
    let actions: ShelfActions
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HeaderBar(model: model, actions: actions, searchFocused: $searchFocused)
            if model.items.isEmpty {
                emptyState
            } else {
                cards
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 14)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .onChange(of: model.focus) { _, focus in searchFocused = focus == .search }
        .onChange(of: searchFocused) { _, focused in
            if focused { model.focus = .search } else if model.focus == .search { model.focus = .cards }
        }
    }

    private var cards: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: 12) {
                    ForEach(Array(model.items.enumerated()), id: \.element.id) { index, item in
                        CardView(item: item, index: index, isSelected: index == model.selectedIndex,
                                 isRenaming: model.renaming == .item(item.id ?? -1),
                                 images: images, pinboards: model.pinboards, actions: actions)
                            .id(item.id)
                            .onAppear { model.loadMoreIfNeeded(visibleIndex: index) }
                    }
                }
                .padding(.horizontal, 4)
                .padding(.vertical, 5)
            }
            .onChange(of: model.selectedIndex) { _, _ in
                guard let id = model.selectedItem?.id else { return }
                withAnimation(.easeOut(duration: 0.15)) { proxy.scrollTo(id) }
            }
            .onChange(of: model.items.first?.id) { _, first in
                if let first { proxy.scrollTo(first, anchor: .leading) }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: model.searchText.isEmpty && !model.hasActiveFilters ? "list.clipboard" : "magnifyingglass")
                .font(.system(size: 30, weight: .light))
            Text(emptyText)
                .font(.system(size: 13))
        }
        .foregroundStyle(.secondary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var emptyText: String {
        if !model.searchText.isEmpty || model.hasActiveFilters { return "Ничего не найдено" }
        if case .pinboard = model.tab { return "Перетащите сюда карточку, чтобы закрепить её" }
        return "Здесь появится всё, что вы скопируете"
    }
}
