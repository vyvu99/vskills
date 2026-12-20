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
# A bare PATH plus stub commands, so only the CLIs this test names count as found, never ones on the machine running it.
mkdir -p "$TMP/bin"; for c in gemini copilot opencode kiro-cli cmd codex droid; do : >"$TMP/bin/$c"; chmod +x "$TMP/bin/$c"; done
PATH_TEST="$TMP/bin:/usr/bin:/bin"
install() { PATH="$PATH_TEST" bash "$REPO/install.sh" "$@" >"$TMP/log" 2>&1 || { cat "$TMP/log" >&2; fail "install.sh $*"; }; }

# Only the CLIs found on the machine are installed: Claude Code always, the rest by their config folder.
PATH_TEST=/usr/bin:/bin
install --dry-run
[[ -z "$(ls -A "$HOME")" ]] || fail "dry run wrote into HOME"
mkdir -p "$HOME/.gemini" "$HOME/.commandcode" "$HOME/.codex"
install
[[ ! -e "$HOME/.gemini/skills" && ! -e "$HOME/.codex/hooks.json" ]] || fail "installed for a CLI whose command is not there"
rm -rf "$HOME/.gemini" "$HOME/.commandcode" "$HOME/.codex"
PATH_TEST="$TMP/bin:/usr/bin:/bin"

mkdir -p "$HOME/.agents" "$HOME/.gemini" "$HOME/.copilot" "$HOME/.config/opencode" "$HOME/.kiro" "$HOME/.commandcode" "$HOME/.cline" "$HOME/.junie"
install
for dir in .claude .agents .gemini .copilot .config/opencode .kiro .commandcode .cline .junie; do
  [[ -L "$HOME/$dir/skills/vcook/SKILL.md" && -f "$HOME/$dir/skills/vcook/SKILL.md" ]] || fail "vcook not linked in $dir"
done

# One instruction file feeds every CLI; one that already has its own is kept.
grep -q 'jobq run' "$HOME/.claude/CLAUDE.md" || fail "starter rules with jobq missing"
[[ "$HOME/.gemini/GEMINI.md" -ef "$HOME/.claude/CLAUDE.md" ]] || fail "gemini instruction file not linked to CLAUDE.md"
rm "$HOME/.junie/AGENTS.md"; echo mine >"$HOME/.junie/AGENTS.md"
install
[[ "$(cat "$HOME/.junie/AGENTS.md")" == mine && ! -L "$HOME/.junie/AGENTS.md" ]] || fail "existing instruction file overwritten"
[[ -x "$HOME/.local/bin/jobq" ]] || fail "jobq not on PATH folder"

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
PATH="$PATH_TEST" bash "$REPO/install.sh" --target=all >"$TMP/out" 2>&1 && fail "options that no longer exist must be refused"
grep -q 'unknown option' "$TMP/out" || fail "unknown option gives no usage message"
PATH="$PATH_TEST" bash "$REPO/install.sh" --lang=xx >"$TMP/out" 2>&1 && fail "unsupported --lang must be refused"
install --lang=vi
[[ "$(readlink "$HOME/.claude/skills/vcook/SKILL.md")" == */skills/vcook/SKILL.vi.md ]] || fail "--lang=vi did not link the Vietnamese skill"
install --lang=en
[[ "$(readlink "$HOME/.claude/skills/vcook/SKILL.md")" == */skills/vcook/SKILL.md ]] || fail "--lang=en did not link the English skill"

# Hooks: merged into each documented hook config, once, with the shell tool's own matcher name.
if command -v jq >/dev/null; then
  export HOME="$TMP/h4"; mkdir -p "$HOME/.codex" "$HOME/.factory" "$HOME/.commandcode" "$HOME/.config/opencode"
  echo '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo mine"}]}]}}' >"$HOME/.codex/hooks.json"
  echo '{not json' >"$HOME/.factory/hooks.json"
  echo '{"plugins":["context-mode"]}' >"$HOME/.config/opencode/opencode.json"
  install
  jq -e '[.hooks.PreToolUse[].hooks[].command] | length == 3 and any(contains("echo mine")) and any(contains("jobq-guard")) and any(contains("related-guard"))' "$HOME/.codex/hooks.json" >/dev/null || fail "codex hooks not merged beside the user's own"
  jq -e '.hooks.PreToolUse[0].matcher == "shell" and (.hooks.Stop | length == 1)' "$HOME/.commandcode/settings.json" >/dev/null || fail "commandcode hooks wrong"
  jq -e '.hooks.Stop | length == 2' "$HOME/.claude/settings.json" >/dev/null || fail "claude should get jobq and vsweep Stop hooks"
  jq -e '.plugins | length == 2 and .[0] == "context-mode" and (.[1] | endswith("job-queue/opencode-plugin"))' "$HOME/.config/opencode/opencode.json" >/dev/null || fail "opencode plugin not added beside the user's"
  [[ "$(cat "$HOME/.factory/hooks.json")" == '{not json' ]] || fail "invalid hook file was touched"
  rm "$HOME/.factory/hooks.json"
  install
  jq -e '.PreToolUse[0].matcher == "Execute"' "$HOME/.factory/hooks.json" >/dev/null || fail "droid hooks wrong"
  jq -e '.hooks.Stop | length == 2' "$HOME/.claude/settings.json" >/dev/null || fail "second run added hooks again"
  jq -e '[.hooks.PreToolUse[].hooks[].command] | length == 3' "$HOME/.codex/hooks.json" >/dev/null || fail "codex hooks duplicated"
  jq -e '.plugins | length == 2' "$HOME/.config/opencode/opencode.json" >/dev/null || fail "opencode plugin duplicated"
fi
echo "PASS test-install"
