import AppKit
import SwiftUI

/// Короткая стеклянная плашка внизу экрана.
final class ToastPresenter {
    private var panel: FloatingPanel?
    private var hideWork: DispatchWorkItem?

    func show(_ text: String, symbol: String = "doc.on.clipboard") {
        hideWork?.cancel()
        let panel = self.panel ?? FloatingPanel(level: .popUpMenu)
        panel.ignoresMouseEvents = true
        self.panel = panel
        let view = HStack(spacing: 8) {
            Image(systemName: symbol)
            Text(text)
        }
        .font(.system(size: 13, weight: .medium))
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        panel.setGlassContent(view, cornerRadius: 18)
        let width = min(CGFloat(text.count) * 8 + 80, 520)
        let vf = screenWithMouse().visibleFrame
        panel.setFrame(NSRect(x: vf.midX - width / 2, y: vf.minY + 40, width: width, height: 40), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()
        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.15
            panel.animator().alphaValue = 1
        }
        let work = DispatchWorkItem { [weak self] in self?.hide() }
        hideWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.6, execute: work)
    }

    private func hide() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.2
            panel.animator().alphaValue = 0
        }, completionHandler: {
            MainActor.assumeIsolated { panel.orderOut(nil) }
        })
    }
}
