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

                            PrivateSessionSettings(settings: viewModel.settings)
                                .id(viewModel.settings.backendBaseURL)

                            Text("API key của AI chỉ nằm trên máy chủ backend — không bao giờ lưu trong ứng dụng iOS.")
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

private struct PrivateSessionSettings: View {
    let settings: TransKeySettings
    @State private var code = ""
    @State private var feedback = ""
    @State private var pairing: Task<Void, Never>?
    @State private var paired = false

    private func pair() {
        guard settings.isConfiguredBackendEndpoint,
              let url = settings.normalizedBackendURL,
              let record = MobileSession(baseURL: url, token: code.trimmingCharacters(in: .whitespacesAndNewlines)) else {
            feedback = "Hãy kiểm tra địa chỉ HTTPS và mã ghép nối bắt đầu bằng tk_."
            return
        }
        feedback = ""
        pairing = Task { @MainActor in
            defer { pairing = nil }
            do {
                let session = try await RenewingTranslationClient(baseURL: url).exchange(record)
                guard !Task.isCancelled else { return }
                if SessionKeychain.save(session) {
                    code = ""
                    paired = true
                    feedback = "Đã ghép nối. Bạn có thể kiểm tra kết nối dịch."
                } else {
                    feedback = "Không lưu được phiên. Kiểm tra quyền App Group của bản cài."
                }
            } catch {
                if !Task.isCancelled { feedback = error.localizedDescription }
            }
        }
    }

    var body: some View {
        Group {
            if paired {
                Label("Đã bật tự động gia hạn", systemImage: "checkmark.shield")
                    .foregroundStyle(.green)
            }
            SecureField("Mã ghép nối thiết bị", text: $code)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .disabled(pairing != nil)
            Button(pairing == nil ? "Ghép nối và bật tự gia hạn" : "Đang ghép nối…") { pair() }
                .disabled(code.isEmpty || pairing != nil)
            Button("Xóa phiên trên thiết bị", role: .destructive) {
                code = ""
                if SessionKeychain.remove() {
                    paired = false
                    feedback = "Đã xóa phiên."
                } else {
                    feedback = "Không xóa được phiên trong Keychain."
                }
            }
            .disabled(pairing != nil)
            Text("Nhập mã một lần. Ứng dụng và bàn phím tự gia hạn khi dịch. Sau 90 ngày không gia hạn, bạn cần ghép nối lại.")
                .font(.caption)
                .foregroundStyle(.secondary)
            if !feedback.isEmpty {
                Text(feedback).font(.footnote)
            }
        }
        .onAppear {
            if let url = settings.normalizedBackendURL, let stored = SessionKeychain.load() {
                paired = stored.authorization(for: url) != nil && stored.refreshToken != nil
            }
        }
        .onDisappear {
            pairing?.cancel()
            code = ""
        }
    }
}
