#!/usr/bin/env bash
# check-rules: kiểm từng luật lint bắt đúng file mẫu xấu (tests/<luật>/bad) và im với file mẫu tốt (tests/<luật>/good). Usage: check-rules.sh [--scope <tên-luật>] [--help]
# In mỗi luật hỏng một dòng; dòng cuối PASS/FAIL. Luật chưa có file mẫu chỉ được đếm, không làm FAIL.
set -euo pipefail

ARGS=("$@")
usage() { sed -n '2p' "$0" | sed 's/^# //'; }
SCOPE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) SCOPE=${2:?thiếu giá trị --scope}; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "FAIL: tham số lạ $1" >&2; usage >&2; exit 2 ;;
  esac
done

[ -n "${JOBQ_ACTIVE:-}" ] || exec "${JOBQ_BIN:-jobq}" run -- "$0" ${ARGS[@]+"${ARGS[@]}"}

HERE="$(cd "$(dirname "$0")" && pwd)"
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
missed=0; noisy=0; bare=0; checked=0

for rule in "$HERE"/rules/*.sh; do
  id=$(basename "$rule" .sh)
  [ -z "$SCOPE" ] || [ "$SCOPE" = "$id" ] || continue
  dir="$HERE/tests/$id"
  if [ ! -d "$dir/bad" ] && [ ! -d "$dir/good" ]; then bare=$((bare+1)); continue; fi
  checked=$((checked+1))
  # Mỗi luật chạy trên đúng tập file mẫu của nó; đếm dòng vi phạm theo id luật.
  if [ -d "$dir/bad" ]; then
    find "$dir/bad" -type f -print0 | xargs -0 bash "$rule" > "$TMP/out" 2>/dev/null || true; hits=$(grep -c "^$id	" "$TMP/out" || true)
    [ "$hits" -gt 0 ] || { echo "MISS  $id: không bắt được file mẫu xấu"; missed=$((missed+1)); }
  fi
  if [ -d "$dir/good" ]; then
    find "$dir/good" -type f -print0 | xargs -0 bash "$rule" > "$TMP/out" 2>/dev/null || true; hits=$(grep -c "^$id	" "$TMP/out" || true)
    [ "$hits" -eq 0 ] || { echo "NOISY $id: báo nhầm $hits chỗ trên file mẫu tốt"; noisy=$((noisy+1)); }
  fi
done

echo "luật đã kiểm: $checked · chưa có file mẫu: $bare · bắt thiếu: $missed · báo nhầm: $noisy"
[ $((missed + noisy)) -eq 0 ] || { echo "FAIL: check-rules"; exit 1; }
echo "PASS: check-rules"
