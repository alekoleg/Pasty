import AppKit
import PastyCore
import SwiftUI

/// Обычное окно настроек. Приложение живёт без Dock, поэтому окно само активирует Pasty.
final class SettingsWindowController {
    private var window: NSWindow?
    private let settings: AppSettings
    private let store: HistoryStore
    private let actions: SettingsActions
    private let navigation = SettingsNavigation()

    init(settings: AppSettings, store: HistoryStore, actions: SettingsActions) {
        self.settings = settings
        self.store = store
        self.actions = actions
    }

    func show(tab: Int? = nil) {
        if let tab { navigation.tab = tab }
        if window == nil {
            let controller = NSHostingController(rootView: SettingsView(settings: settings, store: store,
                                                                        actions: actions, navigation: navigation))
            let window = NSWindow(contentViewController: controller)
            window.title = "Настройки Pasty"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}
