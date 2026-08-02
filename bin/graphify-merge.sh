#!/bin/bash
# Merge multiple graphify graphs into a single system-wide graph
# Detects cross-repo links automatically (shared function signatures)
# Output: $GRAPHIFY_SYSTEM_DIR/graph.json (default: ./system-graph/graph.json)
set -uo pipefail

OUT_DIR="${GRAPHIFY_SYSTEM_DIR:-./system-graph}"
mkdir -p "$OUT_DIR"

REPOS=("$@")

if [ ${#REPOS[@]} -eq 0 ]; then
  if [ -n "${GRAPHIFY_REPOS:-}" ]; then
    IFS=':' read -ra REPOS <<< "$GRAPHIFY_REPOS"
  else
    echo "Usage: graphify-merge.sh <repo1> <repo2> ..."
    exit 1
  fi
fi

VALID_REPOS=()
for REPO in "${REPOS[@]}"; do
  [ -f "$REPO/graphify-out/graph.json" ] && VALID_REPOS+=("$REPO")
done

if [ ${#VALID_REPOS[@]} -eq 0 ]; then
  echo "No repos with graphify-out/graph.json found"
  exit 1
fi

export _MERGE_REPOS
_MERGE_REPOS=$(IFS=':'; echo "${VALID_REPOS[*]}")

python3 << 'PYEOF'
import json, os
from pathlib import Path
from collections import defaultdict

repos = [r for r in os.environ.get("_MERGE_REPOS", "").split(":") if r]
repos = [r for r in repos if Path(r).joinpath("graphify-out/graph.json").exists()]
out_dir = os.environ.get("GRAPHIFY_SYSTEM_DIR", "./system-graph")

all_nodes = []
all_edges = []
stats = {"repos": 0, "totalNodes": 0, "totalEdges": 0}

for repo in repos:
    graph_path = Path(repo) / "graphify-out" / "graph.json"
    repo_name = Path(repo).name
    data = json.loads(graph_path.read_text(encoding="utf-8"))

    nodes = data.get("nodes", [])
    edges = data.get("links", []) or data.get("edges", [])

    for n in nodes:
        n["id"] = f"{repo_name}::{n['id']}"
        n["metadata"] = n.get("metadata", {})
        n["metadata"]["repo"] = repo_name

    for e in edges:
        e["source"] = f"{repo_name}::{e['source']}"
        e["target"] = f"{repo_name}::{e['target']}"

    all_nodes.extend(nodes)
    all_edges.extend(edges)
    stats["repos"] += 1
    stats["totalNodes"] += len(nodes)
    stats["totalEdges"] += len(edges)

# Auto-detect cross-repo links via shared function signatures
by_sig = defaultdict(list)
skip_labels = {'GET()','POST()','PUT()','DELETE()','PATCH()','HEAD()','OPTIONS()',
               'middleware()','default()','.constructor()','.start()','.stop()'}
for n in all_nodes:
    label = n.get("label", "")
    src = n.get("source_file", "")
    repo = n.get("metadata", {}).get("repo", "")
    if "(" in label and src and repo and label not in skip_labels:
        sig = f"{label}|{src}"
        by_sig[sig].append(n["id"])

cross_count = 0
for sig, ids in by_sig.items():
    repos_in = set(i.split("::")[0] for i in ids)
    if len(repos_in) < 2:
        continue
    seen = set()
    for i, src_id in enumerate(ids):
        src_repo = src_id.split("::")[0]
        for tgt_id in ids[i+1:]:
            tgt_repo = tgt_id.split("::")[0]
            if src_repo != tgt_repo and (src_id, tgt_id) not in seen:
                all_edges.append({
                    "source": src_id,
                    "target": tgt_id,
                    "label": "shares_implementation",
                    "context": "cross-repo",
                })
                seen.add((src_id, tgt_id))
                cross_count += 1

stats["totalEdges"] += cross_count
stats["crossRepoEdges"] = cross_count

merged = {
    "nodes": all_nodes,
    "edges": all_edges,
    "links": all_edges,
    "stats": stats,
}

out = Path(out_dir) / "graph.json"
out.write_text(json.dumps(merged, ensure_ascii=False), encoding="utf-8")
print(f"Merged: {stats['repos']} repos, {stats['totalNodes']} nodes, {stats['totalEdges']} edges ({cross_count} cross-repo)")
print(f"Output: {out}")
PYEOF
