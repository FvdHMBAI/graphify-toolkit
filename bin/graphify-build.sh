#!/bin/bash
# Build knowledge graphs for multiple repositories
# Usage: graphify-build.sh [repo-path ...]
# Without arguments: builds all repos listed in GRAPHIFY_REPOS
set -uo pipefail

GRAPHIFY="${GRAPHIFY_BIN:-graphify}"
SYSTEM_GRAPH_DIR="${GRAPHIFY_SYSTEM_DIR:-./system-graph}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

REPOS=("$@")

if [ ${#REPOS[@]} -eq 0 ]; then
  if [ -n "${GRAPHIFY_REPOS:-}" ]; then
    IFS=':' read -ra REPOS <<< "$GRAPHIFY_REPOS"
  else
    echo "Usage: graphify-build.sh <repo1> <repo2> ..."
    echo "   or: GRAPHIFY_REPOS=/path/repo1:/path/repo2 graphify-build.sh"
    exit 1
  fi
fi

if [ -n "${GEMINI_API_KEY:-}" ]; then
  export GEMINI_API_KEY
elif [ -n "${GOOGLE_API_KEY:-}" ]; then
  export GOOGLE_API_KEY
else
  echo "Note: No API key set — AST extraction only (no semantic enrichment)"
fi

for REPO in "${REPOS[@]}"; do
  if [ ! -d "$REPO" ]; then
    echo "SKIP: $REPO does not exist"
    continue
  fi

  REPO=$(cd "$REPO" && pwd)
  REPO_NAME=$(basename "$REPO")
  echo "=== Graphify: $REPO_NAME ==="

  (
    cd "$REPO" || exit 1
    "$GRAPHIFY" . 2>&1 | tail -5

    if [ -f "graphify-out/graph.json" ]; then
      SIZE=$(du -sh graphify-out/graph.json | cut -f1)
      echo "  OK: graph.json ($SIZE)"
    else
      echo "  ERROR: No graph.json generated"
    fi
  )
  echo ""
done

echo "=== Merge: System Graph ==="
"$SCRIPT_DIR/graphify-merge.sh" "${REPOS[@]}"
