import Foundation
import os

public enum MonitorEvent: Equatable, Sendable {
    case saved(id: Int64, result: SaveResult, kind: ItemKind)
    case placeholder(id: Int64)
    case skipped(SkipReason)
}

/// Следит за буфером: опрашивает changeCount, читает новую копию, проверяет приватность и сохраняет.
@MainActor
public final class PasteboardMonitor {
    private let pasteboard: any PasteboardAccess
    private let store: HistoryStore
    private let rules: @MainActor () -> PrivacyRules
    private let frontmostApp: @MainActor () -> SourceApp?
    private let readTimeout: Duration
    private let maxBytes: Int
    private let now: () -> Date
    private let log = Logger(subsystem: "dev.local.pasty", category: "monitor")

    public var onEvent: (@MainActor (MonitorEvent) -> Void)?

    private var lastChangeCount = -1
    private var isChecking = false
    private var timer: Timer?

    public init(pasteboard: any PasteboardAccess, store: HistoryStore,
                rules: @escaping @MainActor () -> PrivacyRules,
                frontmostApp: @escaping @MainActor () -> SourceApp?,
                readTimeout: Duration = .seconds(30), maxBytes: Int = 104_857_600,
                now: @escaping () -> Date = Date.init) {
        self.pasteboard = pasteboard
        self.store = store
        self.rules = rules
        self.frontmostApp = frontmostApp
        self.readTimeout = readTimeout
        self.maxBytes = maxBytes
        self.now = now
    }

    /// Считать текущее содержимое буфера уже виденным (то, что лежало до запуска, не сохраняется).
    public func markCurrentAsSeen() {
        lastChangeCount = pasteboard.changeCount
    }

    public func start(interval: TimeInterval = 0.4) {
        markCurrentAsSeen()
        timer?.invalidate()
        let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in await self?.checkNow() }
        }
        timer.tolerance = interval / 4
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    public func stop() {
        timer?.invalidate()
        timer = nil
    }

    public func checkNow() async {
        guard !isChecking else { return }
        let count = pasteboard.changeCount
        guard count != lastChangeCount else { return }
        lastChangeCount = count
        isChecking = true
        defer { isChecking = false }

        let types = pasteboard.types
        log.debug("Буфер изменился, типы: \(types.sorted().joined(separator: ", "), privacy: .public)")
        if types.contains(PasteboardTypes.pastyMarker) { return }

        let isRemote = types.contains(PasteboardTypes.remoteClipboard)
        let source: ItemSource = isRemote ? .iphone : .mac
        let app = isRemote ? nil : frontmostApp()
        let rules = rules()
        if let reason = PrivacyFilter.skipReason(types: types, source: source, bundleID: app?.bundleID, rules: rules) {
            onEvent?(.skipped(reason))
            return
        }

        guard let snapshot = await readSnapshot() else {
            log.error("Не удалось прочитать буфер за \(self.readTimeout, privacy: .public), удалённая: \(isRemote)")
            if isRemote { savePlaceholder(.remoteTimeout, source: source, app: app) }
            return
        }
        if let reason = PrivacyFilter.skipReason(types: snapshot.allTypes, source: source, bundleID: app?.bundleID, rules: rules) {
            onEvent?(.skipped(reason))
            return
        }
        if snapshot.totalBytes > maxBytes {
            savePlaceholder(.tooLarge(bytes: snapshot.totalBytes), source: source, app: app)
            return
        }
        guard let classified = ItemClassifier.classify(snapshot) else {
            // Копия с iPhone объявила типы, но данные не пришли: оставляем карточку, а не теряем молча.
            if isRemote && snapshot.totalBytes == 0 {
                log.error("Копия с iPhone пришла без данных, типы: \(snapshot.allTypes.sorted().joined(separator: ", "), privacy: .public)")
                savePlaceholder(.remoteTimeout, source: source, app: app)
            }
            return
        }
        do {
            let result = try store.save(classified, source: source, app: app, at: now())
            onEvent?(.saved(id: result.id, result: result, kind: classified.kind))
        } catch {
            log.error("Не удалось сохранить запись: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func savePlaceholder(_ reason: PlaceholderReason, source: ItemSource, app: SourceApp?) {
        do {
            let id = try store.savePlaceholder(reason, source: source, app: app, at: now())
            onEvent?(.placeholder(id: id))
        } catch {
            log.error("Не удалось сохранить заглушку: \(error.localizedDescription, privacy: .public)")
        }
    }

    /// Читает снимок в фоне; если не успел за readTimeout, возвращает nil.
    private func readSnapshot() async -> PasteboardSnapshot? {
        let pb = pasteboard
        let timeout = readTimeout
        return await withCheckedContinuation { (cont: CheckedContinuation<PasteboardSnapshot?, Never>) in
            let once = ResumeOnce()
            Task.detached(priority: .userInitiated) {
                let snapshot = try? pb.snapshot()
                if once.claim() { cont.resume(returning: snapshot) }
            }
            Task.detached {
                try? await Task.sleep(for: timeout)
                if once.claim() { cont.resume(returning: nil) }
            }
        }
    }
}

private final class ResumeOnce: @unchecked Sendable {
    private let lock = NSLock()
    private var done = false

    func claim() -> Bool {
        lock.withLock {
            if done { return false }
            done = true
            return true
        }
    }
}
