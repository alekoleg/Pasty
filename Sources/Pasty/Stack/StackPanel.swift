import AppKit

/// Стеклянная панель стопки в правом верхнем углу. Не забирает фокус у приложения, куда вставляют.
final class StackPanel: FloatingPanel {
    static let size = CGSize(width: 260, height: 360)

    init() {
        super.init(level: .statusBar)
        becomesKeyOnlyIfNeeded = true
    }
}
