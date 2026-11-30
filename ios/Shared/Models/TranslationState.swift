import Foundation

/// Explicit UI states for the in-keyboard translation workflow.
public enum TranslationState: Equatable, Sendable {
    case idle
    case translating(original: String)
    case success(original: String, translated: String, targetLanguage: TargetLanguage)
    case failed(original: String, message: String)
    case offline(original: String)
    case emptyInput
    case fullAccessUnavailable(original: String?)

    public var isPanelVisible: Bool {
        switch self {
        case .idle:
            return false
        case .translating, .success, .failed, .offline, .emptyInput, .fullAccessUnavailable:
            return true
        }
    }

    public var preservedOriginalText: String? {
        switch self {
        case .translating(let original),
             .success(let original, _, _),
             .failed(let original, _),
             .offline(let original):
            return original
        case .fullAccessUnavailable(let original):
            return original
        case .idle, .emptyInput:
            return nil
        }
    }
}
