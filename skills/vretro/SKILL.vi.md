---
name: vretro
description: "Rà mọi việc đã làm trong một khoảng thời gian (các phiên chat và ghi nhớ của dự án) bằng script, tìm chỗ bất cứ thứ gì trong vskills làm trượt hoặc bị sửa lại (skill, CLAUDE.md mẫu, script, lint rule, hook, evals, installer), rồi viết báo cáo đề xuất cải thiện chi tiết. Chỉ đề xuất, không tự sửa bộ công cụ."
argument-hint: "--from <7d|YYYY-MM-DD> [--to <ngày>] [--project <tên>]"
user-invocable: true
when_to_use: "Dùng để nhìn lại một khoảng thời gian và cải thiện bộ công cụ từ việc dùng thật: 'retro tuần qua', 'skill của mình hay trượt ở đâu', 'rà lại 7 ngày qua để cải thiện bộ skills, hook, lint', hoặc /vretro --from 7d. Không dùng để review code (vreview) hay tóm tắt một phiên (handoff)."
metadata:
  author: vyvu
  version: "1.1.0"
---
> **CLI khác:** tên công cụ ở đây là của Claude Code. Đọc `AskUserQuestion` là "hỏi thẳng người dùng", `Skill tool` là nạp một skill khác đã cài, `CLAUDE.md` là `AGENTS.md` / `GEMINI.md`, và `$ARGUMENTS` là chữ đứng sau tên skill. `_vskills-shared/` là thư mục anh em của thư mục skill này. Skill đọc file chat của Claude Code (`~/.claude/projects`); trên CLI khác sẽ không thấy phiên nào và nói rõ như vậy.

# vretro

Bằng chứng trước, ý kiến sau. Một script gom mọi sự kiện trong khoảng thời gian kèm id; bạn biến bằng chứng thành đề xuất; lần chạy thứ hai của script kiểm tra không sự kiện nào bị bỏ sót. Kết quả là một báo cáo để người dùng duyệt. Bộ công cụ không bị đổi gì.

```
$ARGUMENTS
```

## Quy tắc

- Thẳng thắn và dám nghĩ lớn: khi bằng chứng ủng hộ, đề xuất đổi hẳn cấu trúc, thay hẳn một skill, thêm skill mới, xóa một skill, hay bất cứ điều gì làm vskills tốt hơn. Đừng thu một ý lớn thành bản vá nhỏ; đặt nó vào mục "Thay đổi lớn" riêng, kèm bằng chứng, chi phí và thứ sẽ vỡ. Lớn không bao giờ là lý do để bỏ qua.
- Phạm vi là mọi thứ trong repo vskills: `skills/`, `claude-md/`, `tools/` (jobq, lint rule, hook), `dev/` (kiểm tra, evals), `install.sh`, README. Mỗi đề xuất nêu một file nằm trong đó. Chỗ cần sửa nằm ngoài (`~/.claude/CLAUDE.md` riêng của người dùng, CLAUDE.md của một dự án, ghi nhớ) thì cho vào danh sách ngắn "Ngoài vskills", không đưa vào bảng đề xuất.
- Chỉ đề xuất. Không sửa skill, luật CLAUDE.md, script, lint rule, hook hay installer, và không commit.
- Quyết định người dùng đã chốt, hoặc luật đã lưu trong ghi nhớ, là cố định: không đề xuất đảo ngược. Nếu bằng chứng đi ngược, ghi vào "Cần bạn quyết" kèm lời gốc của người dùng, bằng chứng mới và đánh đổi.
- Mỗi đề xuất dẫn id sự kiện trong dossier. Không có id thì không có đề xuất. Một lời sửa là gợi ý; cùng một lỗi ở từ hai phiên trở lên mới là quy luật.
- Đọc file định sửa trước khi đề xuất sửa nó, và nêu đúng file, đúng thay đổi.
- Viết báo cáo bằng ngôn ngữ của người dùng, theo `_vskills-shared/plain-writing.md`.

## Các bước

1. **Khoảng thời gian.** Cần `--from` (`7d`, `36h`, hoặc một ngày), luôn tính lùi từ hiện tại; `--to` mặc định là bây giờ. Thiếu `--from` thì hỏi một lần. `--project` thu hẹp về một thư mục dự án; không có thì quét mọi dự án, nên nói rõ đã dùng gì.
2. **Gom.** Chạy `node <thư mục skill này>/scripts/collect.js --from … [--to …] [--project …] --out plans/reports/retro-<from>-<to>`. Script ghi `retro-dossier.json` (mọi sự kiện) và `retro-raw.md` (độ phủ, skill đã dùng, chỗ bị chặn theo khu vực, danh sách bắt buộc xử lý). Đọc khối độ phủ trước: dòng không đọc được, thiếu file ghi nhớ hay không có `sqlite3` đều ghi vào báo cáo như giới hạn, không im lặng. Script đọc chat của Claude Code kể cả file subagent, các câu đã gõ cũ hơn trong `~/.claude/history.jsonl`, và chat của Copilot CLI; Codex, Gemini CLI, OpenCode, Kiro, Command Code hiện "không có dữ liệu" hoặc "có dữ liệu nhưng chưa có bộ đọc", và báo cáo phải nhắc lại để không ai tưởng đã rà. Muốn thêm công cụ, viết một hàm đọc như `readCopilot`.
3. **Đọc bằng chứng.** Với mỗi khu vực trong `retro-raw.md`, mở các sự kiện xung quanh trong dossier theo id và đọc chuyện xảy ra trước và sau, không chỉ dòng bị gắn cờ. Khu vực: skill (lời sửa ngay sau khi skill chạy), luật CLAUDE.md và ghi nhớ (cùng một chỉ dẫn lặp lại qua nhiều phiên, luật bị bỏ qua; chỉ luật dự án nào cũng cần mới vào `claude-md/CLAUDE.md`, luật cá nhân ở lại file riêng của người dùng), hook (chặn nhầm, hoặc báo quá muộn), lint rule (báo trên code vốn đúng, hoặc sót mà người dùng phải bắt), script như `jobq` và `check-*` (hết giờ, chạy lại, chạy tay lại), eval, installer, README, và chính vretro (chỗ nó báo nhiễu, sự kiện nó bỏ sót hoặc đếm sai).
4. **Tách nguyên nhân.** Mỗi cụm quyết định: bộ công cụ sai (sửa), bộ công cụ đúng còn yêu cầu của người dùng đã đổi (không đổi), hay chưa rõ (cần bạn quyết). Kiểm tra file hiện tại trước khi nói nó sai; có thể đã được sửa rồi.
5. **Viết báo cáo** tại `plans/reports/retro-<from>-<to>/retro-report.md`: kết luận và việc người dùng cần làm; mục "Thay đổi lớn" (hoặc một dòng nói bằng chứng không ủng hộ cái nào); độ phủ và giới hạn; một bảng đề xuất xếp theo tác động trên công sức (`Khu vực · File · Vấn đề · Thay đổi · Id bằng chứng · Công sức · Rủi ro`); từng đề xuất chi tiết (trước, sau, vì sao, cách kiểm tra đã hiệu quả); bảng "Không đổi" kèm lý do cho từng id được gỡ; "Cần bạn quyết" kèm phương án và đề xuất; việc làm tay lặp lại nên thành script.
6. **Kiểm.** Chạy `node <thư mục skill>/scripts/collect.js --verify plans/reports/retro-<from>-<to>/retro-report.md`. Nếu FAIL, mỗi id cụm được liệt kê phải thành một đề xuất hoặc một dòng "Không đổi" có lý do, nằm trên dòng có chữ đi kèm id (id đứng một mình không tính); bổ sung rồi chạy lại đến khi PASS. Không xóa id khỏi dossier để cho qua.
7. **Trả lời** bằng đường dẫn báo cáo, ba đề xuất hàng đầu và việc người dùng cần quyết. Gợi ý `vcook` hoặc sửa trực tiếp cho các mục được duyệt; không tự bắt đầu.

## Giới hạn

- File chat chỉ có những gì CLI ghi lại; việc làm ngoài Claude Code không thấy được. Nói rõ khi khoảng thời gian có vẻ ít dữ liệu.
- Mẫu lời sửa trong script chỉ là gợi ý (`sai rồi`, `don't`, `again`), không phải kết luận; đọc ngữ cảnh trước khi tính.
