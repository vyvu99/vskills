#!/usr/bin/env bash
# Runs install.sh against a throwaway HOME, from a repo path holding a quote and a space.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
REPO="$TMP/it's a repo"
export HOME="$TMP/it's home"
mkdir -p "$REPO" "$HOME"
cp -R "$ROOT/install.sh" "$ROOT/skills" "$ROOT/claude-md" "$ROOT/scripts" "$REPO/"
fail() { echo "FAIL test-install: $*" >&2; exit 1; }
install() { bash "$REPO/install.sh" "$@" >"$TMP/log" 2>&1 || { cat "$TMP/log" >&2; fail "install.sh $*"; }; }

install --dry-run --target=all --with-rules
[[ -z "$(ls -A "$HOME")" ]] || fail "dry run wrote into HOME"

install --target=all --with-rules
for dir in .claude .agents .gemini .copilot .config/opencode .kiro .commandcode .cline .junie; do
  [[ -L "$HOME/$dir/skills/vcook/SKILL.md" && -f "$HOME/$dir/skills/vcook/SKILL.md" ]] || fail "vcook not linked in $dir"
done

# A skill removed from the repo: its links go, the user's own file stays.
SKILLS="$HOME/.claude/skills"
echo mine >"$SKILLS/vci/notes.txt"
rm -rf "$REPO/skills/vci" "$REPO/skills/vrollback"
install
[[ -f "$SKILLS/vci/notes.txt" && ! -L "$SKILLS/vci/SKILL.md" ]] || fail "orphan with user file handled wrongly"
[[ ! -e "$SKILLS/vrollback" ]] || fail "empty orphan not removed"
# Your own symlinks (e.g. into dotfiles) are moved aside, never deleted.
mkdir -p "$SKILLS/vplan" "$HOME/dotfiles"; echo mine >"$HOME/dotfiles/vplan.md"
ln -sf "$HOME/dotfiles/vplan.md" "$SKILLS/vplan/SKILL.md"
# Per-skill folders and helper files of any kind are linked; SKILL*.md is not copied through.
mkdir -p "$REPO/skills/vplan/scripts" "$REPO/skills/vplan/hooks"; echo x >"$REPO/skills/vplan/check-plan"; chmod +x "$REPO/skills/vplan/check-plan"
install
[[ "$(cat "$SKILLS"/vplan/SKILL.md.bak.*)" == mine ]] || fail "foreign symlink not backed up"
[[ -x "$SKILLS/vplan/check-plan" && -L "$SKILLS/vplan/scripts" && -L "$SKILLS/vplan/hooks" ]] || fail "skill helpers not linked"
[[ ! -e "$SKILLS/vplan/SKILL.vi.md" ]] || fail "SKILL.vi.md must not be linked"
grep -q 'skills OK' "$TMP/log" || fail "health check summary missing"
rm "$REPO/skills/vplan/check-plan"; install
[[ ! -L "$SKILLS/vplan/check-plan" ]] || fail "link to a removed helper not cleaned"
"$REPO/install.sh" --target= >"$TMP/out" 2>&1 && fail "empty --target must fail"
grep -q 'is empty' "$TMP/out" || fail "empty --target gives no usage message"
# jobq rules are part of the starter only together with --with-scripts.
export HOME="$TMP/h2"; mkdir -p "$HOME"; install --with-rules
grep -q 'jobq' "$HOME/.claude/CLAUDE.md" && fail "jobq rules installed without --with-scripts"
export HOME="$TMP/h3"; mkdir -p "$HOME"; install --with-rules --with-scripts
grep -q 'jobq run' "$HOME/.claude/CLAUDE.md" || fail "jobq rules missing with --with-scripts"
# Hooks: merged into each documented hook config, once, with the shell tool's own matcher name.
if command -v jq >/dev/null; then
  export HOME="$TMP/h4"; mkdir -p "$HOME/.codex" "$HOME/.factory"
  echo '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo mine"}]}]}}' >"$HOME/.codex/hooks.json"
  echo '{not json' >"$HOME/.factory/hooks.json"
  install --target=claude,codex,commandcode,droid,opencode --with-scripts --with-hooks
  jq -e '[.hooks.PreToolUse[].hooks[].command] | length == 2 and any(contains("echo mine")) and any(contains("jobq-guard"))' "$HOME/.codex/hooks.json" >/dev/null || fail "codex hooks not merged beside the user's own"
  jq -e '.hooks.PreToolUse[0].matcher == "shell" and (.hooks.Stop | length == 1)' "$HOME/.commandcode/settings.json" >/dev/null || fail "commandcode hooks wrong"
  jq -e '.hooks.Stop | length == 2' "$HOME/.claude/settings.json" >/dev/null || fail "claude should get jobq and vsweep Stop hooks"
  [[ "$(cat "$HOME/.factory/hooks.json")" == '{not json' ]] || fail "invalid hook file was touched"
  grep -q 'no documented hook format for opencode' "$TMP/log" || fail "opencode skip not reported"
  rm "$HOME/.factory/hooks.json"
  install --target=claude,codex,commandcode,droid --with-scripts --with-hooks
  jq -e '.PreToolUse[0].matcher == "Execute"' "$HOME/.factory/hooks.json" >/dev/null || fail "droid hooks wrong"
  jq -e '.hooks.Stop | length == 2' "$HOME/.claude/settings.json" >/dev/null || fail "second run added hooks again"
  jq -e '[.hooks.PreToolUse[].hooks[].command] | length == 2' "$HOME/.codex/hooks.json" >/dev/null || fail "codex hooks duplicated"
fi
echo "PASS test-install"
