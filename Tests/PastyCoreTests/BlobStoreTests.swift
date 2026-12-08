import Foundation
import Testing
@testable import PastyCore

@Suite struct BlobStoreTests {
    @Test func writeReadDelete() throws {
        let dir = TempDir()
        let b = BlobStore(root: dir.url)
        let p = try b.write(Data([1, 2, 3]))
        #expect(p.hasPrefix("blobs/"))
        #expect(try b.read(p) == Data([1, 2, 3]))
        #expect(b.totalBytes() == 3)
        b.delete(p)
        #expect(throws: (any Error).self) { try b.read(p) }
    }

    @Test func thumbsFolder() throws {
        let dir = TempDir()
        let p = try BlobStore(root: dir.url).write(Data([1]), folder: "thumbs")
        #expect(p.hasPrefix("thumbs/"))
    }

    @Test func thumbnailer() {
        let t = Thumbnailer.thumbnail(from: Fixtures.png(width: 1000, height: 500), maxPixel: 480)
        #expect(t?.width == 1000)
        #expect(t?.height == 500)
        #expect(t?.png.isEmpty == false)
        #expect(Thumbnailer.thumbnail(from: Data([1, 2, 3])) == nil)
    }
}
