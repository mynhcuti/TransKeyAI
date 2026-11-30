import Foundation

public enum AppGroupConfig {
    public static let defaultSuiteName = "group.com.transkeyai.shared"
    public static let defaultBackendBaseURL = "https://api.transkeyai.example.com"
    public static let maxTranslationCharacters = 1000
    public static let requestTimeoutSeconds: TimeInterval = 15

    public static var suiteName: String {
        if let configured = Bundle.main.object(forInfoDictionaryKey: "TransKeyAppGroup") as? String,
           !configured.isEmpty,
           !configured.contains("$(") {
            return configured
        }
        return defaultSuiteName
    }
}
