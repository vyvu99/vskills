# vskills

[![CI](https://github.com/vyvu99/vskills/actions/workflows/ci.yml/badge.svg)](https://github.com/vyvu99/vskills/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

🌐 [English](README.md) | Tiếng Việt

**Bộ skill đưa một task lập trình đi từ ý tưởng đến pull request: viết specs, lập plan, code, kiểm tra, review, sửa.**
Mỗi skill là một tệp `SKILL.md` thuần. Một lệnh là đủ để liên kết chúng vào mọi CLI lập trình AI trên máy bạn. Không có lớp plugin, không có tệp cấu hình.

## Quy trình

```mermaid
flowchart LR
    start(["Ý tưởng hoặc lỗi"]) --> specs["/vspecs<br/>làm gì"]
    specs --> plan["/vplan<br/>làm thế nào"]
    plan --> cook["/vcook<br/>làm ra"]
    cook --> ci["/vci<br/>format, type, build"]
    ci --> review["/vreview<br/>tìm vấn đề"]
    review -->|có vấn đề| fix["/vreview --fix<br/>sửa"]
    fix --> review
    review -->|sạch| ship(["Giao"])

    classDef step fill:#e8f1ff,stroke:#3b82f6,color:#0b2a5b
    classDef edge fill:#e9f9ee,stroke:#22a559,color:#0b3d1f
    class specs,plan,cook,ci,review,fix step
    class start,ship edge
```

## Cài đặt

```bash
git clone git@github.com:vyvu99/vskills.git && cd vskills
./install.sh
```

Cần `bash` và `git`. Có thêm thì tốt: `jq` (hook), `gh` (skill dùng GitHub), Node.js (lint rule). Muốn cập nhật thì chạy lại sau mỗi lần `git pull`.

Bộ cài tự tìm các CLI AI trên máy và thiết lập cho từng CLI: skill, một tệp quy tắc dùng chung, hook và script của hàng đợi lệnh.

| CLI | Skill | Hook |
|---|:---:|:---:|
| Claude Code, Codex, Command Code, Factory Droid | ✓ | ✓ |
| OpenCode | ✓ | ✓ (plugin) |
| Gemini, Copilot, Kiro, Qwen, Goose, Cline | ✓ | chưa có |
| Cursor, Windsurf, Warp, Roo, Amp, Kilo, Crush, Zed, Devin, Pi, Junie | ✓ | chưa có |

Một CLI được tính là có trên máy khi lệnh của nó nằm trong `PATH`. Trình soạn thảo không có lệnh (Cline, Zed, Junie, Cursor) thì xét thư mục cấu hình.

- **An toàn mặc định.** Không xoá gì của bạn. Tệp nằm vướng đường được chuyển sang `<tên>.bak.<giờ>` (thư mục skill do bạn tự liên kết được chuyển vào `skills.bak/`), hook và tệp chỉ dẫn của bạn được giữ nguyên, chạy lại không thêm trùng.
- **Sửa trong repo.** Skill là symlink, nên hãy sửa tệp trong thư mục này, đừng sửa qua `~/.claude/skills/...`.
- **Xem trước.** `--dry-run` cho xem việc sẽ làm mà không đổi gì. Skill chỉ có bản tiếng Anh.

> [!NOTE]
> Skill được viết cho Claude Code, và các bài kiểm tra hành vi chỉ chạy ở đó. Với CLI khác, tệp được liên kết và nạp được, nhưng chưa ai kiểm tra quy trình có chạy giống hệt hay không.

## Các skill

`*` chỉ chạy khi bạn tự gõ.

| Skill | Việc làm | Ví dụ |
|---|---|---|
| `vspecs` | Viết specs tính năng bằng lời thường, cùng bạn chốt các ca biên | `/vspecs Feature: rebooking` |
| `vplan` | Đối chiếu từng ca trong specs với code, viết plan theo giai đoạn | `/vplan plans/specs/rebooking.md` |
| `vcook`* | Tạo nhánh, viết test trước, code, review, mở PR từ plan hoặc một task | `/vcook plans/rebooking` |
| `vci` | Format, typecheck, build, lint (và test) cả repo JS/TS, tự sửa chỗ lỗi | `/vci --changed` |
| `vreview` | Review diff, PR, nhánh hoặc thư mục ra `.code-review/REPORT.md`; `--fix` sửa theo mức ưu tiên | `/vreview #482` |
| `vdesign` | Thiết kế lại trang hoặc thành phần: nghiên cứu, rà soát, sửa, kiểm tra ở 3 cỡ màn hình | `/vdesign /clients/[id]` |
| `vsweep` | Chạy không cần ai trông qua một backlog, có hạn chót; việc chưa rõ chờ bạn quyết | `/vsweep --until 06:00` |
| `vguide` | Viết hướng dẫn sử dụng theo từng vai cho một sản phẩm hoặc tính năng | `/vguide Feature: checkout` |
| `vrollback`* | Hoàn tác một migration trên database dev cục bộ, sau khi bạn xác nhận | `/vrollback 0007_add_status` |
| `vretro` | Nhìn lại một khoảng thời gian và đề xuất cải thiện skill, quy tắc, script, hook | `/vretro --from 7d` |

Cờ và ca biên nằm trong `skills/<tên>/SKILL.md`.

## Hàng đợi lệnh (tuỳ chọn)

`jobq` giữ máy mượt khi agent chạy các lệnh nặng:

- Cho chạy nhiều lệnh tới mức RAM cho phép.
- Điều tiết CPU khi lệnh đang chạy: ưu tiên nền, lệnh mới nhất bị tạm dừng khi máy giật.
- Báo agent chia nhỏ lệnh chạy quá lâu.
- Bộ cài thêm hook nhắc để agent dùng nó.

```bash
jobq run -- pnpm --filter api test   # xếp một lệnh vào hàng đợi
jobq watch                           # xem trực tiếp (q để thoát)
```

Chi tiết: [`tools/job-queue/README.vi.md`](tools/job-queue/README.vi.md).

## Nhắc rà liên quan khi commit (bật mặc định)

Trước lần `git commit` đầu tiên của một tập thay đổi, một hook hỏi agent bốn câu về những gì khác mà thay đổi chạm tới: nó đã bỏ hay đổi tên gì, còn nơi nào hiện cùng dữ liệu, đơn vị cùng loại nào chưa được sửa theo, và plan còn gì. Agent trả lời rồi chạy lại đúng lệnh commit đó thì được qua. Thay đổi chỉ là tài liệu hoặc file khoá thì bỏ qua. Hook được đăng ký cho Claude Code, Codex, Command Code và Factory Droid; các CLI khác đọc được skill nhưng không có hook này. Tắt bằng `VSKILLS_RELATED_GUARD=off`.

Chi tiết: [`tools/guards/README.vi.md`](tools/guards/README.vi.md).

## Đóng góp

Báo lỗi và pull request đều được chào đón. Xem [CONTRIBUTING.md](CONTRIBUTING.md) để biết cấu trúc và các bước kiểm tra. Lỗi bảo mật xin báo riêng, theo hướng dẫn trong [SECURITY.md](SECURITY.md).

## Giấy phép

[MIT](LICENSE). Copyright (c) 2026 vyvu.
