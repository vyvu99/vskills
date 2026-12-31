# vskills

[![CI](https://github.com/vyvu99/vskills/actions/workflows/ci.yml/badge.svg)](https://github.com/vyvu99/vskills/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

🌐 [English](README.md) | Tiếng Việt

**Bộ skill đưa một task lập trình đi từ ý tưởng đến pull request: viết specs, lập plan, code, kiểm tra, review, sửa.**
Mỗi skill là một tệp `SKILL.md` thuần, viết bằng tiếng Anh. Một lệnh là đủ để liên kết chúng vào mọi CLI lập trình AI trên máy bạn. Không có lớp plugin, không có tệp cấu hình.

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
git clone https://github.com/vyvu99/vskills.git && cd vskills
./install.sh
```

Bộ cài tự tìm các CLI AI trên máy và thiết lập giúp bạn. File bạn đang có được giữ lại hoặc sao lưu.

- **Cần có:** `bash` và `git`; Node.js cho `vreview`, `vretro`, `vguide` và `vrollback`.
- **Có thêm thì tốt:** `jq` (hook), `gh` (skill dùng GitHub), Node.js (lint rule).
- **Xem trước:** `./install.sh --dry-run` cho biết sẽ thay đổi gì.
- **Cập nhật:** `git pull` rồi chạy lại `./install.sh`.

| Dùng được với | Skill | Hook |
|---|:---:|:---:|
| Claude Code, Codex, Command Code, Factory Droid, OpenCode | ✓ | ✓ |
| Gemini, Copilot, Kiro, Qwen, Goose, Cline, Cursor, Windsurf, Warp, Roo, Amp, Kilo, Crush, Zed, Devin, Pi, Junie | ✓ | |

Bộ skill được viết và kiểm thử trên Claude Code. Hook cho OpenCode cần OpenCode 2 trở lên.

Bộ cài đọc `CLAUDE_CONFIG_DIR`, `CODEX_HOME` và, riêng cho OpenCode, `XDG_CONFIG_HOME`; các CLI khác được cài vào thư mục mặc định. Công cụ luôn nằm ở `~/.claude/scripts`.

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

`jobq` chạy các lệnh nặng mà agent bật lên:

- Xếp hàng: lệnh tiếp theo chạy ngay khi có một nhân CPU rảnh.
- Chia số nhân CPU cho các lệnh đang chạy, và chỉ tạm dừng lệnh mới nhất khi máy đơ liên tục.
- Báo agent chia nhỏ lệnh chạy quá lâu.
- Bộ cài thêm hook nhắc để agent dùng nó.

```bash
jobq run -- pnpm --filter api test   # chạy một lệnh
jobq watch                           # xem trực tiếp (q để thoát)
```

Chi tiết: [`tools/job-queue/README.vi.md`](tools/job-queue/README.vi.md).

## Nhắc rà liên quan khi commit (bật mặc định)

Trước lần `git commit` đầu tiên của một tập thay đổi, một hook bắt agent rà xem thay đổi còn chạm tới đâu:

- Đã bỏ hay đổi tên gì mà nơi khác còn dùng.
- Còn nơi nào hiện cùng dữ liệu.
- Phần nào cùng loại chưa được sửa theo.
- Kế hoạch còn việc gì chưa làm.

Agent trả lời, chạy lại đúng lệnh commit đó thì được qua.

- **Bỏ qua:** thay đổi chỉ gồm tài liệu hoặc file khoá.
- **Chạy trên:** Claude Code, Codex, Command Code, Factory Droid.
- **Tắt:** `VSKILLS_RELATED_GUARD=off`.

Chi tiết: [`tools/guards/README.vi.md`](tools/guards/README.vi.md).

## Các hook

Khi máy có `jq`, bộ cài thêm các hook sau:

| Hook | Việc làm | Thêm vào | Tắt |
|---|---|---|---|
| `jobq-guard` | Nhắc agent xếp lệnh nặng vào hàng đợi | Mọi CLI có hook | Xoá mục của nó |
| `related-guard` | [Nhắc rà khi commit](#nhắc-rà-liên-quan-khi-commit-bật-mặc-định) | Trừ OpenCode | `VSKILLS_RELATED_GUARD=off` |
| `jobq-stop-guard` | Giữ phiên chạy tiếp khi còn job trong hàng đợi | Trừ OpenCode | Xoá mục của nó |
| `solution-hint` | Nhắc agent cân nhắc cách làm, và đổi cách khi một lỗi cứ quay lại | Claude Code | `VSKILLS_SOLUTION_HINT=off` |
| `read-range` | Để `context-mode` không cắt lần đọc file ngắn | Claude Code có plugin đó | `VSKILLS_READ_RANGE=off` |
| `vsweep/stop-guard.sh` | Không cho phiên `vsweep` đang chạy dừng sớm | Claude Code | `rm ~/.claude/vsweep-active-*` |

Các mục nằm trong `~/.claude/settings.json`, `~/.codex/hooks.json`, `~/.commandcode/settings.json`, `~/.factory/hooks.json` và, với OpenCode, khoá `plugins` trong `~/.config/opencode/opencode.json`. Mục đã xoá sẽ được thêm lại khi bạn chạy bộ cài lần sau.

## Gỡ cài đặt

1. Xoá các mục ở trên khỏi những file đó.
2. Đứng trong thư mục repo, xoá các link:

```bash
find ~/.claude ~/.agents ~/.gemini ~/.copilot ~/.config/opencode ~/.kiro ~/.commandcode ~/.cline ~/.junie \
  -maxdepth 6 -type l -lname "$PWD/*" -delete 2>/dev/null
rm -f ~/.local/bin/jobq ~/.local/bin/stepper ~/.local/bin/lint-script
```

3. Khôi phục các file `*.bak.*` bạn muốn lấy lại, rồi xoá thư mục repo.

## Đóng góp

Báo lỗi và pull request đều được chào đón. Xem [CONTRIBUTING.md](CONTRIBUTING.md) để biết cấu trúc và các bước kiểm tra. Lỗi bảo mật xin báo riêng, theo hướng dẫn trong [SECURITY.md](SECURITY.md).

## Giấy phép

[MIT](LICENSE). Copyright (c) 2026 vyvu.
