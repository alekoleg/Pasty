import AppKit

final class StatusItemController {
    private let item: NSStatusItem

    init(menu: NSMenu) {
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        let image = NSImage(systemSymbolName: "list.clipboard", accessibilityDescription: "Pasty")
        image?.isTemplate = true
        item.button?.image = image
        item.menu = menu
    }

    var isPausedAppearance: Bool {
        get { item.button?.appearsDisabled ?? false }
        set { item.button?.appearsDisabled = newValue }
    }
}
