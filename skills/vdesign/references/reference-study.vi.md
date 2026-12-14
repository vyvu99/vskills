# Nghiên cứu tham chiếu

Chỉ khi một ảnh, một site hoặc "giống X" là chuẩn, kể cả cặp before/target. Chạy trước Design Brief. Lấy nguyên tắc (tone, nhịp, ánh sáng, chất liệu, sự tiết chế), không lấy layout hay nội dung.

1. **Đọc nó như dữ liệu trước.**
   - Ảnh: nhìn trước và tả cái bạn thấy. Có thể củng cố bằng số: `python3 <thư mục skill này>/scripts/measure-image.py <ảnh>` in palette, dải tông, độ ấm, độ bão hòa, hướng sáng, tỉ lệ màu chủ đạo, độ chi tiết và độ hạt; `--tokens <ảnh>` đổi thành vai màu khởi đầu kèm tỉ lệ tương phản. Số để chỉnh cảm nhận, không thay nó. Không có Pillow: ước bằng mắt và ghi "ước lượng".
   - Site: ghi font family và vai, các hue ngoài màu trung tính, cỡ heading và body cùng tỉ lệ, bo góc và dáng nút, loại hình ảnh (ảnh chụp, minh họa riêng, stock, không có) và giọng câu chữ. Chụp ở 1280 và 390px; không có trình duyệt thì ghi phần hình "chưa thấy".
2. Viết `## Vibe sheet` trong file brief: 3-5 từ tâm trạng, giá trị đo được, một câu về cảm giác tham chiếu gây ra cho người xem, và điều số không cho được (nhịp, điểm nhìn đầu tiên, chất liệu, thời đại hay văn hóa, cách chỉnh màu ảnh). Với site thêm `## Craft readout`: vài sự thật đo được làm nó đáng nhớ và một nước đi đặc trưng của nó.
3. Brief trích dòng của bản vibe cho mọi nhóm nó có nói tới; nhóm nó im lặng ghi "không có tín hiệu từ tham chiếu". Chỉ nhận giá trị mà research và bước đọc user của lần này ủng hộ, có thể không nhận gì.
4. Viết `## Asset gap`: tham chiếu dựa vào cái gì mà code không tạo ra được (kiểu chữ đặt riêng, ảnh chụp thật, hình vẽ tay, giọng thương hiệu). Xem `asset-plan.md`.

Dựng xong, chụp ở 1280px đặt cạnh tham chiếu và chấm từng dòng bản vibe là khớp, khớp một phần hay trượt; sửa các dòng trượt một lần. `measure-image.py --compare <tham chiếu> <ảnh chụp> --board <out.png>` cho ý kiến thứ hai và bảng đặt cạnh nhau; gợi ý của nó không bao giờ là đạt hay trượt.
