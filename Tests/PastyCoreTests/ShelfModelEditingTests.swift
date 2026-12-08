import Foundation
import Testing
@testable import PastyCore

@MainActor @Suite struct ShelfModelEditingTests {
    let store: HistoryStore
    let m: ShelfModel

    init() throws {
        store = try memStore()
        for i in 0..<3 { try store.save(text("запись \(i)"), at: t0 + Double(i)) }
        m = ShelfModel(store: store)
    }

    @Test func renameItemUpdatesTitleAndEndsRenaming() throws {
        let id = try #require(m.items[0].id)
        m.renaming = .item(id)
        m.renameItem(id: id, title: "  Важное  ")
        #expect(m.items[0].title == "Важное")
        #expect(m.renaming == nil)
        m.renameItem(id: id, title: "   ")
        #expect(m.items[0].title == nil)
    }

    @Test func updateTextIsSearchable() throws {
        let id = try #require(m.items[1].id)
        m.updateText(id: id, text: "совершенно новый текст")
        m.searchText = "совершенно"
        #expect(m.items.map(\.id) == [id])
    }

    @Test func undoRevertsEditWithKindRepresentationsAndSearch() throws {
        let id = try store.insertedID(classify(string: "https://example.com/page")!, at: t0 + 10)
        m.reload()
        let before = try #require(try store.item(id: id))
        let beforeUTIs = try store.representations(for: id).map(\.uti)
        m.updateText(id: id, text: "совершенно новый текст")
        #expect(try store.item(id: id)?.kind == .text)
        #expect(m.undo())
        let after = try #require(try store.item(id: id))
        #expect(after.kind == before.kind)
        #expect(after.previewText == before.previewText)
        #expect(after.linkURL == before.linkURL)
        #expect(!after.isEdited)
        #expect(try store.representations(for: id).map(\.uti) == beforeUTIs)
        #expect(m.selectedItem?.id == id)
        m.searchText = "совершенно"
        #expect(m.items.isEmpty)
        m.searchText = "example"
        #expect(m.items.map(\.id) == [id])
    }

    @Test func clearUndoForgetsDeletesAndEdits() throws {
        let id = try #require(m.items[0].id)
        m.updateText(id: id, text: "правка")
        m.deleteSelected()
        m.clearUndo()
        #expect(!m.undo())
    }

    @Test func createPinboardUsesNextPaletteColorAndStartsRenaming() throws {
        let first = try #require(m.createPinboard())
        let second = try #require(m.createPinboard())
        #expect(first.name == "Новая подборка")
        #expect(first.colorHex == Pinboard.palette[0])
        #expect(second.colorHex == Pinboard.palette[1])
        #expect(m.pinboards.count == 2)
        #expect(m.renaming == .pinboard(try #require(second.id)))
    }

    @Test func renameRecolorDeletePinboard() throws {
        let board = try #require(m.createPinboard())
        let id = try #require(board.id)
        m.renamePinboard(id: id, name: " Код ")
        #expect(m.pinboards[0].name == "Код")
        m.renamePinboard(id: id, name: "  ")
        #expect(m.pinboards[0].name == "Код")
        m.recolorPinboard(id: id, colorHex: Pinboard.palette[3])
        #expect(m.pinboards[0].colorHex == Pinboard.palette[3])
        m.tab = .pinboard(id)
        m.deletePinboard(id: id)
        #expect(m.pinboards.isEmpty)
        #expect(m.tab == .history)
    }

    @Test func togglePinAddsAndRemoves() throws {
        let board = try #require(m.createPinboard())
        let boardID = try #require(board.id)
        let itemID = try #require(m.items[2].id)
        m.togglePin(itemID: itemID, pinboardID: boardID)
        #expect(m.pinboardIDs(for: itemID) == [boardID])
        m.tab = .pinboard(boardID)
        #expect(m.items.map(\.id) == [itemID])
        m.togglePin(itemID: itemID, pinboardID: boardID)
        #expect(m.pinboardIDs(for: itemID).isEmpty)
        #expect(m.items.isEmpty)
    }

    @Test func pinIsIdempotent() throws {
        let boardID = try #require(m.createPinboard()?.id)
        let itemID = try #require(m.items[0].id)
        m.pin(itemID: itemID, pinboardID: boardID)
        m.pin(itemID: itemID, pinboardID: boardID)
        #expect(m.pinboardIDs(for: itemID) == [boardID])
    }
}
