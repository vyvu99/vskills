# Window matcher used instead of one sed+grep per hit (that took minutes on big files).
# Env: HIT  regex a line must match
#      NEED/NEED_FROM/NEED_TO  regex that must appear in lines [n+FROM, n+TO]
#      DENY/DENY_FROM/DENY_TO  regex that must NOT appear in that window
#      JOIN   let HIT span this many following lines (the match must start on line n)
#      BLOCK  =1: windows end where the brace block opened on line n closes
#      STOP   =1: windows end before the next HIT line
function found(re, from, to,   k, d, t) {
  if (from < 0) { for (k = n + from; k <= n + to; k++) if (k >= 1 && k <= NR && L[k] ~ re) return 1; return 0 }
  for (k = n; k <= n + to && k <= NR; k++) {
    if (stop && k > n && L[k] ~ hit) return 0
    t = L[k]
    if (block && k == n) sub(/^[^{]*\}/, "", t)
    if (k >= n + from && (block && k == n ? t : L[k]) ~ re) return 1
    if (block) { d += gsub(/\{/, "{", t) - gsub(/\}/, "}", t); if (d <= 0) return 0 }
  }
  return 0
}
{ L[NR] = $0 }
END {
  hit = ENVIRON["HIT"]; need = ENVIRON["NEED"]; deny = ENVIRON["DENY"]
  join = ENVIRON["JOIN"] + 0; block = ENVIRON["BLOCK"] + 0; stop = ENVIRON["STOP"] + 0
  for (n = 1; n <= NR; n++) {
    t = L[n]
    for (k = 1; k <= join && n + k <= NR; k++) t = t " " L[n + k]
    if (!match(t, hit) || RSTART > length(L[n]) + 0) continue
    if (need != "" && !found(need, ENVIRON["NEED_FROM"] + 0, ENVIRON["NEED_TO"] + 0)) continue
    if (deny != "" && found(deny, ENVIRON["DENY_FROM"] + 0, ENVIRON["DENY_TO"] + 0)) continue
    print n
  }
}
