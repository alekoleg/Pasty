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
    private var settingsWindow: SettingsWindowController!
    private var onboarding: OnboardingWindowController!
    private var timers: [Timer] = []

    /// Ручная проверка из папки проекта: своя папка данных, без автозапуска и окна первого запуска.
    private var isDevRun: Bool { ProcessInfo.processInfo.environment["PASTY_DATA_DIR"] != nil }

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
        shelf.onOpenSettings = { [weak self] in self?.settingsWindow.show() }

        enricher = Enricher(
            store: store,
            fetchLinkMetadata: { [unowned self] in settings.fetchLinkMetadata },
            fetchLink: { [linkMetadata] url in await linkMetadata.fetch(url) },
            onUpdate: { [weak self] _ in self?.shelf.refreshIfVisible() })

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

        settingsWindow = SettingsWindowController(settings: settings, store: store, actions: makeSettingsActions())
        onboarding = OnboardingWindowController(settings: settings, store: store, pasteService: pasteService)
        statusItem = StatusItemController(settings: settings, actions: makeMenuActions())
        stack.onChange = { [weak self] in self?.statusItem.refreshAppearance() }
        stack.hotKeys = { [weak self] in
            guard let settings = self?.settings else { return [] }
            return [settings.panelHotKey, settings.stackHotKey]
        }

        applyHotKeys()
        prune()
        startTimers()
        if settings.shouldRegisterLaunchAtLogin && !isDevRun && LaunchAtLogin.isAvailable {
            do {
                try LaunchAtLogin.set(true)
                settings.didApplyLaunchAtLogin = true
            } catch {
                NSLog("Pasty: не удалось включить автозапуск: \(error.localizedDescription)")
            }
        }
        if !settings.didOnboard && !isDevRun { onboarding.show() }

        if let steps = ProcessInfo.processInfo.environment["PASTY_DEBUG_STEPS"] {
            DevScript.extraCommands = [
                "settings": { [weak self] in self?.settingsWindow.show(tab: 0) },
                "privacy": { [weak self] in self?.settingsWindow.show(tab: 1) },
                "storage": { [weak self] in self?.settingsWindow.show(tab: 2) },
                "appearance": { [weak self] in self?.settingsWindow.show(tab: 3) },
                "onboarding": { [weak self] in self?.onboarding.show() },
                "pause": { [weak self] in self?.settings.pause(for: 15 * 60) },
                "resume": { [weak self] in self?.settings.resume() },
            ]
            DevScript.run(steps, shelf: shelf, stack: stack)
        }
    }

    private func handle(_ event: MonitorEvent) {
        stack.handle(event)
        enricher.handle(event)
        onboarding.handle(event)
        switch event {
        case .saved, .placeholder:
            shelf.refreshIfVisible()
        case .skipped:
            break
        }
    }

    // MARK: Сочетания, хранение, таймеры

    private func applyHotKeys() {
        let panelOK = HotKeyCenter.shared.register(settings.panelHotKey, id: .panel) { [weak self] in self?.shelf.toggle() }
        let stackOK = HotKeyCenter.shared.register(settings.stackHotKey, id: .stack) { [weak self] in self?.stack.toggle() }
        if !panelOK || !stackOK {
            shelf.toast.show("Сочетание занято другой программой", symbol: "exclamationmark.triangle.fill")
        }
    }

    private func suspendHotKeys(_ suspended: Bool) {
        if suspended {
            HotKeyCenter.shared.unregister(.panel)
            HotKeyCenter.shared.unregister(.stack)
        } else {
            applyHotKeys()
        }
    }

    private func prune() {
        guard let cutoff = settings.retention.cutoff(now: Date()) else { return }
        if let removed = try? store.prune(olderThan: cutoff), removed > 0 {
            shelf.refreshIfVisible()
        }
    }

    private func startTimers() {
        let hourly = Timer.scheduledTimer(withTimeInterval: 60 * 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.prune() }
        }
        // Пауза кончается сама: значок обновляется раз в 20 секунд.
        let pause = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.statusItem.refreshAppearance() }
        }
        timers = [hourly, pause]
    }

    // MARK: Меню и настройки

    private func makeMenuActions() -> MenuActions {
        var actions = MenuActions()
        actions.openHistory = { [weak self] in self?.shelf.show() }
        actions.toggleStack = { [weak self] in self?.stack.toggle() }
        actions.isStackActive = { [weak self] in self?.stack.isActive ?? false }
        actions.pause = { [weak self] interval in
            self?.settings.pause(for: interval)
            self?.statusItem.refreshAppearance()
        }
        actions.resume = { [weak self] in
            self?.settings.resume()
            self?.statusItem.refreshAppearance()
        }
        actions.openSettings = { [weak self] in self?.settingsWindow.show() }
        actions.openOnboarding = { [weak self] in self?.onboarding.show() }
        actions.about = {
            NSApp.activate()
            NSApp.orderFrontStandardAboutPanel(options: [
                .credits: NSAttributedString(string: "Личный менеджер буфера обмена. Сохраняет копии с Mac и iPhone."),
            ])
        }
        return actions
    }

    private func makeSettingsActions() -> SettingsActions {
        var actions = SettingsActions()
        actions.applyHotKeys = { [weak self] in self?.applyHotKeys() }
        actions.setHotKeysSuspended = { [weak self] in self?.suspendHotKeys($0) }
        actions.prune = { [weak self] in self?.prune() }
        actions.historyCleared = { [weak self] in
            self?.model.reload()
            self?.shelf.refreshIfVisible()
        }
        actions.pauseChanged = { [weak self] in self?.statusItem.refreshAppearance() }
        return actions
    }
}
