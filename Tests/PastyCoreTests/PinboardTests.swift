import Foundation
import Testing
@testable import PastyCore

@Suite struct PinboardTests {
    let s: HistoryStore
    init() throws { s = try memStore() }

    @Test func createListsInOrder() throws {
        let a = try s.createPinboard(name: "Код", colorHex: "#0A84FF")
        let b = try s.createPinboard(name: "Адреса", colorHex: "#30D158")
        #expect(try s.pinboards().map(\.name) == ["Код", "Адреса"])
        #expect(b.sortOrder > a.sortOrder)
    }

    @Test func pinAndListBoard() throws {
        let a = try s.insertedID(text("a"), at: t0)
        _ = try s.insertedID(text("b"), at: t0 + 1)
        let board = try s.createPinboard(name: "Код", colorHex: "#0A84FF")
        try s.pin(itemID: a, to: board.id!)
        try s.pin(itemID: a, to: board.id!)
        #expect(try s.fetch(HistoryQuery(pinboardID: board.id), limit: 10, offset: 0).map(\.id) == [a])
    }

    @Test func itemInTwoBoards() throws {
        let a = try s.insertedID(text("a"))
        let b1 = try s.createPinboard(name: "1", colorHex: "#0A84FF").id!
        let b2 = try s.createPinboard(name: "2", colorHex: "#0A84FF").id!
        try s.pin(itemID: a, to: b1)
        try s.pin(itemID: a, to: b2)
        #expect(try s.pinboardIDs(for: a) == [b1, b2])
        try s.unpin(itemID: a, from: b1)
        #expect(try s.pinboardIDs(for: a) == [b2])
    }

    @Test func renameAndRecolor() throws {
        var board = try s.createPinboard(name: "Новая подборка", colorHex: "#0A84FF")
        board.name = "Код"
        board.colorHex = "#FF375F"
        try s.updatePinboard(board)
        #expect(try s.pinboards() == [board])
    }

    @Test func deleteBoardKeepsItems() throws {
        let a = try s.insertedID(text("a"))
        let b = try s.createPinboard(name: "Код", colorHex: "#0A84FF").id!
        try s.pin(itemID: a, to: b)
        try s.deletePinboard(id: b)
        #expect(try s.item(id: a) != nil)
        #expect(try s.pinboards().isEmpty)
        #expect(try s.pinboardIDs(for: a).isEmpty)
    }
}
