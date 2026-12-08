import Foundation
@testable import PastyCore

final class TempDir {
    let url: URL
    init() {
        url = FileManager.default.temporaryDirectory.appendingPathComponent("pasty-tests-\(UUID().uuidString)")
        try! FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
    deinit { try? FileManager.default.removeItem(at: url) }

    func fileCount(in sub: String) -> Int {
        (try? FileManager.default.contentsOfDirectory(atPath: url.appendingPathComponent(sub).path))?.count ?? 0
    }
}

func memStore(_ dir: TempDir = TempDir()) throws -> HistoryStore {
    try HistoryStore(databaseURL: nil, blobRoot: dir.url)
}

func text(_ s: String) -> ClassifiedItem { classify(string: s)! }

let t0 = Date(timeIntervalSince1970: 1_800_000_000)

extension HistoryStore {
    func insertedID(_ c: ClassifiedItem, source: ItemSource = .mac, at: Date = t0) throws -> Int64 {
        guard case .inserted(let id) = try save(c, source: source, at: at) else { fatalError("not inserted") }
        return id
    }
}
