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
    private var stack: PasteStackController!
    private var enricher: Enricher!
    private let linkMetadata = LinkMetadataService()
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
        stack = PasteStackController(store: store, pasteService: pasteService, toast: shelf.toast)
        shelf.onAddToStack = { [weak self] item in
            guard let id = item.id else { return }
            self?.stack.add(id)
        }

        enricher = Enricher(
            store: store,
            fetchLinkMetadata: { [unowned self] in settings.fetchLinkMetadata },
            fetchLink: { [linkMetadata] url in await linkMetadata.fetch(url) },
            onUpdate: { [weak self] id in
                self?.shelf.refreshIfVisible()
            })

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
        HotKeyCenter.shared.register(settings.stackHotKey, id: .stack) { [weak self] in self?.stack.toggle() }
        statusItem = StatusItemController(menu: makeMenu())

        if let steps = ProcessInfo.processInfo.environment["PASTY_DEBUG_STEPS"] {
            DevScript.run(steps, shelf: shelf, stack: stack)
        }
    }

    private func handle(_ event: MonitorEvent) {
        stack.handle(event)
        enricher.handle(event)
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
        let stackItem = NSMenuItem(title: "Стопка вставки", action: #selector(toggleStack), keyEquivalent: "c")
        stackItem.keyEquivalentModifierMask = [.command, .shift]
        stackItem.target = self
        menu.addItem(stackItem)
        menu.addItem(.separator())
        menu.addItem(withTitle: "Выход", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        return menu
    }

    @objc private func toggleStack() {
        stack.toggle()
    }

    @objc private func openHistory() {
        shelf.show()
    }
}
