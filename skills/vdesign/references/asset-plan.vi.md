# Kế hoạch tài sản

Chỉ khi brief cần ảnh, hình vẽ, font hoặc texture mà project chưa có. Tài sản của chính user luôn thắng. Ghi từng cái vào `## Asset register` trong file brief: đường dẫn, loại (`placeholder`, `code-drawn` hoặc `final`), nguồn và giấy phép, cái gì sẽ thay nó.

Chọn một đường cho mỗi tài sản:
1. **Vẽ bằng code:** hình vector, mép giấy cắt, grain, hoa văn canvas hoặc CSS, hình học sinh tự động. Ưu tiên cho trang trí, vì không có giấy phép phải theo dõi.
2. **Placeholder giấy phép mở:** từ nguồn có giấy phép cho phép cách dùng này, chọn theo chủ đề và từ tâm trạng của brief qua research. Ghi giấy phép và ghi công, đánh dấu `placeholder`.
3. **File prompt cho dịch vụ khác:** `plans/reports/vdesign-assets-<slug>-<YYMMDD-HHMMSS>.md`, mỗi tài sản gồm: tên file và đường dẫn, kích thước pixel và tỉ lệ, định dạng và độ trong suốt, chỗ dùng, palette (hex) và từ tâm trạng, prompt dán được ngay, negative prompt, và "lưu đúng tên file này" để thay mà không sửa code.

Các đường để đưa user chọn: tự cung cấp, vẽ bằng code hoặc placeholder, file prompt, hoặc bỏ qua. Placeholder không bao giờ tính là xong; liệt kê mọi cái còn lại trong báo cáo.
