#!/bin/bash
# Installs vskills for every AI coding CLI found on this machine. Run it again after a pull to update.
# Usage: ./install.sh [--dry-run] [--lang=en|vi]
# A CLI counts as found when its command is on PATH or its config folder exists (Claude Code always counts). For each one it:
#   - symlinks the skills into the CLI's skills folder (many CLIs share ~/.agents/skills);
#   - links this repo's scripts into ~/.claude/scripts and the job-queue commands into ~/.local/bin;
#   - adds the job-queue hooks where the CLI's hook format is documented (needs jq);
#   - links the CLI's instruction file to your ~/.claude/CLAUDE.md, only when it has none (the repo starter fills in a missing one).
# A file of yours that is in the way is moved aside to <name>.bak.<timestamp>, never deleted.
# --lang picks the skill language: en or vi (SKILL.vi.md). Without it, a vi locale gives Vietnamese, anything else English.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=false
LANG_CHOICE=""
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --lang=*) LANG_CHOICE="${arg#--lang=}" ;;
    -h|--help) sed -n '2,/^$/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "[install] unknown option: $arg (see --help)" >&2; exit 2 ;;
  esac
done
if [[ -z "$LANG_CHOICE" ]]; then
  LANG_CHOICE=en
  case "${LC_ALL:-${LANG:-}}" in vi*) LANG_CHOICE=vi ;; esac
fi
case "$LANG_CHOICE" in
  en|vi) ;;
  *) echo "[install] unsupported --lang=$LANG_CHOICE (use en or vi)" >&2; exit 2 ;;
esac

# target_info <name> — sets SK (skills folder) and MD (instruction file, empty if none)
target_info() {
  case "$1" in
    claude)      SK="$HOME/.claude/skills";          MD="$HOME/.claude/CLAUDE.md" ;;
    codex)       SK="$HOME/.agents/skills";          MD="$HOME/.codex/AGENTS.md" ;;
    gemini)      SK="$HOME/.gemini/skills";          MD="$HOME/.gemini/GEMINI.md" ;;
    copilot)     SK="$HOME/.copilot/skills";         MD="$HOME/.copilot/copilot-instructions.md" ;;
    opencode)    SK="$HOME/.config/opencode/skills"; MD="$HOME/.config/opencode/AGENTS.md" ;;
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
# found <name> — is that CLI on this machine: a command on PATH, or its config folder
found() {
  local -a cmds=() dirs=(); local c d
  case "$1" in
    claude) return 0 ;;
    codex)       cmds=(codex);               dirs=("$HOME/.codex") ;;
    gemini)      cmds=(gemini);              dirs=("$HOME/.gemini") ;;
    copilot)     cmds=(copilot);             dirs=("$HOME/.copilot") ;;
    opencode)    cmds=(opencode);            dirs=("$HOME/.config/opencode") ;;
    kiro)        cmds=(kiro-cli kiro);       dirs=("$HOME/.kiro") ;;
    commandcode) cmds=(cmd commandcode);     dirs=("$HOME/.commandcode") ;;
    qwen)        cmds=(qwen);                dirs=("$HOME/.qwen") ;;
    amp)         cmds=(amp);                 dirs=("$HOME/.config/amp") ;;
    kilo)        cmds=(kilo);                dirs=("$HOME/.config/kilo") ;;
    crush)       cmds=(crush);               dirs=("$HOME/.config/crush") ;;
    zed)         cmds=(zed);                 dirs=("$HOME/.config/zed") ;;
    goose)       cmds=(goose);               dirs=("$HOME/.config/goose") ;;
    droid)       cmds=(droid);               dirs=("$HOME/.factory") ;;
    cline)       cmds=(cline);               dirs=("$HOME/.cline") ;;
    junie)                                   dirs=("$HOME/.junie") ;;
    agents)      cmds=(cursor windsurf warp devin pi); dirs=("$HOME/.agents" "$HOME/.cursor" "$HOME/.codeium" "$HOME/.warp" "$HOME/.config/devin" "$HOME/.pi" "$HOME/.roo") ;;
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
into_repo() { case "$(readlink "$1")" in "$REPO_DIR"/*) return 0 ;; *) return 1 ;; esac; }
link() {
  local src="$1" dst="$2"
  if [[ -L "$dst" && "$(readlink "$dst")" == "$src" ]]; then
    log "up to date: $dst"; return
  elif [[ -L "$dst" ]] && into_repo "$dst"; then
    run rm "$dst"
  elif [[ -e "$dst" || -L "$dst" ]]; then
    run mv "$dst" "$dst.bak.$(date +%Y%m%d%H%M%S)"
    log "backed up existing $dst"
  fi
  run mkdir -p "$(dirname "$dst")"
  run ln -s "$src" "$dst"
  log "linked: $dst → $src"
}

# ── Skills (always installed) ───────────────────────────────────────────────
# SKILL.md itself is symlinked per-file (not the whole dir) so the locale can pick
# SKILL.md (English, default) or SKILL.<lang>.md (e.g. SKILL.vi.md) as the source
# while the destination filename stays exactly "SKILL.md", as Claude Code requires.
SKILLS_SRC="$REPO_DIR/skills"
install_skills() {
  local SKILLS_DST="$1"

  if [[ -d "$SKILLS_SRC" ]]; then
    for skill_dir in "$SKILLS_SRC"/*/; do
      skill_name="$(basename "$skill_dir")"
      # shared reference dirs (e.g. _shared/) are not skills — linked whole, below
      [[ "$skill_name" == _* ]] && continue
      src_file="${skill_dir}SKILL.md"
      if [[ "$LANG_CHOICE" != "en" && -f "${skill_dir}SKILL.$LANG_CHOICE.md" ]]; then
        src_file="${skill_dir}SKILL.$LANG_CHOICE.md"
      fi
      dst_dir="$SKILLS_DST/$skill_name"
      # a dir-level symlink: ours from an older install.sh is dropped, yours is moved aside
      if [[ -L "$dst_dir" ]]; then
        if into_repo "$dst_dir"; then run rm "$dst_dir"; else run mv "$dst_dir" "$dst_dir.bak.$(date +%Y%m%d%H%M%S)"; log "backed up existing $dst_dir"; fi
      fi
      link "$src_file" "$dst_dir/SKILL.md"
      # Everything else a skill ships (references/, scripts/, helper executables such as
      # stop-guard.sh) is linked as is; only SKILL*.md is subject to the language.
      for entry in "${skill_dir}"*; do
        case "${entry##*/}" in SKILL.md|SKILL.*.md|__pycache__) continue ;; esac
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
      skill_name="$(basename "$dst_skill_dir")"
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
      log "removed orphaned skill: $skill_name (no longer in this repo)"
    done
  fi

  # ── Shared reference docs (always installed — skills read these at runtime) ──
  [[ -d "$SKILLS_SRC/_vskills-shared" ]] && link "$SKILLS_SRC/_vskills-shared" "$SKILLS_DST/_vskills-shared"
}
for t in "${TARGETS[@]}"; do target_info "$t"; install_skills "$SK"; done

# ── Post-install health check ───────────────────────────────────────────────
# Looks only at this repo's skills and prints only what is wrong: missing SKILL.md,
# a description over 1024 characters or a body of 500 lines or more.
print_health_check() {
  local SKILLS_DST="$1" skill_dir skill_name md total_lines close_line body_lines desc problems=0 count=0
  for skill_dir in "$SKILLS_SRC"/*/; do
    skill_name="$(basename "$skill_dir")"
    [[ "$skill_name" == _* ]] && continue
    count=$((count + 1))
    md="$SKILLS_DST/$skill_name/SKILL.md"
    if [[ ! -f "$md" ]]; then
      log "health check: $skill_name has no SKILL.md in $SKILLS_DST"; problems=$((problems + 1)); continue
    fi
    total_lines=$(wc -l < "$md" | tr -d ' ')
    close_line=$(awk '/^---$/{n++; if (n==2) { print NR; exit }}' "$md")
    body_lines=$(( ${close_line:-0} > 0 ? total_lines - close_line : total_lines ))
    desc=$(awk '/^---$/{n++; next} n==1' "$md" | grep '^description:' | head -1 | sed -E 's/^description:[[:space:]]*//; s/^"(.*)"$/\1/' || true)
    if (( ${#desc} == 0 || ${#desc} > 1024 || body_lines >= 500 )); then
      log "health check: $skill_name: description ${#desc} chars, body $body_lines lines"; problems=$((problems + 1))
    fi
  done
  log "health check: $((count - problems))/$count skills OK in $SKILLS_DST"
}

# ── Scripts: this repo's scripts, and the job-queue commands on PATH ────────
SCRIPTS_SRC="$REPO_DIR/scripts"
SCRIPTS_DST="$HOME/.claude/scripts"
for script_dir in "$SCRIPTS_SRC"/*/; do
  link "${script_dir%/}" "$SCRIPTS_DST/$(basename "$script_dir")"
done
for bin in jobq stepper lint-script; do
  link "$SCRIPTS_DST/job-queue/$bin" "$HOME/.local/bin/$bin"
done
case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) log "add ~/.local/bin to your PATH so the jobq command is found" ;; esac

# ── Instruction files: ~/.claude/CLAUDE.md is the one source ─────────────────
# Other CLIs link to it so every one follows the same rules and an edit reaches all. A file a CLI already has is kept.
RULES_SRC="$HOME/.claude/CLAUDE.md"
if [[ ! -e "$RULES_SRC" ]]; then
  run mkdir -p "$HOME/.claude"
  run cp "$REPO_DIR/claude-md/CLAUDE.md" "$RULES_SRC"
  if $DRY_RUN; then echo "[dry-run] append claude-md/jobq-rules.md to $RULES_SRC"
  else { echo; cat "$REPO_DIR/claude-md/jobq-rules.md"; } >> "$RULES_SRC"; fi
  log "created $RULES_SRC from the repo starter"
fi
for t in "${TARGETS[@]}"; do
  target_info "$t"
  [[ -n "$MD" && "$MD" != "$RULES_SRC" ]] || continue
  if [[ "$MD" -ef "$RULES_SRC" ]]; then log "up to date: $MD"
  elif [[ -e "$MD" || -L "$MD" ]]; then log "kept your $MD"
  else
    run mkdir -p "$(dirname "$MD")"
    run ln -s "$RULES_SRC" "$MD"
    log "linked: $MD → $RULES_SRC"
  fi
done

# ── Hooks: merged into each CLI's own hook config, keeping a .bak copy ──────
# hook_info <target> — sets HK_FILE (hook config, empty = no documented hook format), HK_PATH (jq path to the
# events object) and HK_BASH (the shell tool's matcher name, which differs per CLI).
hook_info() {
  case "$1" in
    claude)      HK_FILE="$HOME/.claude/settings.json";      HK_PATH='["hooks"]'; HK_BASH=Bash ;;
    codex)       HK_FILE="$HOME/.codex/hooks.json";          HK_PATH='["hooks"]'; HK_BASH=Bash ;;
    commandcode) HK_FILE="$HOME/.commandcode/settings.json"; HK_PATH='["hooks"]'; HK_BASH=shell ;;
    droid)       HK_FILE="$HOME/.factory/hooks.json";        HK_PATH='[]';        HK_BASH=Execute ;;
    *)           HK_FILE="" ;;
  esac
}
# write_json <file> <current> <new> <what> — writes new over file (backing it up) unless nothing changed.
write_json() {
  local file="$1" current="$2" new="$3" what="$4"
  if [[ "$(printf '%s' "$current" | jq -cS .)" == "$(printf '%s' "$new" | jq -cS .)" ]]; then
    log "hooks: $what already in $file"; return
  fi
  if $DRY_RUN; then echo "[dry-run] add $what to $file"; return; fi
  mkdir -p "$(dirname "$file")"
  [[ -f "$file" ]] && cp -p "$file" "$file.bak.$(date +%Y%m%d%H%M%S)"
  printf '%s\n' "$new" > "$file"
  log "hooks: added $what to $file"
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
# OpenCode takes hooks as a JavaScript plugin, listed in its config.
add_opencode_plugin() {
  local file="$HOME/.config/opencode/opencode.json" plugin="$SCRIPTS_DST/job-queue/opencode-plugin" current new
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
    add_hook Stop "" "$(printf '%q' "$SCRIPTS_DST/job-queue/jobq-stop-guard")" jobq-stop-guard
    # The sweep guard is armed with a Claude session id, so no other CLI can arm it.
    [[ "$t" == claude ]] && add_hook Stop "" "bash $(printf '%q' "$HOME/.claude/skills/vsweep/stop-guard.sh")" vsweep/stop-guard.sh
  done
fi

if ! $DRY_RUN; then
  for t in "${TARGETS[@]}"; do target_info "$t"; print_health_check "$SK"; done
fi

log "Done for: ${TARGETS[*]}. (lang: $LANG_CHOICE)"
