/// Очередь стопки вставки: первым скопировал, первым вставил.
public struct PasteStack: Equatable, Sendable {
    public private(set) var ids: [Int64] = []

    public init() {}

    public var head: Int64? { ids.first }
    public var isEmpty: Bool { ids.isEmpty }

    public mutating func push(_ id: Int64) {
        guard !ids.contains(id) else { return }
        ids.append(id)
    }

    @discardableResult
    public mutating func popFirst() -> Int64? {
        ids.isEmpty ? nil : ids.removeFirst()
    }

    public mutating func remove(_ id: Int64) {
        ids.removeAll { $0 == id }
    }
}
