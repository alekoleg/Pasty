import AppKit
import SwiftUI

/// Панель без активации приложения: окно, где работал пользователь, остаётся активным.
class FloatingPanel: NSPanel {
    init(level: NSWindow.Level = .popUpMenu) {
        super.init(contentRect: .zero, styleMask: [.nonactivatingPanel, .borderless, .fullSizeContentView],
                   backing: .buffered, defer: true)
        isFloatingPanel = true
        self.level = level
        collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient, .ignoresCycle]
        hidesOnDeactivate = false
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        animationBehavior = .none
        isMovable = false
    }

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }

    /// Ставит стеклянный фон и SwiftUI-содержимое.
    func setGlassContent<V: View>(_ view: V, cornerRadius: CGFloat, tint: NSColor? = nil) {
        let glass = NSGlassEffectView()
        glass.cornerRadius = cornerRadius
        glass.tintColor = tint
        let host = NSHostingView(rootView: view)
        host.sizingOptions = []
        glass.contentView = host
        contentView = glass
    }
}

final class ShelfPanel: FloatingPanel {}

/// Экран, на котором сейчас курсор.
func screenWithMouse() -> NSScreen {
    let point = NSEvent.mouseLocation
    return NSScreen.screens.first { NSMouseInRect(point, $0.frame, false) } ?? NSScreen.main ?? NSScreen.screens[0]
}
