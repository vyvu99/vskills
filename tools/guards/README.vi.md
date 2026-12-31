# guards

Các hook nhắc agent đúng lúc cần. Bộ cài liên kết thư mục này vào `~/.claude/scripts/guards` và đăng ký từng hook một lần, nằm cạnh hook của bạn.

| Script | Sự kiện | Việc làm |
|---|---|---|
| `related-guard` | PreToolUse, công cụ shell | Trước lần `git commit` đầu tiên của một tập thay đổi, từ chối một lần và hỏi bốn câu về những gì khác mà thay đổi chạm tới. Chạy lại đúng lệnh commit đó thì được qua một lần. Nếu CLI chạy hook hai lần cho cùng một lệnh (hai file cấu hình cùng đăng ký), bản thứ hai cũng qua. |
| `check-related-guard` | (kiểm tra) | Chạy hook trên các repo tạm và in một dòng PASS/FAIL. |
| `solution-hint` | UserPromptSubmit, chỉ Claude Code | Trỏ agent tới chuẩn chọn giải pháp, và trong phiên dài thì nhắc đổi cách làm thay vì vá mãi một lỗi. |
| `check-solution-hint` | (kiểm tra) | Kiểm hook nhắc này. |
| `read-range` | PreToolUse, `Read`, chỉ Claude Code | Để plugin cắt kết quả dài không cắt lần đọc trọn một file ngắn. |
| `check-read-range` | (kiểm tra) | Kiểm hook đọc file. |

## Bốn câu hỏi

1. Đã bỏ, chuyển hay đổi tên gì mà nơi khác còn dùng? Hook liệt kê các file bị xoá hoặc đổi tên.
2. Còn nơi nào khác đọc hoặc hiện cùng dữ liệu hay quy tắc này (thống kê, xuất file, tài liệu, dữ liệu mẫu)?
3. Đơn vị cùng loại nào (trang, form, vai trò) chưa được sửa theo? Hook đếm số file cùng loại nằm cạnh file đã đổi.
4. So với plan hoặc specs, còn gì chưa làm?

## Cài đặt

- `VSKILLS_RELATED_GUARD=off` tắt hook.
- Việc "đã nhắc" được nhớ theo từng tập thay đổi trong `${XDG_STATE_HOME:-~/.local/state}/vskills/related-guard` và dọn sau một ngày. `VSKILLS_STATE_DIR` đổi thư mục cha của chỗ lưu. `VSKILLS_RELATED_GUARD_GAP` (mili giây, mặc định 1000) là khoảng cách tối đa giữa hai lần chạy để coi là cùng một lệnh.

## Giới hạn

- Bỏ qua thay đổi chỉ gồm `.md`, `.txt` hoặc file khoá.
- Hook chỉ đọc chữ của lệnh, nên commit đi qua một script bọc sẽ không bị thấy.
- Lời nhắc không bắt được agent kiểm kỹ. Nó chỉ làm cho việc bỏ qua bước kiểm trở thành một lựa chọn nhìn thấy được.

## solution-hint

- **Chuẩn chọn giải pháp:** một dòng trỏ tới `_vskills-shared/solution-bar.md`, kèm câu đầu tiên của phiên và nhắc lại sau khi phiên bị nén.
- **Đổi cách làm:** một dòng ở câu thứ 8, 16, 32...: nếu bạn đã báo cùng một lỗi ba lần thì agent nên thay thiết kế gây ra nó, không vá thêm.
- **Mọi ngôn ngữ:** hook chỉ đếm số câu, không đọc nội dung. Agent tự xét dòng nhắc có đúng trường hợp không.
- **Giới hạn:** chỉ nhắc, không kiểm được câu trả lời.
- **Tắt:** `VSKILLS_SOLUTION_HINT=off`.

## read-range

- **Khi nào:** agent đọc trọn một file chữ không quá 60 KB.
- **Làm gì:** thêm khoảng dòng bao trọn file, để loại plugin này không cắt.
- **Bộ cài tự thêm** chỉ khi plugin `context-mode` đang bật. Dùng plugin cắt kết quả khác thì tự thêm vào `hooks.PreToolUse`:

```json
{ "matcher": "Read", "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/guards/read-range", "timeout": 10 }] }
```

- **Giới hạn:** không đụng tới quyền; lần đọc đã có khoảng dòng thì giữ nguyên.
- **Tắt:** `VSKILLS_READ_RANGE=off`.
