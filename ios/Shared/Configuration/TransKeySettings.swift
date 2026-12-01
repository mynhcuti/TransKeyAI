import Foundation

/// Deployment environment selector for the backend URL shared between Main App and Keyboard Extension.
/// Never stores API keys or static production secrets.
public enum DeploymentEnvironment: String, Codable, CaseIterable, Sendable, Identifiable {
    case development
    case staging
    case production

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .development: return "Development"
        case .staging: return "Staging"
        case .production: return "Production"
        }
    }

    public var defaultBaseURL: String {
        switch self {
        case .development: return AppGroupConfig.defaultDevelopmentBackendURL
        case .staging: return AppGroupConfig.defaultStagingBackendURL
        case .production: return AppGroupConfig.defaultBackendBaseURL
        }
    }
}

/// Height density preset for the custom keyboard rows (especially helpful in landscape games).
public enum KeyboardSizePreset: String, Codable, CaseIterable, Sendable, Identifiable {
    case compact
    case standard
    case comfortable

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .compact: return "Gọn (Chơi game)"
        case .standard: return "Chuẩn"
        case .comfortable: return "Thoải mái"
        }
    }

    public var rowHeightDelta: Double {
        switch self {
        case .compact: return -16
        case .standard: return 0
        case .comfortable: return 18
        }
    }
}

public struct TransKeySettings: Codable, Equatable, Sendable {
    public var targetLanguage: TargetLanguage
    public var tone: TranslationTone
    public var telexEnabled: Bool
    public var autoCapitalize: Bool
    public var hapticFeedbackEnabled: Bool
    public var keyboardSizePreset: KeyboardSizePreset
    public var showQuickCallouts: Bool
    public var deploymentEnvironment: DeploymentEnvironment
    public var backendBaseURL: String
    public var useMockTranslation: Bool
    public var hasCompletedOnboarding: Bool

    public init(
        targetLanguage: TargetLanguage = .simplifiedChinese,
        tone: TranslationTone = .natural,
        telexEnabled: Bool = true,
        autoCapitalize: Bool = true,
        hapticFeedbackEnabled: Bool = true,
        keyboardSizePreset: KeyboardSizePreset = .standard,
        showQuickCallouts: Bool = true,
        deploymentEnvironment: DeploymentEnvironment = AppGroupConfig.defaultDeploymentEnvironment,
        backendBaseURL: String? = nil,
        useMockTranslation: Bool = false,
        hasCompletedOnboarding: Bool = false
    ) {
        self.targetLanguage = targetLanguage
        self.tone = tone
        self.telexEnabled = telexEnabled
        self.autoCapitalize = autoCapitalize
        self.hapticFeedbackEnabled = hapticFeedbackEnabled
        self.keyboardSizePreset = keyboardSizePreset
        self.showQuickCallouts = showQuickCallouts
        self.deploymentEnvironment = deploymentEnvironment
        self.backendBaseURL = backendBaseURL ?? deploymentEnvironment.defaultBaseURL
        self.useMockTranslation = useMockTranslation
        self.hasCompletedOnboarding = hasCompletedOnboarding
    }

    enum CodingKeys: String, CodingKey {
        case targetLanguage
        case tone
        case telexEnabled
        case autoCapitalize
        case hapticFeedbackEnabled
        case keyboardSizePreset
        case showQuickCallouts
        case deploymentEnvironment
        case backendBaseURL
        case useMockTranslation
        case hasCompletedOnboarding
    }

    /// Backward-compatible decoder so existing App Group settings saved before Milestone 6 decode cleanly.
    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        targetLanguage = try container.decodeIfPresent(TargetLanguage.self, forKey: .targetLanguage) ?? .simplifiedChinese
        tone = try container.decodeIfPresent(TranslationTone.self, forKey: .tone) ?? .natural
        telexEnabled = try container.decodeIfPresent(Bool.self, forKey: .telexEnabled) ?? true
        autoCapitalize = try container.decodeIfPresent(Bool.self, forKey: .autoCapitalize) ?? true
        hapticFeedbackEnabled = try container.decodeIfPresent(Bool.self, forKey: .hapticFeedbackEnabled) ?? true
        keyboardSizePreset = try container.decodeIfPresent(KeyboardSizePreset.self, forKey: .keyboardSizePreset) ?? .standard
        showQuickCallouts = try container.decodeIfPresent(Bool.self, forKey: .showQuickCallouts) ?? true
        deploymentEnvironment = try container.decodeIfPresent(DeploymentEnvironment.self, forKey: .deploymentEnvironment) ?? .production
        backendBaseURL = try container.decodeIfPresent(String.self, forKey: .backendBaseURL) ?? AppGroupConfig.defaultBackendBaseURL
        useMockTranslation = try container.decodeIfPresent(Bool.self, forKey: .useMockTranslation) ?? false
        hasCompletedOnboarding = try container.decodeIfPresent(Bool.self, forKey: .hasCompletedOnboarding) ?? false
    }

    /// Applies the primary Arena of Valor Taiwan (傳說對決) preset: VI -> zh-TW (Traditional Chinese) + Gaming tone.
    public mutating func applyTaiwanGamingPreset() {
        targetLanguage = .traditionalChinese
        tone = .gaming
    }

    public var isTaiwanGamingPresetActive: Bool {
        targetLanguage == .traditionalChinese && tone == .gaming
    }

    public mutating func selectDeploymentEnvironment(_ environment: DeploymentEnvironment) {
        deploymentEnvironment = environment
        backendBaseURL = environment.defaultBaseURL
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
    /// Prevents issuing external network requests to unconfigured `example.com` placeholders.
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
