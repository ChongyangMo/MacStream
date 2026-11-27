import Foundation
import ServiceManagement

enum BackgroundSettings {
    static let loginItem = SMAppService.mainApp

    static func applyLoginItem(_ enabled: Bool) throws {
        let registered = loginItem.status == .enabled || loginItem.status == .requiresApproval
        if enabled && !registered {
            try loginItem.register()
        } else if !enabled && registered {
            try loginItem.unregister()
        }
    }

    static func update(_ key: WritableKeyPath<Config, Bool>, to value: Bool, apply: () throws -> Void) throws {
        let original = try JSONDecoder().decode(Config.self, from: Data(contentsOf: Config.url))
        var updated = original
        updated[keyPath: key] = value
        try updated.save()
        do {
            try apply()
        } catch {
            do {
                try original.save()
            } catch {
                Log.info("恢复后台设置失败：\(error.localizedDescription)")
            }
            throw error
        }
    }
}
