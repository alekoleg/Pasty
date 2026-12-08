import Foundation

/// Крупные данные и миниатюры на диске. Пути относительные: «blobs/…», «thumbs/…».
public final class BlobStore: Sendable {
    public let root: URL

    public init(root: URL) {
        self.root = root
    }

    public func write(_ data: Data, folder: String = "blobs") throws -> String {
        let dir = root.appendingPathComponent(folder, isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let path = "\(folder)/\(UUID().uuidString)"
        try data.write(to: root.appendingPathComponent(path), options: .atomic)
        return path
    }

    public func read(_ path: String) throws -> Data {
        try Data(contentsOf: root.appendingPathComponent(path))
    }

    public func delete(_ path: String) {
        try? FileManager.default.removeItem(at: root.appendingPathComponent(path))
    }

    public func totalBytes() -> Int64 {
        var total: Int64 = 0
        for folder in ["blobs", "thumbs"] {
            let dir = root.appendingPathComponent(folder)
            guard let names = try? FileManager.default.contentsOfDirectory(atPath: dir.path) else { continue }
            for name in names {
                let attrs = try? FileManager.default.attributesOfItem(atPath: dir.appendingPathComponent(name).path)
                total += (attrs?[.size] as? NSNumber)?.int64Value ?? 0
            }
        }
        return total
    }
}
