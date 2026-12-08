import AppKit
import Testing
@testable import PastyCore

private func freshDefaults() -> UserDefaults {
    UserDefaults(suiteName: "pasty-tests-\(UUID().uuidString)")!
}

@MainActor @Suite struct SettingsTests {
    @Test func hotKeyDisplay() {
        #expect(HotKeyCombo.defaultPanel.displayString == "⇧⌘V")
        #expect(HotKeyCombo.defaultStack.displayString == "⇧⌘C")
        #expect(HotKeyCombo(keyCode: 9, modifiers: [.control, .option, .command]).displayString == "⌃⌥⌘V")
    }

    @Test func carbonModifiers() {
        #expect(HotKeyCombo.defaultPanel.carbonModifiers == 256 | 512)
    }

    @Test func modifiersFromEventFlags() {
        #expect(HotKeyCombo.Modifiers(eventFlags: [.command, .shift, .capsLock]) == [.command, .shift])
    }

    @Test func settingsPersist() {
        let d = freshDefaults()
        let a = AppSettings(defaults: d)
        a.retention = .week
        a.panelHotKey = HotKeyCombo(keyCode: 9, modifiers: [.option, .command])
        let b = AppSettings(defaults: d)
        #expect(b.retention == .week)
        #expect(b.panelHotKey.displayString == "⌥⌘V")
    }

    @Test func defaults() {
        let s = AppSettings(defaults: freshDefaults())
        #expect(s.ignoredBundleIDs.contains("com.apple.Passwords"))
        #expect(s.ignoredBundleIDs.contains("com.1password.1password"))
        #expect(s.launchAtLogin)
        #expect(s.skipConcealed && s.skipTransient && s.fetchLinkMetadata)
        #expect(s.retention == .forever)
        #expect(s.theme == .system)
        #expect(!s.didOnboard)
        #expect(s.panelHotKey == .defaultPanel)
    }

    @Test func launchAtLoginRegistersOnlyOnce() {
        let d = freshDefaults()
        let s = AppSettings(defaults: d)
        #expect(s.shouldRegisterLaunchAtLogin)
        s.didApplyLaunchAtLogin = true
        #expect(!s.shouldRegisterLaunchAtLogin)
        // После перезапуска Pasty не включает автозапуск снова, даже если его выключили в Системных настройках.
        #expect(!AppSettings(defaults: d).shouldRegisterLaunchAtLogin)
    }

    @Test func launchAtLoginOffNeverRegisters() {
        let s = AppSettings(defaults: freshDefaults())
        s.launchAtLogin = false
        #expect(!s.shouldRegisterLaunchAtLogin)
    }

    @Test func retentionCutoff() {
        let t = Date(timeIntervalSince1970: 1_000_000_000)
        #expect(RetentionPeriod.week.cutoff(now: t) == t.addingTimeInterval(-7 * 86400))
        #expect(RetentionPeriod.forever.cutoff(now: t) == nil)
        #expect(RetentionPeriod.forever.title == "Без ограничений")
    }

    @Test func pauseIndefinitely() {
        let s = AppSettings(defaults: freshDefaults())
        s.pause(for: nil)
        #expect(s.isPaused)
        #expect(s.privacyRules.isPaused)
        s.resume()
        #expect(!s.isPaused)
    }

    @Test func pauseExpires() {
        let s = AppSettings(defaults: freshDefaults())
        s.pausedUntil = Date().addingTimeInterval(-1)
        #expect(!s.isPaused)
    }
}
