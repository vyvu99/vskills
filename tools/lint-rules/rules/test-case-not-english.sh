#!/bin/bash
RULE_ID="test-case-not-english"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(test|spec)\.(ts|tsx|js)$ ]] || continue
  [[ -f "$file" ]] || continue
  # Only the label (first argument of it/test/describe) must be English. The Vietnamese
  # letters are an alternation, not a bracket, so matching is byte-safe under LC_ALL=C.
  VN="(à|á|â|ã|è|é|ê|ì|í|ò|ó|ô|õ|ù|ú|ý|ă|đ|ĩ|ũ|ơ|ư|ạ|ả|ấ|ầ|ẩ|ẫ|ậ|ắ|ằ|ẳ|ẵ|ặ|ẹ|ẻ|ẽ|ế|ề|ể|ễ|ệ|ỉ|ị|ọ|ỏ|ố|ồ|ổ|ỗ|ộ|ớ|ờ|ở|ỡ|ợ|ụ|ủ|ứ|ừ|ử|ữ|ự|ỳ|ỵ|ỷ|ỹ|À|Á|Â|Ã|È|É|Ê|Ì|Í|Ò|Ó|Ô|Õ|Ù|Ú|Ý|Ă|Đ|Ĩ|Ũ|Ơ|Ư)"
  CALL="(^|[^A-Za-z0-9_.])(it|test|describe)(\.(only|skip|todo|concurrent))?[[:space:]]*\([[:space:]]*"
  strip keep "$file" | grep -nE "$CALL(\"[^\"]*$VN|'[^']*$VN|\`[^\`]*$VN)" | emit "$RULE_ID" "$file"
done
