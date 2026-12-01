import Foundation

struct OnboardingStep: Identifiable, Equatable {
    let id: Int
    let symbolName: String
    let title: String
    let description: String

    static let defaultSteps: [OnboardingStep] = [
        OnboardingStep(
            id: 0,
            symbolName: "keyboard.badge.ellipsis",
            title: "Gõ tiếng Việt mượt mọi nơi",
            description: "Bàn phím Telex tích hợp sẵn, phím nổi khi chạm, giữ phím Space kéo con trỏ và thanh câu gọi combat 0 ms ngay trong game."
        ),
        OnboardingStep(
            id: 1,
            symbolName: "character.bubble",
            title: "Dịch 1 chạm sang 12 ngôn ngữ",
            description: "Bấm Dịch ngay trên thanh bàn phím để dịch sang Phồn thể Đài Loan, Giản thể, Anh, Nhật, Hàn, Thái… rồi Chèn, Thay thế hoặc Sao chép ngay lập tức."
        ),
        OnboardingStep(
            id: 2,
            symbolName: "hand.raised.shield",
            title: "Riêng tư làm gốc",
            description: "TransKey AI không bao giờ tự gửi nội dung bạn gõ. Chỉ dịch khi bạn bấm Dịch, không lưu lịch sử chat và luôn tạm dừng tại ô mật khẩu."
        ),
    ]
}
