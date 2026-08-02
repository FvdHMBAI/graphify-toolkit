#!/usr/bin/env bash
# graphify-query.sh — Query a graphify knowledge graph
#
# Usage:
#   graphify-query.sh search "auth"                      # find nodes matching "auth"
#   graphify-query.sh path "login" "database"            # shortest path between two nodes
#   graphify-query.sh impact "src/auth/middleware.ts"     # what's affected by changes to this file
#   graphify-query.sh impact --diff                      # impact of all uncommitted changes
#   graphify-query.sh stats                              # graph statistics
#   graphify-query.sh neighbors "node_id" [--depth N]    # show neighbors
#   graphify-query.sh god-nodes [--top N]                # most connected nodes
set -uo pipefail

ACTION="${1:-}"
shift || true

# Find graph.json
find_graph() {
  if [[ -n "${GRAPHIFY_GRAPH:-}" ]] && [[ -f "$GRAPHIFY_GRAPH" ]]; then
    echo "$GRAPHIFY_GRAPH"
    return 0
  fi
  local dir="${GRAPHIFY_PROJECT:-$(pwd)}"
  if [[ -f "$dir/graphify-out/graph.json" ]]; then
    echo "$dir/graphify-out/graph.json"
    return 0
  fi
  # Try git root
  local root
  root=$(git -C "$dir" rev-parse --show-toplevel 2>/dev/null || echo "")
  if [[ -n "$root" ]] && [[ -f "$root/graphify-out/graph.json" ]]; then
    echo "$root/graphify-out/graph.json"
    return 0
  fi
  echo "ERROR: No graph.json found. Run graphify-core.sh first." >&2
  return 1
}

GRAPH=$(find_graph) || exit 1

case "$ACTION" in
  search|find|query)
    QUERY="${1:-}"
    [[ -z "$QUERY" ]] && { echo "Usage: graphify-query.sh search \"<term>\"" >&2; exit 1; }
    python3 << PYEOF
import json, re, sys

with open("$GRAPH") as f:
    data = json.load(f)

query = "$QUERY".lower()
terms = query.split()
matches = []

for n in data.get("nodes", []):
    nid = n.get("id", "").lower()
    label = n.get("label", "").lower()
    src = n.get("source_file", "").lower()
    ntype = n.get("type", "")

    score = 0
    for t in terms:
        if t in label: score += 3
        if t in nid: score += 2
        if t in src: score += 1

    if score > 0:
        matches.append((score, n))

matches.sort(key=lambda x: -x[0])

if not matches:
    print(f"No nodes matching '{query}'")
    sys.exit(0)

print(f"Found {len(matches)} nodes matching '{query}':\n")
for score, n in matches[:20]:
    src = n.get("source_file", "")
    ntype = n.get("type", "unknown")
    print(f"  [{ntype:12s}] {n['label']:40s} {src}")

if len(matches) > 20:
    print(f"\n  ... and {len(matches)-20} more")
PYEOF
    ;;

  path)
    FROM="${1:-}"
    TO="${2:-}"
    [[ -z "$FROM" ]] || [[ -z "$TO" ]] && { echo "Usage: graphify-query.sh path \"<from>\" \"<to>\"" >&2; exit 1; }
    python3 << PYEOF
import json, sys
from collections import defaultdict, deque

with open("$GRAPH") as f:
    data = json.load(f)

nodes = {n["id"]: n for n in data.get("nodes", [])}
edges = data.get("links", []) or data.get("edges", [])

def find_node(term):
    term_l = term.lower()
    best = None
    best_score = 0
    for nid, n in nodes.items():
        label = n.get("label", "").lower()
        if term_l == label or term_l == nid:
            return nid
        score = 0
        if term_l in label: score = 3
        elif term_l in nid: score = 2
        if score > best_score:
            best_score = score
            best = nid
    return best

src = find_node("$FROM")
tgt = find_node("$TO")

if not src:
    print(f"Node not found: $FROM")
    sys.exit(1)
if not tgt:
    print(f"Node not found: $TO")
    sys.exit(1)

# BFS shortest path
adj = defaultdict(list)
for e in edges:
    s, t = e.get("source", ""), e.get("target", "")
    rel = e.get("relation", "")
    adj[s].append((t, rel))
    adj[t].append((s, rel))

visited = {src}
queue = deque([(src, [(src, "")])])

while queue:
    current, path = queue.popleft()
    if current == tgt:
        print(f"Path from '{nodes[src]['label']}' to '{nodes[tgt]['label']}' ({len(path)-1} hops):\n")
        for i, (nid, rel) in enumerate(path):
            n = nodes.get(nid, {})
            prefix = "  " + ("-> " if i > 0 else "   ")
            rel_str = f" [{rel}]" if rel else ""
            print(f"{prefix}{n.get('label', nid):40s} ({n.get('type', '?')}){rel_str}")
        sys.exit(0)

    for neighbor, rel in adj.get(current, []):
        if neighbor not in visited:
            visited.add(neighbor)
            queue.append((neighbor, path + [(neighbor, rel)]))

print(f"No path found between '{nodes.get(src,{}).get('label',src)}' and '{nodes.get(tgt,{}).get('label',tgt)}'")
PYEOF
    ;;

  impact)
    TARGET_FILE="${1:-}"
    DEPTH=2
    DIFF_MODE=false
    while [[ $# -gt 0 ]]; do
      case "$1" in
        --diff) DIFF_MODE=true; shift ;;
        --depth) DEPTH="${2:-2}"; shift 2 ;;
        *) TARGET_FILE="$1"; shift ;;
      esac
    done

    if [[ "$DIFF_MODE" == "true" ]]; then
      CHANGED=$(git diff --name-only HEAD 2>/dev/null; git diff --cached --name-only 2>/dev/null)
      if [[ -z "$CHANGED" ]]; then
        echo "No changed files found"
        exit 0
      fi
      echo "=== Impact analysis for uncommitted changes ==="
      echo ""
      while IFS= read -r file; do
        [[ "$file" == *.lock ]] && continue
        [[ "$file" == package-lock* ]] && continue
        "$0" impact "$file" --depth "$DEPTH"
        echo ""
      done <<< "$CHANGED"
      exit 0
    fi

    [[ -z "$TARGET_FILE" ]] && { echo "Usage: graphify-query.sh impact <file> [--depth N]" >&2; exit 1; }
    python3 << PYEOF
import json, sys
from collections import defaultdict

with open("$GRAPH") as f:
    data = json.load(f)

nodes = {n["id"]: n for n in data.get("nodes", [])}
edges = data.get("links", []) or data.get("edges", [])
target_file = "$TARGET_FILE"
depth = $DEPTH

# Find matching nodes
target_base = target_file.rsplit("/", 1)[-1].rsplit(".", 1)[0] if "/" in target_file else target_file.rsplit(".", 1)[0]
matched = []
for nid, n in nodes.items():
    src = n.get("source_file", "")
    if target_file in src or target_base in nid.lower():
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
for d in range(depth):
    next_frontier = set()
    for nid in frontier:
        for neighbor in adj.get(nid, []):
            if neighbor not in affected and neighbor not in set(matched):
                next_frontier.add(neighbor)
                affected.add(neighbor)
    frontier = next_frontier

print(f"  File: {target_file}")
print(f"  Direct nodes: {len(matched)}")
print(f"  Affected (depth {depth}): {len(affected)}")

if affected:
    by_type = defaultdict(list)
    for nid in list(affected)[:40]:
        n = nodes.get(nid, {})
        ntype = n.get("type", "unknown")
        by_type[ntype].append(n.get("label", nid)[:50])

    for t, items in sorted(by_type.items()):
        shown = ", ".join(items[:5])
        extra = f" ... +{len(items)-5}" if len(items) > 5 else ""
        print(f"    [{t}] {shown}{extra}")

if len(affected) > 20:
    print(f"\n  WARNING: HIGH IMPACT — {len(affected)} affected nodes!")
PYEOF
    ;;

  stats)
    python3 << PYEOF
import json
from collections import Counter

with open("$GRAPH") as f:
    data = json.load(f)

nodes = data.get("nodes", [])
edges = data.get("links", []) or data.get("edges", [])
stats = data.get("stats", {})

print("=== Graph Statistics ===\n")
print(f"  Nodes:       {len(nodes)}")
print(f"  Edges:       {len(edges)}")
print(f"  Communities: {stats.get('communities', '?')}")
print(f"  Version:     {stats.get('version', 'unknown')}")
print()

types = Counter(n.get("type", "unknown") for n in nodes)
print("  Node types:")
for t, c in types.most_common():
    print(f"    {t:20s} {c:5d}")

rels = Counter(e.get("relation", "unknown") for e in edges)
print("\n  Edge types:")
for r, c in rels.most_common():
    print(f"    {r:20s} {c:5d}")

langs = Counter(n.get("file_type", "?") for n in nodes if n.get("type") == "file")
if langs:
    print("\n  Languages:")
    for l, c in langs.most_common():
        print(f"    {l:20s} {c:5d}")
PYEOF
    ;;

  god-nodes|gods|hubs)
    TOP="${1:-10}"
    [[ "${1:-}" == "--top" ]] && TOP="${2:-10}"
    python3 << PYEOF
import json
from collections import Counter

with open("$GRAPH") as f:
    data = json.load(f)

nodes = {n["id"]: n for n in data.get("nodes", [])}
edges = data.get("links", []) or data.get("edges", [])

degree = Counter()
for e in edges:
    degree[e.get("source", "")] += 1
    degree[e.get("target", "")] += 1

print(f"=== Top $TOP most connected nodes ===\n")
for nid, count in degree.most_common(int("$TOP")):
    n = nodes.get(nid, {})
    print(f"  {count:4d} connections  [{n.get('type','?'):10s}]  {n.get('label', nid):40s}  {n.get('source_file','')}")
PYEOF
    ;;

  neighbors)
    NODE="${1:-}"
    DEPTH=1
    [[ "${2:-}" == "--depth" ]] && DEPTH="${3:-1}"
    [[ -z "$NODE" ]] && { echo "Usage: graphify-query.sh neighbors \"<node>\" [--depth N]" >&2; exit 1; }
    python3 << PYEOF
import json
from collections import defaultdict

with open("$GRAPH") as f:
    data = json.load(f)

nodes = {n["id"]: n for n in data.get("nodes", [])}
edges = data.get("links", []) or data.get("edges", [])

# Find node
target = None
for nid in nodes:
    if "$NODE".lower() in nid.lower() or "$NODE".lower() in nodes[nid].get("label","").lower():
        target = nid
        if "$NODE".lower() == nid.lower() or "$NODE".lower() == nodes[nid].get("label","").lower():
            break

if not target:
    print(f"Node not found: $NODE")
    import sys; sys.exit(1)

adj = defaultdict(list)
for e in edges:
    s, t = e.get("source", ""), e.get("target", "")
    rel = e.get("relation", "")
    adj[s].append((t, rel, "->"))
    adj[t].append((s, rel, "<-"))

n = nodes[target]
print(f"Neighbors of '{n['label']}' ({n.get('type','?')}):\n")

visited = {target}
frontier = [(target, 0)]
while frontier:
    cur, d = frontier.pop(0)
    if d >= int("$DEPTH"):
        continue
    for neighbor, rel, direction in adj.get(cur, []):
        if neighbor not in visited:
            visited.add(neighbor)
            nn = nodes.get(neighbor, {})
            indent = "  " * (d + 1)
            print(f"{indent}{direction} [{rel:12s}] {nn.get('label', neighbor):40s} ({nn.get('type','?')})")
            frontier.append((neighbor, d + 1))

print(f"\n  Total: {len(visited)-1} neighbors (depth $DEPTH)")
PYEOF
    ;;

  ""|--help|-h)
    echo "graphify-query.sh — Query a graphify knowledge graph"
    echo ""
    echo "Commands:"
    echo "  search <term>              Find nodes matching a term"
    echo "  path <from> <to>           Shortest path between two nodes"
    echo "  impact <file> [--depth N]  What's affected by changes to a file"
    echo "  impact --diff              Impact of all uncommitted changes"
    echo "  stats                      Graph statistics"
    echo "  neighbors <node> [--depth] Show node neighbors"
    echo "  god-nodes [--top N]        Most connected nodes"
    echo ""
    echo "Environment:"
    echo "  GRAPHIFY_GRAPH=<path>      Path to graph.json"
    echo "  GRAPHIFY_PROJECT=<path>    Project root (auto-detects graphify-out/)"
    ;;

  *)
    echo "Unknown command: $ACTION" >&2
    echo "Run 'graphify-query.sh --help' for usage" >&2
    exit 1
    ;;
esac
