# Prints "line:opening tag" for each JSX tag named ENVIRON["TAG"], reading across lines.
# A > inside {…} or a string does not close the tag.
function scan(s,   i, c) {
  for (i = 1; i <= length(s); i++) {
    c = substr(s, i, 1)
    if (q != "") { if (c == q) q = "" }
    else if (c == "\"" || c == "\047" || c == "`") q = c
    else if (c == "{") depth++
    else if (c == "}") depth--
    else if (c == ">" && depth == 0) { tag = tag substr(s, 1, i); return 1 }
  }
  tag = tag s " "; return 0
}
!open && match($0, "<" ENVIRON["TAG"] "([ \t\r>/]|$)") { open = 1; line = NR; tag = ""; q = ""; depth = 0; rest = substr($0, RSTART + length(ENVIRON["TAG"]) + 1) }
open { if (scan(line == NR ? rest : $0)) { open = 0; print line ": " tag } }
