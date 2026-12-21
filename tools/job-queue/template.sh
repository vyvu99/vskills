#!/usr/bin/env bash
# <name>: <one-line description>. Usage: <name>.sh [--scope <package|folder>] [--help]
# Shared template for every test/check script: runs through jobq, takes a scope, one PASS/FAIL line, exit ≠ 0 on error.
# Heavy script: split into steps/NN-name.sh and run with `stepper`, do not cram it into one file.
set -euo pipefail

ARGS=("$@")
usage() { sed -n '2p' "$0" | sed 's/^# //'; }
SCOPE=""
while [ $# -gt 0 ]; do
  case "$1" in
    --scope) SCOPE=${2:?missing --scope value}; shift 2 ;;
    --help|-h) usage; exit 0 ;;
    *) echo "FAIL: unknown argument $1" >&2; usage >&2; exit 2 ;;
  esac
done

# Self-queuing: any script from this template goes through jobq even when called directly, so the hook need not know script names.
[ -n "${JOBQ_ACTIVE:-}" ] || exec "${JOBQ_BIN:-jobq}" run -- "$0" ${ARGS[@]+"${ARGS[@]}"}

WORKERS=${JOBQ_WORKERS:-2}   # default worker count, never raised automatically
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# --- the work: heavy commands run as `jobq run -- <command>`, using $WORKERS and $SCOPE ---
# jobq run -- pnpm --filter "${SCOPE:-.}" test --maxWorkers="$WORKERS"

echo "PASS: <name> (${SCOPE:-all}) ${SECONDS}s"
