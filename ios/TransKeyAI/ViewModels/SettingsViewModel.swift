import Foundation
import SwiftUI
import TransKeyCore

@MainActor
final class SettingsViewModel: ObservableObject {
    enum ConnectionTestState: Equatable {
        case idle
        case testing
        case success(String)
        case failure(String)
    }

    struct SandboxTranslationOutcome: Equatable {
        let sourceText: String
        let translatedText: String
        let targetLanguage: TargetLanguage
        let latencyMs: Int
        let isMock: Bool
    }

    enum SandboxTranslationState: Equatable {
        case idle
        case translating
        case success(SandboxTranslationOutcome)
        case failure(String)
    }

    @Published var settings: TransKeySettings {
        didSet {
            if settings != oldValue { resetSandbox() }
            store.save(settings)
        }
    }
    @Published var isKeyboardEnabled: Bool = false
    @Published var connectionTestState: ConnectionTestState = .idle
    private var sandboxTask: Task<Void, Never>?
    @Published private(set) var sandboxState: SandboxTranslationState = .idle

    private let store: SettingsStoring

    init(store: SettingsStoring = SharedSettingsStore()) {
        self.store = store
        self.settings = store.load()
        refreshKeyboardStatus()
    }

    func refreshKeyboardStatus() {
        isKeyboardEnabled = KeyboardStatusChecker.isKeyboardEnabled()
    }

    func completeOnboarding() {
        settings.hasCompletedOnboarding = true
    }

    func resetDefaults() {
        store.reset()
        settings = TransKeySettings()
        connectionTestState = .idle
        resetSandbox()
    }

    func resetSandbox() {
        sandboxTask?.cancel()
        sandboxTask = nil
        sandboxState = .idle
    }

    func testBackendConnection() async {
        connectionTestState = .testing

        guard let client = makeActiveClient() else {
            connectionTestState = .failure(
                "Chưa cấu hình máy chủ dịch. Bật Chế độ Demo (Offline) hoặc nhập URL https:// của backend."
            )
            return
        }

        let start = Date()
        do {
            let response = try await client.translate(
                TranslationRequest(
                    text: "Xin chào, bạn khỏe không?",
                    sourceLanguage: .vietnamese,
                    targetLanguage: settings.targetLanguage,
                    tone: settings.tone
                )
            )
            let ms = Int(Date().timeIntervalSince(start) * 1000)
            connectionTestState = .success("Kết nối OK (\(ms) ms): \"\(response.translatedText)\"")
        } catch {
            connectionTestState = .failure(error.localizedDescription)
        }
    }

    func translateSandboxText(_ rawText: String) {
        resetSandbox()
        let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            sandboxState = .failure("Hãy nhập hoặc chọn một câu tiếng Việt trước khi dịch.")
            return
        }

        guard let client = makeActiveClient() else {
            sandboxState = .failure(
                "Chưa có máy chủ dịch. Vào Cài đặt → Máy chủ để nhập URL https:// hoặc bật Chế độ Demo."
            )
            return
        }

        sandboxState = .translating
        let target = settings.targetLanguage
        let start = Date()

        sandboxTask = Task {
            guard !Task.isCancelled else { return }
            do {
                let response = try await client.translate(
                    TranslationRequest(
                        text: trimmed,
                        sourceLanguage: .vietnamese,
                        targetLanguage: target,
                        tone: settings.tone
                    )
                )
                guard !Task.isCancelled else { return }
                let ms = max(1, Int(Date().timeIntervalSince(start) * 1000))
                sandboxState = .success(
                    SandboxTranslationOutcome(
                        sourceText: trimmed,
                        translatedText: response.translatedText,
                        targetLanguage: response.targetLanguage,
                        latencyMs: ms,
                        isMock: response.isMock ?? settings.useMockTranslation
                    )
                )
            } catch {
                guard !Task.isCancelled else { return }
                sandboxState = .failure(error.localizedDescription)
            }
        }
    }

    private func makeActiveClient() -> TranslationClientProtocol? {
        if settings.useMockTranslation {
            return MockTranslationClient(simulatedDelayMilliseconds: 150)
        }
        guard settings.isConfiguredBackendEndpoint, let url = settings.normalizedBackendURL else {
            return nil
        }
        return TranslationAPIClient(baseURL: url, mobileSession: SessionKeychain.load())
    }
}
