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

    /// Буфер с подменённым счётчиком изменений: writeHead сдвигает счётчик, как настоящая запись.
    func sessionWithCounter() -> (PasteStackSession, Counter) {
        let s = PasteStackSession()
        let c = Counter()
        s.changeCount = { c.count }
        s.isOwnContent = { c.own }
        s.writeHead = { c.writes.append($0); c.count += 1; c.own = true }
        return (s, c)
    }

    final class Counter {
        var count = 10
        var own = true
        var writes: [Int64] = []
    }

    @Test func foreignCopyBeforePasteKeepsHeadInQueue() {
        let (s, c) = sessionWithCounter()
        s.start()
        s.add(1)
        s.add(2)
        c.writes.removeAll()
        // Пользователь скопировал новое, монитор ещё не успел это заметить.
        c.count += 1
        c.own = false
        s.didPaste()
        #expect(s.stack.ids == [1, 2])
        #expect(c.writes.isEmpty)
    }

    @Test func pasteFromHistoryRestoresHeadWithoutPopping() {
        let (s, c) = sessionWithCounter()
        s.start()
        s.add(1)
        s.add(2)
        c.writes.removeAll()
        // Pasty положил в буфер запись из истории и нажал ⌘V за пользователя.
        c.count += 1
        c.own = true
        s.didPaste()
        #expect(s.stack.ids == [1, 2])
        #expect(c.writes == [1])
        // Следующая ⌘V уже вставила первую запись стопки.
        s.didPaste()
        #expect(s.stack.ids == [2])
        #expect(c.writes == [1, 2])
    }
}

@Suite struct PasteKeystrokeTests {
    let hotKeys = [HotKeyCombo.defaultPanel, HotKeyCombo.defaultStack]

    @Test func commandVCounts() {
        #expect(PasteKeystroke.counts(keyCode: 9, modifiers: [.command], hotKeys: hotKeys, pastyWindowIsKey: false))
    }

    @Test func panelHotKeyIsNotAPaste() {
        #expect(!PasteKeystroke.counts(keyCode: 9, modifiers: [.command, .shift], hotKeys: hotKeys, pastyWindowIsKey: false))
    }

    @Test func optionCommandVCountsUnlessItIsAHotKey() {
        #expect(PasteKeystroke.counts(keyCode: 9, modifiers: [.command, .option], hotKeys: hotKeys, pastyWindowIsKey: false))
        let custom = [HotKeyCombo(keyCode: 9, modifiers: [.command, .option])]
        #expect(!PasteKeystroke.counts(keyCode: 9, modifiers: [.command, .option], hotKeys: custom, pastyWindowIsKey: false))
    }

    @Test func controlAndOtherKeysAreNotPastes() {
        #expect(!PasteKeystroke.counts(keyCode: 9, modifiers: [.command, .control], hotKeys: hotKeys, pastyWindowIsKey: false))
        #expect(!PasteKeystroke.counts(keyCode: 9, modifiers: [], hotKeys: hotKeys, pastyWindowIsKey: false))
        #expect(!PasteKeystroke.counts(keyCode: 8, modifiers: [.command], hotKeys: hotKeys, pastyWindowIsKey: false))
    }

    @Test func pasteIntoPastyWindowIsNotCounted() {
        #expect(!PasteKeystroke.counts(keyCode: 9, modifiers: [.command], hotKeys: hotKeys, pastyWindowIsKey: true))
    }
}
