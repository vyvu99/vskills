#!/bin/bash
# Installs vskills for every AI coding CLI found on this machine. Run it again after a pull to update.
# Usage: ./install.sh [--dry-run]
# A CLI counts as found when its command is on PATH (editors and extensions without a command: when their config folder exists; goose and cmd are common names, so they need both). Claude Code always counts. For each one it:
#   - symlinks the skills into the CLI's skills folder (many CLIs share ~/.agents/skills);
#   - links this repo's tools/ into ~/.claude/scripts and the job-queue commands into ~/.local/bin;
#   - adds the job-queue hooks where the CLI's hook format is documented (needs jq);
#   - links the CLI's instruction file to your ~/.claude/CLAUDE.md, only when it has none (the repo starter fills in a missing one).
# A file of yours that is in the way is moved aside to <name>.bak.<timestamp>, never deleted.
# CLAUDE_CONFIG_DIR (Claude Code), CODEX_HOME (Codex) and XDG_CONFIG_HOME (OpenCode) are honored; tools always go to ~/.claude/scripts.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=false
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    -h|--help) sed -n '2,/^$/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "[install] unknown option: $arg (see --help)" >&2; exit 2 ;;
  esac
done

CLAUDE_DIR="${CLAUDE_CONFIG_DIR:-$HOME/.claude}"
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
OPENCODE_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"

# target_info <name> — sets SK (skills folder) and MD (instruction file, empty if none)
target_info() {
  case "$1" in
    claude)      SK="$CLAUDE_DIR/skills";            MD="$CLAUDE_DIR/CLAUDE.md" ;;
    codex)       SK="$HOME/.agents/skills";          MD="$CODEX_DIR/AGENTS.md" ;;
    gemini)      SK="$HOME/.gemini/skills";          MD="$HOME/.gemini/GEMINI.md" ;;
    copilot)     SK="$HOME/.copilot/skills";         MD="$HOME/.copilot/copilot-instructions.md" ;;
    opencode)    SK="$OPENCODE_DIR/skills";          MD="$OPENCODE_DIR/AGENTS.md" ;;
    kiro)        SK="$HOME/.kiro/skills";            MD="" ;;
    commandcode) SK="$HOME/.commandcode/skills";     MD="$HOME/.commandcode/AGENTS.md" ;;
    # These read ~/.agents/skills themselves; each entry only adds its own instruction file.
    qwen)        SK="$HOME/.agents/skills";          MD="$HOME/.qwen/QWEN.md" ;;
    amp)         SK="$HOME/.agents/skills";          MD="$HOME/.config/amp/AGENTS.md" ;;
    kilo)        SK="$HOME/.agents/skills";          MD="$HOME/.config/kilo/AGENTS.md" ;;
    crush)       SK="$HOME/.agents/skills";          MD="$HOME/.config/crush/CRUSH.md" ;;
    zed)         SK="$HOME/.agents/skills";          MD="$HOME/.config/zed/AGENTS.md" ;;
    goose)       SK="$HOME/.agents/skills";          MD="$HOME/.config/goose/.goosehints" ;;
    droid)       SK="$HOME/.agents/skills";          MD="" ;;
    # These two do not read ~/.agents/skills, so they get their own folder.
    cline)       SK="$HOME/.cline/skills";           MD="$HOME/.agents/AGENTS.md" ;;
    junie)       SK="$HOME/.junie/skills";           MD="$HOME/.junie/AGENTS.md" ;;
    # Cursor, Windsurf, Warp, Devin, Pi and Roo read the shared folder and need nothing of their own.
    agents)      SK="$HOME/.agents/skills";          MD="" ;;
  esac
}
# found <name> — is that CLI on this machine? Command-line tools count by their command on PATH; editors and
# extensions with no command (Cline, Zed, Junie, Cursor, Windsurf, Warp…) by their config folder. A leftover folder of a removed CLI does not count.
found() {
  local -a cmds=() dirs=(); local c d
  case "$1" in
    claude) return 0 ;;
    codex)       cmds=(codex) ;;
    gemini)      cmds=(gemini) ;;
    copilot)     cmds=(copilot) ;;
    opencode)    cmds=(opencode) ;;
    kiro)        cmds=(kiro-cli kiro) ;;
    commandcode) cmds=(commandcode); if [[ -d "$HOME/.commandcode" ]]; then cmds+=(cmd); fi ;;
    qwen)        cmds=(qwen) ;;
    amp)         cmds=(amp) ;;
    kilo)        cmds=(kilo) ;;
    crush)       cmds=(crush) ;;
    zed)         cmds=(zed);                 dirs=("$HOME/.config/zed") ;;
    goose)       if [[ -d "$HOME/.config/goose" ]]; then cmds=(goose); fi ;;  # `goose` is also a Go migration tool
    droid)       cmds=(droid) ;;
    cline)       cmds=(cline);               dirs=("$HOME/.cline") ;;
    junie)                                   dirs=("$HOME/.junie") ;;
    agents)      cmds=(cursor windsurf warp devin); dirs=("$HOME/.agents" "$HOME/.cursor" "$HOME/.codeium" "$HOME/.warp" "$HOME/.config/devin" "$HOME/.pi" "$HOME/.roo") ;;
  esac
  for c in ${cmds[@]+"${cmds[@]}"}; do command -v "$c" >/dev/null && return 0; done
  for d in ${dirs[@]+"${dirs[@]}"}; do [[ -d "$d" ]] && return 0; done
  return 1
}
TARGETS=()
for t in claude codex gemini copilot opencode kiro commandcode qwen amp kilo crush zed goose droid cline junie agents; do
  if found "$t"; then TARGETS+=("$t"); fi
done
log() { echo "[install] $*"; }
# Arguments are passed through as-is (no eval), so quotes or spaces in a path stay literal.
run() { if $DRY_RUN; then echo "[dry-run] $*"; else "$@"; fi; }

# link <src> <dst> — symlinks dst → src. A symlink into this repo is replaced; anything else
# already there (your own file or folder, or your own symlink, e.g. into a dotfiles repo) is moved
# aside to <dst>.bak.<timestamp> instead of deleted, so nothing of yours is lost.
# did <message> — reports a change; a dry run only prints the commands.
did() { $DRY_RUN || log "$@"; }
MOVED=0
into_repo() { case "$(readlink "$1")" in "$REPO_DIR"/*) return 0 ;; *) return 1 ;; esac; }
link() {
  local src="$1" dst="$2"
  # -ef: dst can resolve to src itself (your folder links into this repo); replacing it would destroy the original
  if [[ "$src" -ef "$dst" ]] || [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
    log "up to date: $dst"; return
  elif [[ -L "$dst" ]] && into_repo "$dst"; then
    run rm "$dst"
  elif [[ -e "$dst" || -L "$dst" ]]; then
    run mv "$dst" "$dst.bak.$(date +%Y%m%d%H%M%S)"
    MOVED=$((MOVED + 1))
    did "backed up existing $dst"
  fi
  [[ -d "${dst%/*}" ]] || run mkdir -p "${dst%/*}"
  run ln -s "$src" "$dst"
  did "linked: $dst → $src"
}

# link_tool <src> <dst> — like link, but a real folder of yours with the same name stays where it is (your hooks
# may point into it) and our entries are linked inside it.
link_tool() {
  local src="$1" dst="$2" entry
  if [[ ! -d "$src" || ! -d "$dst" || -L "$dst" || "$src" -ef "$dst" ]]; then link "$src" "$dst"; return; fi
  for entry in "$src"/*; do
    if [[ -e "$entry" && "${entry##*/}" != __pycache__ ]]; then link_tool "$entry" "$dst/${entry##*/}"; fi
  done
  for entry in "$dst"/*; do
    if [[ -L "$entry" && ! -e "$entry" ]] && into_repo "$entry"; then run rm "$entry"; fi
  done
}

# Where the repo was at the last install: links left dead by moving it are repointed, not backed up as yours.
REPO_RECORD="${XDG_STATE_HOME:-$HOME/.local/state}/vskills/repo"
OLD_REPO="$(cat "$REPO_RECORD" 2>/dev/null || true)"
repoint() { # <folder>
  local entry target
  [[ -n "$OLD_REPO" && "$OLD_REPO" != "$REPO_DIR" && -d "$1" ]] || return 0
  while IFS= read -r entry; do
    target="$(readlink "$entry")"
    if [[ ! -e "$entry" && "$target" == "$OLD_REPO"/* ]]; then run ln -sfn "$REPO_DIR${target#"$OLD_REPO"}" "$entry"; fi
  done < <(find "$1/" -maxdepth 5 -type l)
}

# ── Skills (always installed) ───────────────────────────────────────────────
# The skill folder is a real folder holding per-entry links, so files you add beside them survive updates.
SKILLS_SRC="$REPO_DIR/skills"
install_skills() {
  local SKILLS_DST="$1"

  if [[ "$SKILLS_DST" -ef "$SKILLS_SRC" ]]; then log "up to date: $SKILLS_DST is this repo's skills folder"; return; fi
  repoint "$SKILLS_DST"

  if [[ -d "$SKILLS_SRC" ]]; then
    for skill_dir in "$SKILLS_SRC"/*/; do
      skill_name="${skill_dir%/}"; skill_name="${skill_name##*/}"
      # shared reference dirs (e.g. _shared/) are not skills — linked whole, below
      [[ "$skill_name" == _* ]] && continue
      dst_dir="$SKILLS_DST/$skill_name"
      # a dir-level symlink: ours from an older install.sh is dropped, yours is moved aside
      if [[ -L "$dst_dir" ]]; then
        if into_repo "$dst_dir"; then run rm "$dst_dir"
        else
          # outside the skills folder, or the CLI loads the backup as a second skill; a sibling keeps relative links valid
          run mkdir -p "$SKILLS_DST.bak"
          run mv "$dst_dir" "$SKILLS_DST.bak/$skill_name.$(date +%Y%m%d%H%M%S)"
          MOVED=$((MOVED + 1))
          did "backed up existing $dst_dir to $SKILLS_DST.bak/"
        fi
      fi
      link "${skill_dir}SKILL.md" "$dst_dir/SKILL.md"
      # Everything else a skill ships (references/, scripts/, helper executables such as
      # stop-guard.sh) is linked as is; SKILL.md is linked above.
      for entry in "${skill_dir}"*; do
        case "${entry##*/}" in SKILL.md|__pycache__) continue ;; esac
        [[ -e "$entry" ]] && link "$entry" "$dst_dir/${entry##*/}"
      done
      # links to files the skill no longer ships
      for entry in "$dst_dir"/*; do
        if [[ -L "$entry" && ! -e "$entry" ]] && into_repo "$entry"; then run rm "$entry"; fi
      done
    done
  fi

  # ── Orphaned skills (removed from this repo since the last install) ────────
  # A destination whose symlink still points into this repo's skills/ dir, but
  # whose source skill dir no longer exists, was deleted upstream — clean it up
  # so it doesn't linger as a dangling symlink. Only touches entries this script
  # itself created (target resolves under $SKILLS_SRC); anything else is left alone.
  if [[ -d "$SKILLS_DST" ]]; then
    for dst_skill_dir in "$SKILLS_DST"/*/; do
      dst_skill_dir="${dst_skill_dir%/}"
      skill_name="${dst_skill_dir##*/}"
      [[ "$skill_name" == _* || "$skill_name" == *.bak.* ]] && continue
      if [[ -L "$dst_skill_dir" ]]; then
        target="$(readlink "$dst_skill_dir")"
      elif [[ -L "$dst_skill_dir/SKILL.md" ]]; then
        target="$(readlink "$dst_skill_dir/SKILL.md")"
      else
        continue
      fi
      case "$target" in
        "$SKILLS_SRC"/*) ;;
        *) continue ;;
      esac
      [[ -d "$SKILLS_SRC/$skill_name" ]] && continue
      # Delete only links into this repo; anything the user added to the folder stays.
      if [[ -L "$dst_skill_dir" ]]; then
        run rm "$dst_skill_dir"
      else
        run find "$dst_skill_dir" -maxdepth 1 -type l -lname "$SKILLS_SRC/*" -delete
        $DRY_RUN || rmdir "$dst_skill_dir" 2>/dev/null || log "kept $dst_skill_dir: it still holds your own files"
      fi
      did "removed orphaned skill: $skill_name (no longer in this repo)"
    done
  fi

  # ── Shared reference docs (always installed — skills read these at runtime) ──
  [[ -d "$SKILLS_SRC/_vskills-shared" ]] && link "$SKILLS_SRC/_vskills-shared" "$SKILLS_DST/_vskills-shared"
}
for t in "${TARGETS[@]}"; do target_info "$t"; install_skills "$SK"; done

# ── Post-install health check ───────────────────────────────────────────────
# Looks only at this repo's skills and prints only what is wrong: a missing SKILL.md or a body of 500 lines
# or more. Frontmatter is checked by dev/check-skills.js, which can parse all of its forms.
print_health_check() {
  local SKILLS_DST="$1" skill_dir skill_name md total_lines close_line body_lines problems=0 count=0
  for skill_dir in "$SKILLS_SRC"/*/; do
    skill_name="${skill_dir%/}"; skill_name="${skill_name##*/}"
    [[ "$skill_name" == _* ]] && continue
    count=$((count + 1))
    md="$SKILLS_DST/$skill_name/SKILL.md"
    if [[ ! -f "$md" ]]; then
      log "health check: $skill_name has no SKILL.md in $SKILLS_DST"; problems=$((problems + 1)); continue
    fi
    total_lines=$(wc -l < "$md" | tr -d ' ')
    close_line=$(awk '/^---$/{n++; if (n==2) { print NR; exit }}' "$md")
    body_lines=$(( ${close_line:-0} > 0 ? total_lines - close_line : total_lines ))
    if (( body_lines >= 500 )); then
      log "health check: $skill_name: body $body_lines lines"; problems=$((problems + 1))
    fi
  done
  log "health check: $((count - problems))/$count skills OK in $SKILLS_DST"
}

# ── Tools: this repo's tools/, and the job-queue commands on PATH ────────
SCRIPTS_SRC="$REPO_DIR/tools"
SCRIPTS_DST="$HOME/.claude/scripts"
repoint "$SCRIPTS_DST"
for script_dir in "$SCRIPTS_SRC"/*/; do
  link_tool "${script_dir%/}" "$SCRIPTS_DST/$(basename "$script_dir")"
done
for bin in jobq stepper lint-script; do
  link "$SCRIPTS_DST/job-queue/$bin" "$HOME/.local/bin/$bin"
done
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) log "add ~/.local/bin to your PATH so the jobq command is found" ;; esac

# ── Instruction files: ~/.claude/CLAUDE.md is the one source ─────────────────
# Other CLIs link to it so every one follows the same rules and an edit reaches all. A file a CLI already has is kept.
RULES_SRC="$CLAUDE_DIR/CLAUDE.md"
if [[ -L "$RULES_SRC" && ! -e "$RULES_SRC" ]]; then
  log "$RULES_SRC is a broken link, left as it is: no starter rules written"
elif [[ ! -e "$RULES_SRC" ]]; then
  run mkdir -p "$CLAUDE_DIR"
  run cp "$REPO_DIR/claude-md/CLAUDE.md" "$RULES_SRC"
  if $DRY_RUN; then echo "[dry-run] append claude-md/jobq-rules.md to $RULES_SRC"
  else { echo; cat "$REPO_DIR/claude-md/jobq-rules.md"; } >> "$RULES_SRC"; fi
  did "created $RULES_SRC from the repo starter"
fi
for t in "${TARGETS[@]}"; do
  target_info "$t"
  [[ -n "$MD" && "$MD" != "$RULES_SRC" ]] || continue
  if [[ "$MD" -ef "$RULES_SRC" ]]; then log "up to date: $MD"
  elif [[ -e "$MD" || -L "$MD" ]]; then log "kept your $MD"
  else
    run mkdir -p "$(dirname "$MD")"
    run ln -s "$RULES_SRC" "$MD"
    did "linked: $MD → $RULES_SRC"
  fi
done

# ── Hooks: merged into each CLI's own hook config, keeping a .bak copy ──────
# hook_info <target> — sets HK_FILE (hook config, empty = no documented hook format), HK_PATH (jq path to the
# events object) and HK_BASH (the shell tool's matcher name, which differs per CLI).
hook_info() {
  case "$1" in
    claude)      HK_FILE="$CLAUDE_DIR/settings.json";        HK_PATH='["hooks"]'; HK_BASH=Bash ;;
    codex)       HK_FILE="$CODEX_DIR/hooks.json";            HK_PATH='["hooks"]'; HK_BASH=Bash ;;
    commandcode) HK_FILE="$HOME/.commandcode/settings.json"; HK_PATH='["hooks"]'; HK_BASH=shell ;;
    droid)       HK_FILE="$HOME/.factory/hooks.json";        HK_PATH='[]';        HK_BASH=Execute ;;
    *)           HK_FILE="" ;;
  esac
}
# write_json <file> <current> <new> <what> [remove] — writes new over file unless nothing changed.
# Backed up once per run: the names only go down to the second, so a second copy would replace the original.
BACKED_UP="|"
write_json() {
  local file="$1" current="$2" new="$3" what="$4" verb="${5:-add}"
  if [[ "$(printf '%s' "$current" | jq -cS .)" == "$(printf '%s' "$new" | jq -cS .)" ]]; then
    log "hooks: $what already in $file"; return
  fi
  if $DRY_RUN; then echo "[dry-run] $verb $what in $file"; return; fi
  # e.g. managed by Nix: report it and go on with the other CLIs
  if [[ -f "$file" && ! -w "$file" ]]; then log "hooks: $file is read-only, $verb $what yourself"; return; fi
  mkdir -p "$(dirname "$file")"
  if [[ -f "$file" && "$BACKED_UP" != *"|$file|"* ]]; then
    cp -p "$file" "$file.bak.$(date +%Y%m%d%H%M%S)"; BACKED_UP="$BACKED_UP$file|"
  fi
  printf '%s\n' "$new" > "$file"
  if [[ "$verb" == remove ]]; then log "hooks: removed $what from $file"; else log "hooks: added $what to $file"; fi
}
# add_hook <event> <matcher> <command> <script name> — adds the entry unless a hook running that script is already there.
add_hook() {
  local ev="$1" matcher="$2" cmd="$3" key="$4" current new
  current="$(cat "$HK_FILE" 2>/dev/null || true)"; [[ -n "$current" ]] || current='{}'
  new="$(printf '%s' "$current" | jq --argjson p "$HK_PATH" --arg ev "$ev" --arg m "$matcher" --arg c "$cmd" --arg k "$key" '
    (getpath($p) // {}) as $h
    | if any(($h[$ev] // [])[]?.hooks[]?; (.command // "") | contains($k)) then .
      else setpath($p; $h + {($ev): (($h[$ev] // []) + [{hooks: [{type: "command", command: $c}]} + (if $m == "" then {} else {matcher: $m} end)])})
      end')" || { log "hooks: $HK_FILE is not valid JSON, left alone"; return; }
  write_json "$HK_FILE" "$current" "$new" "$ev hook $key"
}
# drop_hook <event> <command suffix> — removes a hook an older install added for a script this repo no longer ships.
drop_hook() {
  local ev="$1" key="$2" current new
  current="$(cat "$HK_FILE" 2>/dev/null || true)"; [[ -n "$current" ]] || return 0
  new="$(printf '%s' "$current" | jq --argjson p "$HK_PATH" --arg ev "$ev" --arg k "$key" '
    def ours: (.command // "") | endswith($k);
    if any((getpath($p + [$ev]) // [])[]?.hooks[]?; ours)
    then setpath($p + [$ev]; [getpath($p + [$ev])[] | if any(.hooks[]?; ours) then (.hooks |= map(select(ours | not))) | select(.hooks | length > 0) else . end])
    else . end' 2>/dev/null)" || return 0
  [[ "$(printf '%s' "$current" | jq -cS .)" == "$(printf '%s' "$new" | jq -cS .)" ]] || write_json "$HK_FILE" "$current" "$new" "$ev hook $key" remove
}
# OpenCode takes hooks as a JavaScript plugin, listed in its config.
add_opencode_plugin() {
  local file="$OPENCODE_DIR/opencode.json" plugin="$SCRIPTS_DST/job-queue/opencode-plugin" current new major
  # OpenCode 1 rejects the whole config on the unknown "plugins" key, so only 2+ gets it.
  major="$(opencode --version 2>/dev/null | grep -Eo '[0-9]+\.[0-9]+' | head -n 1 || true)"; major="${major%%.*}"
  if [[ -z "$major" ]] || (( major < 2 )); then
    log "hooks: the OpenCode plugin needs OpenCode 2 or newer, skipped"
    current="$(cat "$file" 2>/dev/null || true)"
    # undo what an older install wrote for OpenCode 1
    [[ "$major" == 1 && -n "$current" ]] || return 0
    new="$(printf '%s' "$current" | jq --arg p "$plugin" 'if (.plugins // [] | index($p)) then (.plugins -= [$p] | if .plugins == [] then del(.plugins) else . end) else . end' 2>/dev/null)" || return 0
    write_json "$file" "$current" "$new" "jobq reminder plugin" remove
    return
  fi
  [[ -f "$file" || ! -e "${file}c" ]] || { log "hooks: ${file}c may hold comments jq cannot keep, add $plugin to its plugins yourself"; return; }
  current="$(cat "$file" 2>/dev/null || true)"; [[ -n "$current" ]] || current='{}'
  new="$(printf '%s' "$current" | jq --arg p "$plugin" '.plugins = ((.plugins // []) | if index($p) then . else . + [$p] end)')" \
    || { log "hooks: $file is not valid JSON, left alone"; return; }
  write_json "$file" "$current" "$new" "jobq reminder plugin"
}
if ! command -v jq >/dev/null; then
  log "hooks: jq is required, skipping"
else
  for t in "${TARGETS[@]}"; do
    if [[ "$t" == opencode ]]; then add_opencode_plugin; continue; fi
    hook_info "$t"
    [[ -n "$HK_FILE" ]] || continue
    add_hook PreToolUse "$HK_BASH" "$(printf '%q' "$SCRIPTS_DST/job-queue/jobq-guard")" jobq-guard
    add_hook PreToolUse "$HK_BASH" "$(printf '%q' "$SCRIPTS_DST/guards/related-guard")" related-guard
    add_hook Stop "" "$(printf '%q' "$SCRIPTS_DST/job-queue/jobq-stop-guard")" jobq-stop-guard
    # Only Claude Code is known to add a prompt hook's output to the context.
    [[ "$t" == claude ]] && add_hook UserPromptSubmit "" "$(printf '%q' "$SCRIPTS_DST/guards/solution-hint")" solution-hint
    [[ "$t" == claude ]] && drop_hook PreToolUse guards/script-hint
    # Only useful beside a plugin that trims Read results, so nobody else gets it.
    [[ "$t" == claude ]] && jq -e '.enabledPlugins // {} | to_entries | any(.value == true and (.key | startswith("context-mode")))' "$HK_FILE" >/dev/null 2>&1 \
      && add_hook PreToolUse Read "$(printf '%q' "$SCRIPTS_DST/guards/read-range")" read-range
    # The sweep guard is armed with a Claude session id, so no other CLI can arm it.
    [[ "$t" == claude ]] && add_hook Stop "" "bash $(printf '%q' "$CLAUDE_DIR/skills/vsweep/stop-guard.sh")" vsweep/stop-guard.sh
  done
fi

if ! $DRY_RUN; then
  for t in "${TARGETS[@]}"; do target_info "$t"; print_health_check "$SK"; done
fi

if ! $DRY_RUN; then
  mkdir -p "${REPO_RECORD%/*}"
  printf '%s\n' "$REPO_DIR" >"$REPO_RECORD"
  if (( MOVED > 0 )); then log "WARNING: moved $MOVED of your files aside (see \"backed up\" above); hooks or settings that point at them need checking"; fi
fi
log "Done for: ${TARGETS[*]}."
