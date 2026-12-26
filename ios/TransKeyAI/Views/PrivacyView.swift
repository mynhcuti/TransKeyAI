import SwiftUI

struct PrivacyView: View {
    var body: some View {
        NavigationStack {
            List {
                Section("Cam kết quyền riêng tư") {
                    privacyRow(
                        icon: "hand.tap",
                        title: "Chỉ dịch khi bạn bấm Dịch",
                        detail: "TransKey AI không bao giờ âm thầm gửi phím bạn gõ chạy nền. Nội dung chỉ được gửi tới máy chủ khi bạn chủ động nhấn nút Dịch."
                    )
                    privacyRow(
                        icon: "trash.slash",
                        title: "Không lưu trữ hay ghi log nội dung",
                        detail: "Backend không lưu tin nhắn vào cơ sở dữ liệu và không ghi nội dung nguồn hay bản dịch vào log máy chủ."
                    )
                    privacyRow(
                        icon: "lock.fill",
                        title: "Bảo vệ ô mật khẩu",
                        detail: "Khi iOS báo trường nhập là mật khẩu (Secure Text Entry), TransKey AI tự dừng bộ đệm, ẩn câu chat nhanh và vô hiệu hóa nút Dịch."
                    )
                    privacyRow(
                        icon: "key",
                        title: "Phiên dịch tự gia hạn",
                        detail: "Ứng dụng và bàn phím dùng chung phiên trong Keychain trên máy này. Khi ghép nối hoặc gia hạn, thiết bị gửi mã, khóa công khai và chữ ký tới máy chủ HTTPS đã chọn. Khóa riêng và nội dung đang gõ không đi kèm yêu cầu gia hạn. Xóa phiên trong Cài đặt → Cấu hình máy chủ."
                    )
                    privacyRow(
                        icon: "key.slash",
                        title: "API key chỉ nằm phía máy chủ",
                        detail: "Khóa API của nhà cung cấp AI chỉ đặt ở biến môi trường server, không bao giờ nhúng trong file cài đặt iOS."
                    )
                }

                Section("Về quyền \"Cho phép truy cập đầy đủ\"") {
                    Text("iOS yêu cầu bật quyền này để bàn phím có thể gửi yêu cầu HTTPS tới máy chủ dịch và đọc các tùy chọn không nhạy cảm (ngôn ngữ, tone, cỡ phím) từ App Group. Khi tắt quyền này, bạn vẫn gõ tiếng Việt Telex và dùng câu chat nhanh 0 ms bình thường.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }

                Section("Xử lý bởi nhà cung cấp AI bên thứ ba") {
                    Text("Khi bạn bấm Dịch ở chế độ Live, đoạn chữ bạn chọn sẽ đi qua backend TransKey AI tới nhà cung cấp AI được cấu hình trên server (Groq, Gemini, OpenAI-compatible hoặc Ollama). Tránh dịch thông tin tài chính hay dữ liệu mật khi dùng các gói API miễn phí công cộng.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Riêng tư")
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
