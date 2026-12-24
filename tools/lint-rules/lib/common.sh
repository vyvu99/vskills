# Shared helpers for the rules. Matching runs on a comment-free copy of the file, so
# commented-out code and prose do not block a write; line numbers stay the same.
LIB="${BASH_SOURCE[0]%/*}"

# strip keep|blank|comments <file>
# keep: comments removed; blank: comments, string contents and JSX text removed; comments: only the comments
strip() { LC_ALL=C awk -v mode="$1" -f "$LIB/strip.awk" "$2"; }

# stdin "N" or "N:..." lines → one violation per line number, showing the original text
emit() { # rule_id file
  local first=""
  # most files have no hit: return without starting a process
  IFS= read -r first || [[ -n "$first" ]] || return 0
  { printf '%s\n' "$first"; cat; } | RULE="$1" FILE="$2" LC_ALL=C awk 'NR == FNR && FILENAME == "-" { split($0, a, ":"); want[a[1] + 0] = 1; next }
    FNR in want { printf "%s\t%s\t%d\t%s\n", ENVIRON["RULE"], ENVIRON["FILE"], FNR, $0 }' - "$2"
}

# stdin = stripped source → numbers of the lines that match HIT and satisfy the window conditions (see near.awk)
near() { LC_ALL=C awk -f "$LIB/near.awk"; }

# JSONB columns that have their own rule, so the generic cast rule does not report them twice
JSONB_FIELDS='academicData|healthData|familyData|aspirationData|answers|scores|recommendations|settings|content|metadata|resultData|quizData'
