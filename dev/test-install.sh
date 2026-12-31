#!/usr/bin/env bash
# Runs install.sh against a throwaway HOME, from a repo path holding a quote and a space.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
REPO="$TMP/it's a repo"
export HOME="$TMP/it's home"
# these would send the installer outside the throwaway HOME
unset CLAUDE_CONFIG_DIR CODEX_HOME XDG_CONFIG_HOME XDG_STATE_HOME
mkdir -p "$REPO" "$HOME"
cp -R "$ROOT/install.sh" "$ROOT/skills" "$ROOT/claude-md" "$ROOT/tools" "$REPO/"
fail() { echo "FAIL test-install: $*" >&2; exit 1; }
# A bare PATH plus stub commands, so only the CLIs this test names count as found, never ones on the machine running it.
mkdir -p "$TMP/bin"; for c in gemini copilot opencode kiro-cli cmd codex droid; do : >"$TMP/bin/$c"; chmod +x "$TMP/bin/$c"; done
printf '#!/bin/sh\necho "opencode v${OPENCODE_STUB_VERSION:-2.0.0}"\n' >"$TMP/bin/opencode"
PATH_TEST="$TMP/bin:/usr/bin:/bin"
install() { PATH="$PATH_TEST" bash "$REPO/install.sh" "$@" >"$TMP/log" 2>&1 || { cat "$TMP/log" >&2; fail "install.sh $*"; }; }

# Only the CLIs found on the machine are installed: Claude Code always, the rest by their config folder.
PATH_TEST=/usr/bin:/bin
install --dry-run
[[ -z "$(ls -A "$HOME")" ]] || fail "dry run wrote into HOME"
grep -qE '^\[install\] (linked|backed up|removed|created)' "$TMP/log" && fail "dry run reports changes it did not make"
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
# A skill folder you linked yourself leaves the skills folder, or the CLI would load it twice.
mkdir -p "$HOME/dotfiles/vspecs"; echo mine >"$HOME/dotfiles/vspecs/SKILL.md"
rm -rf "$SKILLS/vspecs"; ln -s ../../dotfiles/vspecs "$SKILLS/vspecs"
# Per-skill folders and helper files of any kind are linked.
mkdir -p "$REPO/skills/vplan/scripts" "$REPO/skills/vplan/hooks"; echo x >"$REPO/skills/vplan/check-plan"; chmod +x "$REPO/skills/vplan/check-plan"
install
[[ "$(cat "$SKILLS"/vplan/SKILL.md.bak.*)" == mine ]] || fail "foreign symlink not backed up"
[[ -x "$SKILLS/vplan/check-plan" && -L "$SKILLS/vplan/scripts" && -L "$SKILLS/vplan/hooks" ]] || fail "skill helpers not linked"
grep -q 'skills OK' "$TMP/log" || fail "health check summary missing"
[[ -z "$(find "$SKILLS" -maxdepth 1 -name 'vspecs.*')" && "$(cat "$SKILLS".bak/vspecs.*/SKILL.md)" == mine ]] || fail "your linked skill folder was not moved out of the skills folder intact"
rm "$REPO/skills/vplan/check-plan"; install
[[ ! -L "$SKILLS/vplan/check-plan" ]] || fail "link to a removed helper not cleaned"
PATH="$PATH_TEST" bash "$REPO/install.sh" --target=all >"$TMP/out" 2>&1 && fail "options that no longer exist must be refused"
grep -q 'unknown option' "$TMP/out" || fail "unknown option gives no usage message"
# Someone who installed the removed Vietnamese skills: the links now dangle, and a re-run must repoint them, with no backup.
for dir in .claude .gemini; do ln -sfn "$REPO/skills/vcook/SKILL.vi.md" "$HOME/$dir/skills/vcook/SKILL.md"; done
LANG=vi_VN.UTF-8 install
for dir in .claude .gemini; do
  [[ "$(readlink "$HOME/$dir/skills/vcook/SKILL.md")" == "$REPO/skills/vcook/SKILL.md" && -f "$HOME/$dir/skills/vcook/SKILL.md" ]] || fail "old Vietnamese link not repointed in $dir"
  [[ -z "$(find "$HOME/$dir/skills/vcook" -name '*.bak.*')" ]] || fail "old Vietnamese link backed up instead of replaced"
done

# Your skills or scripts folder linked into the repo: source and destination are the same files.
export HOME="$TMP/h1"; mkdir -p "$HOME/.claude"
ln -s "$REPO/skills" "$HOME/.claude/skills"; ln -s "$REPO/tools" "$HOME/.claude/scripts"
install; install
[[ -f "$REPO/skills/vcook/SKILL.md" && ! -L "$REPO/skills/vcook/SKILL.md" && -d "$REPO/tools/guards" && ! -L "$REPO/tools/guards" ]] || fail "installing through a link into the repo destroyed it"
[[ -z "$(find "$REPO" -name '*.bak.*')" ]] || fail "repo files were backed up as yours"

# A tools folder of your own with the same name stays in place.
export HOME="$TMP/h2"; mkdir -p "$HOME/.claude/scripts/guards"; echo mine >"$HOME/.claude/scripts/guards/my-hook"
install; install
[[ ! -L "$HOME/.claude/scripts/guards" && "$(cat "$HOME/.claude/scripts/guards/my-hook")" == mine && -x "$HOME/.claude/scripts/guards/related-guard" ]] || fail "your scripts folder was moved away"

# Relocated config folders.
export HOME="$TMP/h3"; mkdir -p "$HOME"
CLAUDE_CONFIG_DIR="$HOME/cc" CODEX_HOME="$HOME/cx" XDG_CONFIG_HOME="$HOME/xdg" install
[[ -f "$HOME/cc/skills/vcook/SKILL.md" && -f "$HOME/cc/CLAUDE.md" && ! -e "$HOME/.claude/skills" && -f "$HOME/cx/AGENTS.md" && -f "$HOME/xdg/opencode/skills/vcook/SKILL.md" ]] || fail "relocated config folders ignored"
if PATH="$PATH_TEST" command -v jq >/dev/null; then
  [[ -f "$HOME/cc/settings.json" && -f "$HOME/cx/hooks.json" && -f "$HOME/xdg/opencode/opencode.json" ]] || fail "hooks not written to the relocated folders"
fi

# A moved repo: its old links are repointed, not backed up, and removed skills still get cleaned.
export HOME="$TMP/h6"; mkdir -p "$HOME"
cp -R "$REPO" "$TMP/first"; SECOND="$TMP/second"
PATH="$PATH_TEST" bash "$TMP/first/install.sh" >"$TMP/log" 2>&1
mv "$TMP/first" "$SECOND"; gone="$(cd "$SECOND/skills" && ls -d v* | head -n 1)"; rm -rf "$SECOND/skills/$gone"
PATH="$PATH_TEST" bash "$SECOND/install.sh" >"$TMP/log" 2>&1 || fail "install from the moved repo"
[[ -z "$(find "$HOME" -name '*.bak.*' -type l)" && ! -e "$HOME/.claude/skills/$gone" && ! -L "$HOME/.claude/skills/$gone/SKILL.md" && -x "$HOME/.local/bin/jobq" ]] || fail "moved repo left dead links"
[[ -z "$(find "$HOME/.claude" "$HOME/.agents" -type l ! -exec test -e {} \; -print)" ]] || fail "moved repo left dead links"

# A common command name alone is not the AI CLI.
export HOME="$TMP/h7"; mkdir -p "$HOME"
: >"$TMP/bin/goose"; chmod +x "$TMP/bin/goose"; install
grep -q 'Done for:.*goose' "$TMP/log" && fail "goose detected without its config folder"
rm "$TMP/bin/goose"

# Hooks: merged into each documented hook config, once, with the shell tool's own matcher name.
HOOKS=""
if ! PATH="$PATH_TEST" command -v jq >/dev/null; then
  [[ -z "${CI:-}" ]] || fail "jq not found, the hook checks cannot run"
  echo "SKIP hook checks: jq not found"; HOOKS=" (hook checks skipped)"
else
  export HOME="$TMP/h4"; mkdir -p "$HOME/.codex" "$HOME/.factory" "$HOME/.commandcode" "$HOME/.config/opencode"
  echo '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"echo mine"}]}]}}' >"$HOME/.codex/hooks.json"
  echo '{not json' >"$HOME/.factory/hooks.json"
  mkdir -p "$HOME/.claude"; # settings.json as an older install left it: the retired script-hint hook, alone and beside the user's own.
  echo '{"model":"mine","hooks":{"PreToolUse":[{"matcher":"Write|Edit","hooks":[{"type":"command","command":"/x/scripts/guards/script-hint"}]},{"matcher":"Write","hooks":[{"type":"command","command":"/x/scripts/guards/script-hint"},{"type":"command","command":"echo mine"}]}]}}' >"$HOME/.claude/settings.json"
  original="$(jq -cS . "$HOME/.claude/settings.json")"
  echo '{"plugins":["context-mode"]}' >"$HOME/.config/opencode/opencode.json"
  install
  jq -e '[.hooks.PreToolUse[].hooks[].command] | length == 3 and any(contains("echo mine")) and any(contains("jobq-guard")) and any(contains("related-guard"))' "$HOME/.codex/hooks.json" >/dev/null || fail "codex hooks not merged beside the user's own"
  jq -e '.hooks.PreToolUse[0].matcher == "shell" and (.hooks.Stop | length == 1)' "$HOME/.commandcode/settings.json" >/dev/null || fail "commandcode hooks wrong"
  jq -e '.hooks.Stop | length == 2' "$HOME/.claude/settings.json" >/dev/null || fail "claude should get jobq and vsweep Stop hooks"
  [[ "$(cat "$HOME"/.claude/settings.json.bak.* | jq -cS .)" == "$original" ]] || fail "the backup does not hold your original settings"
  grep -q read-range "$HOME/.claude/settings.json" && fail "read-range added without the plugin it is for"
  ( export HOME="$TMP/h4b"; mkdir -p "$HOME/.claude"; echo '{"enabledPlugins":{"context-mode@any":true}}' >"$HOME/.claude/settings.json"
    for _ in 1 2; do PATH="$PATH_TEST" bash "$REPO/install.sh" >/dev/null 2>&1; done
    [[ "$(grep -c guards/read-range "$HOME/.claude/settings.json")" == 1 ]] ) || fail "read-range not added once beside the plugin it is for"
  jq -e '[.hooks.PreToolUse[].hooks[].command] | any(endswith("guards/script-hint")) | not' "$HOME/.claude/settings.json" >/dev/null || fail "stale script-hint hook not removed"
  jq -e '.model == "mine" and ([.hooks.PreToolUse[] | select(.matcher == "Write")] | length == 1 and .[0].hooks == [{type: "command", command: "echo mine"}]) and ([.hooks.PreToolUse[] | select(.matcher == "Write|Edit")] | length == 0)' "$HOME/.claude/settings.json" >/dev/null || fail "removing the stale hook touched the user's own"
  jq -e '.hooks.UserPromptSubmit | length == 1' "$HOME/.claude/settings.json" >/dev/null || fail "claude should get the solution hint hook"
  jq -e '.plugins | length == 2 and .[0] == "context-mode" and (.[1] | endswith("job-queue/opencode-plugin"))' "$HOME/.config/opencode/opencode.json" >/dev/null || fail "opencode plugin not added beside the user's"
  [[ "$(cat "$HOME/.factory/hooks.json")" == '{not json' ]] || fail "invalid hook file was touched"
  rm "$HOME/.factory/hooks.json"
  install
  jq -e '.PreToolUse[0].matcher == "Execute"' "$HOME/.factory/hooks.json" >/dev/null || fail "droid hooks wrong"
  jq -e '.hooks.Stop | length == 2' "$HOME/.claude/settings.json" >/dev/null || fail "second run added hooks again"
  jq -e '[.hooks.PreToolUse[].hooks[].command] | length == 3' "$HOME/.codex/hooks.json" >/dev/null || fail "codex hooks duplicated"
  jq -e '.plugins | length == 2' "$HOME/.config/opencode/opencode.json" >/dev/null || fail "opencode plugin duplicated"
fi
if PATH="$PATH_TEST" command -v jq >/dev/null; then
  # A read-only hook file is reported and the other CLIs still get their hooks. OpenCode 1 gets no plugin.
  export HOME="$TMP/h8"; mkdir -p "$HOME/.codex" "$HOME/.claude" "$HOME/.config/opencode"
  echo '{}' >"$HOME/.claude/settings.json"; chmod a-w "$HOME/.claude/settings.json"
  plugin="$HOME/.claude/scripts/job-queue/opencode-plugin"
  jq -n --arg p "$plugin" '{plugins: [$p], model: "mine"}' >"$HOME/.config/opencode/opencode.json"
  OPENCODE_STUB_VERSION=1.4.0 install
  [[ -f "$HOME/.codex/hooks.json" ]] || fail "a read-only hook file stopped the install"
  [[ -w "$HOME/.claude/settings.json" ]] || grep -q 'read-only' "$TMP/log" || fail "read-only hook file not reported"
  jq -e '.model == "mine" and (has("plugins") | not)' "$HOME/.config/opencode/opencode.json" >/dev/null || fail "OpenCode 1 config still holds the plugins key"
fi

# A CLAUDE.md link whose target is not there yet (dotfiles not checked out) must not stop the install.
export HOME="$TMP/h5"; mkdir -p "$HOME/.claude"; ln -s "$TMP/absent/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
install
[[ -L "$HOME/.claude/CLAUDE.md" && ! -e "$TMP/absent" ]] && grep -q 'broken link' "$TMP/log" && grep -q '] Done for' "$TMP/log" || fail "broken CLAUDE.md link mishandled"
echo "PASS test-install$HOOKS"
