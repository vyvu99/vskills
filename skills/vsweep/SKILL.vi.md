---
name: vsweep
description: "Đợt quét không người trông, có giới hạn thời gian, qua một khối việc mở (audit, backlog, nghiên cứu, viết lách, dọn dữ liệu, checklist vận hành, brainstorm): giao subagent, làm xong và kiểm chứng mục rõ ràng, ghi mục mơ hồ thành quyết định chờ user, và khi resume thì implement câu trả lời của user."
argument-hint: "[--until <HH:MM>|<duration>] [--resume] [topic/scope hint]"
user-invocable: true
when_to_use: "Dùng cho một lượt quét mở có deadline mà không có danh sách task cố định: 'audit toàn hệ thống tới sáng', 'brainstorm mọi góc trong 2 giờ', 'làm dần backlog khi tôi đi vắng', 'kiểm tra toàn hệ thống tới sáng', hoặc --resume kèm quyết định cho lượt quét trước. Không dùng cho một task đơn lẻ đã rõ."
metadata:
  author: vyvu
  version: "2.2.0"
---
> **CLI khác:** tên công cụ ở đây là của Claude Code. Đọc `AskUserQuestion` là "hỏi thẳng người dùng", `TodoWrite` là danh sách việc của CLI bạn, `Skill tool` là nạp một skill khác đã cài, `subagent` là tính năng giao việc của CLI (hoặc tự làm), `CLAUDE.md` là `AGENTS.md` / `GEMINI.md`, `$ARGUMENTS` là chữ người dùng gõ sau tên skill. `_vskills-shared/` là thư mục nằm cạnh thư mục skill này.

# vsweep

Đây là một vòng lặp, không phải task một lần. Skill không giả định loại việc: "mục việc" là đơn vị mà chủ đề tách ra (một module, một câu hỏi, một tài liệu, một lát dữ liệu, một dòng checklist), và "đã kiểm chứng" là bất cứ thứ gì chứng minh được loại việc đó (một test, một phép tính lại, kiểm tra nguồn, chạy thử, người đọc thứ hai). Mỗi vòng chọn một mục, giao subagent, phân loại báo cáo và xem đồng hồ, cho tới điều kiện dừng. Các bước nhắc tới server, test, build hay migration chỉ áp dụng khi việc có liên quan. Phạm vi là chủ đề của user: không thêm tính năng, test hay tài liệu không được yêu cầu.

```
$ARGUMENTS
```

`--resume` hoặc có quyết định cho các phát hiện đã ghi: đọc `references/resume-mode.md`; nó thay Giai đoạn 1-4, còn quy tắc cố định và Giai đoạn 5-6 vẫn áp dụng.

## Quy tắc cố định

- Không bao giờ start, restart hay tự phục hồi server/service. Nếu service chết chặn một vùng, nói rõ và quét vùng khác. Quy tắc cố định của user thắng mọi sự cho phép giữa chừng.
- Không bao giờ chạy migration, reset hay xóa hàng loạt trừ khi user yêu cầu đích danh.
- Việc mà hook, cổng phê duyệt hay chỉ dẫn của user đánh dấu "hỏi trước" (đánh đổi, hiểu hai cách, abstraction hay dependency mới, đổi nhánh) thì ghi thành quyết định chờ rồi quét tiếp. Không bao giờ tự đặt cờ phê duyệt (`CMD_APPROVED=1` hay tương tự).
- Không bao giờ cho hai agent chạy trên cùng một tài nguyên live dùng chung (phiên browser, lock độc quyền): chúng va nhau và có thể làm sập dev server dùng chung.
- Không bao giờ tự đóng một quyết định chờ user đã ghi; chỉ câu trả lời của user mới đóng được.
- Mở báo cáo bằng văn bản của subagent trước khi tin một phát hiện. Câu trả lời chat bị nén và không được lưu lại.
- Điều user tự kiểm chứng bằng tay thắng mọi thứ agent đọc hay suy ra. Trang vendor, listing trên store hay lời quảng cáo vẫn là chưa kiểm chứng cho tới khi có người dùng thật.

## Giai đoạn 0 — Phạm vi

1. Xác định điều kiện dừng từ lời user: một mốc giờ, một khoảng thời lượng, hoặc "tới khi tôi bảo dừng". Nếu thật sự mơ hồ, hỏi một lần bằng `AskUserQuestion` thay vì đoán deadline.
2. Quyết định và ghi lại ba điều cho loại việc này: **vùng** mà một vòng phủ (module, câu hỏi, chương, bảng, dòng checklist); **bằng chứng hoàn thành** (test fail-rồi-pass cộng một check runtime, nguồn bạn tự mở, người đọc thứ hai, đếm lại, chạy thử; lời agent tự nói không bao giờ tính); **song song** (các mục độc lập chỉ đọc có thể chạy cạnh nhau, mọi thứ đụng tài nguyên live dùng chung chạy từng cái một).
3. Ghi lại service nào đang chạy và port của chúng, cách kiểm chứng một thay đổi an toàn (query chỉ đọc, build, preview, chạy thử), và rằng thao tác phá hủy bị cấm trừ khi user nói khác. Lấy credential hay tài liệu tham chiếu cần cho việc từ seed script, fixture hoặc spec, không bao giờ tự bịa.
   Ghi `git status --porcelain` và `git diff --stat` vào state file, để sửa dở chưa commit của user không bao giờ bị coi là của đợt quét.
   Agent nào viết script thì đọc `_vskills-shared/script-performance.md` trước; chép dòng này vào brief với đường dẫn đã đổi thành tuyệt đối, vì agent đứng ở thư mục project.
4. Lấy tiến độ trước đó từ project memory và các báo cáo cũ, để không khám phá lại việc đã xong.
5. Tạo state file `{reports}/vsweep-<slug>-state.md` (`{reports}` là thư mục reports của project, ví dụ `plans/reports/`) trước khi giao việc. Nó chứa giờ bắt đầu và `DEADLINE` (lấy từ `date`, không bao giờ ước lượng; `none` cho "tới khi tôi bảo dừng"), coverage map (một checkbox mỗi vùng), ba quyết định ở bước 2, mục **User decisions (sticky)** trích nguyên văn lời user (không đảo ngược nếu chưa hỏi), mục **Pending decisions** (một checkbox mỗi mục), và các phát hiện đã chốt. Đọc lại sau mỗi lần context bị nén, và trỏ prompt giao việc vào nó thay vì gõ lại ngữ cảnh.
6. Có deadline thì bật stop guard riêng cho phiên này: `mkdir -p ~/.claude && printf '%s\n%s\n' "<absolute state file path>" "$(( $(date +%s) + <seconds> ))" > ~/.claude/vsweep-active-$CLAUDE_CODE_SESSION_ID`. Rồi chạy `grep -qs vsweep/stop-guard.sh ~/.claude/settings.json .claude/settings*.json || echo "stop guard not installed"` và nếu nó in ra, báo user một dòng rằng không gì giữ đợt quét chạy tiếp. Bỏ bước này khi `DEADLINE` là `none`.
7. Viết file prompt `{reports}/vsweep-<slug>-prompt.md`: mọi yêu cầu user đã đưa cho việc này, bằng ngôn ngữ của họ, gộp và biên tập để người không có bối cảnh đọc là làm được. Không thêm điều họ không yêu cầu; giới hạn bạn tự đặt để ở một mục riêng, ghi rõ. User thêm hay đổi yêu cầu thì cập nhật ngay trong lượt đó. Các lượt làm lại (Giai đoạn 4) chạy từ file này.

## Giai đoạn 1 — Chọn vùng tiếp theo

Giá trị cao nhất trước:
1. Vùng chưa từng đụng tới, hoặc mới chỉ xem trên giấy.
2. Vùng chưa xem lại kể từ một thay đổi gần đó (một bản sửa, nâng dependency, đổi spec).
3. Một góc nhìn hệ thống khác trên vùng đã phủ (ví dụ "cái này có theo pattern các anh em của nó dùng không", "tài liệu còn khớp với code không"), không phải thêm một lượt với cùng góc nhìn.
4. Bất cứ thứ gì báo cáo trước đã đánh dấu là chưa xác nhận hoặc bị cắt dở.

Nếu chưa rõ vùng nào giá trị nhất, chạy một subagent rẻ chỉ để lập coverage map trước khi chọn; việc đó tốn ít hơn làm trùng.

## Giai đoạn 2 — Giao việc

Mặc định chạy song song: giao cùng lúc mọi mục độc lập không dùng chung tài nguyên live, tối đa 3 cái đang chạy (nhiều hơn thì khâu phân loại thành nút cổ chai và tải tăng); chỉ chạy một cái khi các mục phụ thuộc nhau hoặc dùng chung tài nguyên live. Agent mới không biết gì về cuộc trò chuyện này, nên brief nào cũng gồm:
- Mục tiêu và đúng một vùng.
- Quyền ghi: `read-only` (mặc định) hoặc `may edit: <files>`, không tệp nào nằm trong hai brief cùng lúc.
- Credential hay tài liệu nó cần, và danh sách ngắn "đã xác nhận, đừng khám phá lại" từ các vòng trước.
- Ba quy tắc cố định đầu tiên ở trên, nguyên văn, và: dừng chứ đừng thử lại mù quáng nếu một service sập.
- Đường dẫn báo cáo và mẫu đặt tên chính xác, một `TL;DR` tối đa 20 dòng ở đầu (để khâu phân loại đọc phần đầu và grep phần còn lại), và hợp đồng kết thúc `Status: DONE | DONE_WITH_CONCERNS | BLOCKED` kèm một dòng `Summary`.
- Rằng file báo cáo phải được ghi; trả lời chat dài mà không có file là giao việc thất bại, nên gọi lại đúng agent đó để nó lưu tệp.

Đừng polling agent đang chạy bằng các lần chờ ngắn: khi nó xong, session này tự được đánh thức. Chỉ chờ chủ động khi không có gì đang chạy và chỉ còn đồng hồ.

## Giai đoạn 3 — Phân loại

Đọc báo cáo bằng văn bản, rồi xếp mỗi phát hiện vào đúng một nhóm:
- **Làm ngay**: an toàn, sửa tận gốc, khớp pattern đã có ở chỗ khác. Bạn tự sửa từng cái một (hoặc giao một agent kèm danh sách tệp). Thêm hoặc chạy check lẽ ra fail trước thay đổi, rồi chạy lại.
- **Làm ngay và kiểm chứng thật**: như trên, nhưng đọc tĩnh chưa đủ làm bằng chứng (quy tắc truy cập, đổi hành vi hay UI, con số phụ thuộc dữ liệu live). Chạy thử hai chiều: ca đang hỏng giờ chạy đúng và ca đang đúng vẫn còn đúng.
- **Ghi thành quyết định chờ user**: một đánh đổi, ranh giới phạm vi, yêu cầu không rõ từ code hay spec, "cố ý hay là thiếu sót". Ghi kịch bản cụ thể, nguyên nhân gốc và 2-3 phương án có tên kèm đề xuất của bạn, vào mục **Pending decisions** của state file, bằng lời thường để user đọc một lần là hiểu theo `_vskills-shared/plain-writing.md`, rồi tiếp tục quét.
- **Đã biết**: trùng lặp. Ghi chú và đi tiếp.

Báo cáo nói "chưa xác nhận" hay "không tái hiện được" tự nó là một phát hiện; mang sự không chắc chắn đó đi tiếp. Trước khi ghi lại bất cứ gì, tự kiểm chứng một khẳng định then chốt mỗi báo cáo (grep file, mở nguồn được trích, tính lại con số). Rồi cập nhật state file: các phát hiện đã chốt, chỉnh sửa cho báo cáo trước, câu hỏi mới cho user.

Chạy một lượt đối kháng (tìm mâu thuẫn giữa các báo cáo, con số không có nguồn, khẳng định chưa ai kiểm tay) khoảng mỗi 3-4 báo cáo và một lần trước bản tổng kết cuối, đưa cho nó báo cáo gốc, không phải kết luận của bạn.

## Giai đoạn 4 — Điều khiển vòng lặp

Sau mỗi vòng, so đồng hồ thật (`date`, không bao giờ ước lượng) với `DEADLINE`. Chưa tới hoặc `none`: về Giai đoạn 1. Đã tới: ngừng giao việc ngay và sang Giai đoạn 5-6.

Một skill không ép được lượt chạy tiếp tục, nên hãy giữ nó chuyển động:
- Gọi tool cho bước kế tiếp ngay trong cùng lượt thay vì viết "tiếp theo tôi sẽ X" rồi kết thúc lượt.
- Kết thúc lượt chỉ ổn khi có agent đang chạy (nó xong sẽ đánh thức bạn) hoặc mọi mục còn lại đều phụ thuộc câu trả lời của user. Ngoài ra thì giao việc ngay.
- Tin nhắn của user giữa chừng được trả lời một hai dòng, rồi vòng lặp tiếp tục ngay trong lượt đó.
- Phủ xong sớm mà còn giờ: không dừng và không độn. Bắt đầu một lượt mới (mục dưới).

### Làm lại nhiều lượt

Khi mọi mục đã xong mà chưa tới deadline, làm lại toàn bộ yêu cầu từ file prompt, hết lượt này tới lượt khác.
- Giao cho agent mới (không bao giờ là agent thừa hưởng cuộc trò chuyện này), đầu vào chỉ có file prompt và chính đối tượng công việc. Dặn họ không đọc memory, state file, báo cáo cũ hay lịch sử, và không tìm lại phiên trước. Nếu CLI vẫn tự chèn memory hay chỉ dẫn project, nói rõ lượt đó không mù hoàn toàn.
- Không đưa danh sách "đã xác nhận" vào brief của các lượt này: mục đích là để họ tự kết luận.
- Bạn tự đối chiếu với các lượt trước: chỉ giữ điều mới hoặc điều mâu thuẫn, và ghi số lượt vào state file.
- Quy tắc cố định vẫn áp dụng. Lượt sau không làm lại thay đổi đã làm, và không mở lại quyết định của user.
- Hai lượt liền không có gì mới: nói trong một dòng rồi đi tiếp bằng góc nhìn các lượt trước chưa dùng. Chỉ dừng sớm khi user bảo.
- Stop guard: `stop-guard.sh` cạnh file này là Stop hook tùy chọn. Khi phiên này đã bật và deadline còn phía trước, nó nhắc một lần mỗi lần dừng, im lặng khi có agent đang chạy, và không bao giờ chặn phiên khác. Cài bằng mục hook ghi trong comment ở đầu script. Tắt bằng `rm -f ~/.claude/vsweep-active-$CLAUDE_CODE_SESSION_ID`.

## Giai đoạn 5 — Kiểm chứng cuối

Trước bản tổng kết khi dừng, kiểm lại mọi thứ đã đụng tới cùng nhau, không phải từng mục riêng lẻ, vì thay đổi tích lũy qua một lượt chạy dài. Với code: full test suite và mọi gate của project (typecheck, lint, build, mọi check ranh giới), chạy đúng theo luật chạy lệnh của dự án và user (hàng đợi, app không được build, trần song song). Test runner chỉ transpile có thể bỏ sót lỗi type mà typecheck thật bắt được, nên test xanh một mình chưa nghĩa là xong. Với loại việc khác, chạy check toàn bộ tương đương. Gate nào không chạy được thì nói trong bản tổng kết.

## Giai đoạn 6 — Dừng và bàn giao

1. Tắt stop guard, rồi so `git status --porcelain` và `git diff --stat` với bản ghi lúc đầu và xác nhận mỗi tệp mới bị đụng truy được về một thay đổi giải thích được.
2. Đưa một bản tổng kết hợp nhất ngay trong cuộc trò chuyện, không tạo file mới trừ khi project yêu cầu, bố cục theo `_vskills-shared/result-format.md` và viết theo `_vskills-shared/plain-writing.md`: cái gì đã chốt và kiểm chứng thế nào, cái gì chưa kiểm chứng, mâu thuẫn tìm thấy, mọi thứ sửa tiện tay, và các quyết định chờ xếp theo mức độ chặn công việc, mỗi cái kèm phương án có tên và đề xuất của bạn.
3. Chỉ thông báo user nếu có gì cần họ quyết khi quay lại, không phải một tin "xong" thường lệ.
