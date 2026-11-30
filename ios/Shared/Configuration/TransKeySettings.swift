import Foundation

public struct TransKeySettings: Codable, Equatable, Sendable {
    public var targetLanguage: TargetLanguage
    public var tone: TranslationTone
    public var telexEnabled: Bool
    public var autoCapitalize: Bool
    public var backendBaseURL: String
    public var useMockTranslation: Bool
    public var hasCompletedOnboarding: Bool

    public init(
        targetLanguage: TargetLanguage = .simplifiedChinese,
        tone: TranslationTone = .natural,
        telexEnabled: Bool = true,
        autoCapitalize: Bool = true,
        backendBaseURL: String = AppGroupConfig.defaultBackendBaseURL,
        useMockTranslation: Bool = false,
        hasCompletedOnboarding: Bool = false
    ) {
        self.targetLanguage = targetLanguage
        self.tone = tone
        self.telexEnabled = telexEnabled
        self.autoCapitalize = autoCapitalize
        self.backendBaseURL = backendBaseURL
        self.useMockTranslation = useMockTranslation
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    public var normalizedBackendURL: URL? {
        let trimmed = backendBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed),
              let scheme = url.scheme?.lowercased(),
              scheme == "https" || scheme == "http",
              url.host != nil else {
            return nil
        }
        return url
    }

    public var isUsingInsecureNonLocalURL: Bool {
        guard let url = normalizedBackendURL,
              url.scheme?.lowercased() == "http",
              let host = url.host?.lowercased() else {
            return false
        }
        return host != "localhost" && host != "127.0.0.1"
    }

    /// Returns true only when a non-placeholder backend URL is explicitly configured.
    /// Prevents Milestone 3 UI from issuing external network requests to the default example placeholder.
    public var isConfiguredBackendEndpoint: Bool {
        guard let url = normalizedBackendURL,
              let host = url.host?.lowercased() else {
            return false
        }
        if host == "example.com" || host.hasSuffix(".example.com") {
            return false
        }
        return true
    }
}
