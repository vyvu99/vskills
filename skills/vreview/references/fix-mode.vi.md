# Fix mode (`vreview --fix`)

Chỉ đọc khi user đã gõ `--fix`. Sửa đúng nguyên nhân gốc đã báo, không gì khác: không refactor, không thêm test hay docs. Sửa trực tiếp; chỉ dùng skill `fix` (nếu có) khi chưa rõ nguyên nhân.

## Trước khi đụng vào gì

```bash
node "${CLAUDE_SKILL_DIR}/scripts/gather-context.js" check-fix '<report-dir if not .code-review>'
```

Lệnh kiểm tra branch hiện tại đúng là branch đã review, working tree sạch và `HEAD` chứa đúng nội dung đã review. Nếu trượt, nói lý do rồi dừng: không đổi branch, stash, commit hay bỏ việc của user để cho qua. Lần review có thể gồm thay đổi chưa commit; user commit chúng rồi fix mode mới chạy được.

Không có `REPORT.md`: hỏi user cần sửa lỗi nào.

## Thứ tự

Xong và commit từng bước rồi mới sang bước sau. Bước rỗng ghi "skip".

1. **Lỗi lint** (`Source: lint`): đọc `~/.claude/scripts/lint-rules/rules/{rule_id}.sh` (`## FIX`), kiểm tra dòng bị chỉ sai thật, và chỉ sửa dòng mà thay đổi này đã chạm. Nếu cách sửa của rule làm hỏng test, dừng và nói rule có vẻ sai. Một commit.
2. **CRITICAL**, gom lô theo luồng hoặc file chung, mỗi lô một commit.
3. **WARNING**, làm tương tự.
4. **SUGGESTION**: mỗi mục cần user quyết. Liệt kê có đánh số, hỏi một lần cần áp mục nào, chỉ sửa mục đó, một commit. Mục còn lại ghi `REJECTED`.

Verify từng lô trước khi commit: test và typecheck của package bị chạm (qua `jobq run --` nếu có; skill `vci` nếu có cài). Trượt thì sửa hoặc hoàn tác phần bạn vừa sửa và ghi `DEFERRED (reason)`. Không có gì verify được thì nói rõ trong `Status:` của mục.

Lô nào đổi shared schema hoặc API route thì chạy script `sdk:generate`, `api:generate` hoặc `codegen` của dự án, nếu có, trước khi commit.

Sau mỗi commit ghi `Status:` là `FIXED (commit <sha>)`, `REJECTED (reason)` hoặc `DEFERRED (reason)`.

## Dừng lại hỏi

Dùng `AskUserQuestion` trước một fix:

- phụ thuộc quyết định nghiệp vụ chưa rõ, hoặc report bảo cần xác nhận;
- cần database migration, hoặc chạy `UPDATE` hay `DELETE` trên dữ liệu có sẵn;
- đổi package được hai app hoặc service trở lên dùng.

## Kết thúc

1. Chạy lệnh format của dự án nếu có; commit riêng thay đổi của nó là `chore: apply format and generated output after review fixes`.
2. Thêm mỗi mục report một dòng vào `.code-review-history.jsonl`: `{date, rule_or_source, file, status}`. Chỉ commit nếu repo đã track file này. Nguồn bị từ chối nhiều lần là ứng viên để siết hoặc bỏ.
3. Hỏi trước khi xoá `.code-review/`. Không push.
