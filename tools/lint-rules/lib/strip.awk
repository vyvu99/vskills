# Comment/string-aware filter for TS/JS. Heuristic, not a parser: it keeps state across
# lines only for block comments and template literals, so a misread cannot spread far.
# mode: keep | blank | comments (see common.sh)
function code(s) { out = out (mode == "comments" ? sp(s) : s) }
function str(s)  { out = out (mode == "keep" || (mode == "blank" && index_key) ? s : mode == "blank" ? "" : sp(s)) }
function com(s)  { out = out (mode == "comments" ? s : "") }
function sp(s)   { gsub(/[^\t]/, " ", s); return s }
# position of the quote that closes a string opened at i, 0 when it does not close on this line
function closing(s, i, q,   j, c) {
  for (j = i + 1; j <= length(s); j++) { c = substr(s, j, 1); if (c == "\\") j++; else if (c == q) return j }
  return 0
}
# end of a regex literal starting at i, so that quotes and /* inside it are not read as openers
function regex_end(s, i,   j, c, cls) {
  for (j = i + 1; j <= length(s); j++) {
    c = substr(s, j, 1)
    if (c == "\\") j++
    else if (c == "[") cls = 1
    else if (c == "]") cls = 0
    else if (c == "/" && !cls) return j
  }
  return 0
}
{
  s = $0; sub(/\r$/, "", s); out = ""; n = length(s); i = 1
  # most lines have nothing to interpret; skipping the character loop keeps the hook fast
  if (!block && !tpl && !depth && s !~ /["\047`\/]/ && s !~ /^[ \t]*\*/) { out = mode == "comments" ? sp(s) : s; i = n + 1 }
  # a "* ..." line is a doc-comment body even when its opener is outside what we read
  if (!block && !tpl && s ~ /^[ \t]*\*([ \t\/]|$)/) { j = index(s, "*/"); if (j) i = j + 2; else i = n + 1; com(substr(s, 1, i - 1)) }
  while (i <= n) {
    c = substr(s, i, 1); two = substr(s, i, 2)
    if (block) {
      # marks a continuation line, so a "//" inside a block comment is not read as its own comment
      if (i == 1 && mode == "comments") out = "* "
      j = index(substr(s, i), "*/")
      if (j) { com(substr(s, i, j + 1)); i += j + 1; block = 0 } else { com(substr(s, i)); i = n + 1 }
      continue
    }
    if (tpl) {
      if (c == "\\") { str(two); i += 2; continue }
      if (c == "`") { code(c); tpl = 0; i++; continue }
      if (two == "${") { code(two); tpl = 0; stack[++depth] = 0; i += 2; continue }
      str(c); i++; continue
    }
    prev = i > 1 ? substr(s, i - 1, 1) : ""
    if (two == "//") { com(substr(s, i)); break }
    # "image/*" inside JSX text is not a comment opener: a real one never follows a word
    if (two == "/*" && prev !~ /[A-Za-z0-9_]/) { block = 1; com(two); i += 2; continue }
    if (c == "/") {
      before = substr(s, 1, i - 1); sub(/[ \t]+$/, "", before)
      if (before == "" || before ~ /([(,=:[!&|?{};]|return)$/) {
        j = regex_end(s, i)
        if (j) { code(substr(s, i, j - i + 1)); i = j + 1; continue }
      }
    }
    # an apostrophe after a letter is prose (JSX text), not a string
    if (c == "\"" || (c == "\047" && (prev !~ /[A-Za-z0-9]/ || substr(s, 1, i - 1) ~ /(return|case)$/))) {
      j = closing(s, i, c)
      if (j) {
        index_key = substr(s, 1, i - 1) ~ /\[[ \t]*$/
        code(c); str(substr(s, i + 1, j - i - 1)); code(c); index_key = 0; i = j + 1; continue
      }
    }
    if (c == "`") { code(c); tpl = 1; i++; continue }
    if (depth && c == "{") stack[depth]++
    if (depth && c == "}") {
      if (stack[depth] == 0) { depth--; tpl = 1; code(c); i++; continue }
      stack[depth]--
    }
    code(c); i++
  }
  if (mode == "blank") gsub(/>[^<>{}()=;]*<\//, "></", out)
  print out
}
