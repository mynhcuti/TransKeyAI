import SwiftUI
import TransKeyCore

struct SettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel

    var body: some View {
        NavigationStack {
            Form {
                Section("Quick Gaming Preset") {
                    Button {
                        viewModel.settings.applyTaiwanGamingPreset()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Arena of Valor Taiwan (傳說對決)")
                                    .font(.subheadline.weight(.semibold))
                                Text("Sets VI → Traditional Chinese (zh-TW) · Gaming tone")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if viewModel.settings.isTaiwanGamingPresetActive {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .accessibilityLabel("Preset active")
                            }
                        }
                    }
                }

                Section("Translation") {
                    Picker("Target Language", selection: $viewModel.settings.targetLanguage) {
                        ForEach(TargetLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }

                    Picker("Tone", selection: $viewModel.settings.tone) {
                        ForEach(TranslationTone.allCases) { tone in
                            Text(tone.displayName).tag(tone)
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
                        Picker("Environment", selection: Binding(
                            get: { viewModel.settings.deploymentEnvironment },
                            set: { viewModel.settings.selectDeploymentEnvironment($0) }
                        )) {
                            ForEach(DeploymentEnvironment.allCases) { env in
                                Text(env.displayName).tag(env)
                            }
                        }

                        TextField("https://api.example.com", text: $viewModel.settings.backendBaseURL)
                            .keyboardType(.URL)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityLabel("Backend URL")

                        if viewModel.settings.isUsingInsecureNonLocalURL {
                            Label(
                                "Use HTTPS for staging and production backends so translation requests stay encrypted in transit.",
                                systemImage: "exclamationmark.triangle.fill"
                            )
                            .font(.caption)
                            .foregroundStyle(.orange)
                        }

                        Text("AI provider keys are stored only on your backend server — never inside the iOS app or App Group storage.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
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
