import Foundation

public enum AppGroupConfig {
    public static let defaultSuiteName = "group.com.transkeyai.shared"
    public static let defaultDevelopmentBackendURL = "http://127.0.0.1:3000"
    public static let fallbackStagingBackendURL = "https://staging-api.transkeyai.example.com"
    public static let defaultBackendBaseURL = "https://api.transkeyai.example.com"
    public static let maxTranslationCharacters = 1000
    public static let requestTimeoutSeconds: TimeInterval = 20

    /// Staging backend URL injected at build time via `TransKeyStagingBackendURL` in Info.plist
    /// (shared identically by Main App and Keyboard Extension; rejects non-HTTPS non-localhost values).
    public static var defaultStagingBackendURL: String {
        resolveConfiguredStagingURL(
            infoValue: Bundle.main.object(forInfoDictionaryKey: "TransKeyStagingBackendURL") as? String
        )
    }

    /// Default deployment environment injected at build time via `TransKeyDefaultEnvironment` in Info.plist.
    public static var defaultDeploymentEnvironment: DeploymentEnvironment {
        resolveDefaultEnvironment(
            infoValue: Bundle.main.object(forInfoDictionaryKey: "TransKeyDefaultEnvironment") as? String
        )
    }

    public static var suiteName: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "TransKeyAppGroup") as? String,
           !configured.isEmpty,
           !configured.contains("$(") {
            return configured
        }
        return defaultSuiteName
    }

    public static func resolveConfiguredStagingURL(infoValue: String?) -> String {
        guard let raw = infoValue?.trimmingCharacters(in: .whitespacesAndNewlines),
              !raw.isEmpty,
              !raw.contains("$("),
              let url = URL(string: raw),
              let scheme = url.scheme?.lowercased(),
              scheme == "https",
              url.host != nil else {
            return fallbackStagingBackendURL
        }
        return raw
    }

    public static func resolveDefaultEnvironment(infoValue: String?) -> DeploymentEnvironment {
        guard let raw = infoValue?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
              !raw.isEmpty,
              !raw.contains("$("),
              let env = DeploymentEnvironment(rawValue: raw) else {
            return .production
        }
        return env
    }
}
