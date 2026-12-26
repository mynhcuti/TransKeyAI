import SwiftUI
import TransKeyCore
import UIKit

struct TranslationSandboxView: View {
    @ObservedObject var viewModel: SettingsViewModel
    @State private var messageText: String = ""
    @State private var copiedBannerVisible: Bool = false
    @FocusState private var isEditorFocused: Bool

    private let samplePhrases: [(tag: String, text: String)] = [
        ("Ăn rồng", "Vào ăn rồng nhanh đi mọi người, đừng đi lẻ!"),
        ("Cảnh báo gank", "Đừng lên cao quá, rừng địch đang gank mid"),
        ("Mở giao tranh", "Đợi mình hồi chiêu cuối rồi mở giao tranh nhé"),
        ("Tên tướng", "Krixi cẩn thận bụi cỏ, sát thủ địch núp ở đó"),
        ("Hỏi thăm", "Xin chào, bạn có muốn lập đội cùng tôi không?"),
    ]

    var body: some View {
        NavigationStack {
            Form {
                // Quick direction & tone selector right in the sandbox
                Section("Ngôn ngữ & Văn phong thử dịch") {
                    Picker("Dịch sang", selection: $viewModel.settings.targetLanguage) {
                        ForEach(TargetLanguage.allCases) { language in
                            Text(language.displayName).tag(language)
                        }
                    }

                    Picker("Văn phong", selection: $viewModel.settings.tone) {
                        ForEach(TranslationTone.allCases) { tone in
                            Text(tone.displayName).tag(tone)
                        }
                    }
                }

                // Interactive composer + Live translate button
                Section("Khung thử bàn phím & dịch trực tiếp") {
                    TextEditor(text: $messageText)
                        .focused($isEditorFocused)
                        .frame(minHeight: 88)
                        .accessibilityLabel("Ô nhập thử tiếng Việt")

                    HStack(spacing: 10) {
                        Button {
                            isEditorFocused = false
                            copiedBannerVisible = false
                            viewModel.translateSandboxText(messageText)
                        } label: {
                            HStack(spacing: 6) {
                                if case .translating = viewModel.sandboxState {
                                    ProgressView()
                                        .tint(.white)
                                } else {
                                    Image(systemName: "character.bubble.fill")
                                }
                                Text("Dịch thử ngay")
                                    .font(.subheadline.weight(.semibold))
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(
                            messageText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                            || viewModel.sandboxState == .translating
                        )

                        if !messageText.isEmpty {
                            Button("Xóa", role: .destructive) {
                                messageText = ""
                                viewModel.resetSandbox()
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    Text("Mẹo: Bạn cũng có thể bấm phím Quả cầu 🌐 ngay tại ô này để kiểm thử trực tiếp bàn phím TransKey AI.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                // Chat-bubble translation preview with real latency
                if viewModel.sandboxState != .idle {
                    Section("Kết quả mô phỏng khung chat") {
                        switch viewModel.sandboxState {
                        case .idle:
                            EmptyView()
                        case .translating:
                            HStack(spacing: 10) {
                                ProgressView()
                                Text("Đang dịch sang \(viewModel.settings.targetLanguage.shortCode)…")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }
                        case .success(let outcome):
                            VStack(alignment: .leading, spacing: 10) {
                                // Source bubble
                                HStack {
                                    Spacer(minLength: 32)
                                    Text(outcome.sourceText)
                                        .font(.subheadline)
                                        .padding(.horizontal, 12)
                                        .padding(.vertical, 8)
                                        .background(Color.secondary.opacity(0.14), in: RoundedRectangle(cornerRadius: 14))
                                }

                                // Translated result bubble
                                HStack {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(outcome.translatedText)
                                            .font(.body.weight(.medium))
                                            .foregroundStyle(.white)
                                            .textSelection(.enabled)

                                        HStack(spacing: 8) {
                                            Text("VI → \(outcome.targetLanguage.shortCode)")
                                            Text("·")
                                            Text("\(outcome.latencyMs) ms")
                                            Text("·")
                                            Text(outcome.isMock ? "Demo" : "Live")
                                        }
                                        .font(.caption2)
                                        .foregroundStyle(.white.opacity(0.85))
                                    }
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 10)
                                    .background(Color.accentColor, in: RoundedRectangle(cornerRadius: 14))

                                    Spacer(minLength: 24)
                                }

                                HStack {
                                    Button {
                                        UIPasteboard.general.string = outcome.translatedText
                                        copiedBannerVisible = true
                                    } label: {
                                        Label(copiedBannerVisible ? "Đã sao chép ✓" : "Sao chép bản dịch", systemImage: "doc.on.doc")
                                            .font(.caption.weight(.semibold))
                                    }
                                    .buttonStyle(.bordered)
                                    Spacer()
                                }
                            }
                            .padding(.vertical, 4)

                        case .failure(let message):
                            Label(message, systemImage: "exclamationmark.triangle.fill")
                                .font(.footnote)
                                .foregroundStyle(.red)
                        }
                    }
                }

                // Tappable sample phrases
                Section("Chạm câu mẫu để thử nhanh") {
                    ForEach(samplePhrases, id: \.text) { sample in
                        Button {
                            messageText = sample.text
                            copiedBannerVisible = false
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(sample.tag)
                                    .font(.caption2.weight(.semibold))
                                    .foregroundStyle(.tint)
                                Text(sample.text)
                                    .font(.subheadline)
                                    .foregroundStyle(.primary)
                                    .multilineTextAlignment(.leading)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
            .onChange(of: messageText) { _ in
                copiedBannerVisible = false
                viewModel.resetSandbox()
            }
            .onDisappear { viewModel.resetSandbox() }
            .navigationTitle("Thử dịch")
            .toolbar {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()
                    Button("Xong") {
                        isEditorFocused = false
                    }
                }
            }
        }
    }
}
