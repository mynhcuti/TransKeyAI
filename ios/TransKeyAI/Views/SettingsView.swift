import SwiftUI
import TransKeyCore

struct SettingsView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @State private var showAdvancedServerSettings: Bool = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Preset chơi game nhanh") {
                    Button {
                        viewModel.settings.applyTaiwanGamingPreset()
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 2) {
                                Text("Liên Quân Đài Loan (傳說對決)")
                                    .font(.subheadline.weight(.semibold))
                                Text("Tự đặt VI → Phồn thể Đài Loan (zh-TW) · Gaming")
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                            }
                            Spacer()
                            if viewModel.settings.isTaiwanGamingPresetActive {
                                Image(systemName: "checkmark.circle.fill")
                                    .foregroundStyle(.green)
                                    .accessibilityLabel("Preset đang bật")
                            }
                        }
                    }
                }

                Section("Dịch thuật") {
                    Picker("Ngôn ngữ đích", selection: $viewModel.settings.targetLanguage) {
                        ForEach(TargetLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }

                    Picker("Văn phong", selection: $viewModel.settings.tone) {
                        ForEach(TranslationTone.allCases) { tone in
                            Text(tone.displayName).tag(tone)
                        }
                    }

                    Text(viewModel.settings.tone.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Section("Bàn phím & Trải nghiệm gõ") {
                    Toggle("Gõ dấu tiếng Việt Telex", isOn: $viewModel.settings.telexEnabled)
                    Toggle("Tự động viết hoa đầu câu", isOn: $viewModel.settings.autoCapitalize)
                    Toggle("Rung phản hồi khi bấm phím (Haptic)", isOn: $viewModel.settings.hapticFeedbackEnabled)
                    Toggle("Thanh câu gọi combat nhanh (0 ms)", isOn: $viewModel.settings.showQuickCallouts)

                    Picker("Chiều cao bàn phím", selection: $viewModel.settings.keyboardSizePreset) {
                        ForEach(KeyboardSizePreset.allCases) { preset in
                            Text(preset.displayName).tag(preset)
                        }
                    }
                }

                Section("Kết nối máy chủ dịch") {
                    Button {
                        Task {
                            await viewModel.testBackendConnection()
                        }
                    } label: {
                        HStack {
                            Label("Kiểm tra kết nối dịch", systemImage: "antenna.radiowaves.left.and.right")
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

                    DisclosureGroup("Cấu hình máy chủ (Nâng cao)", isExpanded: $showAdvancedServerSettings) {
                        Toggle("Chế độ Demo Offline (Mock)", isOn: $viewModel.settings.useMockTranslation)

                        if !viewModel.settings.useMockTranslation {
                            Picker("Môi trường", selection: Binding(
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
                                .accessibilityLabel("Địa chỉ máy chủ backend")

                            if viewModel.settings.isUsingInsecureNonLocalURL {
                                Label(
                                    "Nên dùng HTTPS để mã hóa nội dung dịch trên đường truyền.",
                                    systemImage: "exclamationmark.triangle.fill"
                                )
                                .font(.caption)
                                .foregroundStyle(.orange)
                            }

                            Text("API key của AI chỉ nằm trên máy chủ backend — không cần nhập key trong ứng dụng iOS.")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Section {
                    Button("Khôi phục cài đặt mặc định", role: .destructive) {
                        viewModel.resetDefaults()
                    }
                }
            }
            .navigationTitle("Cài đặt")
        }
    }
}
