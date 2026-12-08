import AppKit
import LinkPresentation
import UniformTypeIdentifiers

/// Заголовок страницы и значок сайта для карточки ссылки.
final class LinkMetadataService {
    func fetch(_ url: URL) async -> (title: String?, iconPNG: Data?) {
        guard url.scheme == "http" || url.scheme == "https" else { return (nil, nil) }
        let provider = LPMetadataProvider()
        provider.timeout = 10
        guard let metadata = try? await provider.startFetchingMetadata(for: url) else { return (nil, nil) }
        let title = metadata.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        var icon: Data?
        if let iconProvider = metadata.iconProvider {
            icon = await Self.pngData(from: iconProvider)
        }
        return (title?.isEmpty == false ? title : nil, icon)
    }

    /// Значок в PNG не больше 64 точек.
    private static func pngData(from provider: NSItemProvider) async -> Data? {
        let data: Data? = await withCheckedContinuation { continuation in
            provider.loadDataRepresentation(forTypeIdentifier: UTType.image.identifier) { data, _ in
                continuation.resume(returning: data)
            }
        }
        guard let data, let image = NSImage(data: data) else { return nil }
        let side = min(64, max(image.size.width, image.size.height))
        guard side > 0 else { return nil }
        let target = NSSize(width: side, height: side)
        let scaled = NSImage(size: target, flipped: false) { rect in
            image.draw(in: rect)
            return true
        }
        guard let tiff = scaled.tiffRepresentation, let rep = NSBitmapImageRep(data: tiff) else { return nil }
        return rep.representation(using: .png, properties: [:])
    }
}
