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
    /// Счётчик изменений системного буфера.
    @ObservationIgnored public var changeCount: () -> Int = { 0 }
    /// В буфере лежит то, что записал сам Pasty.
    @ObservationIgnored public var isOwnContent: () -> Bool = { true }

    /// Счётчик буфера сразу после того, как стопка положила туда первую запись.
    @ObservationIgnored private var expectedChangeCount: Int?

    public init() {}

    public func start() {
        isActive = true
    }

    public func stop() {
        isActive = false
        stack = PasteStack()
        expectedChangeCount = nil
    }

    public func add(_ id: Int64) {
        guard isActive else { return }
        stack.push(id)
        putHead()
    }

    public func handle(_ event: MonitorEvent) {
        guard isActive, case .saved(let id, _, _) = event else { return }
        add(id)
    }

    /// Пользователь нажал ⌘V: первая запись ушла, буфер получает следующую.
    /// Если буфер с тех пор поменялся, вставилось что-то другое и очередь стоит на месте.
    public func didPaste() {
        guard isActive, !stack.isEmpty else { return }
        if let expected = expectedChangeCount, changeCount() != expected {
            // Своё содержимое (вставка из истории) заменяем первой записью сразу.
            // Чужую копию не трогаем: монитор добавит её в стопку и сам вернёт первую запись.
            if isOwnContent() { putHead() }
            return
        }
        stack.popFirst()
        if stack.head != nil {
            putHead()
        } else {
            stop()
            onFinish()
        }
    }

    private func putHead() {
        guard let head = stack.head else { return }
        writeHead(head)
        expectedChangeCount = changeCount()
    }
}
