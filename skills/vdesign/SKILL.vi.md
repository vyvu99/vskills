---
name: vdesign
description: "Redesign UI/UX của một page, component, feature hoặc PR diff hiện có. Đọc real user và task, research thực hành hiện hành và tham chiếu từ nguồn ngách, viết Design Brief dựa trên bằng chứng đó, rồi audit, dựng và verify ở 375/768/1280px. Khi chuẩn là showpiece (cấp giải thưởng, hoặc 'chưa ấn tượng') thì chạy thêm cổng khái niệm và lập kế hoạch tài sản. Được sửa API-layer; không được đụng DB schema."
user-invocable: true
when_to_use: "Dùng khi user muốn redesign, nâng cấp, hiện đại hóa hoặc làm cho page, component, feature, PR hiện có đẹp và dễ dùng hơn, hoặc muốn theo một site tham chiếu, kết quả cấp giải thưởng, hay hiệu ứng điện ảnh nhiều chuyển động (`--creative`). Không dùng để dựng UI mới từ đầu, review thiết kế chỉ-đọc, hay sửa 1 dòng CSS."
argument-hint: "[URL | localhost:PORT/path | component | feature | --pr | --diff | --ref <URL> | --creative | [Image]]"
metadata:
  author: vyvu
  version: "12.0.0"
---
> **Other CLIs:** tên tool ở đây là của Claude Code. Đọc `AskUserQuestion` là "hỏi user trực tiếp", `TodoWrite` là danh sách việc của bạn, `Skill tool` là nạp một skill khác đã cài, `subagent` là tính năng ủy quyền của CLI (hoặc làm inline), `CLAUDE.md` là `AGENTS.md` / `GEMINI.md`, và `$ARGUMENTS` là chữ đứng sau tên skill. `_vskills-shared/` là thư mục anh em của thư mục skill này.

# vdesign — Redesign UI/UX

Nâng một UI web hiện có lên chuẩn thực thi cao. Hướng đi (táo bạo hay tiết chế, gần hệ hiện tại hay rời đi) được quyết lại mỗi lần dựa trên research, người dùng thật và việc thật của họ; không theo thói quen và không hỏi trước. Nó sửa mọi thứ audit tìm ra, từ spacing lên tới đổi hướng thị giác. Giữ tech stack và chỉ đổi những gì audit và brief đòi hỏi. Không bao giờ đổi DB schema hay chạy migration; đổi API/service nằm trong phạm vi khi một view tốt hơn cần nó. App di động gốc nằm ngoài phạm vi, vì các phép kiểm ở đây là của web.

Chỉ nạp một file trong `references/` khi bước của nó yêu cầu.

## Nguyên tắc

1. **Bằng chứng hơn thói quen.** Mọi lựa chọn định hình diện mạo (typeface, màu, motion, layout, khái niệm, nước đi đặc trưng) truy về một nguồn: finding research (URL và ngày), bước đọc user và task, project profile, hoặc file gu. Việc bạn tự thấy đẹp không phải nguồn. Lựa chọn không nguồn ghi "mặc định, không có bằng chứng" và phải bảo thủ; nước đi đặc trưng không nguồn thì lần chạy bị trượt.
2. **Research tránh đại trà.** Trang đại trà chỉ xác nhận được finding, không tự nó là bằng chứng, và không bao giờ cung cấp nước đi đặc trưng.
3. **Luật phong cách là mặc định.** Brief được lệch khỏi mọi con số hay danh sách phong cách kèm một dòng lý do. Accessibility, an toàn và các hard rule là cố định.
4. **Tên được nêu chỉ là ví dụ.** Chọn thư viện, font hay sản phẩm vì research ủng hộ, không vì skill này nhắc tên.
5. **Tham chiếu là một mẫu.** Lấy nguyên tắc và giá trị đo được, không lấy layout hay tài sản.
6. **Gu và ý tưởng gốc thuộc về user.** Bạn không đảm bảo được độ độc đáo.

## Input modes

| Input | Xử lý |
|-------|-------|
| _(trống)_ | Hỏi một câu: "Bạn muốn redesign phần nào?" |
| URL hoặc `localhost:PORT/path` | Chụp màn hình trước, rồi đọc file nguồn tương ứng |
| Route path, tên component hoặc feature | Tìm ra file page và component |
| `[Image]` | Rút khoảng cách thiết kế và áp dụng. Ảnh làm chuẩn (mockup, ảnh đối thủ) thì chạy thêm Reference study |
| `--ref <URL>`, hoặc "giống <site>" | Site đó là chuẩn; chạy Reference study |
| `--pr` | Mọi file UI trong `gh pr diff --name-only`. Chỉ đọc `_vskills-shared/repo-profile.md` §2; không có gh thì in thông báo của mục đó và hỏi branch hoặc dùng `--diff` |
| `--diff` | File UI trong `git diff --name-only HEAD` cộng `git ls-files --others --exclude-standard` |
| `--creative` | Đi với mọi target: hiệu ứng điện ảnh, theo `references/creative-mode.md` |

**Showpiece bar:** user nêu đích cấp giải thưởng, hoặc nói trang vẫn chưa ấn tượng sau một lần redesign. Nếu họ không nói phần nào, hỏi phần nào trước; làm lại cả trang theo đoán đã bị từ chối nhiều lần.

## Lần chạy dừng chờ user ở đâu

| Lần chạy | Điểm dừng |
|----------|-----------|
| Thường, hoặc `--creative` không có showpiece bar | Một câu hỏi sau audit, chỉ khi có gì để hỏi; duyệt pilot, chỉ khi có bảng kiểm kê component |
| Showpiece bar | Chọn khái niệm trước brief; câu hỏi sau audit; duyệt cảnh hero trước phần còn lại |

## Phase 0: Phạm vi và đọc

Đường dẫn báo cáo nằm trong `plans/reports/` và `.vdesign/` ở gốc git (`git rev-parse --show-toplevel`). Hỏi trước khi tạo một trong hai thư mục; user từ chối thì dùng thư mục tạm.

1. **Project profile.** Dùng `.vdesign/profile.md` nếu có; không thì suy ra thư viện UI, design token, breakpoint, thư viện motion và các màn dựng tốt nhất từ `package.json`, config styling và thư mục components. Vẫn mơ hồ: hỏi một câu và đề nghị lưu câu trả lời. Đọc `.vdesign/taste.md` nếu có: mẫu đã bị từ chối thì vẫn bị từ chối trừ khi brief nêu lý do. Khi user khen hoặc chê kết quả, thêm một dòng có ngày vào đó.
2. **Người dùng thật và mục đích.** Đọc dữ liệu thật cấp cho target (prop type, query hoặc server action, kiểu response), vì output render ra che mất field không dùng; đọc được file DB schema thì ghi field chưa từng tải. Suy ra persona (vai, việc, áp lực thời gian, thiết bị, trình độ) và nêu cái gì phải nổi, cái gì là nhiễu, kiểu view hiện tại (bảng, card, kanban, timeline, master-detail, lịch, cây, …) có hợp không. Bước đọc này là giấy phép duy nhất để tái cấu trúc.
3. **Cây component.** Đọc target, component cục bộ xuống hai cấp (dừng ở component thư viện), design token và một component tham chiếu tốt. Ghi layout, variant, motion, và trong loading, empty, error, hover, focus, active, disabled cái nào đã có. Khi user nói "giống X", đọc X trước.
4. **Kiểm kê** (chỉ cả trang có từ 2 cụm component): đánh số mọi instance nhìn thấy thành checkbox và nhóm các cái cùng vai.
5. **Ảnh "trước"** của trang chạy được ở 375, 768 và 1280px (hoặc breakpoint của project cộng 375), lưu ra file. Trang cần đăng nhập hoặc chưa có server chạy: hỏi user; không bao giờ tự bật server. Không có tool trình duyệt: nói rõ rồi làm tiếp.

Ghi persona, task, 2-3 quyết định kiến trúc thông tin, bảng kiểm kê và đường dẫn ảnh vào `plans/reports/vdesign-brief-<slug>-<YYMMDD-HHMMSS>.md` (file brief).

## Phase 1: Research và brief

Research và brief đi trước mọi việc chọn mẫu, nếu không kết quả là mớ chắp vá.

- **Một component, hoặc diff từ 3 file trở xuống:** tự tìm, không sinh subagent.
- **Còn lại: 2 subagent trong một message:** `visual` (layout, chữ, UI, chiều sâu không gian) và `experience` (UX, motion, câu chữ, luồng). Với `--creative` hoặc showpiece bar thêm `cinematic`.
- Dùng lại `researcher-vdesign-<slug>-<aspect>-*.md` có ngày hôm nay thay vì chạy lại.
- Mỗi brief giao việc gồm: aspect và target trong domain của nó; mẫu hiện hành có tên, không lời khuyên chung; đường dẫn tuyệt đối của `_vskills-shared/research-sources.md` để làm theo; mỗi nguồn gắn nhãn `niche`, `mid` hoặc `mainstream` kèm URL và ngày; đường dẫn đầu ra tuyệt đối `plans/reports/researcher-vdesign-<slug>-<aspect>-<YYMMDD-HHMMSS>.md`; chỉ research, không sửa code, không đề xuất phạm vi.
- Aspect lỗi thì thử lại một lần, rồi đánh dấu không có; không lấp bằng trí nhớ. Dưới một nửa nguồn `niche`: chạy lại một lần, rồi coi là không có bằng chứng và nói rõ.
- Trước khi trích research vào brief, tự mở 2-3 URL được trích. Link chết hoặc trang không nói điều đó thì bỏ finding ấy.
- Có trình duyệt thì xem 1-3 nguồn tốt nhất: chụp màn hình và đọc `getComputedStyle()` của 1-2 phần tử nổi bật.
- **Có chuẩn tham chiếu:** làm theo `references/reference-study.md` trước brief.
- **Showpiece bar hoặc `--creative`:** đọc `references/creative-mode.md`; cổng khái niệm trong đó đi trước brief.

**Design brief.** Đọc `references/aesthetic-customization.md`, quyết 8 nhóm trong đó, ghi mỗi lựa chọn kèm nguồn, rồi 5-10 dòng cụ thể (tên typeface thật, palette, thời gian motion, hình khối và hình ảnh, thang spacing, layout, tone, độ táo bạo) vào file brief. Phase 3 đọc lại file thay vì tin trí nhớ. Brief là hợp đồng: không dựng táo bạo hơn hay rụt rè hơn nó.

## Phase 2: Audit

Đọc `references/audit-checklist.md`, cộng đúng những phần áp dụng: `references/audit-forms-tables.md` (form, wizard, bảng hoặc danh sách), `references/audit-theming-embeds.md` (dark mode, hoặc component bên thứ ba tự mang style), `references/audit-media.md` (ảnh, minh họa hoặc video). Con số (tràn ngang, tương phản, cỡ vùng chạm, số cỡ chữ và bo góc) lấy từ script ở Phase 4; trang chạy được thì chạy ngay bây giờ làm mốc. Ghi finding vào `## Audit Findings` trong file brief.

**Rồi hỏi một lần** (`AskUserQuestion`), mọi thứ cần được đồng ý, trước khi viết code:
- Field dữ liệu đáng hiển thị mà UI không render hoặc chưa từng tải ("tất cả / một số / không"). Với mỗi field, nêu vai nào được xem và chỗ máy chủ kiểm quyền đó. Mật khẩu, token và dữ liệu cá nhân bị loại trừ khi user chọn đích danh field đó.
- Mọi dependency mới, gộp một lượt, kể cả thư viện motion.
- Thiếu hình, font hay ảnh: đọc `references/asset-plan.md` trước và đưa ra các đường của nó.

## Phase 3: Fix

Sửa mọi thứ tìm ra, gồm cả field được duyệt từ đầu đến cuối. Độ sâu tương xứng: finding về spacing không cho phép viết lại. Layout chung chung mà section nào cũng một kiểu hộp là finding cấu trúc, và thay đổi cấu trúc đi theo bước đọc ở Phase 0. Bảng vẫn là bảng trừ khi bước đọc đó nói khác.

- **Pilot trước** (khi có bảng kiểm kê, hoặc cảnh hero của showpiece bar): redesign cụm nhiều finding nhất, đưa ảnh trước/sau hoặc diff, hỏi duyệt, chỉnh hay hướng khác (tối đa 3 vòng), rồi lan cùng ngôn ngữ thiết kế và tick từng ô.
- **Một signature element** (brief táo bạo, có chuẩn tham chiếu, hoặc "chưa ấn tượng"): một nước đi cấu trúc từ research hoặc khái niệm; phần còn lại tiết chế.
- Mẫu chỉ lấy từ research của lần chạy này.
- **Vượt tham chiếu:** khớp cách nhóm, tầng màu, icon và nước đi layout của nó, rồi vượt ở sự nhất quán, motion thật, responsive và accessibility.
- Một quyết định không còn hợp thì quyết lại nhóm đó, sửa file brief và báo lại.

**Cổng chống rập khuôn.** Chỉ chấm thứ lần chạy này đưa vào; font, token và dữ liệu project đã có không tính là lỗi, và không bao giờ sửa dữ liệu thật để qua cổng. Trượt khi: một typeface mặc định bị dùng tràn là mặt chữ duy nhất, diện mạo gradient tím sang xanh, từ 3 card giống hệt một hàng trong khi nội dung khác nhau, tên giữ chỗ hoặc số mẫu tròn trĩnh, câu chữ startup chung chung, nền `#000000` thuần, thiếu hover hay focus, minh họa stock hoặc template để nguyên (ưu tiên vẽ tay riêng, line-art, isometric, flat tùy biến, trừu tượng, không dùng), hoặc kết quả không có gì để người xem nhớ. Một icon nét riêng nhỏ (32px trở xuống) đặt có chủ ý thì không sao.

**Hard rules:**
- Làm trong stack hiện có.
- Dùng thư viện component của project cho mọi control, link, ảnh và field form. Chỉ dùng HTML thuần khi project không có thư viện; chỉ thêm `role`/`aria-*` khi cả hai không diễn đạt được, và khi đó đủ bộ.
- Design token, không hardcode hex; không dùng màu mặc định của thư viện khi project có primary riêng.
- Mobile-first. Ẩn bằng opacity hoặc visibility khi state của component phải còn.
- Chỉ animate `transform` và `opacity`, trừ khi `--creative`.
- Chỉ thêm toast cho một khoảnh khắc hoàn thành có chủ ý.
- Không bao giờ đổi accessibility lấy phong cách.
- Không bao giờ lấy ảnh, hình vẽ, font hay code từ site tham chiếu hoặc trang nào không có giấy phép mở rõ ràng.

## Phase 4: Verify

1. **Kiểm của project.** Đã đổi API: sinh lại SDK hoặc client bằng lệnh của project. Chạy format, typecheck, lint và test của phần bạn đụng, theo cách project và chỉ dẫn của user quy định cho lệnh nặng, giới hạn trong gói bị ảnh hưởng.
2. **Phép đo.** Chạy `scripts/ui-check.js` (trong thư mục skill này) trên trang. Tool nạp được file từ đĩa thì nạp (Playwright `page.evaluate`, browser-use `js()`); không thì đọc file và đưa nội dung cho trình chạy JavaScript của tool. Nó đo ở 375, 768 và 1280px (`await vdesignCheck([...])` cho bề rộng khác): tràn ngang, vùng chạm, tương phản, control không tên, cỡ chữ ô nhập, số cỡ chữ và bo góc, cộng quan hệ giữa các phần tử: chữ tràn khỏi thẻ, chữ bị cắt mà không có tooltip, nút hoặc nhãn dính hay đè nhau, thẻ cùng hàng cao khác nhau. Chạy ở mọi trạng thái đổi bố cục (hộp thoại mở, hàng mở rộng, form đã điền, dữ liệu dài), không chỉ lần tải đầu. Sửa mọi FAIL trong target và liệt kê cái nằm ngoài; phán đoán từng WARN và vùng cuộn; báo từng NOT MEASURED.
3. **Hành vi.** Tự đi lại việc chính đã ghi ở Phase 0 bằng dữ liệu thử, hỏi trước mọi thao tác gửi đi hay xóa. Đọc lỗi console và mạng bằng tool trình duyệt, và gọi lại `vdesignCheck()` mà không tải lại trang.
4. **Nhìn.** Chụp cùng các bề rộng và so với file "trước"; nhìn bằng mắt xem có bị cắt hay xếp sai. Component không có route: dùng trang preview của project. Không có trình duyệt hay trang chạy được: nói các bước 2-4 chưa chạy, nêu các bề rộng, và không nhận là đã verify.
5. **Accessibility.** Chạy `axe-core` nếu project có; luôn đi bằng phím Tab qua việc chính.
6. **Adversarial verify** (cấu trúc đổi, brief táo bạo, hoặc đụng logic tương tác): một subagent mới, chỉ đọc, không nhận lập luận của bạn. Đưa nó đường dẫn tuyệt đối của file brief, các phần checklist đã dùng và ảnh kết quả; diff gồm cả file chưa được git theo dõi; dán nguyên cổng chống rập khuôn. Nó trả PASS hoặc danh sách lỗi còn lại, sửa quá tay, rập khuôn, và nước đi đặc trưng nào không có nguồn trong brief. Lưu vào `plans/reports/vdesign-adversarial-<slug>-<YYMMDD-HHMMSS>.md`; sửa và chạy lại một lần.
7. **Tự kiểm:** finding đã đóng, đã theo brief, bảng kiểm kê đã tick, mọi lựa chọn sáng tạo có nguồn hoặc ghi mặc định.

Ảnh ghi đè cùng đường dẫn có thể còn bị bộ tối ưu ảnh cache; hard-refresh hoặc xóa cache của nó.

## Báo cáo

Dùng `_vskills-shared/result-format.md`, bằng ngôn ngữ của user. Mục riêng của vdesign: thay đổi chính (3-5), độ táo bạo và 1-2 nhóm định hình nó, tình trạng research, kết quả script theo bề rộng, kiểm hành vi, kết quả adversarial, các lần quyết lại giữa chừng, placeholder còn lại, mọi thứ chưa verify. Có tham chiếu thì dòng nào của bản vibe đã khớp. Có khái niệm thì câu khái niệm, cái gì đến từ user và cái gì từ bạn, và độ độc đáo không được đảm bảo.
