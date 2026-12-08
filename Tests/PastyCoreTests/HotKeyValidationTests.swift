import Foundation
import Testing
@testable import PastyCore

@Suite struct HotKeyValidationTests {
    @Test func acceptsCommandOptionOrControl() {
        #expect(HotKeyCombo(keyCode: 9, modifiers: [.option, .command]).validationError(other: .defaultStack) == nil)
        #expect(HotKeyCombo(keyCode: 9, modifiers: [.control]).validationError(other: .defaultStack) == nil)
    }

    @Test func rejectsShiftOnlyAndBareKeys() {
        #expect(HotKeyCombo(keyCode: 9, modifiers: [.shift]).validationError(other: .defaultStack)
                == "Добавьте ⌘, ⌥ или ⌃")
        #expect(HotKeyCombo(keyCode: 9, modifiers: []).validationError(other: .defaultStack)
                == "Добавьте ⌘, ⌥ или ⌃")
    }

    @Test func rejectsTheOtherShortcut() {
        #expect(HotKeyCombo.defaultStack.validationError(other: .defaultStack) == "Это сочетание уже занято")
    }
}

@Suite struct PauseStatusTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)
    var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Moscow")!
        return c
    }

    @Test func notPaused() {
        #expect(PauseStatus.title(pausedUntil: nil, now: now, calendar: calendar) == nil)
        #expect(PauseStatus.title(pausedUntil: now.addingTimeInterval(-1), now: now, calendar: calendar) == nil)
    }

    @Test func pausedUntilTime() {
        // 1_800_000_000 = 2027-01-15 08:00 UTC = 11:00 МСК
        let title = PauseStatus.title(pausedUntil: now.addingTimeInterval(15 * 60), now: now, calendar: calendar)
        #expect(title == "Пауза до 11:15")
    }

    @Test func pausedUntilResume() {
        #expect(PauseStatus.title(pausedUntil: .distantFuture, now: now, calendar: calendar) == "Пауза до возобновления")
    }
}

@Suite struct HotKeyMenuTests {
    @Test func keyEquivalentIsLowercaseLetter() {
        #expect(HotKeyCombo.defaultPanel.keyEquivalent == "v")
        #expect(HotKeyCombo(keyCode: 18, modifiers: [.command]).keyEquivalent == "1")
        #expect(HotKeyCombo(keyCode: 49, modifiers: [.command]).keyEquivalent == " ")
        #expect(HotKeyCombo(keyCode: 122, modifiers: [.command]).keyEquivalent == "")
    }

    @Test func menuModifiersMatchCombo() {
        #expect(HotKeyCombo.defaultPanel.eventFlags == [.command, .shift])
        #expect(HotKeyCombo(keyCode: 9, modifiers: [.option, .control]).eventFlags == [.option, .control])
    }
}
