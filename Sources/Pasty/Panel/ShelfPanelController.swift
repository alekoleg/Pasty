import AppKit
import PastyCore
import SwiftUI

/// Действия, которые панель отдаёт своим SwiftUI-представлениям.
struct ShelfActions {
    var paste: (ClipItem, Bool) -> Void = { _, _ in }
    var select: (Int) -> Void = { _ in }
    var newPinboard: () -> Void = {}
    var commitRename: (RenameTarget, String) -> Void = { _, _ in }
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
    private let preview: PreviewController
    private let editor = EditController()
    private var keyRouter: KeyRouter?
    private(set) var isVisible = false
    /// Пока true, потеря фокуса не прячет панель.
    var suppressAutoHide = false

    init(model: ShelfModel, pasteService: PasteService, settings: AppSettings, images: ImageCache) {
        self.model = model
        self.pasteService = pasteService
        self.settings = settings
        self.images = images
        self.preview = PreviewController(store: model.store)
        super.init()
        panel.delegate = self
        preview.window.delegate = self
        editor.window.delegate = self
        panel.setGlassContent(ShelfView(model: model, images: images, actions: makeActions()), cornerRadius: 26)
    }

    func toggle() {
        isVisible ? hide() : show()
    }

    // MARK: Отладка (DevScript)

    /// Поле поиска сейчас принимает ввод.
    var isEditingSearch: Bool { panel.firstResponder is NSTextView }

    func debugWindow(_ name: String) -> NSWindow? {
        switch name {
        case "shelf": panel
        case "preview": preview.window
        case "editor": editor.window
        default: nil
        }
    }

    /// Пропускает событие через KeyRouter так же, как локальный монитор.
    func debugRoute(_ event: NSEvent) -> Bool {
        keyRouter?.handle(event) ?? false
    }

    func debugDrop(itemIndex: Int, pinboardIndex: Int) {
        guard model.items.indices.contains(itemIndex), model.pinboards.indices.contains(pinboardIndex),
              let id = model.items[itemIndex].id else { return }
        makeActions().contextMenu.dropOnPinboard(id, model.pinboards[pinboardIndex])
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
        // Поле поиска не должно забирать фокус при открытии: стрелки листают карточки.
        panel.makeFirstResponder(nil)
        DispatchQueue.main.async { [weak self] in
            guard let self, model.focus != .search || model.searchText.isEmpty else { return }
            panel.makeFirstResponder(nil)
            model.focus = .cards
        }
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
        model.renaming = nil
        model.clearUndo()
        preview.close()
        editor.close()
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

    /// Панель прячется, когда фокус уходит из всех окон Pasty.
    func windowDidResignKey(_ notification: Notification) {
        DispatchQueue.main.async { [weak self] in
            guard let self, isVisible, !suppressAutoHide else { return }
            if let key = NSApp.keyWindow, key === panel || key === preview.window || key === editor.window { return }
            hide()
        }
    }

    /// Окно, которому принадлежит событие клавиатуры.
    func isPreviewWindow(_ window: NSWindow?) -> Bool { window != nil && window === preview.window }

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

    // MARK: Предпросмотр, правка, переименование

    func isPreviewOpen() -> Bool { preview.isOpen }

    func togglePreview() {
        if preview.isOpen {
            closePreview()
        } else if let item = model.selectedItem {
            showPreview(item)
        } else {
            NSSound.beep()
        }
    }

    private func showPreview(_ item: ClipItem) {
        preview.show(item, above: panel.frame, on: panel.screen ?? screenWithMouse()) { [weak self] in
            self?.closePreview()
        }
    }

    func closePreview() {
        preview.close()
        if isVisible { panel.makeKey() }
    }

    /// Выделение сменилось: предпросмотр следует за ним.
    func selectionDidChange() {
        guard preview.isOpen, let item = model.selectedItem, item.id != preview.itemID else { return }
        showPreview(item)
    }

    static let editableKinds: Set<ItemKind> = [.text, .richText, .link, .color]

    func editSelected() {
        guard let item = model.selectedItem else { return }
        edit(item)
    }

    func edit(_ item: ClipItem) {
        guard Self.editableKinds.contains(item.kind), let id = item.id else { NSSound.beep(); return }
        preview.close()
        let reps = (try? model.store.representations(for: id)) ?? []
        let text = PasteboardWriter.plainText(from: reps)
        editor.show(text: text.isEmpty ? item.searchText : text, above: panel.frame,
                    on: panel.screen ?? screenWithMouse(),
                    save: { [weak self] newText in
                        self?.model.updateText(id: id, text: newText)
                        self?.closeEditor()
                    },
                    cancel: { [weak self] in self?.closeEditor() })
    }

    private func closeEditor() {
        editor.close()
        if isVisible { panel.makeKey() }
    }

    func renameSelected() {
        guard let item = model.selectedItem else { return }
        rename(item)
    }

    func rename(_ item: ClipItem) {
        guard let id = item.id else { return }
        if let index = model.items.firstIndex(where: { $0.id == id }) { model.selectedIndex = index }
        model.focus = .cards
        model.renaming = .item(id)
    }

    func newPinboard() {
        model.createPinboard()
    }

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
            self?.selectionDidChange()
        }
        actions.newPinboard = { [weak self] in self?.newPinboard() }
        actions.commitRename = { [weak self] target, text in
            guard let self, model.renaming == target else { return }
            switch target {
            case .item(let id): model.renameItem(id: id, title: text)
            case .pinboard(let id): model.renamePinboard(id: id, name: text)
            }
            panel.makeKey()
        }
        actions.contextMenu.copy = { [weak self] in self?.copy($0) }
        actions.contextMenu.open = { [weak self] in self?.open($0) }
        actions.contextMenu.edit = { [weak self] in self?.edit($0) }
        actions.contextMenu.rename = { [weak self] in self?.rename($0) }
        actions.contextMenu.pinboardIDs = { [weak self] item in
            guard let self, let id = item.id else { return [] }
            return model.pinboardIDs(for: id)
        }
        actions.contextMenu.togglePin = { [weak self] item, board in
            guard let itemID = item.id, let boardID = board.id else { return }
            self?.model.togglePin(itemID: itemID, pinboardID: boardID)
        }
        actions.contextMenu.dropOnPinboard = { [weak self] itemID, board in
            guard let boardID = board.id else { return }
            self?.model.pin(itemID: itemID, pinboardID: boardID)
            self?.toast.show("Закреплено в «\(board.name)»", symbol: "pin.fill")
        }
        actions.contextMenu.addToStack = { [weak self] in self?.onAddToStack($0) }
        actions.contextMenu.renamePinboard = { [weak self] board in
            guard let id = board.id else { return }
            self?.model.renaming = .pinboard(id)
        }
        actions.contextMenu.recolorPinboard = { [weak self] board, hex in
            guard let id = board.id else { return }
            self?.model.recolorPinboard(id: id, colorHex: hex)
        }
        actions.contextMenu.deletePinboard = { [weak self] board in
            guard let id = board.id else { return }
            self?.model.deletePinboard(id: id)
        }
        actions.contextMenu.delete = { [weak self] item in
            guard let self, let index = model.items.firstIndex(where: { $0.id == item.id }) else { return }
            model.selectedIndex = index
            model.deleteSelected()
        }
        return actions
    }
}
