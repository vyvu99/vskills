#!/bin/bash
# Symlink skills (+ optionally scripts, starter rules) into ~/.claude,
# and remove any previously-installed skill symlinks whose source was since
# deleted from this repo.
# Usage: ./install.sh [--dry-run] [--with-scripts] [--with-rules] [--lang=en|vi] [--target=<list>] [--help]
# --target: comma list of claude (default), codex, gemini, copilot, opencode, kiro, commandcode, agents, all.
#   Each links the skills into that CLI's skills folder; --with-rules replaces that CLI's instruction file
#   (CLAUDE.md / AGENTS.md / GEMINI.md / copilot-instructions.md) with your ~/.claude/CLAUDE.md (the repo starter if you have none), keeping a .bak copy.
#   codex and agents both use ~/.agents/skills, the shared folder several other CLIs also read.

set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DRY_RUN=false
WITH_SCRIPTS=false
WITH_RULES=false
LANG_CHOICE=en
TARGET=claude
for arg in "$@"; do
  case "$arg" in
    --dry-run) DRY_RUN=true ;;
    --with-scripts) WITH_SCRIPTS=true ;;
    --with-rules) WITH_RULES=true ;;
    --lang=*) LANG_CHOICE="${arg#--lang=}" ;;
    --target=*) TARGET="${arg#--target=}" ;;
    -h|--help) sed -n '2,/^$/p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "[install] unknown option: $arg (see --help)" >&2; exit 2 ;;
  esac
done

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
    agents)      SK="$HOME/.agents/skills";          MD="" ;;
    *) return 1 ;;
  esac
}
[[ "$TARGET" == all ]] && TARGET="claude,codex,gemini,copilot,opencode,kiro,commandcode"
[[ -n "${TARGET//,/}" ]] || { echo "[install] --target= is empty (use claude, codex, gemini, copilot, opencode, kiro, commandcode, agents or all; see --help)" >&2; exit 2; }
IFS=',' read -ra TARGETS <<< "$TARGET"
for t in "${TARGETS[@]}"; do
  target_info "$t" || { echo "[install] unsupported --target=$t (use claude, codex, gemini, copilot, opencode, kiro, commandcode, agents or all)" >&2; exit 2; }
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
# SKILL.md itself is symlinked per-file (not the whole dir) so --lang can pick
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
      # stop-guard.sh) is linked as is; only SKILL*.md is subject to --lang.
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
# ── Webapp (always installed — vspecs starts it from here) ──
[[ -d "$REPO_DIR/web" ]] && link "$REPO_DIR/web" "$HOME/.claude/vskills-web"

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

# ── Scripts (opt-in — personal lint rules, may not fit your codebase) ──────
if $WITH_SCRIPTS; then
  SCRIPTS_SRC="$REPO_DIR/scripts"
  SCRIPTS_DST="$HOME/.claude/scripts"

  if [[ -d "$SCRIPTS_SRC" ]]; then
    for script_dir in "$SCRIPTS_SRC"/*/; do
      name="$(basename "$script_dir")"
      link "${script_dir%/}" "$SCRIPTS_DST/$name"
    done
    # job-queue ships commands meant to be on PATH (the queue, the step runner, the script linter).
    if [[ -d "$SCRIPTS_SRC/job-queue" ]]; then
      for bin in jobq stepper lint-script; do
        link "$SCRIPTS_DST/job-queue/$bin" "$HOME/.local/bin/$bin"
      done
      log "job-queue: make sure ~/.local/bin is on PATH, then add the jobq-guard hook to ~/.claude/settings.json (see scripts/job-queue/README.md)"
    fi
  fi
else
  log "skipped scripts/ (lint rules) — pass --with-scripts to install"
fi

# ── Rules (opt-in; replaces each target's instruction file after backing it up) ──
# Source is your own ~/.claude/CLAUDE.md so every CLI follows the same rules; the repo's
# starter is only the fallback for a user who has none yet.
# Copied, not symlinked: this is a personal file you're meant to edit right
# away, not something that should silently change when the repo updates.
if $WITH_RULES; then
  STARTER_SRC="$REPO_DIR/claude-md/CLAUDE.md"
  RULES_SRC="$HOME/.claude/CLAUDE.md"
  [[ -f "$RULES_SRC" ]] || RULES_SRC="$STARTER_SRC"
  for t in "${TARGETS[@]}"; do
    target_info "$t"
    [[ -n "$MD" ]] || { log "no instruction file for target $t — skipping its rules"; continue; }
    # The source can be the target itself (claude); moving it aside would delete the rules we copy from.
    [[ "$MD" -ef "$RULES_SRC" ]] && { log "up to date: $MD is the rules source"; continue; }
    # Passing --with-rules is the explicit choice to replace; the old file is moved aside, not deleted.
    if [[ -e "$MD" ]]; then
      run mv "$MD" "$MD.bak.$(date +%Y%m%d%H%M%S)"
      log "backed up existing $MD"
    fi
    run mkdir -p "$(dirname "$MD")"
    run cp "$RULES_SRC" "$MD"
    log "copied $RULES_SRC → $MD (edit freely, not synced)"
    # The job queue rules only make sense when jobq is installed; your own CLAUDE.md is never altered.
    if $WITH_SCRIPTS && [[ "$RULES_SRC" == "$STARTER_SRC" ]]; then
      if $DRY_RUN; then echo "[dry-run] append claude-md/jobq-rules.md to $MD"
      else { echo; cat "$REPO_DIR/claude-md/jobq-rules.md"; } >> "$MD"; fi
    fi
  done
else
  log "skipped starter rules — pass --with-rules to install (replaces your existing instruction file, keeping a .bak copy)"
fi

if ! $DRY_RUN; then
  for t in "${TARGETS[@]}"; do target_info "$t"; print_health_check "$SK"; done
fi

log "Done. (lang: $LANG_CHOICE)"
