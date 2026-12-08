import AppKit
import PastyCore

final class AppDelegate: NSObject, NSApplicationDelegate {
    private var store: HistoryStore!
    private var settings: AppSettings!
    private var monitor: PasteboardMonitor!
    private var model: ShelfModel!
    private var images: ImageCache!
    private var pasteService: PasteService!
    private var shelf: ShelfPanelController!
    private var statusItem: StatusItemController!

    func applicationDidFinishLaunching(_ notification: Notification) {
        do {
            store = try HistoryStore.live()
        } catch {
            let alert = NSAlert()
            alert.messageText = "Pasty не может открыть историю"
            alert.informativeText = error.localizedDescription
            alert.runModal()
            NSApp.terminate(nil)
            return
        }
        settings = AppSettings()
        images = ImageCache(store: store)
        pasteService = PasteService(store: store)
        model = ShelfModel(store: store)
        shelf = ShelfPanelController(model: model, pasteService: pasteService, settings: settings, images: images)

        monitor = PasteboardMonitor(
            pasteboard: SystemPasteboard(),
            store: store,
            rules: { [unowned self] in settings.privacyRules },
            frontmostApp: {
                guard let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier else { return nil }
                return SourceApp(bundleID: id, name: app.localizedName ?? id)
            })
        monitor.onEvent = { [weak self] event in self?.handle(event) }
        monitor.start()

        HotKeyCenter.shared.register(settings.panelHotKey, id: .panel) { [weak self] in self?.shelf.toggle() }
        statusItem = StatusItemController(menu: makeMenu())

        let env = ProcessInfo.processInfo.environment
        if env["PASTY_SHOW_ON_LAUNCH"] == "1" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { [weak self] in self?.shelf.show() }
            if let path = env["PASTY_SNAPSHOT"] {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                    self?.shelf.snapshot(to: URL(fileURLWithPath: path))
                }
            }
        }
    }

    private func handle(_ event: MonitorEvent) {
        switch event {
        case .saved, .placeholder:
            shelf.refreshIfVisible()
        case .skipped:
            break
        }
    }

    private func makeMenu() -> NSMenu {
        let menu = NSMenu()
        let open = NSMenuItem(title: "Открыть историю", action: #selector(openHistory), keyEquivalent: "v")
        open.keyEquivalentModifierMask = [.command, .shift]
        open.target = self
        menu.addItem(open)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Выход", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    @objc private func openHistory() {
        shelf.show()
    }
}
