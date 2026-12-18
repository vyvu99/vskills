# vskills

[![CI](https://github.com/vyvu99/vskills/actions/workflows/ci.yml/badge.svg)](https://github.com/vyvu99/vskills/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)

🌐 [English](README.md) | Tiếng Việt

Bộ skill cho toàn bộ vòng đời một task lập trình: specs, plan, code, review, sửa. Mỗi skill là một tệp `SKILL.md` thuần, được symlink vào thư mục skill của mọi CLI lập trình AI tìm thấy trên máy bạn. Không có lớp plugin, không có tệp cấu hình.

```mermaid
flowchart LR
    idea(["idea / bug"]) --> specs["/vspecs"] --> plan["/vplan"] --> cook["/vcook"] --> review["/vreview"] --> fix["/vreview --fix"] --> ship(["ship"])
    fix -. more issues .-> review
```

## Cài đặt

Cần một CLI đọc được skill `SKILL.md` (Claude Code, Codex, Gemini CLI…), `git` và `bash`. Tùy chọn: `gh` (skill GitHub), Node.js (lint rule, `check-skills`), `jq` (eval, các hook của `jobq`).

```bash
git clone git@github.com:vyvu99/vskills.git && cd vskills
./install.sh
```

> [!NOTE]
> Skill được viết cho Claude Code, và eval hành vi chỉ chạy ở đó. Với CLI khác, bộ cài đã đặt symlink và mỗi skill có ghi chú đổi tên công cụ, nhưng chưa ai kiểm chứng các quy trình chạy giống nhau.

Bộ cài có hai tuỳ chọn: `--dry-run` (in ra việc sẽ làm, không đổi gì) và `--lang=vi` (cài bản tiếng Việt của mọi skill; mặc định là `en`). Nó tự tìm từng CLI (lệnh nằm trong `PATH`; với trình soạn thảo và tiện ích không có lệnh như Cline, Zed, Junie, Cursor thì xét thư mục cấu hình; Claude Code luôn được tính). Thư mục còn sót của một CLI đã gỡ không được tính rồi với mỗi CLI tìm thấy:

| Bước | Việc làm |
|---|---|
| Skill | Symlink mọi skill vào thư mục skill của CLI. Claude, Gemini, Copilot, OpenCode, Kiro, Command Code, Cline và Junie có thư mục riêng; Codex, Qwen, Amp, Kilo, Crush, Zed, Goose, Factory Droid, Cursor, Windsurf, Warp, Devin CLI, Pi và Roo đọc thư mục chung `~/.agents/skills` |
| Script | Liên kết lint rule và hàng đợi lệnh `jobq` vào `~/.claude/scripts`, và `jobq`, `stepper`, `lint-script` vào `~/.local/bin` |
| Tệp chỉ dẫn | Liên kết tệp chỉ dẫn của CLI (`AGENTS.md`, `GEMINI.md`…) tới `~/.claude/CLAUDE.md` của bạn, sửa một nơi là mọi CLI thấy. Tệp CLI đã có thì giữ nguyên; chưa có `CLAUDE.md` thì tạo từ quy tắc khởi tạo của repo |
| Hook | Có `jq` thì thêm hook `jobq-guard` (PreToolUse) và `jobq-stop-guard` (Stop) cho Claude, Codex, Command Code và Factory Droid, và plugin nhắc nhở cho OpenCode. Tên công cụ chạy lệnh mỗi CLI một khác nên mỗi CLI có matcher riêng. Tệp hook cũ được sao lưu, hook của bạn được giữ, chạy lại không thêm trùng. Hook chặn dừng của `vsweep` chỉ thêm cho Claude, vì chỉ Claude bật được nó |

CLI khác chỉ có skill, không có hook: Gemini, Copilot, Qwen, Cursor, Kiro, Goose và Cline dùng tên sự kiện khác hoặc chưa có định dạng cấp người dùng được xác minh. Không có `--lang` thì ngôn ngữ máy bắt đầu bằng `vi` sẽ cài bản tiếng Việt, còn lại là tiếng Anh.

Skill là symlink nên sửa trong repo là sửa skill đã cài. Hãy sửa tệp trong thư mục repo, không sửa qua `~/.claude/skills/...`: một số công cụ từ chối ghi qua symlink. Tệp, thư mục hoặc symlink của riêng bạn ở đích được đổi tên thành `<path>.bak.<timestamp>`, không bao giờ bị xóa. Chạy lại sẽ gỡ các skill đã bị xóa khỏi repo.

## Skills

`*` chỉ chạy khi gọi tay.

| Skill | Chức năng | Ví dụ |
|---|---|---|
| `vspecs` | Viết specs bằng ngôn ngữ thường, cùng bạn chốt các trường hợp biên | `/vspecs Feature: rebooking` |
| `vplan` | Đối chiếu từng case với code (PASS/FAIL/MISSING), viết plan theo pha | `/vplan plans/specs/rebooking.md` |
| `vcook`* | Tạo branch, viết test trước, code, review, mở PR từ plan hoặc task | `/vcook plans/rebooking` |
| `vreview` | Review diff, PR, branch hoặc thư mục ra `.code-review/REPORT.md`; `--fix` sửa theo mức ưu tiên | `/vreview #482` |
| `vtickets`* | Tạo hoặc đồng bộ epic và sub-issue GitHub từ plan | `/vtickets plans/rebooking` |
| `vci` | Format, typecheck, build, lint (thêm test với `--test`) trên repo JS/TS, tự sửa lỗi | `/vci --changed` |
| `vdesign` | Thiết kế lại trang hoặc component: nghiên cứu, audit, sửa, kiểm ở 375/768/1280px | `/vdesign /clients/[id]` |
| `vsweep` | Rà backlog không cần canh đến hạn chót; mục chưa rõ thành quyết định chờ xử lý | `/vsweep --until 06:00` |
| `vretro` | Rà chat và ghi nhớ trong một khoảng thời gian, viết báo cáo đề xuất cải thiện mọi thứ trong vskills: skill, CLAUDE.md, script, lint, hook | `/vretro --from 7d` |
| `vrollback`* | Rollback một migration trên database dev cục bộ, có xác nhận | `/vrollback 0007_add_status` |
| `vguide` | Viết hướng dẫn sử dụng theo vai trò cho sản phẩm hoặc tính năng | `/vguide Feature: checkout` |

Cờ và trường hợp biên nằm trong `skills/<name>/SKILL.md`.

## Hàng đợi lệnh (tùy chọn)

`jobq` giữ cho máy luôn mượt khi Claude chạy lệnh nặng: chỉ chạy vài lệnh cùng lúc, giới hạn tự suy ra từ CPU và RAM, và báo các lệnh quá giới hạn thời gian để chia nhỏ.

```bash
./install.sh                        # cũng liên kết jobq, stepper, lint-script vào ~/.local/bin
jobq run -- pnpm --filter api test # đưa một lệnh vào hàng đợi
jobq watch                         # màn hình sống ngay trong terminal (bấm q để thoát)
```

Bộ cài cũng thêm hook `jobq-guard` (chỉ nhắc, không chặn) cho các CLI hỗ trợ hook, để agent được nhắc dùng hàng đợi (cần `jq`). Chi tiết: [`scripts/job-queue/README.vi.md`](scripts/job-queue/README.vi.md).

## Đóng góp

Hoan nghênh báo lỗi và pull request. Xem [CONTRIBUTING.md](CONTRIBUTING.md) (tiếng Anh) để biết cấu trúc repo và các bước kiểm tra. Lỗi bảo mật báo riêng theo [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE). Copyright (c) 2026 vyvu.
