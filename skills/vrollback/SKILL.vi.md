---
name: vrollback
description: "Rollback đúng một migration trên database local/dev và xóa dòng tracking của nó, để database trông như migration chưa từng chạy. Tự nhận diện framework (Drizzle, Prisma, Knex, TypeORM, raw SQL), database (Postgres, MySQL, SQLite) và Docker container, và từ chối mọi target không phải local. Chạy tường minh bằng /vrollback <migration>."
argument-hint: "<migration-name-or-version>"
user-invocable: true
disable-model-invocation: true
when_to_use: "Dùng khi user muốn hoàn tác một migration trên database dev local và xóa bản ghi lịch sử migration của nó. Không bao giờ dùng cho staging hay production."
metadata:
  author: vyvu
  version: "2.1.0"
---
> **CLI khác:** tên công cụ ở đây là của Claude Code. Đọc `AskUserQuestion` là "hỏi thẳng người dùng", `TodoWrite` là danh sách việc của CLI bạn, `Skill tool` là nạp một skill khác đã cài, `subagent` là tính năng giao việc của CLI (hoặc tự làm), `CLAUDE.md` là `AGENTS.md` / `GEMINI.md`, `$ARGUMENTS` là chữ người dùng gõ sau tên skill. `_vskills-shared/` là thư mục nằm cạnh thư mục skill này.

# vrollback

Gỡ một migration khỏi database local, cả schema lẫn dòng tracking. Skill này phá hủy dữ liệu nên chỉ chạy trên database local/dev, chỉ sau khi user xác nhận (Bước 3), và chỉ cho đúng migration được yêu cầu. Dữ liệu chỉ bị đụng ở đường A, do user chọn khi biết rõ nó xóa sạch database. Rule và hook của user thắng skill này: lệnh bị chặn thì cho user xem và chỉ chạy khi họ đồng ý.

```
$ARGUMENTS
```

Nếu `$ARGUMENTS` rỗng, hỏi tên hoặc version của migration.

## Bước 1 — Nhận diện môi trường

1. Framework: xem `package.json` có `drizzle-orm`/`drizzle-kit`, `@prisma/client`/`prisma`, `knex`, `typeorm`, hoặc script tự viết dưới `scripts/migrate*`. Tìm config: `drizzle.config.ts`, `prisma/schema.prisma` và `prisma.config.ts`, `knexfile.*`, `ormconfig.json`/`data-source.ts`.
2. Database đích: không bao giờ đọc `.env` vào hội thoại. Chạy một lệnh nạp nó đúng như lệnh migration nạp và chỉ in host, port, tên database, ví dụ `node --env-file=.env -e 'const u=new URL(process.env.DATABASE_URL);console.log(u.hostname,u.port,u.pathname)'`. Host phải là `localhost`, `127.0.0.1` hoặc container local; khác đi, hoặc không đọc được giá trị: dừng và cảnh báo user. Port local do `ssh`, cloud SQL proxy hay `kubectl` giữ (`lsof -nP -iTCP:<port> -sTCP:LISTEN`) là đường hầm: dừng. Lệnh từ chối này là tuyệt đối vì rollback trên database dùng chung thì skill này không khôi phục được.
3. Docker: `docker ps` tìm container khớp loại database. Nhiều kết quả: hỏi chọn cái nào. Không có: database chạy native hoặc là file SQLite, chạy lệnh trực tiếp, không dùng `docker exec`.

## Bước 2 — Tìm migration và xác nhận đã được apply

1. Tìm file migration trong thư mục migrations của project.
2. Query bảng tracking qua `docker exec <container> psql -U <user> -d <db> -c "..."` (hoặc `mysql -e`, `sqlite3 <file>`): Drizzle `drizzle.__drizzle_migrations` (schema `drizzle`, không phải `public`), Prisma `_prisma_migrations`, Knex `knex_migrations`, TypeORM `migrations`, tool raw SQL thường là `schema_migrations`.
3. Không có trong bảng tracking: báo user là không có gì để rollback rồi dừng. Đã có migration mới hơn được apply (có thể phụ thuộc migration này): liệt kê chúng và hỏi trước khi tiếp tục.

## Bước 3 — Xác nhận với user (luôn luôn, kể cả khi họ bảo bỏ qua)

Đây là thao tác phá hủy trên database thật, nên tên migration rõ ràng hay câu "cứ làm đi" không thay được bước xác nhận. Đưa ra hai đường:
- **A, reset rồi áp lại** (nên chọn khi dữ liệu dev bỏ được): xóa sạch database, áp lại các migration trước cái cần bỏ, seed.
- **B, SQL ngược** (giữ dữ liệu): chỉ hoàn tác migration này.

Hiển thị migration (tên hoặc version, đường dẫn file), đích (tên database, container, host), dòng tracking, lệnh hoặc SQL chính xác, và thư mục sao lưu `~/.vrollback/<db>-<YYYYMMDD-HHMMSS>/`. Đường B: nếu migration có `INSERT`/`UPDATE`/`DELETE` trên dòng đã có, nói rõ dữ liệu không được khôi phục và yêu cầu xác nhận lần hai.

Yêu cầu user gõ đúng tên database. Việc này bắt được trường hợp host qua được check local nhưng sai database. Nếu tên database hoặc role chứa `prod`, `live` hay `production`, cảnh báo và không im lặng đi tiếp. Chờ câu trả lời rồi mới sang Bước 4. Viết lời xác nhận này theo `_vskills-shared/plain-writing.md`: nói bằng lời thường điều gì sẽ mất, rồi mới đưa lệnh.

Sau khi user xác nhận và trước mọi thay đổi, sao lưu vào thư mục đó (`pg_dump`, `mysqldump`, hoặc copy file `.sqlite`). Sao lưu fail hoặc rỗng thì dừng; chỉ bỏ sao lưu khi user bảo.

## Bước 4 — Đường A: reset rồi áp lại

1. Chuyển migration cần bỏ và mọi migration sau nó vào thư mục sao lưu. Drizzle trước v1: copy `meta/` vào đó trước, rồi gỡ entry của chúng khỏi `meta/_journal.json` cùng các snapshot.
2. Prisma: `prisma migrate reset --force`; nếu nó từ chối vì agent đang chạy, cho user xem thông báo và làm theo câu trả lời của họ. Tool khác: drop rồi tạo lại database (SQLite: xóa file), rồi chạy lệnh migrate của tool.
3. Seed bằng lệnh seed của project (Prisma 7: `prisma db seed`, reset không tự seed nữa).
4. Chuyển các migration sau về chỗ cũ (Drizzle: cả entry trong journal và snapshot), kể cả khi có bước fail. Chúng ở trạng thái chưa apply; chỉ apply khi user bảo.

## Bước 5 — Đường B: SQL ngược

- Knex: `knex migrate:down <name>`, không phải `migrate:rollback` vì lệnh đó revert cả batch cuối. TypeORM: `typeorm migration:revert` chỉ khi target là cái chạy gần nhất. Cả hai tự xóa dòng tracking, nên bỏ qua DELETE.
- Còn lại: đọc file up, viết SQL ngược (`DROP TABLE` cho `CREATE TABLE`, v.v.) và cho user xem. Không có câu lệnh nào thì dừng, vì xóa dòng tracking sẽ làm lịch sử và schema lệch nhau. Không dùng `prisma migrate resolve --rolled-back`: nó chỉ áp dụng cho migration fail.
- Trên Postgres và SQLite đặt SQL và lệnh DELETE dòng tracking trong cùng một `BEGIN; ... COMMIT;`, để cả hai cùng xảy ra hoặc không cái nào. DDL của MySQL không có transaction, nên nói rõ điều đó và chỉ xóa dòng sau khi SQL thành công.
- Drizzle: `drizzle."__drizzle_migrations"`, khớp `name` nếu có cột, không thì `created_at` = `when` của entry trong `meta/_journal.json`. Trước v1 chỉ entry mới hơn dòng mới nhất được apply, nên migration cũ đã gỡ không tự quay lại.
- Prisma: `"_prisma_migrations"`, khớp `migration_name`. TypeORM và raw SQL: cột name hoặc version của bảng tracking.
- Chạy qua `docker exec` vào container ở Bước 1, hoặc trực tiếp với database native hay SQLite.

Cả hai đường: sau đó hỏi nên xóa hay giữ file migration cần bỏ (đường A: chuyển nó về chỗ cũ); nếu file còn trong thư mục migrations, lần `migrate` sau sẽ apply lại nó. Drizzle trước v1: xóa cùng lúc file `.sql`, entry trong journal và snapshot, không thì `migrate` lỗi; nếu còn giữ migration sau, nói rõ chuỗi snapshot cần chạy `drizzle-kit check`.

## Bước 6 — Xác minh

Chạy lệnh status của framework (hoặc query schema) và một `SELECT` trên bảng tracking. Báo rằng thay đổi schema đã mất và dòng tracking không còn, kèm output và thư mục sao lưu. Check nào không chạy được thì nói rõ là check nào.

In kết quả cuối ra terminal theo `_vskills-shared/result-format.md`.

