import AppKit
import PastyCore

/// Действия пунктов меню-бара.
struct MenuActions {
    var openHistory: () -> Void = {}
    var toggleStack: () -> Void = {}
    var isStackActive: () -> Bool = { false }
    var pause: (TimeInterval?) -> Void = { _ in }
    var resume: () -> Void = {}
    var openSettings: () -> Void = {}
    var openOnboarding: () -> Void = {}
    var about: () -> Void = {}
}

/// Значок в меню-баре. Меню собирается заново при каждом открытии.
final class StatusItemController: NSObject, NSMenuDelegate {
    private let item: NSStatusItem
    private let settings: AppSettings
    private let actions: MenuActions

    init(settings: AppSettings, actions: MenuActions) {
        self.settings = settings
        self.actions = actions
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        super.init()
        let image = NSImage(systemSymbolName: "list.clipboard", accessibilityDescription: "Pasty")
        image?.isTemplate = true
        item.button?.image = image
        let menu = NSMenu()
        menu.delegate = self
        item.menu = menu
        refreshAppearance()
    }

    /// Во время паузы значок приглушён.
    func refreshAppearance() {
        item.button?.appearsDisabled = settings.isPaused
        item.button?.toolTip = PauseStatus.title(pausedUntil: settings.pausedUntil) ?? "Pasty"
    }

    private func menuItem(_ title: String, key: String = "", modifiers: NSEvent.ModifierFlags = [.command],
                                handler: @escaping () -> Void) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: #selector(runItem(_:)), keyEquivalent: key)
        item.keyEquivalentModifierMask = modifiers
        item.target = self
        item.representedObject = MenuHandler(handler)
        return item
    }

    @objc private func runItem(_ sender: NSMenuItem) {
        (sender.representedObject as? MenuHandler)?.run()
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        let panel = settings.panelHotKey
        let stack = settings.stackHotKey
        menu.addItem(menuItem("Открыть историю", key: panel.keyEquivalent, modifiers: panel.eventFlags,
                                    handler: actions.openHistory))
        let stackItem = menuItem("Стопка вставки", key: stack.keyEquivalent, modifiers: stack.eventFlags,
                                       handler: actions.toggleStack)
        stackItem.state = actions.isStackActive() ? .on : .off
        menu.addItem(stackItem)
        menu.addItem(.separator())

        if let status = PauseStatus.title(pausedUntil: settings.pausedUntil) {
            let statusItem = NSMenuItem(title: status, action: nil, keyEquivalent: "")
            statusItem.isEnabled = false
            menu.addItem(statusItem)
            menu.addItem(menuItem("Возобновить", handler: actions.resume))
        }
        let pauseMenu = NSMenu()
        pauseMenu.addItem(menuItem("15 минут") { [actions] in actions.pause(15 * 60) })
        pauseMenu.addItem(menuItem("1 час") { [actions] in actions.pause(60 * 60) })
        pauseMenu.addItem(menuItem("До возобновления") { [actions] in actions.pause(nil) })
        let pauseItem = NSMenuItem(title: "Пауза", action: nil, keyEquivalent: "")
        pauseItem.submenu = pauseMenu
        menu.addItem(pauseItem)
        menu.addItem(.separator())

        menu.addItem(menuItem("Настройки…", key: ",", handler: actions.openSettings))
        menu.addItem(menuItem("Как настроить…", handler: actions.openOnboarding))
        menu.addItem(menuItem("О Pasty", handler: actions.about))
        menu.addItem(.separator())
        menu.addItem(menuItem("Выход", key: "q") { NSApp.terminate(nil) })
    }
}

/// Замыкание пункта меню хранится в representedObject.
private final class MenuHandler: NSObject {
    let run: () -> Void
    init(_ run: @escaping () -> Void) { self.run = run }
}
