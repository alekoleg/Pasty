import Foundation
import Testing
@testable import PastyCore

@Suite struct RetentionTests {
    @Test func pruneKeepsPinnedAndFresh() throws {
        let dir = TempDir()
        let s = try memStore(dir)
        let old = try s.insertedID(text(String(repeating: "o", count: 300_000)), at: t0)
        let oldPinned = try s.insertedID(text("старое закреплённое"), at: t0)
        let fresh = try s.insertedID(text("свежее"), at: t0 + 1000)
        let b = try s.createPinboard(name: "Код", colorHex: "#0A84FF").id!
        try s.pin(itemID: oldPinned, to: b)
        #expect(try s.prune(olderThan: t0 + 500) == 1)
        #expect(try s.item(id: old) == nil)
        #expect(try s.item(id: oldPinned) != nil)
        #expect(try s.item(id: fresh) != nil)
        #expect(dir.fileCount(in: "blobs") == 0)
    }

    @Test func clearKeepsPinned() throws {
        let s = try memStore()
        let a = try s.insertedID(text("a"))
        try s.save(text("b"))
        try s.save(text("c"))
        let b = try s.createPinboard(name: "Код", colorHex: "#0A84FF").id!
        try s.pin(itemID: a, to: b)
        try s.clearHistory()
        #expect(try s.count() == 1)
        #expect(try s.item(id: a) != nil)
    }
}
