import AppKit
import PastyCore

/// Кэш картинок для карточек: миниатюры, значки приложений, сайтов и файлов.
final class ImageCache {
    private let store: HistoryStore
    private let images = NSCache<NSString, NSImage>()

    init(store: HistoryStore) {
        self.store = store
        images.countLimit = 600
    }

    func thumbnail(for item: ClipItem) -> NSImage? {
        guard let path = item.thumbnailPath else { return nil }
        return cached("thumb:\(path)") { store.thumbnail(for: item).flatMap(NSImage.init(data:)) }
    }

    func linkIcon(for item: ClipItem) -> NSImage? {
        guard let path = item.linkIconPath else { return nil }
        return cached("link:\(path)") { store.linkIcon(for: item).flatMap(NSImage.init(data:)) }
    }

    func appIcon(bundleID: String?) -> NSImage? {
        guard let bundleID, !bundleID.isEmpty else { return nil }
        return cached("app:\(bundleID)") {
            NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
                .map { NSWorkspace.shared.icon(forFile: $0.path) }
        }
    }

    func fileIcon(path: String) -> NSImage {
        cached("file:\(path)") { NSWorkspace.shared.icon(forFile: path) } ?? NSImage()
    }

    private func cached(_ key: String, _ make: () -> NSImage?) -> NSImage? {
        if let image = images.object(forKey: key as NSString) { return image }
        guard let image = make() else { return nil }
        images.setObject(image, forKey: key as NSString)
        return image
    }
}
