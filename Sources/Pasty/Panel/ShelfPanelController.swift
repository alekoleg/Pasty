import AppKit
import PastyCore
import SwiftUI

/// Действия, которые панель отдаёт своим SwiftUI-представлениям.
struct ShelfActions {
    var paste: (ClipItem, Bool) -> Void = { _, _ in }
    var select: (Int) -> Void = { _ in }
    var newPinboard: () -> Void = {}
    var contextMenu: ContextMenuActions = ContextMenuActions()
}

struct ContextMenuActions {
    var copy: (ClipItem) -> Void = { _ in }
    var open: (ClipItem) -> Void = { _ in }
    var edit: (ClipItem) -> Void = { _ in }
    var rename: (ClipItem) -> Void = { _ in }
    var delete: (ClipItem) -> Void = { _ in }
    var togglePin: (ClipItem, Pinboard) -> Void = { _, _ in }
    var pinboardIDs: (ClipItem) -> Set<Int64> = { _ in [] }
    var addToStack: (ClipItem) -> Void = { _ in }
    var renamePinboard: (Pinboard) -> Void = { _ in }
    var recolorPinboard: (Pinboard, String) -> Void = { _, _ in }
    var deletePinboard: (Pinboard) -> Void = { _ in }
    var dropOnPinboard: (Int64, Pinboard) -> Void = { _, _ in }
}

/// Управляет стеклянной панелью истории: показ, скрытие, вставка.
final class ShelfPanelController: NSObject, NSWindowDelegate {
    static let height: CGFloat = 272
    static let margin: CGFloat = 12

    let model: ShelfModel
    let pasteService: PasteService
    let settings: AppSettings
    let images: ImageCache
    let toast = ToastPresenter()

    var onOpenSettings: () -> Void = {}
    var onAddToStack: (ClipItem) -> Void = { _ in }

    private let panel = ShelfPanel()
    private var keyRouter: KeyRouter?
    private(set) var isVisible = false
    /// Пока открыт предпросмотр или правка, потеря фокуса не прячет панель.
    var suppressAutoHide = false

    init(model: ShelfModel, pasteService: PasteService, settings: AppSettings, images: ImageCache) {
        self.model = model
        self.pasteService = pasteService
        self.settings = settings
        self.images = images
        super.init()
        panel.delegate = self
        panel.setGlassContent(ShelfView(model: model, images: images, actions: makeActions()), cornerRadius: 26)
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    /// Отладка: сохранить окно панели в PNG. Своё окно приложение снимает без разрешения на запись экрана.
    func snapshot(to url: URL) {
        typealias CreateImage = @convention(c) (CGRect, UInt32, UInt32, UInt32) -> Unmanaged<CGImage>?
        guard let sym = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "CGWindowListCreateImage") else { return }
        let create = unsafeBitCast(sym, to: CreateImage.self)
        // .optionIncludingWindow = 8, .boundsIgnoreFraming = 1
        guard let image = create(.null, 8, UInt32(panel.windowNumber), 1)?.takeRetainedValue() else { return }
        let rep = NSBitmapImageRep(cgImage: image)
        try? rep.representation(using: .png, properties: [:])?.write(to: url)
    }

    func show() {
        applyTheme()
        model.searchText = ""
        model.clearFilters()
        model.tab = .history
        model.reloadPinboards()
        model.reload()
        model.focus = .cards

        let vf = screenWithMouse().visibleFrame
        let frame = NSRect(x: vf.minX + Self.margin, y: vf.minY + Self.margin,
                           width: vf.width - Self.margin * 2, height: Self.height)
        panel.setFrame(frame.offsetBy(dx: 0, dy: -28), display: false)
        panel.alphaValue = 0
        panel.makeKeyAndOrderFront(nil)
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.2
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(frame, display: true)
            panel.animator().alphaValue = 1
        }
        let router = KeyRouter(controller: self)
        router.start()
        keyRouter = router
        isVisible = true
    }

    func hide(animated: Bool = true) {
        guard isVisible else { return }
        isVisible = false
        keyRouter?.stop()
        keyRouter = nil
        guard animated else {
            panel.orderOut(nil)
            return
        }
        let panel = self.panel
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.14
            panel.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated { panel.orderOut(nil) }
        })
    }

    /// Перечитать историю, если панель открыта (пришла новая копия).
    func refreshIfVisible() {
        guard isVisible else { return }
        let selectedID = model.selectedItem?.id
        model.reload()
        if let selectedID, let index = model.items.firstIndex(where: { $0.id == selectedID }) {
            model.selectedIndex = index
        }
    }

    func windowDidResignKey(_ notification: Notification) {
        if !suppressAutoHide { hide() }
    }

    func applyTheme() {
        switch settings.theme {
        case .system: NSApp.appearance = nil
        case .light: NSApp.appearance = NSAppearance(named: .aqua)
        case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
        }
    }

    // MARK: Действия

    func escape() {
        if model.clearSearchOrReturnFalse() {
            model.focus = .cards
            return
        }
        if model.hasActiveFilters {
            model.clearFilters()
            return
        }
        hide()
    }

    func pasteSelected(plain: Bool) {
        guard let item = model.selectedItem else { return }
        paste(item, plain: plain)
    }

    func quickPaste(_ n: Int, plain: Bool) {
        guard let item = model.quickPasteItem(n) else { NSSound.beep(); return }
        paste(item, plain: plain)
    }

    func paste(_ item: ClipItem, plain: Bool) {
        guard item.kind != .placeholder else { NSSound.beep(); return }
        hide(animated: false)
        switch pasteService.paste(item, plainText: plain) {
        case .pasted: break
        case .copiedOnly: toast.show("Скопировано, нажмите ⌘V")
        case .nothing: NSSound.beep()
        }
    }

    func copySelected() {
        guard let item = model.selectedItem else { return }
        copy(item)
    }

    func copy(_ item: ClipItem) {
        if pasteService.copy(item) {
            hide()
            toast.show("Скопировано")
        } else {
            NSSound.beep()
        }
    }

    func openSelected() {
        guard let item = model.selectedItem else { return }
        open(item)
    }

    func open(_ item: ClipItem) {
        if let link = item.linkURL, let url = URL(string: link) {
            hide()
            NSWorkspace.shared.open(url)
        } else if item.kind == .file, let id = item.id,
                  let reps = try? model.store.representations(for: id) {
            let urls = reps.filter { $0.uti == PasteboardTypes.fileURL }
                .compactMap { String(data: $0.data, encoding: .utf8) }
                .compactMap(URL.init(string:))
            hide()
            urls.forEach { NSWorkspace.shared.open($0) }
        } else {
            NSSound.beep()
        }
    }

    func togglePreview() { NSSound.beep() }
    func editSelected() { NSSound.beep() }
    func renameSelected() { NSSound.beep() }
    func isPreviewOpen() -> Bool { false }

    func openSettings() {
        hide()
        onOpenSettings()
    }

    private func makeActions() -> ShelfActions {
        var actions = ShelfActions()
        actions.paste = { [weak self] item, plain in self?.paste(item, plain: plain) }
        actions.select = { [weak self] index in
            self?.model.selectedIndex = index
            self?.model.focus = .cards
        }
        actions.contextMenu.copy = { [weak self] in self?.copy($0) }
        actions.contextMenu.open = { [weak self] in self?.open($0) }
        actions.contextMenu.delete = { [weak self] item in
            guard let self, let index = model.items.firstIndex(where: { $0.id == item.id }) else { return }
            model.selectedIndex = index
            model.deleteSelected()
        }
        return actions
    }
}
