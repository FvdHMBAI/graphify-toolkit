#!/usr/bin/env bash
# Example: Pre-commit hook that warns about high-impact changes
# Install: cp examples/ci-integration.sh .git/hooks/pre-commit
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
QUERY="${SCRIPT_DIR}/../core/graphify-query.sh"
THRESHOLD="${GRAPHIFY_IMPACT_THRESHOLD:-20}"

if [[ ! -f "graphify-out/graph.json" ]]; then
  exit 0
fi

export GRAPHIFY_GRAPH="graphify-out/graph.json"

CHANGED=$(git diff --cached --name-only | grep -E '\.(ts|tsx|js|jsx|py|sh|go|rs)$' || true)
[[ -z "$CHANGED" ]] && exit 0

HIGH_IMPACT=false

while IFS= read -r file; do
  RESULT=$("$QUERY" impact "$file" 2>&1)
  AFFECTED=$(echo "$RESULT" | grep -oP 'Affected.*?(\d+)' | grep -oP '\d+$' || echo 0)

  if [[ "$AFFECTED" -gt "$THRESHOLD" ]]; then
    echo "WARNING: $file affects $AFFECTED nodes (threshold: $THRESHOLD)"
    HIGH_IMPACT=true
  fi
done <<< "$CHANGED"

if $HIGH_IMPACT; then
  echo ""
  echo "High-impact changes detected. Review before committing."
  echo "Override with: git commit --no-verify"
  exit 1
fi

exit 0
