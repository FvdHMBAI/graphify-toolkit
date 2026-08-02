#!/bin/bash
# Automatic graphify rebuild — triggered via post-push hook or cron
# Incremental (--update) when graph.json exists, otherwise full build
# Runs async, writes log, single-instance via lockfile
set -uo pipefail

GRAPHIFY="${GRAPHIFY_BIN:-graphify}"
LOG="${GRAPHIFY_LOG:-/var/log/graphify-auto-rebuild.log}"
LOCKFILE="/tmp/graphify-rebuild.lock"
REPOS=("${@}")

if [ "${1:-}" = "--all" ]; then
  shift
  if [ -n "${GRAPHIFY_REPOS:-}" ]; then
    IFS=':' read -ra REPOS <<< "$GRAPHIFY_REPOS"
  else
    echo "Set GRAPHIFY_REPOS to use --all"
    exit 1
  fi
fi

if [ ${#REPOS[@]} -eq 0 ]; then
  REPOS=("$(git rev-parse --show-toplevel 2>/dev/null || pwd)")
fi

mkdir -p "$(dirname "$LOG")" 2>/dev/null || true

# Single instance only
if [ -f "$LOCKFILE" ]; then
  PID=$(cat "$LOCKFILE" 2>/dev/null)
  if kill -0 "$PID" 2>/dev/null; then
    echo "$(date -Iseconds) SKIP: rebuild already running (PID $PID)" >> "$LOG"
    exit 0
  fi
  rm -f "$LOCKFILE"
fi

echo $$ > "$LOCKFILE"
trap 'rm -f "$LOCKFILE"' EXIT

if [ -n "${GEMINI_API_KEY:-}" ]; then
  export GEMINI_API_KEY
fi

for REPO in "${REPOS[@]}"; do
  [ ! -d "$REPO" ] && continue
  REPO_NAME=$(basename "$REPO")
  REPO=$(cd "$REPO" && pwd)

  (
    cd "$REPO" || exit 1

    MODE="full"
    FLAGS=""
    if [ -f "graphify-out/graph.json" ]; then
      MODE="incremental"
      FLAGS="--update"
    fi

    echo "$(date -Iseconds) START: $REPO_NAME ($MODE)" >> "$LOG"

    if "$GRAPHIFY" . $FLAGS >> "$LOG" 2>&1; then
      SIZE=$(du -sh graphify-out/graph.json 2>/dev/null | cut -f1)
      echo "$(date -Iseconds) OK: $REPO_NAME graph.json ($SIZE)" >> "$LOG"
    else
      echo "$(date -Iseconds) ERROR: $REPO_NAME graphify failed" >> "$LOG"
    fi
  )
done
