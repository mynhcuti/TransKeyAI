import SwiftUI
import TransKeyCore

struct SettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Translation") {
                    Picker("Target Chinese", selection: $viewModel.settings.targetLanguage) {
                        ForEach(TargetLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }

                    Picker("Tone", selection: $viewModel.settings.tone) {
                        ForEach(TranslationTone.allCases) { tone in
                            VStack(alignment: .leading) {
                                Text(tone.displayName)
                            }
                            .tag(tone)
                        }
                    }

                    Text(viewModel.settings.tone.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Vietnamese Typing") {
                    Toggle("Vietnamese Telex Input", isOn: $viewModel.settings.telexEnabled)
                    Toggle("Auto-Capitalize Sentences", isOn: $viewModel.settings.autoCapitalize)
                }

                Section("Translation Service") {
                    Toggle("Offline Demo Mode (Mock)", isOn: $viewModel.settings.useMockTranslation)

                    if !viewModel.settings.useMockTranslation {
                        TextField("https://api.example.com", text: $viewModel.settings.backendBaseURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()

                        if viewModel.settings.isUsingInsecureNonLocalURL {
                            Label(
                                "Use HTTPS for production backends so translation requests stay encrypted in transit.",
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .font(.caption)
                            .foregroundStyle(.orange)
                        }
                    }

                    Button {
                        Task {
                            await viewModel.testBackendConnection()
                        }
                    } label: {
                        HStack {
                            Text("Test Translation Connection")
                            Spacer()
                            if case .testing = viewModel.connectionTestState {
                                ProgressView()
                            }
                        }
                    }
                    .disabled(viewModel.connectionTestState == .testing)

                    switch viewModel.connectionTestState {
                    case .idle, .testing:
                        EmptyView()
                    case .success(let message):
                        Label(message, systemImage: "checkmark.circle.fill")
                            .font(.caption)
                            .foregroundStyle(.green)
                    case .failure(let message):
                        Label(message, systemImage: "xmark.octagon.fill")
                            .font(.caption)
                            .foregroundStyle(.red)
                    }
                }

                Section {
                    Button("Reset Preferences to Default", role: .destructive) {
                        viewModel.resetDefaults()
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }
}
