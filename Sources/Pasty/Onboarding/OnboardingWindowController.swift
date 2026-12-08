import AppKit
import ApplicationServices
import PastyCore
import SwiftUI

/// Окно первого запуска. Открывается само при первом запуске и из меню «Как настроить…».
final class OnboardingWindowController: NSObject, NSWindowDelegate {
    private var window: NSWindow?
    private var timer: Timer?
    private let model = OnboardingModel()
    private let settings: AppSettings
    private let store: HistoryStore
    private let pasteService: PasteService

    init(settings: AppSettings, store: HistoryStore, pasteService: PasteService) {
        self.settings = settings
        self.store = store
        self.pasteService = pasteService
    }

    func show() {
        if window == nil {
            var actions = OnboardingActions()
            actions.requestAccessibility = { [weak self] in
                self?.pasteService.promptForAccess()
                Self.openSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")
            }
            actions.openHandoffSettings = {
                Self.openSettings("x-apple.systempreferences:com.apple.preferences.Handoff",
                                  fallback: "x-apple.systempreferences:com.apple.systempreferences.GeneralSettings")
            }
            actions.finish = { [weak self] in
                self?.settings.didOnboard = true
                self?.window?.close()
            }
            let view = OnboardingView(model: model, panelHotKey: settings.panelHotKey.displayString,
                                      stackHotKey: settings.stackHotKey.displayString, actions: actions)
            let window = NSWindow(contentViewController: NSHostingController(rootView: view))
            window.title = "Добро пожаловать в Pasty"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.center()
            self.window = window
        }
        model.step = 0
        model.accessibilityGranted = AXIsProcessTrusted()
        startPolling()
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }

    /// Проба буфера с iPhone: галочка при первой копии с меткой Universal Clipboard.
    func handle(_ event: MonitorEvent) {
        guard window?.isVisible == true, !model.iphoneSeen, case .saved(let id, _, _) = event else { return }
        if (try? store.item(id: id))??.source == .iphone {
            model.iphoneSeen = true
        }
    }

    func windowWillClose(_ notification: Notification) {
        timer?.invalidate()
        timer = nil
    }

    private func startPolling() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.model.accessibilityGranted = AXIsProcessTrusted() }
        }
    }

    private static func openSettings(_ link: String, fallback: String? = nil) {
        if let url = URL(string: link), NSWorkspace.shared.open(url) { return }
        if let fallback, let url = URL(string: fallback) { NSWorkspace.shared.open(url) }
    }
}
