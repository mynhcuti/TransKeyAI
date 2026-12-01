import SwiftUI
import TransKeyCore
import UIKit

struct KeyboardSetupGuideView: View {
    @ObservedObject var viewModel: SettingsViewModel

    var body: some View {
        NavigationStack {
            List {
                // Hero Status Card
                Section {
                    VStack(alignment: .leading, spacing: 14) {
                        HStack(spacing: 12) {
                            ZStack {
                                Circle()
                                    .fill((viewModel.isKeyboardEnabled ? Color.green : Color.orange).opacity(0.14))
                                    .frame(width: 44, height: 44)
                                Image(systemName: viewModel.isKeyboardEnabled ? "checkmark.circle.fill" : "keyboard.badge.ellipsis")
                                    .font(.title2)
                                    .foregroundStyle(viewModel.isKeyboardEnabled ? .green : .orange)
                            }

                            VStack(alignment: .leading, spacing: 3) {
                                Text(viewModel.isKeyboardEnabled ? "Bàn phím đã sẵn sàng" : "Chưa bật bàn phím TransKey AI")
                                    .font(.headline)
                                Text(
                                    viewModel.isKeyboardEnabled
                                        ? "Bấm phím Quả cầu 🌐 trong game hoặc chat để chuyển sang TransKey AI."
                                        : "Làm theo 4 bước bên dưới để kích hoạt trong Cài đặt iOS."
                                )
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            }
                        }

                        // 3 quick status pills
                        HStack(spacing: 8) {
                            statusPill(
                                icon: "globe",
                                text: "VI → \(viewModel.settings.targetLanguage.shortCode)",
                                tint: .accentColor
                            )
                            statusPill(
                                icon: "sparkles",
                                text: viewModel.settings.tone.displayName,
                                tint: .purple
                            )
                            statusPill(
                                icon: viewModel.settings.useMockTranslation ? "wrench.and.screwdriver" : "bolt.fill",
                                text: viewModel.settings.useMockTranslation ? "Demo" : "Live",
                                tint: viewModel.settings.useMockTranslation ? .orange : .green
                            )
                        }

                        if !viewModel.settings.isTaiwanGamingPresetActive {
                            Button {
                                viewModel.settings.applyTaiwanGamingPreset()
                            } label: {
                                Label("Bật nhanh Preset Liên Quân Đài Loan (傳說對決)", systemImage: "gamecontroller.fill")
                                    .font(.subheadline.weight(.semibold))
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)
                            .controlSize(.small)
                        }
                    }
                    .padding(.vertical, 6)
                }

                Section("4 bước kích hoạt trên iPhone") {
                    setupStepRow(
                        number: "1",
                        title: "Mở Cài đặt iOS",
                        detail: "Bấm nút bên dưới hoặc vào Cài đặt → Cài đặt chung → Bàn phím → Bàn phím."
                    )
                    setupStepRow(
                        number: "2",
                        title: "Thêm bàn phím TransKey AI",
                        detail: "Chọn \"Thêm bàn phím mới…\" rồi chọn \"TransKey AI\"."
                    )
                    setupStepRow(
                        number: "3",
                        title: "Bật Cho phép truy cập đầy đủ",
                        detail: "Chạm lại vào \"TransKey AI\" và bật \"Cho phép truy cập đầy đủ (Allow Full Access)\" để dịch online qua HTTPS."
                    )
                    setupStepRow(
                        number: "4",
                        title: "Chuyển bằng phím Quả cầu 🌐",
                        detail: "Mở game hoặc khung chat, nhấn/giữ biểu tượng Quả cầu để chọn TransKey AI, gõ tiếng Việt rồi bấm Dịch."
                    )
                }

                Section {
                    Button {
                        if let settingsURL = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(settingsURL)
                        }
                    } label: {
                        Label("Mở Cài đặt iOS", systemImage: "gear")
                            .font(.subheadline.weight(.semibold))
                            .frame(maxWidth: .infinity, alignment: .center)
                    }

                    Button {
                        viewModel.refreshKeyboardStatus()
                    } label: {
                        Label("Kiểm tra lại trạng thái bàn phím", systemImage: "arrow.clockwise")
                            .frame(maxWidth: .infinity, alignment: .center)
                    }
                }

                Section("Vì sao cần \"Cho phép truy cập đầy đủ\"?") {
                    Text("iOS bắt buộc bật quyền này để bàn phím bên thứ ba có thể gọi HTTPS tới máy chủ dịch và đọc cài đặt dùng chung. Nếu tắt, bạn vẫn gõ tiếng Việt Telex và dùng câu chat nhanh 0 ms bình thường.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("TransKey AI")
            .onReceive(NotificationCenter.default.publisher(for: UIApplication.willEnterForegroundNotification)) { _ in
                viewModel.refreshKeyboardStatus()
            }
        }
    }

    private func statusPill(icon: String, text: String, tint: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon)
                .font(.caption2)
            Text(text)
                .font(.caption2.weight(.semibold))
                .lineLimit(1)
        }
        .foregroundStyle(tint)
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(tint.opacity(0.12), in: Capsule())
    }

    private func setupStepRow(number: String, title: String, detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.caption.bold())
                .foregroundStyle(.white)
                .frame(width: 24, height: 24)
                .background(Color.accentColor, in: Circle())

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                Text(detail)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 2)
    }
}
