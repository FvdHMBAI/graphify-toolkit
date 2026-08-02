#!/bin/bash
# Impact analysis: show what a file change affects in the knowledge graph
# Usage: graphify-impact.sh <file-path> [--depth N]
#        graphify-impact.sh --diff              # analyze all changed files from git
set -uo pipefail

DEPTH=2
TARGET=""
POSITIONAL=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --depth) DEPTH="${2:-2}"; shift 2 ;;
    --diff) TARGET="--diff"; shift ;;
    *) POSITIONAL+=("$1"); shift ;;
  esac
done
set -- "${POSITIONAL[@]+"${POSITIONAL[@]}"}"

resolve_graph() {
  local filepath="$1"
  local abs=$(readlink -f "$filepath" 2>/dev/null || echo "$filepath")

  if [ -n "${GRAPHIFY_REPOS:-}" ]; then
    IFS=':' read -ra repos <<< "$GRAPHIFY_REPOS"
  else
    local git_root
    git_root=$(git rev-parse --show-toplevel 2>/dev/null || echo "")
    if [ -n "$git_root" ] && [ -f "$git_root/graphify-out/graph.json" ]; then
      echo "$git_root"
      return 0
    fi
    return 1
  fi

  for repo in "${repos[@]}"; do
    if [[ "$abs" == "$repo"* ]] && [ -f "$repo/graphify-out/graph.json" ]; then
      echo "$repo"
      return 0
    fi
  done
  return 1
}

analyze_file() {
  local filepath="$1"
  local repo="$2"
  local rel_path="${filepath#$repo/}"
  local graph="$repo/graphify-out/graph.json"

  python3 << PYEOF
import json, sys
from collections import defaultdict

with open("$graph") as f:
    data = json.load(f)

nodes = {n["id"]: n for n in data.get("nodes", [])}
edges = data.get("links", []) or data.get("edges", [])

target_file = "$rel_path"
target_base = target_file.rsplit("/", 1)[-1].rsplit(".", 1)[0] if "/" in target_file else target_file.rsplit(".", 1)[0]

matched = []
for nid, n in nodes.items():
    src = n.get("source_file", "") or n.get("source_location", "") or n.get("metadata", {}).get("file_path", "") or ""
    if target_file in src or target_base in nid.lower():
        matched.append(nid)

if not matched:
    parts = target_file.replace("/", ".").replace(".tsx", "").replace(".ts", "").replace(".py", "")
    search_parts = [p for p in parts.split(".")[-2:] if len(p) > 4]
    for nid in nodes:
        if search_parts and any(p in nid.lower() for p in search_parts):
            matched.append(nid)

if not matched:
    print(f"  No graph nodes found for {target_file}")
    sys.exit(0)

adj = defaultdict(set)
for e in edges:
    s, t = e.get("source", ""), e.get("target", "")
    if s and t:
        adj[s].add(t)
        adj[t].add(s)

affected = set()
frontier = set(matched)
for depth in range($DEPTH):
    next_frontier = set()
    for nid in frontier:
        for neighbor in adj.get(nid, []):
            if neighbor not in affected and neighbor not in set(matched):
                next_frontier.add(neighbor)
                affected.add(neighbor)
    frontier = next_frontier

print(f"  File: {target_file}")
print(f"  Direct nodes: {len(matched)}")
print(f"  Affected nodes (depth {$DEPTH}): {len(affected)}")

if affected:
    by_type = defaultdict(list)
    for nid in list(affected)[:30]:
        n = nodes.get(nid, {})
        ntype = n.get("type", "unknown")
        by_type[ntype].append(n.get("label", nid)[:60])

    for t, items in sorted(by_type.items()):
        print(f"    [{t}] {', '.join(items[:5])}")
        if len(items) > 5:
            print(f"      ... and {len(items)-5} more")

high_impact = len(affected) > 20
if high_impact:
    print(f"  WARNING: HIGH IMPACT — {len(affected)} affected nodes!")
PYEOF
}

if [ -n "${1:-}" ] && [ "$TARGET" != "--diff" ]; then
  repo=$(resolve_graph "$1")
  if [ $? -ne 0 ]; then
    echo "No graphify graph found for $1"
    exit 1
  fi
  echo "Impact analysis: $1"
  analyze_file "$(realpath "$1")" "$repo"
else
  repo_dir=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
  repo=$(resolve_graph "$repo_dir/dummy")
  if [ $? -ne 0 ]; then
    echo "No graphify graph found for $(pwd)"
    exit 1
  fi

  changed=$(cd "$repo" && git diff --name-only HEAD 2>/dev/null; git diff --cached --name-only 2>/dev/null)
  if [ -z "$changed" ]; then
    echo "No changed files found"
    exit 0
  fi

  echo "=== Impact analysis for $(basename "$repo") ==="
  echo ""
  while IFS= read -r file; do
    [[ "$file" == *.md ]] && continue
    [[ "$file" == *.json ]] && continue
    [[ "$file" == package-lock* ]] && continue
    analyze_file "$repo/$file" "$repo"
    echo ""
  done <<< "$changed"
fi
