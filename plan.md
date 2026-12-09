# Kế hoạch nâng cấp TransKeyAI

- [x] Thêm kiểm thử Swift cho ngữ cảnh bị cắt và yêu cầu xác minh toàn bộ đoạn trước khi Replace.
- [x] Đồng bộ giới hạn API theo cụm ký tự Unicode và thử chuỗi có emoji ở ranh giới 1.000 ký tự.
- [x] Giữ Retry-After từ upstream và trả lỗi nếu thời gian chờ vượt giới hạn retry nội bộ.
- [x] Giới hạn số bucket, giải phóng bucket hết hạn theo thứ tự và kiểm thử khi bộ nhớ đầy.
- [x] Bổ sung bước kiểm tra staging theo yêu cầu, dùng câu mẫu cố định trên API thật.
- [x] Cập nhật dependency phát triển theo kết quả audit, giữ tương thích với Node của CI.
- [ ] Chạy kiểm tra cục bộ, đẩy nhánh riêng lên GitHub, chạy CI cho commit mới và đối chiếu log các lần lỗi.
- [ ] Đánh giá chất lượng zh-TW và độ trễ trên staging nếu có quyền truy cập. Kiểm tra Replace trên iPhone thật ở vòng kiểm thử thiết bị.
