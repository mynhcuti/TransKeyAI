import SwiftUI

struct TranslationSandboxView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @State private var messageText: String = ""
    @FocusState private var isEditorFocused: Bool

    private let samplePhrases = [
        "Xin chào, bạn có muốn lập đội cùng tôi không?",
        "Tập trung đánh boss",
        "Đừng vào vội, chờ team",
        "Đi mid đi, tôi hỗ trợ",
    ]

    var body: some View {
        NavigationStack {
            Form {
                Section("Try TransKey AI Keyboard") {
                    TextEditor(text: $messageText)
                        .focused($isEditorFocused)
                        .frame(minHeight: 110)
                        .accessibilityLabel("Keyboard sandbox input")

                    HStack {
                        Text("Switch to TransKey AI with the Globe key, type Vietnamese, then tap Translate.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Spacer()
                        if !messageText.isEmpty {
                            Button("Clear") {
                                messageText = ""
                            }
                            .font(.caption.weight(.semibold))
                        }
                    }
                }

                Section("Current Keyboard Preferences") {
                    LabeledContent("Direction", value: "VI → \(viewModel.settings.targetLanguage.shortCode)")
                    LabeledContent("Tone", value: viewModel.settings.tone.displayName)
                    LabeledContent("Telex Input", value: viewModel.settings.telexEnabled ? "Enabled" : "Off")
                    LabeledContent("Mode", value: viewModel.settings.useMockTranslation ? "Offline Demo" : "Live Backend")
                }

                Section("Sample Gaming & Chat Phrases to Practice") {
                    ForEach(samplePhrases, id: \.self) { phrase in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(phrase)
                                .font(.subheadline)
                            Text("Type this with TransKey AI and tap Translate")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle("Keyboard Sandbox")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Done") {
                        isEditorFocused = false
                    }
                }
            }
        }
    }
}
