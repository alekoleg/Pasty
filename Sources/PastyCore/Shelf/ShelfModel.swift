import Foundation
import Observation
import os

public enum ShelfTab: Equatable, Hashable, Sendable {
    case history
    case pinboard(Int64)
}

public enum ShelfFocus: Sendable {
    case cards, search
}

/// Состояние панели истории: записи, выделение, поиск, фильтры, вкладки, отмена удаления.
@MainActor @Observable
public final class ShelfModel {
    @ObservationIgnored public let store: HistoryStore
    @ObservationIgnored private let pageSize: Int
    @ObservationIgnored private var hasMore = false
    @ObservationIgnored private var undoStack: [DeletedItem] = []
    @ObservationIgnored private let log = Logger(subsystem: "dev.local.pasty", category: "shelf")

    public private(set) var items: [ClipItem] = []
    public var selectedIndex = 0
    public private(set) var pinboards: [Pinboard] = []
    public var focus: ShelfFocus = .cards

    public var searchText = "" { didSet { if searchText != oldValue { reload() } } }
    public var kinds: Set<ItemKind> = [] { didSet { if kinds != oldValue { reload() } } }
    public var source: ItemSource? { didSet { if source != oldValue { reload() } } }
    public var appBundleID: String? { didSet { if appBundleID != oldValue { reload() } } }
    public var date: DateFilter? { didSet { if date != oldValue { reload() } } }
    public var tab: ShelfTab = .history { didSet { if tab != oldValue { reload() } } }

    public init(store: HistoryStore, pageSize: Int = 60) {
        self.store = store
        self.pageSize = pageSize
        reloadPinboards()
        reload()
    }

    public var query: HistoryQuery {
        var pinboardID: Int64?
        if case .pinboard(let id) = tab { pinboardID = id }
        return HistoryQuery(text: searchText, kinds: kinds, source: source, appBundleID: appBundleID,
                            date: date, pinboardID: pinboardID)
    }

    public var hasActiveFilters: Bool {
        !kinds.isEmpty || source != nil || appBundleID != nil || date != nil
    }

    public var selectedItem: ClipItem? {
        items.indices.contains(selectedIndex) ? items[selectedIndex] : nil
    }

    public func reload() {
        do {
            items = try store.fetch(query, limit: pageSize, offset: 0)
            hasMore = items.count == pageSize
        } catch {
            log.error("Не удалось загрузить историю: \(error.localizedDescription, privacy: .public)")
            items = []
            hasMore = false
        }
        selectedIndex = 0
    }

    public func reloadPinboards() {
        pinboards = (try? store.pinboards()) ?? []
        if case .pinboard(let id) = tab, !pinboards.contains(where: { $0.id == id }) {
            tab = .history
        }
    }

    public func loadMoreIfNeeded(visibleIndex: Int) {
        guard hasMore, visibleIndex >= items.count - 10 else { return }
        do {
            let more = try store.fetch(query, limit: pageSize, offset: items.count)
            items.append(contentsOf: more)
            hasMore = more.count == pageSize
        } catch {
            hasMore = false
        }
    }

    public func moveSelection(by delta: Int) {
        guard !items.isEmpty else { selectedIndex = 0; return }
        selectedIndex = min(max(selectedIndex + delta, 0), items.count - 1)
        loadMoreIfNeeded(visibleIndex: selectedIndex)
    }

    public func selectFirst() { selectedIndex = 0 }

    public func selectLast() {
        selectedIndex = max(items.count - 1, 0)
        loadMoreIfNeeded(visibleIndex: selectedIndex)
    }

    /// Запись для ⌘1–⌘9.
    public func quickPasteItem(_ n: Int) -> ClipItem? {
        guard (1...9).contains(n), items.indices.contains(n - 1) else { return nil }
        return items[n - 1]
    }

    public var tabs: [ShelfTab] {
        [.history] + pinboards.compactMap { $0.id.map(ShelfTab.pinboard) }
    }

    public func nextTab() { shiftTab(by: 1) }
    public func previousTab() { shiftTab(by: -1) }

    private func shiftTab(by delta: Int) {
        let all = tabs
        let index = all.firstIndex(of: tab) ?? 0
        tab = all[(index + delta + all.count) % all.count]
    }

    /// Чип типа: выбирает один тип, повторное нажатие снимает. «Текст» включает и форматированный.
    public func toggleKind(_ kind: ItemKind) {
        let group: Set<ItemKind> = (kind == .text || kind == .richText) ? [.text, .richText] : [kind]
        kinds = kinds == group ? [] : group
    }

    /// Чип «Все»: снимает фильтры, текст поиска остаётся.
    public func clearFilters() {
        kinds = []
        source = nil
        appBundleID = nil
        date = nil
    }

    public func deleteSelected() {
        guard let id = selectedItem?.id else { return }
        do {
            let deleted = try store.delete(id: id)
            undoStack.append(deleted)
            if undoStack.count > 20 { undoStack.removeFirst() }
            items.remove(at: selectedIndex)
            selectedIndex = min(selectedIndex, max(items.count - 1, 0))
        } catch {
            log.error("Не удалось удалить запись: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Возвращает последнюю удалённую запись. false, если отменять нечего.
    public func undo() -> Bool {
        guard let last = undoStack.popLast() else { return false }
        do {
            try store.restore(last)
        } catch {
            log.error("Не удалось вернуть запись: \(error.localizedDescription, privacy: .public)")
            return false
        }
        reload()
        if let index = items.firstIndex(where: { $0.id == last.item.id }) { selectedIndex = index }
        return true
    }

    /// Esc: сначала очищает поиск. Возвращает false, если очищать было нечего.
    public func clearSearchOrReturnFalse() -> Bool {
        guard !searchText.isEmpty else { return false }
        searchText = ""
        return true
    }
}
