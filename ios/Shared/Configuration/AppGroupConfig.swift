import Foundation

public enum AppGroupConfig {
    public static let defaultSuiteName = "group.com.transkeyai.shared"
    public static let defaultDevelopmentBackendURL = "http://127.0.0.1:3000"
    public static let defaultStagingBackendURL = "https://staging-api.transkeyai.example.com"
    public static let defaultBackendBaseURL = "https://api.transkeyai.example.com"
    public static let maxTranslationCharacters = 1000
    public static let requestTimeoutSeconds: TimeInterval = 20

    public static var suiteName: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "TransKeyAppGroup") as? String,
           !configured.isEmpty,
           !configured.contains("$(") {
            return configured
        }
        return defaultSuiteName
    }
}
