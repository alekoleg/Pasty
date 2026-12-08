import Foundation
import Testing
@testable import PastyCore

@MainActor @Suite struct PasteStackSessionTests {

    func saved(_ id: Int64) -> MonitorEvent { .saved(id: id, result: .inserted(id), kind: .text) }

    @Test func inactiveSessionIgnoresCopies() {
        let s = PasteStackSession()
        var writes: [Int64] = []
        s.writeHead = { writes.append($0) }
        s.handle(saved(1))
        #expect(s.stack.isEmpty)
        #expect(writes.isEmpty)
    }

    @Test func activeSessionQueuesCopiesAndKeepsHeadOnPasteboard() {
        let s = PasteStackSession()
        var writes: [Int64] = []
        s.writeHead = { writes.append($0) }
        s.start()
        s.handle(saved(1))
        s.handle(saved(2))
        s.handle(.saved(id: 3, result: .bumped(3), kind: .text))
        #expect(s.stack.ids == [1, 2, 3])
        #expect(writes == [1, 1, 1])
    }

    @Test func placeholdersAndSkipsAreIgnored() {
        let s = PasteStackSession()
        s.start()
        s.handle(.placeholder(id: 5))
        s.handle(.skipped(.concealed))
        #expect(s.stack.isEmpty)
        #expect(s.isActive)
    }

    @Test func pastesInOrderThenFinishes() {
        let s = PasteStackSession()
        var writes: [Int64] = []
        var finished = 0
        s.writeHead = { writes.append($0) }
        s.onFinish = { finished += 1 }
        s.start()
        for id in [1, 2, 3] as [Int64] { s.add(id) }
        writes.removeAll()
        s.didPaste()
        #expect(writes == [2])
        s.didPaste()
        #expect(writes == [2, 3])
        #expect(finished == 0)
        s.didPaste()
        #expect(writes == [2, 3])
        #expect(!s.isActive)
        #expect(finished == 1)
    }

    @Test func pasteWithEmptyStackDoesNothing() {
        let s = PasteStackSession()
        var finished = 0
        s.onFinish = { finished += 1 }
        s.start()
        s.didPaste()
        #expect(s.isActive)
        #expect(finished == 0)
    }

    @Test func stopClearsStack() {
        let s = PasteStackSession()
        s.start()
        s.add(1)
        s.stop()
        #expect(!s.isActive)
        #expect(s.stack.isEmpty)
        s.didPaste()
        #expect(s.stack.isEmpty)
    }
}
