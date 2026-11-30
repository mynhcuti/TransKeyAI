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
                    Text("iOS requires \"Allow Full Access\" for any third-party keyboard that makes HTTPS network calls or reads shared App Group settings. TransKey AI uses Full Access strictly to read your language/backend preferences and call the translation endpoint when you press Translate.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Third-Party AI Processing & Honest Limitations") {
                    Text("When you press Translate in live mode, the text you chose to translate is forwarded by your configured TransKey AI backend to the configured AI translation provider (such as Gemini or an OpenAI-compatible provider) over HTTPS to generate the Chinese translation. Review your chosen backend deployment and AI provider's data retention policies before translating sensitive information.")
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
