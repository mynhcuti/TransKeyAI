import SwiftUI

struct PrivacyView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Core Privacy Commitments") {
                    privacyRow(
                        icon: "hand.tap",
                        title: "Manual Translation Only",
                        detail: "TransKey AI never streams or collects what you type in the background. Text is sent to the translation backend only when you explicitly tap Translate."
                    )
                    privacyRow(
                        icon: "trash.slash",
                        title: "No Default Storage or Logging",
                        detail: "The TransKey AI backend does not persist your messages in a database and is designed not to log original or translated text."
                    )
                    privacyRow(
                        icon: "lock.fill",
                        title: "Password Fields Protected",
                        detail: "When iOS marks a field as secure text entry, TransKey AI suspends its composition buffer and disables the translation button."
                    )
                    privacyRow(
                        icon: "key.slash",
                        title: "Server-Side AI Credentials",
                        detail: "AI provider credentials live exclusively on the backend server, never inside the iOS app or keyboard binary."
                    )
                }

                Section("About \"Allow Full Access\"") {
                    Text("iOS requires \"Allow Full Access\" for any third-party keyboard that communicates over the network or reads shared App Group preferences. TransKey AI uses Full Access strictly to read your non-secret settings (language, tone, backend URL) and send your text to the configured backend only when you explicitly tap Translate. Offline Vietnamese typing still works with Full Access disabled, and TransKey AI never uses the clipboard as a substitute for UITextDocumentProxy.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Third-Party AI Processing & Honest Limitations") {
                    Text("When you tap Translate with a live backend configured, the text you chose to translate is sent to your TransKey AI backend and processed by the server's configured AI provider (such as Google Gemini, an OpenAI-compatible provider, or a self-hosted Ollama model). Review your backend deployment and chosen AI provider's privacy terms before translating sensitive content.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Privacy")
        }
    }

    private func privacyRow(icon: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .font(.title3)
                .foregroundStyle(.tint)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 3)
    }
}
