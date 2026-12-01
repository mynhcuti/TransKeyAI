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
    case english = "en"
    case japanese = "ja"
    case korean = "ko"
    case thai = "th"
    case indonesian = "id"
    case french = "fr"
    case german = "de"
    case spanish = "es"
    case portuguese = "pt"
    case russian = "ru"

    public var id: String { rawValue }

    public var shortCode: String {
        switch self {
        case .simplifiedChinese: return "ZH (简)"
        case .traditionalChinese: return "ZH (繁)"
        case .english: return "EN"
        case .japanese: return "JA"
        case .korean: return "KO"
        case .thai: return "TH"
        case .indonesian: return "ID"
        case .french: return "FR"
        case .german: return "DE"
        case .spanish: return "ES"
        case .portuguese: return "PT"
        case .russian: return "RU"
        }
    }

    public var compactCode: String {
        switch self {
        case .simplifiedChinese, .traditionalChinese: return "ZH"
        case .english: return "EN"
        case .japanese: return "JA"
        case .korean: return "KO"
        case .thai: return "TH"
        case .indonesian: return "ID"
        case .french: return "FR"
        case .german: return "DE"
        case .spanish: return "ES"
        case .portuguese: return "PT"
        case .russian: return "RU"
        }
    }

    public var displayName: String {
        switch self {
        case .simplifiedChinese: return "Simplified Chinese (简体中文)"
        case .traditionalChinese: return "Traditional Chinese (繁體中文)"
        case .english: return "English"
        case .japanese: return "Japanese (日本語)"
        case .korean: return "Korean (한국어)"
        case .thai: return "Thai (ภาษาไทย)"
        case .indonesian: return "Indonesian (Bahasa Indonesia)"
        case .french: return "French (Français)"
        case .german: return "German (Deutsch)"
        case .spanish: return "Spanish (Español)"
        case .portuguese: return "Portuguese (Português)"
        case .russian: return "Russian (Русский)"
        }
    }

    public func toggled() -> TargetLanguage {
        let all = Self.allCases
        guard let index = all.firstIndex(of: self) else {
            return .simplifiedChinese
        }
        return all[(index + 1) % all.count]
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
        case .natural: return "Balanced everyday conversational phrasing"
        case .casual: return "Relaxed everyday phrasing"
        case .polite: return "Courteous and respectful wording"
        case .gaming: return "Concise team callouts & gaming terms"
        }
    }
}
