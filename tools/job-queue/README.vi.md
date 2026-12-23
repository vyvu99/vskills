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

Cần `~/.local/bin` có trong `PATH`. Bộ cài cũng thêm hook (cần `jq`): `jobq-guard` ở PreToolUse và `jobq-stop-guard` ở Stop cho Claude, Codex, Command Code và Factory Droid, và `opencode-plugin/` cho OpenCode. Plugin chạy cùng `jobq-guard` và thêm lời nhắc vào kết quả của lệnh. Muốn gắn hook Claude bằng tay, thêm vào mảng `hooks.PreToolUse` trong `~/.claude/settings.json`:

```json
{ "matcher": "Bash", "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/job-queue/jobq-guard", "timeout": 5 }] }
```

## Dùng nhanh

```bash
jobq run -- pnpm --filter api test        # xếp hàng rồi chạy
jobq run -t 1800 -- pnpm test:e2e         # tuỳ chọn: dừng lệnh sau 30 phút
jobq run --cost cpu=3,mem=2000 -- <lệnh>  # khai sẵn mức nặng cho lệnh chưa có lịch sử
jobq profile                             # các ngưỡng tự suy từ số nhân, RAM và độ trễ lúc rảnh của máy này
jobq each [-n MAX] -- lệnh... ::: mục...  # nhóm luồng cho script đang chạy dưới `jobq run`: tự chỉnh số luồng mỗi 5 giây theo tải máy, đã tính phần mình dùng
jobq slots                               # máy đang chạy được bao nhiêu lệnh cùng lúc (đang chạy + còn chỗ)
jobq map [-n N] [-t GIÂY] -- lệnh... ::: mục...   # chia mục thành lô, đẩy hết một lượt, chờ, chạy lại lô lỗi một lần
jobq watch [-n GIÂY]                      # màn hình sống trong terminal: thanh CPU/RAM/slot, áp lực RAM và swap, lệnh đang chạy có hàng tiêu đề cột, lý do đang chờ, lệnh bị tạm dừng, 8 lệnh vừa xong; bấm f xem đủ lệnh, q để thoát
jobq status                               # lệnh đang chạy và đang chờ (lệnh chờ giống nhau gộp một dòng), giới hạn đang áp dụng, tải máy
jobq stats                                # lệnh nặng nhất (số lần, CPU/RAM lớn nhất, thời gian) và lý do lệnh đầu hàng phải chờ
jobq clean                                # dọn chỗ của tiến trình đã chết, cắt lịch sử còn 2000 dòng
```

Mã thoát: của chính lệnh, trừ `124` (chỉ khi bạn tự đặt giới hạn: quá hạn, đã dừng cả cây tiến trình), `125` (từ chối vì lần trước lệnh này dùng quá nhiều RAM, xem mục Lỗi hay gặp) và `130` (bị ngắt bằng Ctrl-C).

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

- **Điểm nặng.** Mỗi lệnh có điểm CPU và RAM bằng số đo lớn nhất trong 5 lần chạy gần nhất của cùng lệnh ở cùng thư mục. Chưa có lịch sử thì ước lượng theo cỡ máy (xem bên dưới).
- **Giới hạn tự suy ra.** Không có gì để chỉnh tay: số chỗ và mức đặt chỗ rất rộng (ba lệnh mỗi nhân, RAM tới 150% tổng RAM, vì điểm ước lượng thường cao hơn mức dùng thật); giới hạn thật là các số đo sống bên dưới. Lệnh được chạy khi tổng điểm đang chạy cộng điểm của nó chưa vượt giới hạn; lệnh nặng hơn cả giới hạn vẫn chạy khi hàng trống, để hàng đợi không kẹt.
- **Điều kiện máy.** Mọi thứ tự thích nghi theo máy, không cần cấu hình gì. Khi đã có lệnh chạy, lệnh tiếp theo chỉ chờ khi bộ nhớ có dấu hiệu quá tải thật: máy đang đẩy RAM ra đĩa nhiều (1500 trang trong một lần đo), swap gần đầy hoặc tăng nhanh, hoặc áp lực bộ nhớ macOS ở mức nguy cấp. Không còn ngưỡng cố định cho CPU hay RAM trống: trần CPU bắt đầu ở 100% và hạ 10 điểm (tối thiểu 70%) mỗi lần có lệnh chạy chậm hơn 1,5 lần so với trung bình gần đây của chính nó, rồi hồi 10 điểm mỗi phút êm; mức RAM trống chừa lại (10% RAM, kẹp 1-6GB) chỉ áp dụng khi macOS báo áp lực bộ nhớ ở mức cảnh báo, còn lại lệnh chỉ cần vừa RAM đỉnh của chính nó. Trần còn tự theo phần cứng (macOS, kiểm tra mỗi 30 giây): máy nóng bị hạ xung thì trần giảm theo đúng tỉ lệ tốc độ còn lại, chạy bằng pin thì còn 85% để máy khỏi nóng và hao pin; nơi không có `pmset` thì hệ số là 100%. Chỉ RAM mới chặn lệnh vào: một lệnh được nhận khi toàn bộ RAM đỉnh của nó còn vừa, sau khi trừ phần các lệnh vừa nhận còn sẽ tăng thêm trong 10 giây đầu. CPU không phải cổng, vì lệnh chạy ở mức ưu tiên nền và lệnh bị tạm dừng vẫn giữ RAM; thay vào đó lệnh mới nhất bị tạm dừng (rồi cho chạy tiếp) mỗi khi máy giật hoặc đẩy RAM ra đĩa, còn trần CPU ở trên chỉ quyết định `jobq workers` cấp bao nhiêu luồng. Lệnh chưa có lịch sử được ước lượng theo cỡ máy (một phần tư số nhân, một phần sáu RAM). Một tiến trình đo mỗi 3 giây, mọi lệnh đang chờ đọc kết quả đó.
- **Chạy lách.** Lệnh nhẹ được vào trước nếu lệnh đầu hàng chưa vừa chỗ. Đầu hàng chờ quá 120 giây thì dừng cho lách, để lệnh nặng không bị bỏ đói.
- **Điều tiết theo số đo thật.** Lệnh đã chạy quá 10 giây được tính theo CPU và RAM đo thật (không dùng ước lượng nữa), nên lệnh nhẹ hơn dự đoán thì nhường chỗ cho lệnh khác, lệnh nặng hơn dự đoán thì chặn bớt. Lệnh mới chạy vẫn tính theo ước lượng cho thận trọng.
- **Chờ khởi động.** Sau khi nhận một lệnh, `jobq` đợi 3 giây (`JOBQ_COOLDOWN_SEC`) rồi mới nhận lệnh tiếp, để lệnh kia kịp dùng đủ tài nguyên, tránh nhận một loạt lệnh cùng lúc rồi cùng nghẽn.
- **Phanh theo swap.** Swap tăng từ 256MB (`JOBQ_SWAP_GROWTH_MB`) giữa hai lần đo cách nhau 5 đến 60 giây thì ngừng nhận lệnh mới 30 giây (`JOBQ_SWAP_BRAKE_SEC`).
- **Đầu dò độ trễ và RAM trống thật.** Cứ 3 giây một tiến trình đo xem lệnh ngủ 0,1 giây bị trễ bao lâu ở độ ưu tiên thường, tức là độ giật bạn cảm thấy. Trễ quá ngưỡng (ít nhất 120ms, `JOBQ_MAX_LAT`; máy chậm hoặc máy ảo tự nâng theo độ trễ lúc rảnh) thì không nhận thêm lệnh. RAM trống trên macOS lấy theo con số của hệ điều hành, lệnh tiếp theo cần trống 60% RAM đỉnh của nó (`JOBQ_RAMF_MIN`).
- **Đóng băng khi máy đuối.** Khi áp lực RAM của macOS ở mức nguy cấp, máy đang đẩy RAM ra đĩa, hoặc đầu dò độ trễ báo giật, và có từ 2 lệnh chạy, `jobq` tạm dừng riêng lệnh mới nhất (`SIGSTOP`) để các lệnh cũ xong trước. Nó nhả khi áp lực hạ, hoặc sau 30 giây (`JOBQ_FREEZE_MAX_SEC`) rồi chờ 20 giây (`JOBQ_FREEZE_COOL_SEC`) mới được đóng băng lại, để hạn giờ của test không bị tiêu hao lâu. Tạm dừng chỉ chặn lệnh ăn thêm RAM, không trả lại RAM đã dùng.
- **Linux.** Kiểm tra đẩy RAM ra đĩa, phanh theo swap và việc nới hạn mức khi bạn rời máy đều dựa vào công cụ của macOS, nên trên Linux chúng không chạy. Giới hạn CPU và RAM trống chạy trên cả hai.
- **Môi trường của lệnh con.** `nice 10` và `taskpolicy -b` (macOS), `NODE_OPTIONS` giới hạn heap 3GB, và `JOBQ_WORKERS` (cùng `UV_THREADPOOL_SIZE`) để script con lấy làm số worker mặc định: 90% số nhân chia cho số lệnh đang chạy cùng lúc, nên lệnh chạy một mình dùng gần hết nhân để xong nhanh, còn đông lệnh thì mỗi lệnh ít worker và không chen nhau CPU.
- **Gọi lồng nhau.** Lệnh con gọi `jobq` lần nữa thì chạy thẳng, vì đã giữ chỗ.

## Cấu hình

Không có tệp cấu hình hay lệnh chỉnh số: mọi giới hạn tự suy ra từ số nhân và RAM của máy rồi được siết thêm bằng số đo thật. Lệnh trong hàng chờ bao lâu cũng được, không bao giờ bị bỏ, và lệnh đang chạy không bị giới hạn thời gian. Theo từng lệnh chỉnh được `-t` (giây chạy tối đa; biến môi trường `JOBQ_TIMEOUT` có cùng tác dụng), cùng `--cost cpu=N,mem=MB` để khai trước mức nặng cho lệnh chưa có lịch sử. Các biến `JOBQ_*` còn lại trong đầu tệp `jobq` chỉ là điểm ghi đè cho kiểm thử.

## Lịch sử lệnh và output

Mỗi lệnh chạy qua `jobq run` được lưu vào `~/.cache/jobq/runs/` (50 lệnh gần nhất, cũ hơn bị xoá): thông tin (`.meta`), output thô (`.log`). Output đi qua `tee` nên người gọi vẫn thấy ngay như cũ, nhưng stdout và stderr được gộp chung. Mỗi lệnh chỉ giữ 512KB cuối của output. Xem trong terminal bằng `jobq logs`. Lệnh bị `kill -9` được chốt mã 137 khi `jobq` dọn.

## Hook `jobq-guard`

Chỉ nhắc, không chặn. Khi một lệnh có vẻ nặng mà không đi qua `jobq run`, hook thêm một dòng nhắc vào ngữ cảnh của Claude (`additionalContext`) rồi vẫn để lệnh chạy. Hook luôn thoát mã 0: việc giới hạn tải là của `jobq`, nên lọt một lệnh thì máy chậm, còn chặn nhầm thì agent bị kẹt.

- **Lệnh nặng:** script trong package (`test`, `check`, `typecheck`, `build`, `lint`, `e2e`, `verify`), công cụ JS/TS (`tsc`, `vitest`, `jest`, `playwright`, `eslint`, `turbo`, `next build`...), `cargo`, `go`, `pytest`, `gradle`, `docker build`, `ffmpeg`, `check-*.sh`... Hook nhìn xuyên qua `timeout`, `nohup`, `npx`, `pnpm -C dir` và đường dẫn đầy đủ. Danh sách nằm trong hàm `heavy()` của hook.
- **Các lời nhắc khác:** chạy `jobq` ở chế độ nền (`JOBQ_FG=1` để tắt nhắc), mỗi `jobq run` một lệnh nặng, `turbo` cần `--filter`, và đừng coi `jobq status` là lý do ngừng đẩy lệnh. `JOBQ_WHOLE=1` tắt các lời nhắc chia lô.

**Tự chia lô** là việc của `jobq`: `jobq run -- vitest run` (cũng `jest`, `playwright`, có thể đứng sau `npx`/`pnpm exec`) mà không có cờ chia/lọc/grep và không chọn tệp thì được chia thành `NCPU/2` lô (2-6); output gộp theo lô, mã thoát là mã lớn nhất. Muốn chạy cả cục thì thêm `JOBQ_WHOLE=1` trước lệnh.

Gỡ hook: xóa mục của nó trong `hooks.PreToolUse`.

## Hook `jobq-stop-guard`

Khi Claude sắp dừng mà một job `jobq` chạy trong thư mục phiên vẫn chưa xong, hook chặn lần dừng đó một lần và bảo Claude làm nốt các việc không phụ thuộc kết quả. Mỗi phiên bị chặn tối đa một lần mỗi 10 phút, nên job chạy lâu có thể được nhắc lại, còn job mới bắt đầu trong 10 phút đó thì không được nhắc. Hook không kiểm gì khác. Thêm vào mảng `hooks.Stop`:

```json
{ "hooks": [{ "type": "command", "command": "$HOME/.claude/scripts/job-queue/jobq-stop-guard", "timeout": 10 }] }
```

## Viết script test/check mới

Mọi script mới bắt đầu từ `template.sh` rồi qua `lint-script`:

```bash
cp template.sh check-foo.sh && lint-script check-foo.sh
```

Khuôn bắt buộc: shebang `#!/usr/bin/env bash`, dòng 2 có `Usage:`, `set -euo pipefail`, `--help`, `--scope`, `trap` dọn tệp tạm, dòng cuối `echo "PASS: ..."`, và dòng tự xếp hàng `exec jobq run -- "$0"` nên script vào hàng dù gọi thẳng. `lint-script` còn chặn tự chạy song song (`&`, `xargs -P`), worker/concurrency lớn hơn 2, gọi lệnh nặng không qua `jobq`, và script dài hơn 120 dòng.

Script nặng (quá 120 dòng, chạy quá 2 phút, hoặc nhiều pha) tách thành thư mục `NN-tên.sh` rồi chạy bằng `stepper`:

```bash
stepper scripts/x/steps                   # chạy lần lượt, mỗi bước qua jobq
stepper <dir> --from 03                   # bắt đầu từ bước 03
stepper <dir> --reset                     # xoá trạng thái, chạy lại từ đầu
```

Bước nào lỗi thì dừng tại đó; sửa xong chạy lại cùng lệnh để tiếp từ bước lỗi, bước đã `PASS` không chạy lại.

## Lỗi hay gặp

- **Exit `124`:** lệnh chạy quá giới hạn đặt bằng `-t` hoặc `JOBQ_TIMEOUT`. `jobq` in "TIMED OUT", ghi vào lịch sử, kèm tên lệnh và 20 dòng output cuối để biết lệnh chạy tới đâu.
- **Exit `125`:** `jobq` từ chối chạy vì một trong 3 lần chạy gần nhất của đúng lệnh này có RAM tối đa vượt một phần tư RAM máy. Chia lệnh thành lô nhỏ (`jobq split N -- <file...>` hoặc `--shard=i/N`) rồi chạy từng lô; thật sự cần chạy cả cục thì thêm `JOBQ_WHOLE=1` trước lệnh.
- **Chỉ một lệnh chạy dù giới hạn cao hơn:** thiếu RAM, swap tăng nhanh, áp lực bộ nhớ nguy cấp, hoặc lệnh vừa được nhận còn trong 3 giây chờ khởi động. `jobq status` hiện CPU đang dùng, RAM trống và số lệnh còn nhận thêm được ngay lúc này (tính sống từ RAM trống và độ nặng của lệnh chờ tiếp theo nên đổi theo máy).
- **Lệnh con tự sinh nhiều worker:** `jobq` không giới hạn được, vẫn phải truyền `--concurrency=2`, `--maxWorkers=2`, `--workers=2` cho turbo/vitest/jest/playwright.
- **Số đo CPU/RAM chỉ gần đúng:** lấy từ `ps` mỗi 2 giây, RAM cộng dồn nên có thể thừa với tiến trình dùng chung bộ nhớ, và tiến trình tự tách nhóm (như Chrome) có thể không được tính.
- **Dev server của bạn (api, web) không đi qua `jobq`:** chúng làm tải máy tăng nên lệnh trong hàng có thể chờ lâu hơn.
