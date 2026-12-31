# job-queue

🌐 [English](README.md) | Tiếng Việt

Hàng đợi cho lệnh nặng (test, typecheck, build, e2e, xử lý ảnh...): lệnh tiếp theo chạy ngay khi có một nhân CPU rảnh. Chỉ cần bash, không có tiến trình nền, không có server.

| Thành phần | Việc làm |
|---|---|
| `jobq` | Xếp hàng tới khi có nhân rảnh, tạm dừng lệnh mới nhất khi máy kẹt, lưu lịch sử, chỉ giới hạn thời gian khi bạn tự đặt |
| `jobq-guard` | Hook của Claude Code, nhắc Claude đưa lệnh nặng vào hàng đợi, không bao giờ chặn |
| `jobq-stop-guard` | Hook tùy chọn, giữ Claude làm tiếp khi còn job nền đang chạy |
| `template.sh` + `lint-script` | Khuôn chung cho mọi script test/check và bộ kiểm tra khuôn |
| `stepper` | Chạy script nặng theo từng bước, lỗi thì dừng và chạy lại tiếp từ bước lỗi |
| `check-jobq` | Tự kiểm tra cả bộ, ra một dòng `PASS`/`FAIL` (khoảng 1 phút khi máy bận) |

## Cài đặt

```bash
./install.sh   # link thư mục này vào ~/.claude/scripts/job-queue và jobq, stepper, lint-script vào ~/.local/bin
```

- Cần `~/.local/bin` có trong `PATH`.
- Bộ cài cũng thêm hook (cần `jq`):
  - Claude, Codex, Command Code, Factory Droid: `jobq-guard` (PreToolUse) và `jobq-stop-guard` (Stop).
  - OpenCode: `opencode-plugin/`, chạy `jobq-guard` rồi thêm lời nhắc vào kết quả của lệnh (ở đó `run_in_background` được đổi thành `background`).

Muốn gắn hook Claude bằng tay, thêm vào mảng `hooks.PreToolUse` trong `~/.claude/settings.json`:

```json
{ "matcher": "Bash", "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/job-queue/jobq-guard", "timeout": 5 }] }
```

## Dùng nhanh

```bash
jobq run -- pnpm --filter api test        # xếp hàng rồi chạy
jobq run -t 1800 -- pnpm test:e2e         # tuỳ chọn: dừng lệnh sau 30 phút
jobq logs [N]                            # các lệnh gần đây kèm output (1 = mới nhất)
jobq split N -- <file...>                # chia danh sách file thành N lô
jobq profile                             # số nhân, RAM và ngưỡng trễ của máy này
jobq workers [N]                         # số luồng: phần chia đều hoặc số nhân rảnh nếu nhiều hơn, chia cho N lô, bằng 1 khi máy kẹt; truyền vào --maxWorkers=$(jobq workers)
jobq each [-n MAX] -- lệnh... ::: mục...  # nhóm luồng cho script đang chạy dưới `jobq run`: theo `jobq workers`, kiểm mỗi 5 giây
jobq slots                               # số lô nên chạy cùng lúc: bằng số nhân đang bật, bằng 1 khi máy kẹt
jobq map [-n N] [-t GIÂY] -- lệnh... ::: mục...   # chia mục thành lô, đẩy hết vào hàng, chờ, chạy lại lô lỗi một lần
jobq watch [-n GIÂY]                      # màn hình sống trong terminal: thanh CPU/RAM, lệnh đang chạy, đang chờ, bị tạm dừng, lý do chờ, 8 lệnh vừa xong, vẽ lại mỗi 2 giây, bấm ⧉ để chép lệnh, lệnh đang chạy kèm thời gian mà lệnh cùng loại thường mất; bấm f xem đủ lệnh, q để thoát
jobq status                               # lệnh đang chạy, đang chờ, bị tạm dừng, lý do chờ, CPU và RAM trống
jobq stats                                # lệnh nặng nhất (số lần, CPU/RAM lớn nhất, thời gian)
jobq clean                                # dọn bản ghi của tiến trình đã chết, cắt lịch sử còn 2000 dòng
```

Mã thoát: của chính lệnh, trừ `124` (chỉ khi bạn tự đặt giới hạn: quá hạn, đã dừng cả cây tiến trình) và `130` (bị ngắt bằng Ctrl-C).

## Cách hoạt động

```mermaid
flowchart LR
    A[jobq run] --> B{Chờ lâu nhất?}
    B -- chưa --> B
    B -- đúng --> C{Không có lệnh nào chạy, hoặc có nhân rảnh và máy không kẹt?}
    C -- chưa --> B
    C -- rồi --> D[Chạy với nice, giới hạn heap, ghi lịch sử]
    D --> E{Máy kẹt 10 giây và có từ 2 lệnh?}
    E -- có --> F[Tạm dừng lệnh mới nhất tới khi hết kẹt hoặc sau 30 giây]
```

**Cho lệnh vào chạy**

- Lệnh chạy theo thứ tự xếp hàng.
- Khi không có lệnh nào đang chạy, lệnh tiếp theo chạy ngay.
- Còn lại nó chờ tới khi máy không kẹt và có ít nhất một nhân rảnh.
  - Số đo CPU phải mới hơn lần cho vào gần nhất, để một số đo cũ không thả cả loạt lệnh vào.
- RAM, swap và `--cost` không bao giờ bắt lệnh chờ. Giới hạn `-t` chỉ tính từ lúc lệnh bắt đầu chạy.

**Khi lệnh đang chạy**

- Lệnh chạy với `nice`, Node được dùng heap tối đa bằng toàn bộ RAM.
- Phanh duy nhất: máy kẹt (ngủ 0,1 giây mà dậy trễ từ 5 giây) liên tục 10 giây khi có từ 2 lệnh đang chạy. Lúc đó lệnh mới nhất bị tạm dừng.
  - Lệnh chạy tiếp khi hết giật hoặc sau 30 giây. Lần dừng sau cách ít nhất 20 giây.
  - Thiếu RAM hay đẩy RAM ra đĩa không làm lệnh nào bị dừng.
- Lệnh con gọi `jobq` lần nữa thì chạy ngay bên trong lệnh ngoài; `-t` của nó bị bỏ qua và có cảnh báo.
- Khi bạn chạy `jobq` trong terminal, lệnh không nhận được bàn phím: câu hỏi kiểu `y/n` đọc thấy hết đầu vào.

**Số luồng**

- Mỗi lệnh được con số lớn hơn trong hai số sau, từ 1 đến số nhân hệ thống đang bật (macOS tắt các nhân nhanh khi bật Low Power Mode hoặc khi máy nóng; `jobq status` sẽ báo):
  - phần chia đều: số nhân chia cho số lệnh đang chạy, làm tròn lên;
  - số nhân đang rảnh lúc này, để lệnh chủ yếu chờ đĩa hay mạng nhường nhân cho lệnh khác.
- Lệnh chạy một mình được dùng mọi nhân. Khi máy đang kẹt thì chỉ còn 1.
- `JOBQ_WORKERS` được đặt theo số này lúc lệnh bắt đầu. `jobq workers N` chia tiếp cho N lô.

`jobq profile` in ra các con số của máy bạn. Trong container, giới hạn CPU và RAM của cgroup được dùng thay số của máy chủ khi nhỏ hơn.

**Chrome ẩn không dùng loa.** Script Node hoặc Bun chạy qua hàng đợi mà mở Chrome ẩn thì Chrome đó không có đầu ra âm thanh, để dịch vụ âm thanh của máy được nghỉ. Script có nhắc audio hoặc sound trong mã thì vẫn giữ, trình duyệt có cửa sổ và trình chạy test cũng vậy (`quiet-chrome.cjs`).

## Cấu hình

- Không có tệp cấu hình.
- Lệnh đang chạy không bị giới hạn thời gian.
- Với từng lệnh bạn đặt được `-t`, là số giây chạy tối đa (hoặc `JOBQ_TIMEOUT`).
- `--cost` vẫn được nhận nhưng bị bỏ qua, để script cũ không lỗi.
- Các biến `JOBQ_*` khác trong tệp `jobq` chỉ dùng để kiểm thử.

## Lịch sử lệnh và output

- Giữ 50 lệnh gần nhất trong `~/.cache/jobq/runs/`: thông tin (`.meta`) và output (`.log`).
- Bạn vẫn thấy output ngay khi chạy, stdout và stderr gộp chung.
- Mỗi lệnh chỉ giữ 512KB cuối.
- Xem bằng `jobq logs`.
- Lệnh bị `kill -9` được ghi mã thoát 137.

## Hook `jobq-guard`

- **Chỉ nhắc:** lệnh nặng không đi qua `jobq run` thì hook chèn một dòng nhắc cho Claude rồi vẫn cho chạy.
- **Luôn thoát mã 0:** lọt một lệnh thì máy chỉ chậm, còn chặn nhầm thì agent bị kẹt.

- **Lệnh được coi là nặng:**
  - Script trong package: `test`, `check`, `typecheck`, `build`, `lint`, `e2e`, `verify`.
  - Công cụ JS/TS: `tsc`, `vitest`, `jest`, `playwright`, `eslint`, `turbo`, `next build`...
  - Loại khác: `cargo`, `go`, `pytest`, `gradle`, `docker build`, `ffmpeg`, `check-*.sh`...
  - Vẫn nhận ra khi đứng sau `timeout`, `nohup`, `npx`, `pnpm -C dir` hoặc đường dẫn đầy đủ.
  - Danh sách đầy đủ nằm ở hàm `heavy()` của hook.
- **Các lời nhắc khác:** chạy `jobq` ở chế độ nền (`JOBQ_FG=1` để tắt nhắc), mỗi `jobq run` một lệnh nặng, `turbo` cần `--filter`, và đừng coi `jobq status` là lý do ngừng đẩy lệnh. `JOBQ_WHOLE=1` tắt các lời nhắc chia lô.

**Tự chia lô** là việc của `jobq`:

- Áp dụng cho `vitest run`, `jest`, `playwright` (kể cả sau `npx` hoặc `pnpm exec`) khi không chia lô, lọc hay chọn tệp.
- Số lô bằng một nửa số nhân (từ 2 đến 6).
- Không chia khi có `--coverage`, `--reporter`, `--outputFile`, `--list`, `--version` hoặc `--help`.
- Chạy lại cả cục khi output cho thấy chia lô không đánh giá được: số tệp test ít hơn số lô, hoặc coverage được bật trong tệp cấu hình.
- Output gộp theo lô, mã thoát là mã lớn nhất.
- Muốn chạy cả cục thì thêm `JOBQ_WHOLE=1` trước lệnh.

Gỡ hook: xóa mục của nó trong `hooks.PreToolUse`.

## Hook `jobq-stop-guard`

- **Làm gì:** nếu còn job `jobq` của thư mục phiên đang chạy, chặn lần dừng một lần và bảo Claude làm nốt việc không phụ thuộc kết quả.
- **Bao lâu một lần:** tối đa một lần mỗi 10 phút trong một phiên. Lần nhắc nào không dẫn tới việc gì thì lần sau chờ gấp đôi; nhắc mà có việc làm thì quay lại 10 phút.
- **Cách gắn:** thêm vào mảng `hooks.Stop`:

```json
{ "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/job-queue/jobq-stop-guard", "timeout": 10 }] }
```

## Viết script test/check mới

Mọi script mới bắt đầu từ `template.sh` rồi qua `lint-script`:

```bash
cp template.sh check-foo.sh && lint-script check-foo.sh
```

`template.sh` đã có sẵn những thứ một script phải có:

- `#!/usr/bin/env bash`, dòng 2 có `Usage:`, `set -euo pipefail`.
- `--help` và `--scope`.
- `trap` dọn tệp tạm, và dòng cuối `echo "PASS: ..."`.
- `exec jobq run -- bash "$0"`, nên gọi thẳng vẫn vào hàng đợi.

`lint-script` còn chặn:

- Tự chạy song song (`&`, `xargs -P`).
- Quá 2 worker.
- Script dài hơn 120 dòng.

Script nặng (quá 120 dòng, chạy quá 2 phút, hoặc nhiều pha) tách thành thư mục `NN-tên.sh` rồi chạy bằng `stepper`:

```bash
stepper scripts/x/steps                   # chạy lần lượt, mỗi bước qua jobq
stepper <dir> --from 03                   # bắt đầu từ bước 03
stepper <dir> --reset                     # xoá trạng thái, chạy lại từ đầu
```

Bước nào lỗi thì dừng tại đó; sửa xong chạy lại cùng lệnh để tiếp từ bước lỗi, bước đã `PASS` không chạy lại.

## Lỗi hay gặp

- **"cannot write the state folder":** `~/.cache/jobq` chỉ đọc (một số sandbox) hoặc đĩa đầy. Trỏ `JOBQ_DIR` sang thư mục ghi được.
- **Exit `124`:** lệnh chạy quá giới hạn bạn đặt bằng `-t` hoặc `JOBQ_TIMEOUT`.
  - `jobq` in "TIMED OUT" kèm mấy dòng output cuối, để biết lệnh chạy tới đâu.
- **Lệnh con tự sinh nhiều worker:** `jobq` không giới hạn được. Truyền `--concurrency`, `--maxWorkers` hoặc `--workers` bằng `$(jobq workers)`.
- **Số đo CPU/RAM chỉ gần đúng:** lấy từ `ps` mỗi 2 giây, RAM cộng dồn nên có thể thừa với tiến trình dùng chung bộ nhớ, và tiến trình tự tách nhóm (như Chrome) có thể không được tính.
- **Dev server của bạn (api, web) không đi qua `jobq`:** chúng không bao giờ bị tạm dừng và vẫn làm tăng tải máy.
