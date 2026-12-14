# Audit: dark mode và component tự mang style

## Dark mode (chỉ khi project có)
- [ ] Kiểm lại tương phản ở chế độ tối: chạy lại `vdesignCheck()` khi đang bật?
- [ ] Nền tối mềm, không phải `#000000` thuần?
- [ ] Elevation thể hiện bằng bề mặt sáng hơn hoặc shadow mạnh hơn, không dùng shadow của chế độ sáng?
- [ ] Ảnh và icon thích ứng (không hộp trắng, không tối trên tối)?

## Component bên thứ ba mang CSS riêng
Trình soạn văn bản hoặc code, chọn ngày hay màu, thư viện select, bản đồ.

- [ ] Đúng một bên vẽ border và shadow (wrapper hoặc thư viện), không viền kép?
- [ ] Focus ring và trạng thái lỗi quản ở cùng một chỗ đó; disabled thấy được cả trên wrapper?
- [ ] Khi wrapper làm chủ: ghi đè biến CSS của thư viện trước, rồi `border: none; box-shadow: none` có phạm vi, rồi state focus trên wrapper?
- [ ] Scrollbar không ăn bề rộng nội dung hay trông lạc lõng?
