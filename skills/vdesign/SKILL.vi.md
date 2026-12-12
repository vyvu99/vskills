---
name: vdesign
description: "Redesign UI/UX của một page, component, feature hoặc PR diff hiện có. Đọc real user và task, research thực hành hiện hành và tham chiếu từ nguồn ngách, viết Design Brief dựa trên bằng chứng đó, rồi audit, dựng và verify ở 375/768/1280px. Khi chuẩn là showpiece (cấp giải thưởng, hoặc 'chưa ấn tượng') thì chạy thêm cổng khái niệm và lập kế hoạch tài sản. Được sửa API-layer; không được đụng DB schema."
user-invocable: true
when_to_use: "Dùng khi user muốn redesign, nâng cấp, hiện đại hóa hoặc làm cho page, component, feature, PR hiện có đẹp và dễ dùng hơn, hoặc muốn theo một site tham chiếu, kết quả cấp giải thưởng, hay hiệu ứng điện ảnh nhiều chuyển động (`--creative`). Không dùng để dựng UI mới từ đầu, review thiết kế chỉ-đọc, hay sửa 1 dòng CSS."
argument-hint: "[URL | localhost:PORT/path | component | feature | --pr | --diff | --ref <URL> | --creative | [Image]]"
metadata:
  author: vyvu
  version: "11.0.0"
---
> **Other CLIs:** tên tool ở đây là của Claude Code. Đọc `AskUserQuestion` là "hỏi user trực tiếp", `TodoWrite` là danh sách việc của bạn, `Skill tool` là nạp một skill khác đã cài, `subagent` là tính năng ủy quyền của CLI (hoặc làm inline), `CLAUDE.md` là `AGENTS.md` / `GEMINI.md`, và `$ARGUMENTS` là chữ đứng sau tên skill. `_vskills-shared/` là thư mục anh em của thư mục skill này.

# vdesign — Redesign UI/UX

Nâng một UI hiện có lên chuẩn thực thi cao. Hướng đi (táo bạo hay tiết chế, gần hệ hiện tại hay chủ ý rời đi) được quyết lại từ đầu mỗi lần, dựa trên research, người dùng thật và việc thật của họ; không bao giờ theo thói quen và không bao giờ hỏi trước.

`vdesign <target>` là mode duy nhất. Nó audit-driven: sửa mọi thứ audit tìm ra, từ spacing lên tới đổi hướng thị giác. Ranh giới: giữ tech stack, chỉ đổi những gì audit và brief đòi hỏi, và không bao giờ đổi DB schema hay chạy migration. Đổi API/service layer nằm trong phạm vi khi redesign cần, vì một view tốt hơn thường cần một field mà API chưa từng trả về.

---

## Nguyên tắc

1. **Bằng chứng quan trọng hơn thói quen.** Mọi lựa chọn định hình diện mạo (typeface, màu, motion, layout, khái niệm, nước đi đặc trưng) phải truy về một nguồn: finding research (URL và ngày), bước đọc real user và task, project profile, hoặc file gu của user. Việc model tự thấy cái gì đẹp không tính là nguồn. Lựa chọn không có nguồn được ghi "mặc định, không có bằng chứng" và chỉ được là lựa chọn bảo thủ. Nước đi đặc trưng không có nguồn thì lần chạy bị coi là trượt.
2. **Research tránh đại trà.** Nguồn là nguồn ngách hoặc trực tiếp (xem Domain Research). Trang đại trà chỉ để xác nhận finding, không bao giờ tự nó là bằng chứng, và không bao giờ cung cấp nước đi đặc trưng.
3. **Luật là mặc định, không phải giới hạn.** Mọi điều về phong cách trong skill này và các reference (danh sách lựa chọn, con số, tỉ lệ, ví dụ) là mặc định. Brief được lệch khỏi bất kỳ điều nào kèm một dòng lý do, vì luật không bao giờ được phá sẽ làm mọi kết quả thành cùng một trang. Cố định: accessibility, an toàn, và các hard rule bên dưới.
4. **Mọi tên được nêu chỉ là ví dụ.** Mọi sản phẩm, thư viện, font hay site được nêu tên trong skill này chỉ minh họa một loại. Không chọn cái gì vì nó được nêu ở đây; chọn vì research ủng hộ.
5. **Tham chiếu để học theo, không để chép.** Lấy nguyên tắc và giá trị đo được mà bằng chứng ủng hộ; không bao giờ chép layout, không bao giờ chép tài sản.
6. **Gu và ý tưởng gốc thuộc về user.** Model làm được các việc research, đề xuất và dựng. Nhưng model không đảm bảo được độ độc đáo, nên user là người phán xét khái niệm và cảnh đầu tiên.

---

## Input modes

| Input | Xử lý |
|-------|-------|
| _(trống)_ | Hỏi một câu: "Bạn muốn redesign phần nào?" |
| URL hoặc `localhost:PORT/path` | Chụp màn hình trước, rồi đọc các file nguồn tương ứng |
| Route path (vd `/clients/[id]?tab=notes`) | Resolve ra page và các file component |
| Tên component hoặc feature | Grep ra file, rồi đọc cây component |
| `[Image]` | Rút ra khoảng cách thiết kế và áp dụng fix. Cặp before/target (hiện trạng + mockup hoặc ảnh đối thủ) thì tham chiếu là chuẩn phải vượt; xem "Vượt tham chiếu" ở Phase 3. Ảnh làm chuẩn cũng chạy Reference study ở Phase 1 |
| `--ref <URL>` | Một site tham chiếu là chuẩn. Chạy Reference study ở Phase 1. "Giống <site>" trong yêu cầu cũng tính là `--ref` |
| `--pr` | `gh pr diff --name-only`, redesign mọi file UI trong đó. Cần gh (`repo-profile.md` §2); không có thì rơi về `--diff` |
| `--diff` | `git diff --name-only` cho file UI đã staged và chưa staged |
| `--creative` | Đi kèm bất kỳ target nào: hiệu ứng điện ảnh (hero sequence, chuyển động máy quay, shader). Quy tắc ở `references/creative-mode.md` |

---

## Sàn chất lượng

Các điều này đúng ở mọi lần chạy bất kể brief quyết gì. Chúng điều chỉnh việc thực thi một lựa chọn tốt đến đâu, không điều chỉnh chọn gì.

| Từ khóa | Nghĩa trong code |
|---------|------------------|
| Refined | Radius nhất quán, icon đều cỡ, xử lý text overflow, không spacing lệch thang |
| Harmonious | Hướng đã chốt áp dụng khắp nơi, không có đảo lẻ; type, spacing và size theo một thang |
| Modern | Không pattern lỗi thời (bảng có viền, nút phẳng không state); dùng whitespace tốt |
| Elegant | Hierarchy rõ, ít nhiễu, phân cấp nút primary/ghost/link thấy được |
| Deep | Các tầng elevation rõ với một nguồn sáng; phẳng chỉ khi brief chọn phẳng |
| True to the brief | Một hướng nửa vời đọc như cẩu thả, nên thực thi brief trọn vẹn |
| Accessible | Label rõ, icon quan trọng có tooltip, có state empty/loading/error |
| Efficient | Ít click hơn: bulk action, inline edit, mặc định an toàn thông minh |

Design Brief là hợp đồng. Đừng làm kết quả táo bạo hơn hay bảo thủ hơn điều brief đã chốt, vì trượt về thói quen là cách chính khiến output thành generic.

---

## Workflow: Scope → Brief → Audit → Fix → Verify

### Phase 0: Scope và đọc

1. Parse input mode. Target là URL hoặc localhost thì chụp màn hình ngay bằng tool trình duyệt có sẵn; không có thì xin user dán ảnh.
2. `--pr`: resolve VCS profile theo `../_vskills-shared/repo-profile.md` §2 (không có: giả định chế độ gh đầy đủ). Chế độ degraded: in thông báo §2, rồi hỏi tên branch hoặc rơi về `--diff`.
3. Project Profile: dùng `.vdesign/profile.md` ở git root (`git rev-parse --show-toplevel`) nếu có. Không thì suy UI library và design token từ `package.json`, config styling và thư mục components. Vẫn mơ hồ: hỏi một câu và đề nghị lưu câu trả lời vào `.vdesign/profile.md`. Đọc thêm `.vdesign/taste.md` nếu có (tham chiếu user thích, mẫu user đã bác, các nhận xét trước): mẫu đã bị bác thì vẫn bị bác trừ khi brief nêu một dòng lý do. Sau lần chạy mà user phản hồi (khen hay chê), ghi thêm một dòng có ngày vào file đó; chưa có thì tạo.
4. **Đọc Real User & Purpose.** Đọc hình dạng data thật cấp cho target: prop type, query/hook/server action nó gọi, và response type hoặc schema (đọc type; output render che các field không dùng). Khi truy cập được file DB schema, ghi các field không bao giờ được fetch; bước kiểm tra sparse ở Phase 2 dùng chúng. Rồi đứng góc nhìn persona (vai trò, mục tiêu task, áp lực thời gian, thiết bị, trình độ) suy từ tên route và profile. Nêu field hay action nào phải nổi bật, cái gì là nhiễu, và cấu trúc hiện tại (bảng, lưới thẻ, kanban, timeline, master-detail, lịch, ma trận, cây, feed, hay bất cứ thứ gì data và task đòi) có hợp persona đó không.
5. Bước đọc này là cổng duy nhất của tự do cấu trúc: restructure bất cứ khi nào nó phục vụ task thật, và mọi restructure truy về một lý do cụ thể nêu ở đây. Ghi persona, task và 2-3 quyết định information-architecture vào `plans/reports/vdesign-brief-<slug>-<HHMMSS>.md`.

---

### Phase 1: Research, Brief và scan

Design Brief phụ thuộc vào bước đọc ở Phase 0 và research bên dưới, nên cả hai làm trước. Không bao giờ chọn pattern trước khi viết brief, vì kết quả sẽ là một mớ pha trộn thay vì một thiết kế.

**Domain Research.** Slug = domain từ profile + feature của target (vd `healthcare-booking-form`).

- Co giãn các aspect theo target, vì fan-out rộng cho target nhỏ tốn nhiều hơn nhiều so với thu về:
  - Một component hoặc PR diff từ 3 file trở xuống: `ui`, `ux`.
  - Một page hoặc feature (mặc định): thêm `animation`, `layout`, `text`.
  - Cả page nhiều cụm hoặc cả flow: thêm `3d` (chỉ khi brief có thể dùng chiều sâu không gian), `features`, `flow`. Hai cái sau là ngữ cảnh và không bao giờ mở rộng phạm vi redesign.
  - Có `--creative` hoặc chuẩn showpiece: thêm `cinematic` (chuyển động máy quay, chuyển cảnh, shader và chiều sâu hợp domain), từ cộng đồng creative-coding và bài viết của cá nhân theo `_vskills-shared/research-sources.md`.
- Tái dùng theo aspect: `plans/reports/researcher-vdesign-bold-<slug>-<aspect>*.md` của phiên này hoặc hôm nay tính là hit.
- Spawn một subagent cho mỗi aspect bị miss, tất cả trong một message. Brief mỗi subagent nêu: aspect và feature của target trong domain; mục tiêu (pattern hiện hành có tên, không phải lời khuyên chung chung); nguồn (theo `_vskills-shared/research-sources.md`: nguồn trực tiếp khó tìm như bài viết của studio nhỏ, teardown sản phẩm, docs và issue tracker của design system, sản phẩm thị trường địa phương và ngách, bản lưu trữ; không bao giờ dùng trang đại trà làm nguồn chính hay nguồn pattern; thư viện tuyển chọn cấp giải thưởng dùng để tìm cái đáng nghiên cứu, rồi đọc chính tác phẩm và bài viết của người làm); report gắn tag mỗi nguồn `niche`, `mid` hoặc `mainstream`; đầu ra (pattern có tên kèm URL nguồn thật, lưu vào `plans/reports/researcher-vdesign-bold-<slug>-<aspect>-<HHMMSS>.md`); và ranh giới (chỉ research, không sửa code, không đề xuất phạm vi cho `features`/`flow`).
- Nghiên cứu top-hit, do bạn làm vì subagent không có trình duyệt: có browser automation thì mở 1-3 URL nguồn tốt nhất, chụp màn hình để xem bố cục và hierarchy, và đọc `getComputedStyle()` trên 1-2 element nổi bật. Giá trị computed sống sót qua CSS minify. Không có tool trình duyệt thì bỏ qua; report văn bản là sàn.
- Aspect lỗi thì thử lại một lần, rồi đánh dấu "unavailable" trong brief và thay bằng profile cộng sàn chất lượng. Không bao giờ rơi về danh sách pattern nhớ sẵn.
- Kiểm từng report trước khi dùng: mọi dòng nguồn có URL, ngày và tag, và ít nhất một nửa là `niche` (chuẩn showpiece cần phần lớn). Không thì chạy lại aspect đó một lần và nêu chỗ thiếu; vẫn thiếu thì dùng, đánh dấu aspect "mostly mainstream sources" trong file brief, coi là không có bằng chứng, và nói trong báo cáo.

**Reference study** (khi user đưa ảnh, site hay "giống X" làm chuẩn; kể cả cặp trước/đích). Chạy trước Design Brief. Lấy nguyên tắc từ tham chiếu (tông, nhịp, ánh sáng, chất liệu, sự tiết chế), không lấy layout hay nội dung.
1. *Đọc như dữ liệu trước.*
   - Ảnh: nhìn trước và mô tả điều bạn thấy. Có thể hỗ trợ bằng số đo: `python3 <thư mục của skill này>/scripts/measure-image.py <ảnh>` in bảng màu, dải tông, độ ấm lạnh, độ bão hòa, hướng sáng, tỉ lệ màu chủ đạo, độ chi tiết và độ hạt; `--tokens <ảnh>` đổi nó thành vai trò màu khởi điểm kèm tỉ lệ tương phản. Số chỉnh lại cảm nhận, không thay cho nó. Không có Pillow: ước lượng bằng mắt và ghi giá trị "estimated".
   - Site: dùng tool scrape hoặc trình duyệt, ghi họ font và vai trò, bảng màu (đếm số hue khác nhau ngoài màu trung tính), cỡ heading và body cùng tỉ lệ, radius và hình dạng nút, loại hình ảnh (ảnh thật, minh họa tự vẽ, stock, không có) và giọng văn. Chụp ở 1280 và 390px khi có trình duyệt; không thì đánh dấu phần thị giác "chưa nhìn thấy".
2. Viết `## Vibe sheet` trong file brief: 3-5 từ cảm xúc, các giá trị đo được, một câu về điều tham chiếu khiến người xem cảm thấy, và những gì số không cho được (nhịp, tiêu điểm đầu tiên, cảm giác chất liệu, thời đại hay văn hóa, cách chỉnh màu hình ảnh). Với site, thêm `## Craft readout`: vài sự thật đo được làm nó đáng nhớ và nước đi đặc trưng của nó. Brief chỉ nhận những giá trị mà research và bước đọc user của chính lần chạy này ủng hộ, và có thể không nhận giá trị nào; số được sao chép tối đa là mục tiêu, layout được sao chép thì không bao giờ.
3. Design Brief trích, với mọi nhóm mà sheet có nói tới, dòng và giá trị nó lấy (đứng đầu thứ tự ưu tiên trong `references/aesthetic-customization.md`). Nhóm mà tham chiếu im lặng thì ghi "không có tín hiệu từ tham chiếu".
4. Viết `## Asset gap`: những gì tham chiếu dựa vào mà code không tạo được (font đặt riêng, ảnh thật, tranh thủ công, giọng thương hiệu). Nó đi vào Kế hoạch tài sản ở Phase 3.

**Cổng khái niệm** (`--creative`, hoặc chuẩn showpiece: user nêu mục tiêu cấp giải thưởng, hoặc nói trang chưa ấn tượng sau một lần redesign). Chạy sau Domain Research và trước Design Brief, không được bỏ qua: không viết code cho tới khi file brief có các mục dưới đây. Bỏ qua sẽ ra một đống hiệu ứng.
1. `## Concept`: làm theo các bước khái niệm trước trong `references/creative-mode.md` (khái niệm một câu, 3 tham chiếu ngoài domain, 3 hướng, liệt kê và loại 5 đáp án phổ biến nhất, hướng được chọn kèm một dòng vì sao từng hướng khác thua). Mọi tham chiếu và mọi "đáp án phổ biến" bị loại đều đến từ research của lần chạy này, không từ trí nhớ.
2. `## Shot list`: 3-5 cảnh theo định dạng trong file đó (cho `--creative`; với chuẩn showpiece không hiệu ứng, là cảnh hero cộng các khoảnh khắc phụ cùng định dạng).
3. Chỉ chuẩn showpiece: khái niệm và 3 hướng được đưa cho user trong một `AskUserQuestion` (chọn, chỉnh, hoặc tự đưa hướng). Đây là ngoại lệ của "không hỏi trước", vì ý tưởng gốc và gu là thứ user phán xét. Khái niệm có thể thuộc về chữ, biên tập hay vật thể; không bắt buộc có hiệu ứng.
4. `--creative` cố định Boldness ở Experimental và Motion ở Expressive; chuẩn showpiece cố định Boldness ở Experimental và để motion theo khái niệm. Typeface, palette và layout suy từ khái niệm, không từ thói quen.

**Design Brief.** Quyết đủ 8 nhóm theo thứ tự ưu tiên trong `references/aesthetic-customization.md` (tham chiếu, Domain Research, Project Profile, lần đọc Real User & Purpose, sàn chất lượng). Mỗi nhóm viết lựa chọn và nguồn của nó (URL, dòng sheet, mục profile, dòng gu, hoặc "mặc định, không có bằng chứng"). Sau đó viết brief cụ thể 5-10 dòng: tên typeface thật, hướng palette, timing motion, hướng shape/icon/imagery, spacing scale, hệ thống layout, tone, mức táo bạo. Một nhãn một từ cho mỗi nhóm không phải brief. Lưu các quyết định và brief vào cùng `vdesign-brief-<slug>-<HHMMSS>.md`, kèm trạng thái mỗi aspect research (cached, fresh, skipped by size, unavailable). Phase 3 đọc lại file này thay vì tin trí nhớ hội thoại.

**Cây component.** Lần theo nó, không chỉ một file:

```
Target component/page
  └── component local (cấp 1) → đọc
        └── sub-component local (cấp 2) → đọc
              └── dừng ở component của UI library (package UI của project hoặc thư viện bên thứ ba)
```

Với mỗi file ghi các class đang dùng, component thư viện có dùng đúng variant không, pattern layout, motion hiện có, và state nào trong loading, empty, error, hover, focus, active, disabled đã có. Đọc thêm design token và một component tham chiếu tốt (mục "Good reference UI" của profile, nếu không thì component tinh tế nhất trong codebase). Khi user nói "giống X", đọc X trước, vì đoán pattern của nó ra kết quả gần giống mà trượt.

**Component Inventory** (chỉ cho cả page hoặc URL có 2 cụm component trở lên): liệt kê mọi instance nhìn thấy thành checkbox có số (ba thẻ stat là ba mục) và gom các instance cùng vai trò liền kề thành cụm. Nối vào file brief dưới `## Component Inventory`. Phase 3 chọn pilot từ đó và Phase 4 tick từng ô.

---

### Phase 2: Audit

Đọc toàn bộ `references/audit-checklist.md` và duyệt qua từng nhóm. Chỉ flag vấn đề ảnh hưởng chất lượng thị giác hoặc UX. Nối các finding (đã kiểm, đã flag, ứng viên mật độ nội dung) vào file brief dưới `## Audit Findings`; có inventory thì gắn mỗi finding với cụm của nó.

---

### Phase 3: Fix

Fix mọi thứ Phase 2 tìm ra. Spacing, state, đổi component, restructure layout và đổi hướng thị giác hoàn toàn đều trong phạm vi. Giữ độ sâu tương xứng: finding chỉ về spacing không cho phép viết lại JSX. Ngoại lệ là layout generic mà mọi section là cùng một cái hộp bất kể nội dung; đó tự nó là finding cấu trúc, nên restructure cho khớp nội dung. Các thay đổi cấu trúc theo bước đọc Phase 0, không theo giới hạn tương xứng.

**Kế hoạch tài sản** (mỗi khi brief cần ảnh, tranh, font hay texture mà project chưa có, điều gần như luôn xảy ra với chuẩn showpiece hay tham chiếu). Ghi mọi tài sản vào `## Asset register` trong file brief: đường dẫn, loại (`placeholder`, `code-drawn` hoặc `final`), nguồn và giấy phép, và thứ sẽ thay nó. Tài sản có sẵn của chính user luôn thắng. Chọn một đường cho mỗi tài sản:
1. **Tự vẽ bằng code.** Làm bằng code: hình vector, mép giấy xé hay cắt, hạt, hoa văn canvas hoặc CSS, hình học tự sinh. Ưu tiên cho trang trí, vì không có giấy phép nào phải theo dõi.
2. **Placeholder giấy phép mở.** Font, ảnh, mô hình 3D và vật liệu từ nguồn có giấy phép cho phép cách dùng này. Chọn theo chủ đề và từ cảm xúc của brief (tìm bằng research, không bằng trí nhớ), ghi giấy phép và yêu cầu ghi nguồn nếu có, và đánh dấu file `placeholder` để dễ thay.
3. **File prompt cho dịch vụ khác.** Viết `plans/reports/vdesign-assets-<slug>-<HHMMSS>.md` gồm, cho mỗi tài sản: tên file và đường dẫn, kích thước pixel và tỉ lệ, định dạng và nền trong suốt, chỗ dùng, bảng màu của brief (hex) và từ cảm xúc, prompt dán sẵn cho dịch vụ tạo ảnh, minh họa hay font, prompt phủ định, và dặn lưu đúng tên file để thay không phải sửa code. Báo user biết file này tồn tại và tài sản nào còn là placeholder.

Không bao giờ tải hay chép ảnh, tranh, font hoặc mã từ site tham chiếu hay bất kỳ trang nào khi không có giấy phép mở rõ ràng. Placeholder không bao giờ tính là xong trong báo cáo; liệt kê mọi cái còn lại. Khoảng trống từ `## Asset gap` đi vào đúng một `AskUserQuestion` gộp của hard rule ("tự cung cấp / tự vẽ bằng code hoặc placeholder / cho tôi file prompt / bỏ").

**Pilot trước** (chỉ khi có inventory; một component hay PR diff thì fix một lần; chuẩn showpiece dựng riêng cảnh hero trước, chụp màn hình và cho user xem trước khi đụng phần còn lại).
1. Lấy cụm nhiều finding nhất (hòa: cụm đầu trong inventory) và redesign ở độ sâu đầy đủ.
2. Trình bày trước khi đụng cái khác: target URL thì có screenshot before/after, loại khác thì có mô tả cụ thể cùng diff của pilot. Hỏi qua `AskUserQuestion`: duyệt, chỉnh, hoặc thử hướng khác. Tối đa 3 vòng, rồi hỏi duyệt kèm bất đồng đã ghi hay dừng.
3. Sau khi duyệt, lan ngôn ngữ thiết kế (màu, elevation, radius, spacing scale, motion; không phải giá trị literal) sang phần còn lại, tick từng ô. Bảng vẫn là bảng, được restyle.

**Thực thi brief.** Brief táo bạo đáng có type scale riêng, layout bất đối xứng, motion tùy biến và khoảnh khắc hoàn thành giàu biểu cảm; brief tiết chế thì ở gần hệ hiện có. Tiết chế vẫn nghĩa là toàn bộ audit dẫn dắt việc restyle: component không lỗi nào vẫn có thể trượt kiểm tra hierarchy hay depth. Các nguyên tắc usability (đủ state, giới hạn lựa chọn nhìn thấy, chỉ confirm hành động phá hủy) là sàn mà độ táo bạo phải vượt qua.

**Một signature element.** Bắt buộc khi brief táo bạo, khi có chuẩn tham chiếu, hoặc khi user nói trang chưa ấn tượng; còn lại tùy chọn. Chốt một nước đi (kỷ luật màu, một typeface, ngôn ngữ motion, phong cách minh họa, hoặc một cử chỉ layout bất đối xứng) và giữ phần còn lại tiết chế xung quanh. Nguồn của nó phải là research hoặc khái niệm, không phải thói quen. Táo bạo rải mỏng đọc còn generic hơn một nước đi chốt hẳn, và nó phải mang tính cấu trúc (scale, contrast, motion làm rõ nghĩa), không bao giờ chỉ để trang trí. Mặc định để nó là thứ duy nhất "to tiếng", mỗi cái lệch được kèm một dòng lý do: ít hue ngoài màu trung tính, một typeface display và một typeface body, scale display lớn rõ so với body. Lớp grain dưới 10% opacity là tùy chọn texture không cần dependency.

**Có `--creative`:** dựng riêng cảnh hero trước và xem các khung hình chính trước khi làm các cảnh phụ. Mọi hiệu ứng trong code phải truy về một cảnh trong `## Shot list`; hiệu ứng không có cảnh thì bỏ. "Một signature element" trở thành một hero sequence cộng tối đa hai khoảnh khắc phụ. Ngân sách, sàn và danh sách hiệu ứng ở `references/creative-mode.md`.

**Chỉ lấy pattern từ các report research của lần chạy này** (`ui`, `ux`, `animation`, `layout`, `3d`, `text`, `cinematic`). `features` và `flow` chỉ định hình brief, không phải nguồn pattern.

**Vượt tham chiếu.** Khớp các thiết bị của nó trước (nhóm, tầng màu, iconography, nước đi layout), rồi vượt nó ở nơi ảnh tĩnh không cạnh tranh được: nhất quán xuyên cả flow, motion thật, spacing và contrast đo được, responsive và accessibility thật.

**Xem lại giữa chừng.** Nếu thực thi cho thấy một quyết định không còn hợp, quyết lại đúng nhóm đó theo cùng thứ tự ưu tiên, cập nhật dòng của nó trong file brief, làm tiếp, và liệt kê trong báo cáo cuối.

**Dependencies.** Xem `package.json` trước. Các thư viện motion chuẩn cho loại việc này (scroll-driven animation, cuộn mượt, player animation vector, scroll-driven animation và view transition gốc) hợp với quyết định motion *Expressive* hoặc *Balanced*. 3D engine (hàng trăm KB), thư viện chuyển trang, công cụ trả phí và shader tự viết cần user duyệt vì nặng hoặc tốn phí. Nếu chỉ dẫn riêng của project bắt hỏi trước mọi dependency mới thì luật đó thắng: hỏi một lần cho cả bộ.

**Anti-slop gate.** Áp dụng mọi lần chạy, vì brief tiết chế nghĩa là tiết chế, không phải generic. Fail lần chạy nếu có: một typeface mặc định dùng quá nhiều là typeface duy nhất, gradient tím-xanh chiếm vai trò chủ đạo, 3 thẻ giống hệt trở lên trong một hàng, tên hay số giả ("John Doe", 50%, $100), copy startup sáo rỗng, nền `#000000` thuần, thiếu hover/focus state, minh họa stock hay template chưa chỉnh, và kết quả chỉ mô tả được là "sạch và hiện đại" mà không có một yếu tố nào người xem nhớ (lỗi safe-clean: sửa bằng cách chốt signature element, không phải thêm đánh bóng). Thứ tự ưu tiên minh họa, tốt nhất trước: vẽ tay tùy biến, line-art, isometric 3D, flat chỉnh sâu, hình học/trừu tượng, không dùng. Một icon line hoặc duotone nhỏ (32px trở xuống) tùy biến, đặt có chủ đích, không phải slop.

**Hard rules**, mỗi cái kèm lý do:
- Làm trong stack hiện có; migrate framework nằm ngoài phạm vi.
- DB schema và migration cấm đụng. Đổi API/service được phép khi redesign cần.
- Phơi bày nội dung chỉ có một lần xác nhận gộp: gom các field chưa render hoặc chưa fetch từ Phase 0 và 2, cùng các khoảng trống tài sản, vào một `AskUserQuestion` ("nối N field này: tất cả / một số / không"), rồi làm hết các cái được duyệt từ đầu tới cuối. Đó là quyết định về data, không phải thẩm mỹ, nên cần một lời đồng ý.
- Ẩn bằng opacity/visibility, không unmount, để state component sống sót.
- Dùng design token, không hardcode hex, để theming còn hoạt động. Màu thương hiệu mới chỉ khi quyết định màu của brief cho phép (accent, full palette hoặc dynamic), và không bao giờ là màu mặc định của thư viện khi project có primary riêng.
- Dùng "Good reference UI" của profile làm chuẩn khi brief là Brand-centric.
- Viết mobile-first và override ở breakpoint lớn hơn; responsive được verify ở Phase 4.
- Wrapper quanh component bên thứ ba có style sở hữu mọi visual state (border, ring, opacity khi disabled); vô hiệu border và shadow bên trong bằng override CSS variable.
- Ưu tiên HTML gốc (`<button>`, `<dialog>`, `<details>`, `<label for>`) hơn ARIA. Chỉ thêm `role`/`aria-*` khi HTML gốc không diễn đạt được, và khi đó thêm đủ bộ role, state, property, vì ARIA nửa vời tệ hơn không có.
- Chỉ animate `transform` và `opacity` (không bao giờ width, height, top, left), để motion ở lại GPU và LCP trên mobile trong ngân sách. Ngoại lệ: `--creative`.
- Chỉ thêm toast khi đó là khoảnh khắc hoàn thành có chủ đích.
- Accessibility (contrast, focus ring, mọi state) không bao giờ đổi lấy phong cách.
- Không lấy tài sản (ảnh, tranh, font, mã) từ site tham chiếu hay trang nào khi không có giấy phép mở rõ ràng; theo Kế hoạch tài sản.

---

### Phase 4: Verify

1. **Viewport (375, 768, 1280px).** Với mọi thay đổi layout, tải route ở từng độ rộng, chụp màn hình và chạy kiểm tra này; mọi overflow hay nội dung bị cắt quay về Phase 3:
   ```js
   [...document.querySelectorAll('body *')].filter(e => e.getBoundingClientRect().right > innerWidth + 1).slice(0, 5)
   ```
   Danh sách rỗng cộng `document.documentElement.scrollWidth <= innerWidth` nghĩa là không cuộn ngang; rồi kiểm bằng mắt rằng không có gì bị cắt, xếp sai, hay dưới 44px làm vùng chạm. Target component không có route: render nó ở nơi project preview component. Không có trình duyệt hoặc trang chạy được: nói verify viewport chưa làm, nêu các độ rộng, và không báo là đã verify.
2. Target URL: so before và after ở 1280px. Input ảnh: xác nhận code khớp ý ảnh. Có tham chiếu: chụp kết quả ở 1280px cạnh tham chiếu và chấm từng dòng vibe-sheet (từ cảm xúc, palette, ánh sáng, nhịp, chất liệu) là khớp, khớp một phần hay trượt; sửa các dòng trượt một lần. `measure-image.py --compare <tham chiếu> <screenshot> --board <out.png>` có thể cho ý kiến thứ hai về độ trôi và ghi một bảng so sánh cạnh nhau. Gợi ý của nó không bao giờ là pass hay fail.
3. Chạy format script của project và typecheck hoặc lint nếu có, và sửa những gì redesign làm vỡ.
4. **Accessibility.** Nếu có công cụ `axe-core` (hoặc user cho phép thêm), chạy nó trên route và in các vi phạm. Không thì in các bước kiểm tay, vì chỉ nhìn bằng mắt không verify được accessibility. Có `--creative`: chụp dưới `prefers-reduced-motion: reduce` (mọi nội dung vẫn phải còn), chụp khung chính của từng cảnh (đầu, giữa, cuối), và đo frame time bằng lấy mẫu `requestAnimationFrame` trong hero sequence (mục tiêu ở `references/creative-mode.md`); không đo được thì báo "performance not measured".
5. **Adversarial verify**, chỉ khi fix đụng cấu trúc (đổi component, restructure layout, đổi hướng), brief táo bạo, hoặc fix UX-logic đụng interaction state. Spawn một subagent mới với diff, `references/audit-checklist.md` và anti-slop gate, chỉ đọc, không có lập luận của bạn. Nó trả PASS hoặc danh sách vấn đề còn lại, fix lố tay và vi phạm slop; nó cũng trượt mọi nước đi đặc trưng hay khái niệm không có nguồn trong brief. Lưu report vào `plans/reports/vdesign-adversarial-<slug>-<HHMMSS>.md`. Fix và chạy lại một lần nếu nó tìm ra vấn đề. Có `--creative` hoặc chuẩn showpiece, đưa thêm `## Concept` và `## Shot list` và yêu cầu nó trượt hiệu ứng không có cảnh, cùng hướng trùng đáp án phổ biến.
6. **Self-check** (inline): độ sâu fix tương xứng; mọi nhóm audit áp dụng được đã xử lý hoặc đánh dấu không áp dụng; anti-slop gate thực sự được kiểm; kết quả khớp brief đã chốt; mọi ô inventory được tick hoặc đánh dấu không áp dụng kèm một lý do; mọi lựa chọn sáng tạo trong brief có nguồn hoặc được ghi là mặc định. Có `--creative` hoặc chuẩn showpiece: `## Concept` và `## Shot list` tồn tại, câu khái niệm không nhắc tên hiệu ứng nào, mọi hiệu ứng truy về một cảnh, không chọn đáp án nào trong 5 đáp án phổ biến. Có tham chiếu: `## Vibe sheet` tồn tại và mọi nhóm nó nói tới đều trích dẫn nó; với site thêm `## Craft readout` và `## Asset gap`. Có tài sản: `## Asset register` đầy đủ và không placeholder nào bị báo là xong.
7. **Xác nhận phơi bày nội dung**, chỉ khi có ứng viên được flag: hỏi câu gộp duy nhất của hard rule, rồi nối các field được duyệt qua API và UI trước khi báo cáo.
8. **Báo cáo ngắn** (câu chữ theo `_vskills-shared/plain-writing.md`): "Đã redesign [X]. Thay đổi chính:" với 3-5 bullet, rồi một dòng nêu brief đã chốt (mức táo bạo và 1-2 nhóm định hình nó), trạng thái research mỗi aspect, kết quả viewport, và kết quả adversarial khi nó chạy. Liệt kê mọi lần xem lại giữa chừng, mọi placeholder còn lại và mọi thứ chưa verify. Có `--creative` hoặc chuẩn showpiece, thêm câu khái niệm, số cảnh, ý tưởng, tài sản và gu thứ nào đến từ user và thứ nào từ model, và nói thẳng rằng độ độc đáo không được đảm bảo. Có tham chiếu, thêm dòng vibe-sheet nào khớp, khớp một phần hay trượt.

Ghi chú về trình tối ưu ảnh: ảnh bị ghi đè cùng đường dẫn dưới thư mục tĩnh có thể vẫn hiện bản cũ vì trình tối ưu cache theo URL và kích thước. Hard-refresh hoặc xóa cache trình tối ưu trước khi sửa tiếp.

---

## Project Profile

Thứ tự resolve ở Phase 0. Profile là bảng ngắn các ràng buộc; dạng điển hình:

| Ràng buộc | Chi tiết |
|-----------|----------|
| UI library | Package UI riêng của project cộng thư viện component của nó; dùng trước HTML thô |
| Design token | CSS variable trong stylesheet toàn cục; không thêm màu mới |
| Thư viện motion | vd một cái đã cài sẵn |
| Ngữ cảnh | vd B2B y tế: rõ ràng hơn gây ấn tượng |
| Good reference UI | Hai ba màn dựng tốt để học pattern |
| Form field | Dùng form wrapper của project, không viết boilerplate thô |

## Cạm bẫy ngoài audit checklist

- Viết lại cả layout khi chỉ cần chỉnh một phần; nó che thay đổi thật và rủi ro regression.
- Line-clamp copy dài ngắn khác nhau trong các thẻ song song; cân lại copy là cách sửa gốc cho thẻ không đều.
- Đổi cấu trúc hay thêm field mà không gắn với bước đọc Phase 0; tự do sáng tạo không phải giấy phép tùy tiện.
- Viết code trước khi có brief; pattern chọn trước ra một mớ pha trộn.
- Chọn phong cách từ trí nhớ vì "thường hiệu quả"; nếu research không ủng hộ thì ghi là mặc định.
- Research trên trang đại trà vì chúng dễ tìm; chúng xác nhận, không truyền cảm hứng.
- Chạy lại research cho aspect đã cache cùng slug; phí subagent.
- Báo xong mà không có screenshot khi có URL.
- Có `--creative`: rải hiệu ứng khắp trang thay vì vài cảnh từ shot list; hiệu ứng nặng trông ổn trên máy dev và giật trên điện thoại tầm trung.

## Next steps

In kết quả cuối theo mô tả ở `_vskills-shared/result-format.md`.

Theo quy ước Next Steps ở `_vskills-shared/repo-profile.md` §7.
