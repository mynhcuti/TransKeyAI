import Foundation

/// Parsed subset of entitlements from `embedded.mobileprovision` (if bundled in the signed app/extension).
public struct EmbeddedProvisioningEntitlements: Equatable, Sendable {
    public let applicationGroups: [String]
    public let keychainAccessGroups: [String]
    public let teamIdentifier: String?

    public init(
        applicationGroups: [String] = [],
        keychainAccessGroups: [String] = [],
        teamIdentifier: String? = nil
    ) {
        self.applicationGroups = applicationGroups
        self.keychainAccessGroups = keychainAccessGroups
        self.teamIdentifier = teamIdentifier
    }

    public static func loadFromMainBundle() -> EmbeddedProvisioningEntitlements? {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let data = try? Data(contentsOf: url) else {
            return nil
        }
        return parse(data: data)
    }

    /// Extracts the XML plist from a CMS-signed `.mobileprovision` blob without assuming UTF-8 outside the plist.
    public static func parse(data: Data) -> EmbeddedProvisioningEntitlements? {
        let startMarker = Data("<plist".utf8)
        let endMarker = Data("</plist>".utf8)

        guard let startRange = data.range(of: startMarker),
              let endRange = data.range(of: endMarker, in: startRange.lowerBound..<data.endIndex) else {
            return nil
        }

        let plistData = data.subdata(in: startRange.lowerBound..<endRange.upperBound)
        guard let root = try? PropertyListSerialization.propertyList(
            from: plistData,
            options: [],
            format: nil
        ) as? [String: Any],
              let entitlements = root["Entitlements"] as? [String: Any] else {
            return nil
        }

        let appGroups = (entitlements["com.apple.security.application-groups"] as? [String]) ?? []
        let keychainGroups = (entitlements["keychain-access-groups"] as? [String]) ?? []

        var teamID = (entitlements["com.apple.developer.team-identifier"] as? String)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        if teamID?.isEmpty ?? true,
           let appID = entitlements["application-identifier"] as? String,
           let dot = appID.firstIndex(of: ".") {
            let prefix = String(appID[..<dot]).trimmingCharacters(in: .whitespacesAndNewlines)
            if !prefix.isEmpty, !prefix.contains("*") {
                teamID = prefix
            }
        }

        return EmbeddedProvisioningEntitlements(
            applicationGroups: appGroups,
            keychainAccessGroups: keychainGroups,
            teamIdentifier: (teamID?.isEmpty == false) ? teamID : nil
        )
    }
}

public enum AppGroupConfig {
    public static let defaultSuiteName = "group.com.transkeyai.shared"
    public static let sharedKeychainSuffix = "com.transkeyai.shared"
    public static let defaultDevelopmentBackendURL = "http://127.0.0.1:3000"
    public static let fallbackStagingBackendURL = "https://staging-api.transkeyai.example.com"
    public static let defaultBackendBaseURL = "https://api.transkeyai.example.com"
    public static let maxTranslationCharacters = 1000
    public static let requestTimeoutSeconds: TimeInterval = 20

    private static let cachedProvisioningEntitlements: EmbeddedProvisioningEntitlements? =
        EmbeddedProvisioningEntitlements.loadFromMainBundle()

    private static let cachedSuiteResolution: (suiteName: String, isAccessible: Bool) = {
        let infoAppGroup = Bundle.main.object(forInfoDictionaryKey: "TransKeyAppGroup") as? String
        let altAppGroups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        return resolveSuiteNameWithAccessibility(
            configuredInfoValue: infoAppGroup,
            altAppGroups: altAppGroups,
            provisioningEntitlements: cachedProvisioningEntitlements,
            hasContainer: { identifier in
                FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) != nil
            }
        )
    }()

    private static let cachedKeychainAccessGroupCandidates: [String] = {
        let infoAppGroup = Bundle.main.object(forInfoDictionaryKey: "TransKeyAppGroup") as? String
        let altAppGroups = Bundle.main.object(forInfoDictionaryKey: "ALTAppGroups") as? [String] ?? []
        return resolveKeychainAccessGroupCandidates(
            configuredInfoValue: infoAppGroup,
            altAppGroups: altAppGroups,
            provisioningEntitlements: cachedProvisioningEntitlements,
            hasContainer: { identifier in
                FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) != nil
            }
        )
    }()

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

    /// Active App Group identifier for `SharedSettingsStore` and shared Keychain access.
    /// Prefers an accessible container from `TransKeyAppGroup`, `ALTAppGroups` (AltStore/SideStore),
    /// or `embedded.mobileprovision` so re-signed IPAs with remapped App Groups still sync cleanly.
    public static var suiteName: String {
        cachedSuiteResolution.suiteName
    }

    /// True when the resolved `suiteName` maps to a live App Group container granted to this binary.
    public static var hasAccessibleAppGroup: Bool {
        cachedSuiteResolution.isAccessible
    }

    /// Ordered, deterministic candidate shared Keychain access groups computed identically
    /// by both the Main App and Keyboard Extension processes.
    public static var keychainAccessGroupCandidates: [String] {
        cachedKeychainAccessGroupCandidates
    }

    public static func resolveSuiteName(
        configuredInfoValue: String?,
        altAppGroups: [String] = [],
        provisioningEntitlements: EmbeddedProvisioningEntitlements? = nil,
        hasContainer: (String) -> Bool
    ) -> String {
        resolveSuiteNameWithAccessibility(
            configuredInfoValue: configuredInfoValue,
            altAppGroups: altAppGroups,
            provisioningEntitlements: provisioningEntitlements,
            hasContainer: hasContainer
        ).suiteName
    }

    public static func resolveSuiteNameWithAccessibility(
        configuredInfoValue: String?,
        altAppGroups: [String] = [],
        provisioningEntitlements: EmbeddedProvisioningEntitlements? = nil,
        hasContainer: (String) -> Bool
    ) -> (suiteName: String, isAccessible: Bool) {
        let candidates = appGroupCandidates(
            configuredInfoValue: configuredInfoValue,
            altAppGroups: altAppGroups,
            provisioningEntitlements: provisioningEntitlements
        )

        if let accessible = candidates.first(where: hasContainer) {
            return (accessible, true)
        }

        if let configured = normalizedExplicitIdentifier(configuredInfoValue) {
            return (configured, false)
        }
        return (defaultSuiteName, false)
    }

    public static func resolveKeychainAccessGroupCandidates(
        configuredInfoValue: String?,
        altAppGroups: [String] = [],
        provisioningEntitlements: EmbeddedProvisioningEntitlements? = nil,
        hasContainer: (String) -> Bool
    ) -> [String] {
        var result: [String] = []
        func appendUnique(_ value: String) {
            guard !value.isEmpty, !result.contains(value) else { return }
            result.append(value)
        }

        let appGroups = appGroupCandidates(
            configuredInfoValue: configuredInfoValue,
            altAppGroups: altAppGroups,
            provisioningEntitlements: provisioningEntitlements
        )

        // 1. Live accessible App Groups first (preserves exact compatibility with properly signed & remapped builds).
        for group in appGroups where hasContainer(group) {
            appendUnique(group)
        }

        // 2. Shared Keychain Access Groups from provisioning profile (works on wildcard paid/ESign/Feather certs
        //    even when com.apple.security.application-groups is absent).
        if let provisioning = provisioningEntitlements {
            var wildcardEntries: [String] = []

            for raw in provisioning.keychainAccessGroups {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty, !trimmed.contains("$(") else { continue }
                if trimmed.hasSuffix(".*") {
                    let prefix = String(trimmed.dropLast(2))
                    if !prefix.isEmpty, !prefix.contains("*") {
                        appendUnique("\(prefix).\(sharedKeychainSuffix)")
                        wildcardEntries.append(trimmed)
                    }
                } else if !trimmed.contains("*") {
                    appendUnique(trimmed)
                }
            }

            if let teamID = provisioning.teamIdentifier?.trimmingCharacters(in: .whitespacesAndNewlines),
               !teamID.isEmpty, !teamID.contains("*") {
                appendUnique("\(teamID).\(sharedKeychainSuffix)")
            }

            for wildcard in wildcardEntries {
                appendUnique(wildcard)
            }
        }

        // 3. Remaining configured/provisioned App Groups as final fallback (e.g. Simulator or non-standard setups).
        for group in appGroups {
            appendUnique(group)
        }

        return result
    }

    private static func appGroupCandidates(
        configuredInfoValue: String?,
        altAppGroups: [String],
        provisioningEntitlements: EmbeddedProvisioningEntitlements?
    ) -> [String] {
        var candidates: [String] = []
        func appendCandidate(_ raw: String?) {
            guard let clean = normalizedExplicitIdentifier(raw), !candidates.contains(clean) else {
                return
            }
            candidates.append(clean)
        }

        appendCandidate(configuredInfoValue)
        for group in altAppGroups {
            appendCandidate(group)
        }
        if let provisioned = provisioningEntitlements?.applicationGroups {
            for group in provisioned {
                appendCandidate(group)
            }
        }
        appendCandidate(defaultSuiteName)
        return candidates
    }

    private static func normalizedExplicitIdentifier(_ raw: String?) -> String? {
        guard let trimmed = raw?.trimmingCharacters(in: .whitespacesAndNewlines),
              !trimmed.isEmpty,
              !trimmed.contains("$("),
              !trimmed.contains("*") else {
            return nil
        }
        return trimmed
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
