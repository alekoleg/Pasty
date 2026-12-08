import Foundation
import Observation

/// Настройки Pasty. Каждое изменение сразу пишется в UserDefaults.
@MainActor @Observable
public final class AppSettings {
    public static let defaultIgnoredBundleIDs = [
        "com.apple.Passwords",
        "com.apple.keychainaccess",
        "com.1password.1password",
        "com.agilebits.onepassword7",
    ]

    @ObservationIgnored private let defaults: UserDefaults

    public var panelHotKey: HotKeyCombo { didSet { save(panelHotKey, Key.panelHotKey) } }
    public var stackHotKey: HotKeyCombo { didSet { save(stackHotKey, Key.stackHotKey) } }
    public var launchAtLogin: Bool { didSet { defaults.set(launchAtLogin, forKey: Key.launchAtLogin) } }
    public var ignoredBundleIDs: [String] { didSet { defaults.set(ignoredBundleIDs, forKey: Key.ignored) } }
    public var skipConcealed: Bool { didSet { defaults.set(skipConcealed, forKey: Key.skipConcealed) } }
    public var skipTransient: Bool { didSet { defaults.set(skipTransient, forKey: Key.skipTransient) } }
    public var fetchLinkMetadata: Bool { didSet { defaults.set(fetchLinkMetadata, forKey: Key.fetchLinks) } }
    public var retention: RetentionPeriod { didSet { defaults.set(retention.rawValue, forKey: Key.retention) } }
    public var theme: AppTheme { didSet { defaults.set(theme.rawValue, forKey: Key.theme) } }
    public var pausedUntil: Date? { didSet { defaults.set(pausedUntil, forKey: Key.pausedUntil) } }
    public var didOnboard: Bool { didSet { defaults.set(didOnboard, forKey: Key.didOnboard) } }
    /// Автозапуск уже зарегистрирован при первом запуске. Дальше им управляет только переключатель.
    public var didApplyLaunchAtLogin: Bool { didSet { defaults.set(didApplyLaunchAtLogin, forKey: Key.didApplyLaunchAtLogin) } }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        panelHotKey = Self.load(defaults, Key.panelHotKey) ?? .defaultPanel
        stackHotKey = Self.load(defaults, Key.stackHotKey) ?? .defaultStack
        launchAtLogin = defaults.object(forKey: Key.launchAtLogin) as? Bool ?? true
        ignoredBundleIDs = defaults.stringArray(forKey: Key.ignored) ?? Self.defaultIgnoredBundleIDs
        skipConcealed = defaults.object(forKey: Key.skipConcealed) as? Bool ?? true
        skipTransient = defaults.object(forKey: Key.skipTransient) as? Bool ?? true
        fetchLinkMetadata = defaults.object(forKey: Key.fetchLinks) as? Bool ?? true
        retention = defaults.string(forKey: Key.retention).flatMap(RetentionPeriod.init) ?? .forever
        theme = defaults.string(forKey: Key.theme).flatMap(AppTheme.init) ?? .system
        pausedUntil = defaults.object(forKey: Key.pausedUntil) as? Date
        didOnboard = defaults.bool(forKey: Key.didOnboard)
        didApplyLaunchAtLogin = defaults.bool(forKey: Key.didApplyLaunchAtLogin)
    }

    /// Зарегистрировать автозапуск при старте: только один раз, если он включён.
    public var shouldRegisterLaunchAtLogin: Bool { launchAtLogin && !didApplyLaunchAtLogin }

    public var isPaused: Bool {
        guard let pausedUntil else { return false }
        return pausedUntil > Date()
    }

    /// Пауза на время или до возобновления (nil).
    public func pause(for interval: TimeInterval?) {
        pausedUntil = interval.map { Date().addingTimeInterval($0) } ?? .distantFuture
    }

    public func resume() {
        pausedUntil = nil
    }

    public var privacyRules: PrivacyRules {
        PrivacyRules(ignoredBundleIDs: Set(ignoredBundleIDs), skipConcealed: skipConcealed,
                     skipTransient: skipTransient, isPaused: isPaused)
    }

    private enum Key {
        static let panelHotKey = "panelHotKey"
        static let stackHotKey = "stackHotKey"
        static let launchAtLogin = "launchAtLogin"
        static let didApplyLaunchAtLogin = "didApplyLaunchAtLogin"
        static let ignored = "ignoredBundleIDs"
        static let skipConcealed = "skipConcealed"
        static let skipTransient = "skipTransient"
        static let fetchLinks = "fetchLinkMetadata"
        static let retention = "retention"
        static let theme = "theme"
        static let pausedUntil = "pausedUntil"
        static let didOnboard = "didOnboard"
    }

    private func save<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }

    private static func load<T: Decodable>(_ defaults: UserDefaults, _ key: String) -> T? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }
}
