import Foundation

struct OnboardingStep: Identifiable, Equatable {
    let id: Int
    let symbolName: String
    let title: String
    let description: String

    static let defaultSteps: [OnboardingStep] = [
        OnboardingStep(
            id: 0,
            symbolName: "keyboard.badge.ellipsis",
            title: "Type Vietnamese Anywhere",
            description: "Write Vietnamese naturally with built-in Telex support directly inside game chats and messaging apps."
        ),
        OnboardingStep(
            id: 1,
            symbolName: "character.bubble",
            title: "One-Tap Chinese Translation",
            description: "Tap Translate on the keyboard bar when you are ready. Review the Chinese result, then Insert or Replace without leaving your app."
        ),
        OnboardingStep(
            id: 2,
            symbolName: "hand.raised.shield",
            title: "Privacy-First by Design",
            description: "TransKey AI never sends keystrokes automatically. Text is only translated when you press Translate, and password fields are always ignored."
        ),
    ]
}
