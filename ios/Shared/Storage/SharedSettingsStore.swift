import Foundation

public protocol SettingsStoring: Sendable {
    func load() -> TransKeySettings
    func save(_ settings: TransKeySettings)
    func reset()
}

/// Persists TransKey settings in the shared App Group UserDefaults container
/// so both the Main App and Keyboard Extension read consistent preferences.
public final class SharedSettingsStore: SettingsStoring, @unchecked Sendable {
    private static let settingsKey = "com.transkeyai.settings.v1"

    private let defaults: UserDefaults
    private let lock = NSLock()
    private let encoder = JSONEncoder()
    private let decoder = JSONDecoder()

    public init(suiteName: String = AppGroupConfig.suiteName) {
        self.defaults = UserDefaults(suiteName: suiteName) ?? .standard
    }

    public init(userDefaults: UserDefaults) {
        self.defaults = userDefaults
    }

    public func load() -> TransKeySettings {
        lock.lock()
        defer { lock.unlock() }

        guard let data = defaults.data(forKey: Self.settingsKey),
              let decoded = try? decoder.decode(TransKeySettings.self, from: data) else {
            return TransKeySettings()
        }
        return decoded
    }

    public func save(_ settings: TransKeySettings) {
        lock.lock()
        defer { lock.unlock() }

        if let data = try? encoder.encode(settings) {
            defaults.set(data, forKey: Self.settingsKey)
        }
    }

    public func reset() {
        lock.lock()
        defer { lock.unlock() }

        defaults.removeObject(forKey: Self.settingsKey)
    }
}
