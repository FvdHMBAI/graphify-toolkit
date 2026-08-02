#!/bin/bash
# Query across ALL repositories' knowledge graphs
# Usage: graphify-query-all.sh "Which modules use the auth service?"
set -uo pipefail

QUERY="${1:-}"
if [ -z "$QUERY" ]; then
  echo "Usage: graphify-query-all.sh \"<question>\""
  exit 1
fi

GRAPHIFY="${GRAPHIFY_BIN:-graphify}"

if [ -n "${GRAPHIFY_REPOS:-}" ]; then
  IFS=':' read -ra REPOS <<< "$GRAPHIFY_REPOS"
else
  echo "Set GRAPHIFY_REPOS=/path/repo1:/path/repo2 to query across repos"
  exit 1
fi

for REPO in "${REPOS[@]}"; do
  GRAPH="$REPO/graphify-out/graph.json"
  [ ! -f "$GRAPH" ] && continue
  REPO_NAME=$(basename "$REPO")
  echo "=== $REPO_NAME ==="
  cd "$REPO" && $GRAPHIFY query "$QUERY" 2>/dev/null | head -20
  echo ""
done
