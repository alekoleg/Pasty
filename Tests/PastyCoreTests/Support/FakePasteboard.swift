import Foundation
@testable import PastyCore

/// Поддельный буфер для тестов монитора.
final class FakePasteboard: PasteboardAccess, @unchecked Sendable {
    private let lock = NSLock()
    private var _changeCount = 0
    private var _items: [[String: Data]] = []
    private var _extraTypes: Set<String> = []
    var snapshotDelay: Duration = .zero

    var changeCount: Int { lock.withLock { _changeCount } }

    var types: Set<String> {
        lock.withLock { _items.reduce(into: _extraTypes) { $0.formUnion($1.keys) } }
    }

    func snapshot() throws -> PasteboardSnapshot {
        if snapshotDelay > .zero {
            Thread.sleep(forTimeInterval: Double(snapshotDelay.components.seconds) + Double(snapshotDelay.components.attoseconds) / 1e18)
        }
        return lock.withLock { PasteboardSnapshot(items: _items, extraTypes: _extraTypes) }
    }

    func set(string: String, extraTypes: Set<String> = []) {
        set(items: [[PasteboardTypes.string: Data(string.utf8)]], extraTypes: extraTypes)
    }

    func set(items: [[String: Data]], extraTypes: Set<String> = []) {
        lock.withLock {
            _items = items.enumerated().map { i, item in
                i == 0 ? item.merging(extraTypes.map { ($0, Data()) }) { a, _ in a } : item
            }
            _extraTypes = []
            _changeCount += 1
        }
    }
}
