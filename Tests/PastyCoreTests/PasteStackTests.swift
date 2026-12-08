import Testing
@testable import PastyCore

@Suite struct PasteStackTests {
    @Test func fifo() {
        var s = PasteStack()
        s.push(1)
        s.push(2)
        s.push(1)
        #expect(s.ids == [1, 2])
        #expect(s.popFirst() == 1)
        #expect(s.head == 2)
        #expect(s.popFirst() == 2)
        #expect(s.isEmpty)
        #expect(s.popFirst() == nil)
    }

    @Test func remove() {
        var s = PasteStack()
        s.push(1)
        s.push(2)
        s.remove(1)
        #expect(s.head == 2)
    }
}
