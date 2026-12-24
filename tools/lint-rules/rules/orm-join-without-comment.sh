#!/bin/bash
RULE_ID="orm-join-without-comment"
. "$(dirname "${BASH_SOURCE[0]}")/../lib/common.sh"
for file in "$@"; do
  [[ "$file" =~ \.(ts|tsx)$ ]] || continue
  [[ -f "$file" ]] || continue
  # JOIN operations need a comment saying why sequential queries are not used; it may sit
  # anywhere in the query chain or on the line above the statement
  LC_ALL=C awk '
    FILENAME == "-" { if ($0 ~ /[^ \t]/) noted[FNR] = 1; next }
    { code[FNR] = $0 }
    /\.(innerJoin|leftJoin|rightJoin|fullJoin)[ \t]*\(/ {
      ok = FNR in noted
      for (k = FNR - 1; k >= 1 && k >= FNR - 20 && !ok; k--) {
        if (k in noted) ok = 1
        else if (code[k] ~ /;[ \t]*$|^[ \t]*$/) break
      }
      if (!ok) print FNR
    }' - <(strip blank "$file") < <(strip comments "$file") | emit "$RULE_ID" "$file"
done
