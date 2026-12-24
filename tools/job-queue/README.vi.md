# job-queue

🌐 [English](README.md) | Tiếng Việt

Hàng đợi cho các lệnh nặng (test, typecheck, build, e2e, xử lý ảnh...) để máy không bị quá tải khi Claude chạy nhiều việc cùng lúc. Chỉ cần bash, không có tiến trình nền, không có server.

| Thành phần | Việc làm |
|---|---|
| `jobq` | Xếp hàng, chỉ cổng RAM mới chặn lệnh vào, điều tiết CPU khi lệnh đang chạy, đo mức nặng, chỉ giới hạn thời gian khi bạn tự đặt |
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
jobq run --cost cpu=3,mem=2000 -- <lệnh>  # khai sẵn mức nặng cho lệnh chưa có lịch sử
jobq logs [N]                            # các lệnh gần đây kèm output (1 = mới nhất)
jobq split N -- <file...>                # chia danh sách file thành N lô
jobq profile                             # các ngưỡng tự suy từ số nhân, RAM và độ trễ lúc rảnh của máy này
jobq workers [N]                         # số luồng một lệnh được dùng lúc này (chia cho N lô); truyền vào --maxWorkers=$(jobq workers)
jobq each [-n MAX] -- lệnh... ::: mục...  # nhóm luồng cho script đang chạy dưới `jobq run`: tự chỉnh số luồng mỗi 5 giây theo tải máy, đã tính phần mình dùng
jobq slots                               # máy đang chạy được bao nhiêu lệnh cùng lúc (đang chạy + còn chỗ)
jobq map [-n N] [-t GIÂY] -- lệnh... ::: mục...   # chia mục thành lô, đẩy hết một lượt, chờ, chạy lại lô lỗi một lần
jobq watch [-n GIÂY]                      # màn hình sống trong terminal: thanh CPU/RAM/slot, áp lực RAM và swap, lệnh đang chạy có hàng tiêu đề cột, lý do đang chờ, lệnh bị tạm dừng, 8 lệnh vừa xong; bấm f xem đủ lệnh, q để thoát
jobq status                               # lệnh đang chạy và đang chờ (lệnh chờ giống nhau gộp một dòng), giới hạn đang áp dụng, tải máy
jobq stats                                # lệnh nặng nhất (số lần, CPU/RAM lớn nhất, thời gian) và lý do lệnh đầu hàng phải chờ
jobq clean                                # dọn chỗ của tiến trình đã chết, cắt lịch sử còn 2000 dòng
```

Mã thoát: của chính lệnh, trừ `124` (chỉ khi bạn tự đặt giới hạn: quá hạn, đã dừng cả cây tiến trình) và `130` (bị ngắt bằng Ctrl-C).

## Cách hoạt động

```mermaid
flowchart LR
    A[Lệnh vào hàng] --> B{Đến lượt?}
    B -- chưa --> C{Lệnh nhẹ, đầu hàng chưa vừa chỗ?}
    C -- có, đầu hàng chờ dưới 120 giây --> D
    C -- không --> B
    B -- đến lượt --> D{Còn chỗ theo số đo thật và máy còn rảnh?}
    D -- chưa --> B
    D -- vừa --> E[Chạy với nice, taskpolicy, giới hạn heap]
    E --> F[Đo CPU/RAM mỗi 2 giây, ghi lịch sử]
```

**Ước lượng một lệnh**

- Mức nặng là CPU và RAM cao nhất trong 5 lần chạy gần nhất của lệnh đó ở cùng thư mục.
- Chưa có lịch sử thì lấy một phần tư số nhân và một phần sáu RAM.
- Chạy quá 10 giây thì dùng số đo thật thay cho ước lượng.

**Cho lệnh vào chạy**

- Khi không có lệnh nào đang chạy, lệnh tiếp theo luôn được chạy.
- Còn lại chỉ bộ nhớ mới bắt lệnh phải chờ:
  - Phải trống 60% RAM đỉnh của lệnh (100% ngay sau một lần tạm dừng, rồi mỗi phút êm giảm 10 điểm).
  - Swap chưa gần đầy (một phần ba RAM) và không tăng nhanh.
  - Máy không đẩy RAM ra đĩa nhiều, và macOS không báo bộ nhớ nguy cấp.
- Mức đặt chỗ rất rộng: 3 lệnh mỗi nhân, RAM tới 150% của máy.
- Sau khi một lệnh vào, lệnh sau chờ 3 giây (1 giây khi CPU gần như rảnh).
- Lệnh nhẹ được chen lên trước, cho tới khi lệnh đầu hàng đã chờ 120 giây.

**Khi lệnh đang chạy**

- Lệnh chạy ở mức ưu tiên thấp, Node bị giới hạn bộ nhớ bằng một phần tư RAM (512MB đến 3GB).
- Khi máy đẩy RAM ra đĩa, bộ nhớ nguy cấp, hoặc giật từ 5 giây trở lên, lệnh mới nhất bị tạm dừng.
  - Chỉ khi có từ 2 lệnh đang chạy.
  - Máy êm lại hoặc sau 30 giây thì lệnh chạy tiếp.
  - Tạm dừng giữ cho RAM không tăng thêm, nhưng không trả lại RAM đã dùng.
- Lệnh con gọi `jobq` lần nữa thì chạy ngay, dùng luôn chỗ đang giữ; `-t` của nó bị bỏ qua và có cảnh báo.
- Khi bạn chạy `jobq` trong terminal, lệnh không nhận được bàn phím: câu hỏi kiểu `y/n` đọc thấy hết đầu vào.

**Số luồng**

- `JOBQ_WORKERS` bằng 90% số nhân chia cho số lệnh đang chạy.
- Số này giảm khi máy nóng, khi chạy pin (còn 85%), hoặc khi lệnh chạy chậm bất thường (thấp nhất 70%).

`jobq profile` in ra các con số của máy bạn. Trên Linux không có phanh theo swap. Trong container, giới hạn CPU và RAM của cgroup được dùng thay số của máy chủ khi nhỏ hơn.

## Cấu hình

- Không có tệp cấu hình: mọi giới hạn suy ra từ số nhân và RAM, rồi chỉnh theo số đo thật.
- Lệnh trong hàng chờ bao lâu cũng được, không bao giờ bị bỏ.
- Lệnh đang chạy không bị giới hạn thời gian.
- Với từng lệnh bạn đặt được:
  - `-t` là số giây chạy tối đa (hoặc `JOBQ_TIMEOUT`).
  - `--cost cpu=N,mem=MB` là mức nặng cho lệnh chưa có lịch sử.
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
- **Bao lâu một lần:** tối đa một lần mỗi 10 phút trong một phiên.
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
- **"so it runs alone":** một lần chạy gần đây của đúng lệnh này dùng quá một phần tư RAM máy, nên nó chạy một mình.
  - Chia lô (`jobq split N -- <file...>` hoặc `--shard=i/N`) thì lệnh khác chạy song song được.
  - Thêm `JOBQ_WHOLE=1` trước lệnh để tính trọng số bình thường.
- **Chỉ một lệnh chạy:** thiếu RAM, swap đang tăng, hoặc lệnh vừa vào còn đang khởi động.
  - `jobq status` cho biết RAM trống và còn nhận thêm được mấy lệnh.
- **Lệnh con tự sinh nhiều worker:** `jobq` không giới hạn được. Truyền `--concurrency`, `--maxWorkers` hoặc `--workers` bằng `$(jobq workers)`.
- **Số đo CPU/RAM chỉ gần đúng:** lấy từ `ps` mỗi 2 giây, RAM cộng dồn nên có thể thừa với tiến trình dùng chung bộ nhớ, và tiến trình tự tách nhóm (như Chrome) có thể không được tính.
- **Dev server của bạn (api, web) không đi qua `jobq`:** chúng làm tải máy tăng nên lệnh trong hàng có thể chờ lâu hơn.
