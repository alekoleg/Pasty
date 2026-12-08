import Foundation
import Testing
@testable import PastyCore

@MainActor @Suite struct ShelfModelTests {
    let store: HistoryStore

    init() throws {
        store = try memStore()
    }

    func seeded(_ n: Int = 100) throws -> ShelfModel {
        for i in 0..<n { try store.save(text(i % 3 == 0 ? "git команда \(i)" : "заметка \(i)"), at: t0 + Double(i)) }
        return ShelfModel(store: store, pageSize: 60)
    }

    @Test func loadsFirstPageAndMore() throws {
        let m = try seeded()
        #expect(m.items.count == 60)
        m.loadMoreIfNeeded(visibleIndex: 30)
        #expect(m.items.count == 60)
        m.loadMoreIfNeeded(visibleIndex: 55)
        #expect(m.items.count == 100)
        m.loadMoreIfNeeded(visibleIndex: 95)
        #expect(m.items.count == 100)
    }

    @Test func selectionClamps() throws {
        let m = try seeded(10)
        m.moveSelection(by: -1)
        #expect(m.selectedIndex == 0)
        m.moveSelection(by: 3)
        #expect(m.selectedIndex == 3)
        m.selectLast()
        m.moveSelection(by: 1)
        #expect(m.selectedIndex == 9)
        m.selectFirst()
        #expect(m.selectedItem?.id == m.items[0].id)
    }

    @Test func emptyModelIsSafe() throws {
        let m = ShelfModel(store: store)
        m.moveSelection(by: 1)
        #expect(m.selectedItem == nil)
        #expect(m.quickPasteItem(1) == nil)
        m.deleteSelected()
        #expect(!m.undo())
    }

    @Test func quickPaste() throws {
        let m = try seeded(10)
        #expect(m.quickPasteItem(3)?.id == m.items[2].id)
        #expect(m.quickPasteItem(0) == nil)
        #expect(m.quickPasteItem(10) == nil)
    }

    @Test func searchReloadsAndResetsSelection() throws {
        let m = try seeded()
        m.selectedIndex = 5
        m.searchText = "git"
        #expect(m.selectedIndex == 0)
        #expect(!m.items.isEmpty)
        #expect(m.items.allSatisfy { $0.searchText.localizedCaseInsensitiveContains("git") })
    }

    @Test func kindChipIsSingleSelectToggle() throws {
        try store.save(text("https://example.com"), at: t0)
        try store.save(text("просто"), at: t0 + 1)
        let m = ShelfModel(store: store)
        m.toggleKind(.link)
        #expect(m.kinds == [.link])
        #expect(m.items.map(\.kind) == [.link])
        m.toggleKind(.text)
        #expect(m.kinds == [.text, .richText])
        m.toggleKind(.text)
        #expect(m.kinds.isEmpty)
        #expect(m.items.count == 2)
    }

    @Test func iphoneFilterAndClear() throws {
        try store.save(text("мак"), source: .mac, at: t0)
        try store.save(text("телефон"), source: .iphone, at: t0 + 1)
        let m = ShelfModel(store: store)
        m.source = .iphone
        #expect(m.items.map(\.previewText) == ["телефон"])
        m.searchText = "тел"
        m.clearFilters()
        #expect(m.items.count == 1)
        #expect(m.source == nil)
        #expect(m.hasActiveFilters == false)
    }

    @Test func tabsCycle() throws {
        let m = try seeded(5)
        let b1 = try store.createPinboard(name: "1", colorHex: "#0A84FF").id!
        let b2 = try store.createPinboard(name: "2", colorHex: "#0A84FF").id!
        m.reloadPinboards()
        m.nextTab()
        #expect(m.tab == .pinboard(b1))
        m.nextTab()
        m.nextTab()
        #expect(m.tab == .history)
        m.previousTab()
        #expect(m.tab == .pinboard(b2))
    }

    @Test func pinboardTabShowsPinned() throws {
        let m = try seeded(5)
        let b = try store.createPinboard(name: "Код", colorHex: "#0A84FF").id!
        try store.pin(itemID: m.items[2].id!, to: b)
        m.reloadPinboards()
        m.tab = .pinboard(b)
        #expect(m.items.count == 1)
    }

    @Test func deletedPinboardTabFallsBackToHistory() throws {
        let m = try seeded(5)
        let b = try store.createPinboard(name: "Код", colorHex: "#0A84FF").id!
        m.reloadPinboards()
        m.tab = .pinboard(b)
        try store.deletePinboard(id: b)
        m.reloadPinboards()
        #expect(m.tab == .history)
    }

    @Test func deleteUndo() throws {
        let m = try seeded(5)
        m.moveSelection(by: 2)
        let id = try #require(m.selectedItem?.id)
        m.deleteSelected()
        #expect(!m.items.contains { $0.id == id })
        #expect(m.selectedIndex == 2)
        #expect(m.undo())
        #expect(m.items.contains { $0.id == id })
        #expect(!m.undo())
    }

    @Test func escClearsSearchFirst() throws {
        let m = try seeded(5)
        m.searchText = "a"
        #expect(m.clearSearchOrReturnFalse())
        #expect(m.searchText == "")
        #expect(!m.clearSearchOrReturnFalse())
    }
}
