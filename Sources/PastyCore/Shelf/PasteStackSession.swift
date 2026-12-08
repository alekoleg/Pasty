import Foundation
import Observation

/// Режим стопки: новые копии встают в очередь, ⌘V вставляет их по одной в порядке копирования.
@MainActor @Observable
public final class PasteStackSession {
    public private(set) var isActive = false
    public private(set) var stack = PasteStack()

    /// Положить запись в системный буфер (первая в очереди).
    @ObservationIgnored public var writeHead: (Int64) -> Void = { _ in }
    /// Очередь закончилась после вставки.
    @ObservationIgnored public var onFinish: () -> Void = {}

    public init() {}

    public func start() {
        isActive = true
    }

    public func stop() {
        isActive = false
        stack = PasteStack()
    }

    public func add(_ id: Int64) {
        guard isActive else { return }
        stack.push(id)
        if let head = stack.head { writeHead(head) }
    }

    public func handle(_ event: MonitorEvent) {
        guard isActive, case .saved(let id, _, _) = event else { return }
        add(id)
    }

    /// Пользователь нажал ⌘V: первая запись ушла, буфер получает следующую.
    public func didPaste() {
        guard isActive, !stack.isEmpty else { return }
        stack.popFirst()
        if let head = stack.head {
            writeHead(head)
        } else {
            stop()
            onFinish()
        }
    }
}
