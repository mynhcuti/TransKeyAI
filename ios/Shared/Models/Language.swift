import Foundation

public enum SourceLanguage: String, Codable, CaseIterable, Sendable, Identifiable {
    case vietnamese = "vi"

    public var id: String { rawValue }

    public var shortCode: String { "VI" }

    public var displayName: String { "Vietnamese" }
}

public enum TargetLanguage: String, Codable, CaseIterable, Sendable, Identifiable {
    case simplifiedChinese = "zh-CN"
    case traditionalChinese = "zh-TW"

    public var id: String { rawValue }

    public var shortCode: String {
        switch self {
        case .simplifiedChinese: return "ZH (简)"
        case .traditionalChinese: return "ZH (繁)"
        }
    }

    public var compactCode: String { "ZH" }

    public var displayName: String {
        switch self {
        case .simplifiedChinese: return "Simplified Chinese (简体中文)"
        case .traditionalChinese: return "Traditional Chinese (繁體中文)"
        }
    }

    public func toggled() -> TargetLanguage {
        switch self {
        case .simplifiedChinese: return .traditionalChinese
        case .traditionalChinese: return .simplifiedChinese
        }
    }
}

public enum TranslationTone: String, Codable, CaseIterable, Sendable, Identifiable {
    case natural
    case casual
    case polite
    case gaming

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .natural: return "Natural"
        case .casual: return "Casual"
        case .polite: return "Polite"
        case .gaming: return "Gaming Chat"
        }
    }

    public var subtitle: String {
        switch self {
        case .natural: return "Balanced conversational Chinese"
        case .casual: return "Relaxed everyday phrasing"
        case .polite: return "Courteous and respectful wording"
        case .gaming: return "Concise team callouts & gaming terms"
        }
    }
}
