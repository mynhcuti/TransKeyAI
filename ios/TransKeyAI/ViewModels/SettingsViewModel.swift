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

    @Published var settings: TransKeySettings {
        didSet {
            store.save(settings)
        }
    }
    @Published var isKeyboardEnabled: Bool = false
    @Published var connectionTestState: ConnectionTestState = .idle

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
    }

    func testBackendConnection() async {
        connectionTestState = .testing

        let client: TranslationClientProtocol
        if settings.useMockTranslation {
            client = MockTranslationClient(simulatedDelayMilliseconds: 150)
        } else {
            guard let url = settings.normalizedBackendURL else {
                connectionTestState = .failure("Invalid backend URL. Enter a valid https:// URL.")
                return
            }
            client = TranslationAPIClient(baseURL: url)
        }

        do {
            let response = try await client.translate(
                TranslationRequest(
                    text: "Xin chào, bạn khỏe không?",
                    sourceLanguage: .vietnamese,
                    targetLanguage: settings.targetLanguage,
                    tone: settings.tone
                )
            )
            connectionTestState = .success("Connected: \"\(response.translatedText)\"")
        } catch {
            connectionTestState = .failure(error.localizedDescription)
        }
    }
}
