# Checklist audit (lõi)

Chỉ những việc cần phán đoán. Tràn ngang, cỡ vùng chạm, tương phản, tên control, cỡ chữ ô nhập, số cỡ chữ/bo góc, chữ tràn khỏi thẻ, chữ bị cắt, nút dính hay đè nhau và thẻ lệch cao do `scripts/ui-check.js` đo, nên không liệt kê. Chỉ flag cái thực sự làm xấu hình thức hoặc trải nghiệm. Tên class là viết tắt; dịch sang hệ styling và breakpoint của project.

## Chữ, tỉ lệ, màu, chiều sâu
- [ ] Thứ bậc đọc được ngay: heading, body, caption, muted?
- [ ] Cỡ và spacing theo thang và token của project, không có giá trị "gần đúng token"?
- [ ] Component cùng variant cùng chiều cao và padding (kiểm class dùng chung, không nhìn bằng mắt)?
- [ ] Icon đúng cỡ và căn quang học với chữ bên cạnh, một bộ icon, mỗi icon một nghĩa?
- [ ] Màu lấy từ token; bề mặt cùng loại giống nhau mọi nơi; trạng thái active và selected có màu riêng, không phải mặc định?
- [ ] Vài tầng elevation dùng nhất quán, một nguồn sáng, shadow đậm và blur chỉ ở lớp nổi?
- [ ] Z-index theo một thang, overlay qua portal, không bị cha có transform, opacity hay sticky cắt?

## Layout
- [ ] Mobile-first; grid và hàng ngang gập được; không có bề rộng cố định thiếu phương án thu?
- [ ] Trang cuộn dùng `min-h-[100dvh]`; khung cuộn trong (header hoặc footer cố định, nội dung cuộn) cần `h-[100dvh]` hoặc cha flex có chặn chiều cao, không dùng `h-screen`?
- [ ] Căn lề và bề rộng container nhất quán; màn hẹp thì padding và heading nhỏ hơn?
- [ ] Chữ dài, email, URL được cắt hoặc xuống dòng; bảng rộng cuộn được hoặc thành card?
- [ ] Menu, modal và sheet vừa điện thoại (`max-h-[90dvh]`, cuộn được); thanh cố định trên dưới có safe-area inset?
- [ ] Header dính có nền đặc, gọn, không che nội dung hay focus?

## Component và trạng thái
- [ ] Dùng component thư viện mọi chỗ, field có wrapper form?
- [ ] Hành động chính, phụ, thứ ba phân hạng rõ?
- [ ] Card không là các hộp y hệt khi spacing hoặc đường kẻ là đủ; card trong grid cao bằng nhau?
- [ ] Tab, tooltip, popover, badge khớp phần còn lại của sản phẩm; tooltip chỉ khi cần?
- [ ] Loading mô phỏng layout thật; empty nói việc làm tiếp; error dễ đọc, không lộ stack trace?
- [ ] Hover, focus, active, disabled đều thấy được?
- [ ] Không gì phụ thuộc riêng vào hover: hành động trên hàng và toolbar hiện khi rê chuột thì cũng hiện khi focus và trên cảm ứng?

## Motion
- [ ] Chuyển động có việc (hé lộ, đổi trạng thái, vào trang), ngắn, và tôn trọng `prefers-reduced-motion`?
- [ ] Animate wrapper chứ không từng con; ẩn mà không unmount khi state phải còn?

## UX
- [ ] Kiểu view hợp dữ liệu và việc ở Phase 0; giá trị hoặc hành động chính thấy được không cần cuộn?
- [ ] Section khác mục đích thì trông khác, không phải hộp lặp chung chung?
- [ ] Field cần mà thiếu vì chưa từng tải, hoặc view thưa trong khi dữ liệu không được render? Liệt kê cho câu hỏi sau audit; không bịa dữ liệu.
- [ ] Lựa chọn trong một màn ít hoặc được nhóm; danh sách lựa chọn dài tìm được?
- [ ] Việc lặp theo hàng có thao tác hàng loạt; một field đơn giản sửa tại chỗ; hoàn tác thay vì xác nhận trừ khi phá hủy?
- [ ] Mọi hành động có phản hồi ngay; lựa chọn hay dùng được nhớ?
- [ ] Nhãn nút có động từ và đối tượng, nút phá hủy nêu hậu quả; lỗi nói việc làm tiếp?
- [ ] Chữ trên màn theo `_vskills-shared/plain-writing.md`?

Cách sửa thật sự cần endpoint mới thì làm endpoint; không giả lập ở client.

## Bàn phím và công nghệ trợ giúp
- [ ] Thứ tự Tab theo thứ tự đọc; có skip link khi điều hướng lặp lại?
- [ ] Widget ghép nhận phím mũi tên; Escape đóng lớp trên cùng?
- [ ] Mọi thao tác kéo có cách bấm thay; đăng nhập cho dán và không bắt giải đố mà không có cách khác?
