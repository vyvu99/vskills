# Chế độ sáng tạo (`--creative`) và showpiece bar

Dành cho UI cần cảm giác như một khung hình trong video điện ảnh do AI tạo (trình tạo video AI và tương tự): chuyển động máy quay, chiều sâu, ánh sáng, chuyển cảnh biến hình, chữ chuyển động. Đây là lớp tùy chọn đặt trên quy trình vdesign bình thường. Nó nới giới hạn của chuyển động và hiệu ứng, không nới accessibility hay các hard rule.

## Cổng khái niệm

Cho `--creative` và showpiece bar. Sau research, trước Design Brief, và bắt buộc: chưa có code khi file brief chưa đủ các mục này, nếu không kết quả là một đống hiệu ứng.
1. `## Concept`: các bước ở "Khái niệm trước". Mọi tham chiếu và mọi đáp án phổ biến bị loại đến từ research của lần này.
2. `## Shot list`: 3-5 cảnh. Showpiece bar không dùng hiệu ứng viết cảnh hero và các khoảnh khắc phụ theo cùng cách.
3. Chỉ showpiece bar: đưa khái niệm và 3 hướng trong một `AskUserQuestion` (chọn, chỉnh hoặc tự đưa ý). Khái niệm có thể thuộc chữ, biên tập hoặc vật chất; không bắt buộc có hiệu ứng.
4. `--creative` cố định độ táo bạo Experimental và motion Expressive; showpiece bar chỉ cố định độ táo bạo.

Bảng và bộ hiệu ứng bên dưới dành cho `--creative`.

## Khác gì so với chạy thường

| Chạy thường | Chế độ sáng tạo |
|---|---|
| Độ táo bạo theo research và người dùng thật | Độ táo bạo cố định *Experimental*; quyết định motion là *Expressive* |
| Một signature element, phần còn lại tiết chế | Một **hero sequence** (cảnh mở đầu) cộng tối đa hai khoảnh khắc phụ; phần còn lại giữ yên để hiệu ứng nổi bật |
| Chỉ animate `transform` và `opacity` | Thêm `filter`, `clip-path`, `mask`, SVG filter, `mix-blend-mode`, canvas và shader, nhưng chỉ trong ngân sách bên dưới |
| Aspect research theo cỡ target | Thêm subagent research `cinematic` (SKILL.md Phase 1) |

## Khái niệm trước (cách một designer chuyên nghiệp bắt đầu)

Hiệu ứng làm sau cùng. Designer chuyên nghiệp bắt đầu từ một ý tưởng, thử nó với các phương án khác, rồi mới dựng chi tiết.

1. **Khái niệm một câu.** Một ẩn dụ rút từ sự thật của sản phẩm và việc người dùng cần làm ("bảng điều khiển là phòng điều hành ca đêm", không phải "glassmorphism tối có glow"). Câu nào nhắc tên một hiệu ứng thì chưa phải khái niệm.
2. **Tham chiếu ngoài domain.** Lấy 3 tham chiếu từ lĩnh vực không giống sản phẩm (kiến trúc, title sequence phim, dụng cụ khoa học, in ấn, menu game), tìm theo `_vskills-shared/research-sources.md`. Mỗi cái ghi nguyên tắc mượn (nhịp, tương phản cỡ, cách hé lộ), không ghi vẻ ngoài.
3. **Mở rộng.** Viết 3 hướng, mỗi hướng có khái niệm riêng và một dòng mô tả cảnh hero. Chúng phải khác nhau về ẩn dụ và cấu trúc, không chỉ khác màu hay typeface. Trước khi giữ hướng nào, liệt kê 5 đáp án phổ biến nhất cho brief này (hero gradient mesh, khối 3D lơ lửng, card glassmorphism, neon trên nền đen, fade-in cuộn trang chung chung) và bỏ hướng nào trùng một trong số đó.
4. **Thu hẹp.** Chấm mỗi hướng theo độ hợp với việc của người dùng, độ xa so với đáp án phổ biến, và khả thi trong ngân sách bên dưới. Chọn một hướng và viết một dòng vì sao từng hướng còn lại thua.
5. **Dựng cảnh hero trước.** Làm riêng nó, xem các khung then chốt, rồi duyệt lại: nheo mắt kiểm tra thứ bậc, cảm nhận đường cong thời gian, bỏ bớt một phần tử. Sau đó mới mở rộng sang các cảnh phụ.
6. **Người chấm tách riêng.** Bước adversarial verify trong SKILL.md chấm kết quả theo câu khái niệm, không chỉ theo checklist.

## Shot list (đưa vào Design Brief)

Trước khi viết code, viết 3-5 cảnh. Mỗi cảnh một dòng: **kích hoạt** (tải trang, vị trí cuộn, hover, hoàn tất), **chuyển động máy quay** (lấy từ bảng), **thời lượng và easing**, **người dùng được báo gì hoặc làm được gì trong lúc đó**, **phương án khi bật reduced-motion**. Trang không có shot list chỉ là một đống hiệu ứng.

Nguyên tắc: cảnh hero được kéo tới 1.2s và không bao giờ chặn thao tác; cảnh phụ 300-600ms; phản hồi hover và nhấn dưới 200ms.

## Từ vựng máy quay và hiệu ứng

| Hiệu ứng | Cách làm | Chi phí / cần gì |
|---|---|---|
| Dolly / đẩy máy vào | Cảnh nhiều lớp trong container `perspective`; scale và `translateZ` các lớp với tốc độ khác nhau, gắn theo cuộn trang | Thấp. thư viện scroll-trigger hoặc `animation-timeline: scroll()` gốc |
| Crash zoom | Scale 1 lên khoảng 1.5 trong 200-300ms, ease-out gắt, có thể thêm lớp radial blur | Thấp. Chỉ blur trên lớp phủ nhỏ |
| Whip pan | View ra và view vào trượt trên một trục với ease gắt; giả motion blur bằng SVG blur chỉ theo chiều ngang hoặc hai bản mờ phía sau | Thấp-vừa. Dùng View Transitions API nơi được hỗ trợ |
| Orbit / parallax chiều sâu | Các lớp có `translateZ` khác nhau; `rotateX/Y` theo con trỏ, chỉ khi `(pointer: fine)` | Thấp |
| Speed ramp | Chậm, nhanh, chậm trong một timeline: keyframe có đoạn giữa dốc hoặc ease tùy chỉnh | Thấp |
| Match cut / biến hình | Phần tử dùng chung giữa các route với `view-transition-name`, hoặc FLIP | Thấp-vừa |
| Chất lỏng / tan chảy / dịch chuyển | SVG `feTurbulence` + `feDisplacementMap` trên một ảnh có giới hạn, animate seed hoặc scale | Vừa. Shader WebGL đẹp hơn |
| Tách kênh RGB / chromatic aberration | Ba bản chữ hoặc ảnh lệch nhau màu đỏ, xanh lá, xanh dương với `mix-blend-mode: screen`, animate độ lệch khi hover hoặc chuyển cảnh | Thấp |
| Light leak, bloom, glow | Lớp phủ radial-gradient với `mix-blend-mode: screen` hoặc `plus-lighter`, animate `opacity` và `transform` | Thấp |
| Độ sâu trường ảnh / rack focus | `filter: blur()` trên các lớp nền, animate bán kính; tối đa 24px trên một lớp lớn | Vừa. Blur trên vùng lớn rất tốn |
| Mask reveal / wipe | `clip-path` inset hoặc circle, hoặc CSS mask, theo từng từ hoặc từng khối | Thấp |
| Chữ chuyển động | Tách chữ theo từ hoặc ký tự; stagger transform và opacity; giữ cả câu đọc được với công nghệ hỗ trợ (bản ẩn về mặt hình ảnh hoặc `aria-label`) | Thấp |
| Hạt, khói, grain | Canvas 2D với số lượng có giới hạn, hoặc một grain SVG `feTurbulence` tĩnh dưới 10% opacity | Vừa |
| Clip nền dựng sẵn | Tạo clip điện ảnh bằng công cụ video, nhúng dạng tắt tiếng, lặp, `playsinline`, có `poster`; UI dựng phía trên | Dung lượng: đặt ngân sách, không `preload` trên mobile |

## Ngân sách (thế nào là quá tay)

- Chỉ một canvas hoặc shader toàn màn hình chạy tại một thời điểm.
- Tối đa một lớp blur lớn; bán kính blur từ 24px trở xuống.
- Mục tiêu 60fps trên desktop, từ 30fps trở lên trên điện thoại tầm trung. Không đạt thì bỏ bớt hiệu ứng, không hạ mục tiêu.
- Tạm dừng mọi thứ khi ra ngoài màn hình (`IntersectionObserver`) và khi tab bị ẩn (`visibilitychange`).
- Dưới 768px hoặc `(pointer: coarse)`, chạy bản nhẹ: ít lớp hơn, không parallax theo con trỏ, không hạt.

## Sàn mà chế độ sáng tạo vẫn phải đạt

- `prefers-reduced-motion: reduce` nhận ảnh tĩnh hoặc fade đơn giản hiển thị cùng nội dung; không bao giờ là trang trống.
- Nội dung và thao tác dùng được trước khi bất kỳ cảnh nào kết thúc, và không có gì tự chạy quá 5s mà không cho bỏ qua.
- Chữ nằm trên vùng chuyển động hoặc phát sáng vẫn đủ tương phản; kiểm tra khung hình tệ nhất, không phải khung đầu.
- Không nhấp nháy quá 3 lần mỗi giây.
- Nếu WebGL hoặc clip tải lỗi, trang rơi về bố cục tĩnh.
- Mọi dependency mới gộp vào một câu hỏi sau audit.
- Cổng anti-slop thường vẫn áp dụng, cộng thêm: hiệu ứng không có việc trong shot list thì bỏ, và không dùng lại cùng một hiệu ứng cho mọi section.

## Verify (thêm vào Phase 4)

- Bằng script Playwright: chụp dưới `reducedMotion: 'reduce'` (nội dung vẫn đủ), chụp đầu, giữa, cuối mỗi cảnh, và lấy mẫu `requestAnimationFrame` trong hero sequence có hãm CPU cho mốc điện thoại. Tool không giả lập được, hoặc tab chạy nền: báo "chưa kiểm giảm chuyển động" hoặc "chưa đo hiệu năng".
- Mỗi hiệu ứng khớp một cảnh, câu khái niệm không nhắc hiệu ứng, không chọn đáp án nào trong 5 đáp án phổ biến.
- Đưa subagent phản biện `## Concept` và `## Shot list`; nó đánh trượt hiệu ứng không có cảnh và hướng trùng đáp án phổ biến.
- Trong báo cáo thêm số cảnh.
