#!/bin/bash
# Entry point cho lint-rules scanner
# Usage: bash run.sh [file1 file2 ...]
# Output: SCRIPT_SCAN.json (có git blame) + stdout
# Không có args → scan file đã sửa so với HEAD và file mới chưa git add (trong thư mục hiện tại)
# Exit: 0 đã scan (kể cả khi có vi phạm), 2 không scan được gì. LINT_STRICT=1: 1 khi có vi phạm, 2 khi có lỗi bất kỳ.
# Rule riêng của project: đặt ở local/rules/ + local/rule-registry.json (git bỏ qua)
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MERGER="$SCRIPT_DIR/merge-reports.js"
OUTPUT_FILE="${SCRIPT_SCAN_OUTPUT:-SCRIPT_SCAN.json}"

die() { echo "ERROR: $1" >&2; exit 2; }
[[ -f "$MERGER" ]] || die "merge-reports.js not found at $MERGER"
command -v node &>/dev/null || { echo '{"error":"node not installed"}' > "$OUTPUT_FILE"; die "node not installed"; }

errors=()
files=()
if [[ $# -gt 0 ]]; then
  for f in "$@"; do
    if [[ -f "$f" ]]; then files+=("$f"); else errors+=("file not found: $f"); fi
  done
else
  git rev-parse --is-inside-work-tree &>/dev/null || die "not a git repository: pass the files to scan as arguments"
  while IFS= read -r line; do
    [[ -f "$line" ]] && files+=("$line")
  done < <({ git diff --name-only --relative HEAD 2>/dev/null || git ls-files; git ls-files -o --exclude-standard; } | grep -E '\.(ts|tsx|js|jsx)$' | grep -v node_modules | sort -u)
fi

# timeout command: GNU coreutils (Linux hoặc macOS via brew install coreutils)
if command -v timeout &>/dev/null; then
  TIMEOUT_CMD="timeout 30s"
elif command -v gtimeout &>/dev/null; then
  TIMEOUT_CMD="gtimeout 30s"
else
  TIMEOUT_CMD=""
fi

# Đọc registry một lần duy nhất → temp file "rule_id<TAB>scope<TAB>confidence" (không dùng
# declare -A vì bash 3.2 stock trên macOS không hỗ trợ associative array)
SCOPE_MAP_FILE="$(mktemp)"
trap 'rm -f "$SCOPE_MAP_FILE"' EXIT
node -e '
  const fs = require("fs");
  for (const file of process.argv.slice(1)) {
    if (!fs.existsSync(file)) continue;
    const r = JSON.parse(fs.readFileSync(file, "utf8"));
    for (const id in r) console.log([id, r[id].scope || "", r[id].confidence || ""].join("\t"));
  }
' "$SCRIPT_DIR/config/rule-registry.json" "$SCRIPT_DIR/local/rule-registry.json" > "$SCOPE_MAP_FILE" || die "cannot read rule-registry.json"

# Mỗi rule in TSV vi phạm; hai dòng đánh dấu __RAN__/__ERROR__ để merger không ghi "passed" cho rule không chạy
scan() {
  local e script rule_id scope f rc
  for e in ${errors[@]+"${errors[@]}"}; do printf '__ERROR__\t%s\n' "$e"; done
  [[ ${#files[@]} -gt 0 ]] || return 0
  for script in "$SCRIPT_DIR"/rules/*.sh "$SCRIPT_DIR"/local/rules/*.sh; do
    [[ -x "$script" ]] || continue
    rule_id="$(basename "$script" .sh)"
    # LINT_MIN_CONFIDENCE=high: hook tự động chỉ chạy rule độ tin cậy cao để nhẹ máy và ít báo nhầm
    if [[ -n "${LINT_MIN_CONFIDENCE:-}" ]] && [[ "$(awk -F'\t' -v id="$rule_id" '$1 == id { print $3 }' "$SCOPE_MAP_FILE")" != "$LINT_MIN_CONFIDENCE" ]]; then
      continue
    fi
    scope=$(awk -F'\t' -v id="$rule_id" '$1 == id { print $2 }' "$SCOPE_MAP_FILE")
    scoped_files=()
    for f in "${files[@]}"; do
      if [[ -z "$scope" ]]; then scoped_files+=("$f"); continue; fi
      grep -qE -- "$scope" <<< "$f"; rc=$?
      [[ $rc -eq 0 ]] && scoped_files+=("$f")
      [[ $rc -gt 1 ]] && { printf '__ERROR__\t%s: invalid scope regex\n' "$rule_id"; break; }
    done
    [[ ${#scoped_files[@]} -eq 0 ]] && continue
    if $TIMEOUT_CMD bash "$script" "${scoped_files[@]}"; then
      printf '__RAN__\t%s\n' "$rule_id"
    else
      printf '__ERROR__\t%s: timed out or failed\n' "$rule_id"
    fi
  done
}

scan | node "$MERGER" | tee "$OUTPUT_FILE"
rc=${PIPESTATUS[1]}
# merger: 3 = có vi phạm, 4 = có lỗi scan; mã khác 0 là merger hỏng
case $rc in
  3) rc=0; [[ -n "${LINT_STRICT:-}" ]] && rc=1 ;;
  4) rc=0; [[ -n "${LINT_STRICT:-}" ]] && rc=2 ;;
esac
# mọi file yêu cầu đều thiếu → không scan được gì
[[ ${#files[@]} -eq 0 && ${#errors[@]} -gt 0 ]] && rc=2
exit "$rc"
