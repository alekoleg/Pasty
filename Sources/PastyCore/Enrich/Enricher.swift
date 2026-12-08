import Foundation
import os

/// Дополняет новые записи в фоне: текст с картинок для поиска, заголовок и значок ссылок.
@MainActor
public final class Enricher {
    public typealias Recognize = @Sendable (Data) async throws -> String
    public typealias FetchLink = @Sendable (URL) async -> (title: String?, iconPNG: Data?)

    private let store: HistoryStore
    private let fetchLinkMetadata: () -> Bool
    private let recognize: Recognize
    private let fetchLink: FetchLink
    private let onUpdate: (Int64) -> Void
    private let log = Logger(subsystem: "dev.local.pasty", category: "enrich")

    public init(store: HistoryStore,
                fetchLinkMetadata: @escaping () -> Bool,
                recognize: @escaping Recognize = { try await OCRService.recognizeText(in: $0) },
                fetchLink: @escaping FetchLink,
                onUpdate: @escaping (Int64) -> Void) {
        self.store = store
        self.fetchLinkMetadata = fetchLinkMetadata
        self.recognize = recognize
        self.fetchLink = fetchLink
        self.onUpdate = onUpdate
    }

    /// Запускает дополнение для только что вставленной записи. Возвращает задачу, если она нужна.
    @discardableResult
    public func handle(_ event: MonitorEvent) -> Task<Void, Never>? {
        guard case .saved(let id, .inserted, let kind) = event else { return nil }
        switch kind {
        case .image:
            guard let data = imageData(id) else { return nil }
            return Task { await self.recognizeImage(id: id, data: data) }
        case .link:
            guard fetchLinkMetadata(),
                  let link = (try? store.item(id: id))??.linkURL,
                  let url = URL(string: link) else { return nil }
            return Task { await self.loadLink(id: id, url: url) }
        default:
            return nil
        }
    }

    private func imageData(_ id: Int64) -> Data? {
        guard let reps = try? store.representations(for: id) else { return nil }
        for uti in PasteboardTypes.imageTypes {
            if let rep = reps.first(where: { $0.uti == uti }) { return rep.data }
        }
        return nil
    }

    private func recognizeImage(id: Int64, data: Data) async {
        do {
            let text = try await recognize(data).trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }
            try store.setOCRText(id: id, text: text)
            onUpdate(id)
        } catch {
            log.error("Распознавание текста не удалось: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func loadLink(id: Int64, url: URL) async {
        let meta = await fetchLink(url)
        guard meta.title != nil || meta.iconPNG != nil else { return }
        do {
            try store.setLinkMetadata(id: id, title: meta.title, iconPNG: meta.iconPNG)
            onUpdate(id)
        } catch {
            log.error("Не удалось сохранить данные ссылки: \(error.localizedDescription, privacy: .public)")
        }
    }
}
