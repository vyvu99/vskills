#!/usr/bin/env bash
# measure-noise: chạy các luật lint độ tin cậy vừa trên mẫu file của một repo, đếm số lần báo để xem luật nào ít báo nhầm. Usage: measure-noise.sh --scope <repo> [--level medium|high] [--sample N]
# In mỗi luật một dòng "số-lần  luật  số-file" kèm 2 dòng mẫu; luật không báo gì thì chỉ gộp vào dòng cuối.
set -euo pipefail

ARGS=("$@")
usage() { sed -n '2p' "$0" | sed 's/^# //'; }
SCOPE=""; LEVEL=medium; SAMPLE=800
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) SCOPE=${2:?thiếu giá trị --scope}; shift 2 ;;
    --level) LEVEL=${2:?thiếu giá trị --level}; shift 2 ;;
    --sample) SAMPLE=${2:?thiếu giá trị --sample}; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "FAIL: tham số lạ $1" >&2; usage >&2; exit 2 ;;
  esac
done
[ -d "$SCOPE" ] || { echo "FAIL: cần --scope <thư mục repo>" >&2; exit 2; }

[ -n "${JOBQ_ACTIVE:-}" ] || exec "${JOBQ_BIN:-jobq}" run -- "$0" ${ARGS[@]+"${ARGS[@]}"}

HERE="$(cd "$(dirname "$0")" && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
(cd "$SCOPE" && git ls-files '*.ts' '*.tsx' | grep -vE 'node_modules|/dist/|\.next/|\.d\.ts$|generated' | sed "s|^|$SCOPE/|") > "$TMP/files"
# Lấy mẫu ngẫu nhiên cố định (seed 7) để lượt đo vừa hạn của jobq mà số báo nhầm vẫn ước lượng được
all=$(wc -l < "$TMP/files" | tr -d ' ')
[ "$all" -le "$SAMPLE" ] || { awk -v n="$SAMPLE" -v t="$all" 'BEGIN{srand(7)} rand() < n/t' "$TMP/files" > "$TMP/s" && mv "$TMP/s" "$TMP/files"; }
total=$(wc -l < "$TMP/files" | tr -d ' ')
node -e '
  const r = require(process.argv[1] + "/config/rule-registry.json");
  for (const id in r) if ((r[id].confidence||"") === process.argv[2]) console.log(id + "\t" + (r[id].scope||""));
' "$HERE" "$LEVEL" > "$TMP/rules"

silent=0
while IFS=$'\t' read -r id scope; do
  [ -f "$HERE/rules/$id.sh" ] || continue
  if [ -n "$scope" ]; then grep -E -- "$scope" "$TMP/files" > "$TMP/sel" || true; else cp "$TMP/files" "$TMP/sel"; fi
  [ -s "$TMP/sel" ] || { silent=$((silent+1)); continue; }
  # alarm giới hạn mỗi luật 60 giây để một luật chậm không làm kẹt cả lượt đo
  xargs -n 300 perl -e 'alarm 60; exec @ARGV' bash "$HERE/rules/$id.sh" < "$TMP/sel" 2>/dev/null | grep "^$id	" > "$TMP/hits" || true
  n=$(wc -l < "$TMP/hits" | tr -d ' ')
  if [ "$n" -eq 0 ]; then silent=$((silent+1)); continue; fi
  printf '%6d  %s  (%s file)\n' "$n" "$id" "$(cut -f2 "$TMP/hits" | sort -u | wc -l | tr -d ' ')"
  head -n 2 "$TMP/hits" | cut -f2-4 | sed "s|$SCOPE/||; s/^/          /"
done < "$TMP/rules"

echo "đã quét $total file; $silent luật mức $LEVEL không báo gì"
echo "PASS: measure-noise ($SCOPE)"
