---
name: vci
description: "Chạy format, typecheck, build và lint (thêm test khi có --test) cho toàn bộ hoặc một phần package của repo JS/TS, sửa lỗi và kiểm lại những gì bản sửa đụng tới."
argument-hint: "[package-names...] [--test] [--changed]"
user-invocable: true
when_to_use: "Dùng khi muốn typecheck, build, lint hoặc test toàn repo hay một nhóm package, ví dụ trước khi commit/PR, hoặc 'sau refactor này mọi thứ còn build được không'. Không dùng để giải thích code, review PR hay viết test."
allowed-tools: Bash(pnpm:*), Bash(npm:*), Bash(yarn:*), Bash(bun:*), Bash(bunx:*), Bash(tsc:*), Bash(turbo:*), Bash(nx:*), Bash(eslint:*), Bash(prettier:*), Bash(biome:*), Bash(git:*), Bash(jobq:*), Bash(timeout:*), Bash(gtimeout:*), Bash(command:*), Bash(mktemp:*), Bash(cat:*), Bash(echo:*), Bash(wait:*)
metadata:
  author: vyvu
  version: "2.1.0"
---
> **CLI khác:** tên công cụ ở đây là của Claude Code. Đọc `AskUserQuestion` là "hỏi thẳng người dùng", `TodoWrite` là danh sách việc của CLI bạn, `Skill tool` là nạp một skill khác đã cài, `subagent` là tính năng giao việc của CLI (hoặc tự làm), `CLAUDE.md` là `AGENTS.md` / `GEMINI.md`, `$ARGUMENTS` là chữ người dùng gõ sau tên skill. `_vskills-shared/` là thư mục nằm cạnh thư mục skill này.

# vci

Kiểm tra repo JS/TS (monorepo hoặc single package) bằng format, typecheck, build và lint, thêm test khi được yêu cầu. Skill này có sửa file: formatter ghi đè file và các check lỗi sẽ được sửa. Phạm vi chỉ là các check, không thêm tính năng, test hay tài liệu không được yêu cầu.

```
$ARGUMENTS
```

## 1. Xác định profile và danh sách package

Chỉ đọc §1 của `../_vskills-shared/repo-profile.md` (và §9 khi có `--changed`): package manager, workspace shape, mẫu lệnh và tên script. File không có thì giả định pnpm + workspace. Nếu §1 báo đây không phải project JS/TS, dừng và nói rõ.

Ghi `git status --porcelain` và `git diff --stat` ngay lúc này, để cuối cùng phân biệt được sửa dở chưa commit của user với sửa của bạn.

Danh sách package, khớp trường hợp đầu tiên:
- Có tên trong `$ARGUMENTS` (sau khi bỏ `--test` và `--changed`): dùng đúng các tên đó.
- `--changed`: lấy `git diff --name-only $(git merge-base <default-branch> HEAD)` cộng `git ls-files --others --exclude-standard` (cả phần đã và chưa commit), map sang package chứa tệp. Đổi config ở gốc hay lockfile thì kiểm toàn workspace. Danh sách rỗng thì báo "không kiểm gói nào", không bao giờ báo đạt.
- Còn lại là toàn workspace: resolve glob trong `pnpm-workspace.yaml` hoặc `workspaces`, đọc `name` từng `package.json`, giữ package có `tsconfig.json` hoặc có script `build`, typecheck, lint hay test. Repo single package thì chỉ có root.

Trước khi chạy gì, đọc luật chạy lệnh của dự án và của user (hàng đợi như `jobq run --`, app không được build, trần song song). Luật đó thắng mọi mẫu bên dưới. Trần mặc định: 3 package cùng lúc.

Nếu có `turbo.json` hoặc `nx.json`, dùng orchestrator cho các check ở bước 3 (`turbo run typecheck build lint --filter=<pkg> --concurrency=3` hoặc `--affected`, `nx run-many -t <targets> --parallel=3`). Nó có cache hit và đúng thứ tự phụ thuộc, và bạn đọc output của nó thay vì log từng package.

## 2. Format trước

Format trước các check để chúng kiểm tra đúng code cuối cùng. Dùng cái đầu tiên áp dụng được: script `format`/`format:fix` ở root, `prettier --write`, `biome check --write`, `eslint --fix`. Khi có tên package hoặc `--changed`, chỉ chạy binary trên các tệp đã đổi của những package đó; format cả repo sẽ viết lại tệp ngoài phạm vi.

## 3. Chạy các check

Mỗi lần một stage: typecheck, rồi build, rồi lint, rồi test.

- Lệnh theo stage: typecheck dùng script `typecheck`, rồi `type-check`, rồi binary `tsc --noEmit`; build dùng script `build` và bỏ qua package không có; lint dùng `lint`, rồi `lint:check`, rồi binary `eslint .`; test (chỉ khi có `--test`) ưu tiên `test:run`/`test:ci` hơn `test` chạy watch. Package không có `tsconfig.json` thì không có typecheck, đó không phải lỗi. Script và binary có mẫu lệnh khác nhau (§1).
- Build trong workspace đi theo thứ tự phụ thuộc: `pnpm --filter <a> --filter <b> --workspace-concurrency=3 run build` hoặc `bun run --filter`. Với npm hay yarn, build các gói được phụ thuộc trước, lần lượt từng cái.
- Stage khác: một dòng cho mỗi package, tối đa 3 dòng mỗi lệnh Bash, mỗi lệnh kết thúc bằng `wait` với timeout của tool là 600000 ms:

```bash
(<command>; echo "exit=$?") > <dir>/<stage>-<safe-name>.log 2>&1 &
wait
```

- `<dir>`: đường dẫn in ra bởi một lần `mktemp -d` cho mỗi lượt chạy, để hai repo hay hai phiên không dùng chung log. `<safe-name>`: tên package với `/` và `@` đổi thành `_`.

Đọc những dòng cuối của từng log. Log không kết thúc bằng `exit=0` là lỗi, kể cả log bị cắt vì quá giờ. Sửa nguyên nhân, rồi chạy lại đúng package và stage đó. Không bao giờ tắt kiểm tra (`@ts-ignore`, `any`, `eslint-disable`, nới config, bỏ qua hay nới lỏng test). Sau 3 vòng sửa cùng một package và stage thì dừng và báo cáo.

## 4. Xác minh và báo cáo

Sau lần sửa cuối, chạy lại các stage liên quan tới tệp đã sửa, cho package đã sửa và các package phụ thuộc vào nó (`pnpm --filter "...<pkg>" run <script>`), để trạng thái cuối được chứng minh chứ không giả định. In một bảng, mỗi package một dòng: typecheck, build, lint, test (đạt, lỗi, hoặc bỏ qua kèm lý do), kèm các tệp formatter đã đổi (so với bản ghi ở bước 1). Stage nào không chạy được (thiếu script, lỗi tooling) thì nói rõ thay vì báo đạt.

In kết quả cuối ra terminal theo `_vskills-shared/result-format.md` và `_vskills-shared/plain-writing.md`.
