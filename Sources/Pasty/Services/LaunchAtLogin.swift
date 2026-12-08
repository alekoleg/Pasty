import Foundation
import ServiceManagement

/// Автозапуск при входе в систему через SMAppService.
enum LaunchAtLogin {
    /// Регистрируем только копию из /Applications: сборка из папки проекта не должна попадать в объекты входа.
    static var isAvailable: Bool {
        Bundle.main.bundlePath.hasPrefix("/Applications/")
            && ProcessInfo.processInfo.environment["PASTY_DATA_DIR"] == nil
    }

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static var needsApproval: Bool {
        SMAppService.mainApp.status == .requiresApproval
    }

    static func set(_ on: Bool) throws {
        guard isAvailable else { return }
        if on {
            if SMAppService.mainApp.status != .enabled { try SMAppService.mainApp.register() }
        } else if SMAppService.mainApp.status == .enabled {
            try SMAppService.mainApp.unregister()
        }
    }
}
