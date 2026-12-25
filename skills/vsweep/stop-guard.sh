#!/bin/bash
# Stop hook for vsweep: while this session's run is armed and before its deadline, nudge once per stop.
# Armed by the skill via ~/.claude/vsweep-active-<session id>
# (line 1: absolute state file path, line 2: deadline epoch). One file per session, so a sweep
# never blocks another session. Fail-open: any missing or invalid input allows the stop.
#
# Enable: add to ~/.claude/settings.json under "hooks":
#   "Stop": [{ "hooks": [{ "type": "command", "command": "bash ~/.claude/skills/vsweep/stop-guard.sh" }] }]
# Cancel every run early: rm ~/.claude/vsweep-active-*

input=$(cat)
# Keys are matched unescaped, so the same text quoted inside a message string never counts.
sid=$(printf '%s' "$input" | grep -Eo '"session_id"[[:space:]]*:[[:space:]]*"[A-Za-z0-9_-]+"' | head -n 1 | sed 's/"$//; s/.*"//')
[ -n "$sid" ] || exit 0
ptr="$HOME/.claude/vsweep-active-$sid"
[ -f "$ptr" ] || exit 0

# A stop that already follows a nudge is allowed, so it never loops.
printf '%s' "$input" | grep -Eq '"stop_hook_active"[[:space:]]*:[[:space:]]*true' && exit 0
# background_tasks: a running agent wakes the session by itself; nudging now only burns a turn.
printf '%s' "$input" | grep -Eq '"type"[[:space:]]*:[[:space:]]*"(subagent|workflow)"' && exit 0

state=$(sed -n 1p "$ptr")
deadline=$(sed -n 2p "$ptr")
case "$deadline" in '' | *[!0-9]*) rm -f "$ptr"; exit 0 ;; esac
now=$(date +%s)
[ "$now" -ge "$deadline" ] && { rm -f "$ptr"; exit 0; }
[ -f "$state" ] || exit 0

left=$(( (deadline - now) / 60 ))
# Queue nearly empty or no recent survey: the run is drifting into small work, so ask for a full re-read.
open=$(awk '/^##/ { skip = /Pending decisions/ } !skip && /^[[:space:]]*- \[ \]/ { n++ } END { print n+0 }' "$state")
last=$(sed -n 's/^survey: \([0-9][0-9]*\).*/\1/p' "$state" | tail -n 1)
survey=''
if [ "$open" -lt 3 ] || [ $(( now - ${last:-0} )) -gt 5400 ]; then
  survey=' A survey wave is due (see Survey waves in the skill): fresh agents re-read the whole work, memory, plans and user messages, research outside and use the result as the user, then add substantial items.'
fi
# Escape backslash and double quote so a path containing them cannot break the JSON.
esc() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
printf '{"decision":"block","reason":"vsweep has %s minutes left until its deadline.%s Read %s and dispatch the next area without waiting to be reminded: first any requirement from the user plans and messages still missing or shallow, and any local tool that fits a gap but sits unused. If every item is done, run the request again from the prompt file with a new lens. Only if every remaining item waits on the user, hand off: delete %s and stop."}\n' "$left" "$survey" "$(esc "$state")" "$(esc "$ptr")"
exit 0
