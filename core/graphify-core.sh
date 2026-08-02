#!/usr/bin/env bash
# graphify-core.sh — Build a knowledge graph from any codebase
# Zero dependencies beyond bash + jq + python3 (stdlib only)
#
# Usage:
#   graphify-core.sh <path>                    # full build
#   graphify-core.sh <path> --update           # incremental (changed files only)
#   graphify-core.sh <path> --format compact   # smaller output
#
# Output: <path>/graphify-out/graph.json
set -uo pipefail

VERSION="1.0.0"
TARGET="${1:-.}"
MODE="full"
FORMAT="standard"

shift || true
while [[ $# -gt 0 ]]; do
  case "$1" in
    --update) MODE="incremental"; shift ;;
    --format) FORMAT="${2:-standard}"; shift 2 ;;
    --version) echo "graphify-core $VERSION"; exit 0 ;;
    --help|-h)
      echo "Usage: graphify-core.sh <path> [--update] [--format compact]"
      echo "Build a knowledge graph from source code, docs, and project structure."
      echo ""
      echo "Options:"
      echo "  --update          Incremental build (only changed files)"
      echo "  --format compact  Smaller JSON output (no metadata)"
      echo "  --version         Show version"
      exit 0
      ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

TARGET=$(cd "$TARGET" && pwd)
OUT_DIR="$TARGET/graphify-out"
GRAPH_FILE="$OUT_DIR/graph.json"
mkdir -p "$OUT_DIR"

command -v jq >/dev/null 2>&1 || { echo "ERROR: jq is required. Install with: apt install jq / brew install jq" >&2; exit 1; }
command -v python3 >/dev/null 2>&1 || { echo "ERROR: python3 is required" >&2; exit 1; }

# Determine files to process
collect_files() {
  local target="$1"
  local mode="$2"

  if [[ "$mode" == "incremental" ]] && git -C "$target" rev-parse HEAD &>/dev/null; then
    local last_build=""
    [[ -f "$OUT_DIR/.last_build" ]] && last_build=$(cat "$OUT_DIR/.last_build")

    if [[ -n "$last_build" ]]; then
      git -C "$target" diff --name-only "$last_build" HEAD 2>/dev/null
      git -C "$target" diff --name-only 2>/dev/null
    else
      find_source_files "$target"
    fi
  else
    find_source_files "$target"
  fi
}

find_source_files() {
  local target="$1"
  find "$target" \
    -not -path '*/node_modules/*' \
    -not -path '*/.git/*' \
    -not -path '*/graphify-out/*' \
    -not -path '*/.next/*' \
    -not -path '*/dist/*' \
    -not -path '*/build/*' \
    -not -path '*/.cache/*' \
    -not -path '*/vendor/*' \
    -not -path '*/__pycache__/*' \
    -not -path '*/.venv/*' \
    -not -name '*.lock' \
    -not -name 'package-lock.json' \
    -not -name '*.min.js' \
    -not -name '*.min.css' \
    -not -name '*.map' \
    -type f \
    \( -name '*.ts' -o -name '*.tsx' -o -name '*.js' -o -name '*.jsx' \
       -o -name '*.py' -o -name '*.sh' -o -name '*.bash' \
       -o -name '*.go' -o -name '*.rs' -o -name '*.rb' \
       -o -name '*.java' -o -name '*.kt' -o -name '*.cs' \
       -o -name '*.md' -o -name '*.mdx' \
       -o -name '*.sql' -o -name '*.graphql' \
       -o -name '*.yaml' -o -name '*.yml' -o -name '*.toml' \
       -o -name '*.json' -o -name 'Dockerfile' -o -name '*.tf' \) \
    | sort
}

echo "graphify-core $VERSION — building graph for $(basename "$TARGET")"
echo "Mode: $MODE"

FILE_LIST=$(collect_files "$TARGET" "$MODE")
FILE_COUNT=$(echo "$FILE_LIST" | grep -c '.' || echo 0)
echo "Files to process: $FILE_COUNT"

if [[ "$FILE_COUNT" -eq 0 ]]; then
  echo "No source files found."
  exit 0
fi

# Run the extraction engine
export _GRAPHIFY_TARGET="$TARGET"
export _GRAPHIFY_FORMAT="$FORMAT"
export _GRAPHIFY_MODE="$MODE"
export _GRAPHIFY_GRAPH_FILE="$GRAPH_FILE"

_GRAPHIFY_FILE_LIST=$(mktemp)
echo "$FILE_LIST" > "$_GRAPHIFY_FILE_LIST"
export _GRAPHIFY_FILE_LIST
trap 'rm -f "$_GRAPHIFY_FILE_LIST"' EXIT

python3 << 'PYEOF'
import json, os, re, sys
from collections import defaultdict
from pathlib import Path

target = os.environ["_GRAPHIFY_TARGET"]
fmt = os.environ["_GRAPHIFY_FORMAT"]
mode = os.environ["_GRAPHIFY_MODE"]
graph_file = os.environ["_GRAPHIFY_GRAPH_FILE"]

nodes = {}
edges = []

# Load existing graph for incremental mode
if mode == "incremental" and os.path.exists(graph_file):
    with open(graph_file) as f:
        existing = json.load(f)
    for n in existing.get("nodes", []):
        nodes[n["id"]] = n
    edges = existing.get("links", []) or existing.get("edges", [])

def make_id(filepath):
    """Create a stable node ID from a file path."""
    rel = os.path.relpath(filepath, target)
    return re.sub(r'[^a-zA-Z0-9]', '_', rel).strip('_').lower()

def detect_language(filepath):
    ext_map = {
        '.ts': 'typescript', '.tsx': 'typescript', '.js': 'javascript', '.jsx': 'javascript',
        '.py': 'python', '.sh': 'bash', '.bash': 'bash', '.go': 'go', '.rs': 'rust',
        '.rb': 'ruby', '.java': 'java', '.kt': 'kotlin', '.cs': 'csharp',
        '.md': 'markdown', '.mdx': 'markdown', '.sql': 'sql', '.graphql': 'graphql',
        '.yaml': 'yaml', '.yml': 'yaml', '.toml': 'toml', '.json': 'json',
        '.tf': 'terraform',
    }
    ext = Path(filepath).suffix.lower()
    name = Path(filepath).name.lower()
    if name == 'dockerfile':
        return 'docker'
    return ext_map.get(ext, 'unknown')

def extract_imports_js(content, filepath):
    """Extract JS/TS imports and exports."""
    imports = []
    exports = []
    # import ... from '...'
    for m in re.finditer(r'''(?:import|export)\s+.*?from\s+['"]([^'"]+)['"]''', content):
        imports.append(m.group(1))
    # require('...')
    for m in re.finditer(r'''require\s*\(\s*['"]([^'"]+)['"]\s*\)''', content):
        imports.append(m.group(1))
    # export function/const/class
    for m in re.finditer(r'export\s+(?:default\s+)?(?:function|const|let|var|class|interface|type|enum)\s+(\w+)', content):
        exports.append(m.group(1))
    return imports, exports

def extract_imports_python(content, filepath):
    """Extract Python imports."""
    imports = []
    exports = []
    for m in re.finditer(r'^(?:from\s+([\w.]+)\s+import|import\s+([\w.]+))', content, re.MULTILINE):
        mod = m.group(1) or m.group(2)
        imports.append(mod)
    # def/class as exports
    for m in re.finditer(r'^(?:def|class)\s+(\w+)', content, re.MULTILINE):
        exports.append(m.group(1))
    return imports, exports

def extract_imports_go(content, filepath):
    """Extract Go imports."""
    imports = []
    exports = []
    for m in re.finditer(r'"([^"]+)"', content):
        if '/' in m.group(1):
            imports.append(m.group(1))
    for m in re.finditer(r'^func\s+(\w+)', content, re.MULTILINE):
        if m.group(1)[0].isupper():
            exports.append(m.group(1))
    return imports, exports

def extract_shell_sources(content, filepath):
    """Extract bash source/. commands."""
    imports = []
    exports = []
    for m in re.finditer(r'(?:source|\.) ["\']?([^"\';\s]+)', content):
        imports.append(m.group(1))
    for m in re.finditer(r'^(\w+)\s*\(\s*\)', content, re.MULTILINE):
        exports.append(m.group(1))
    return imports, exports

def extract_md_links(content, filepath):
    """Extract markdown links and headers."""
    imports = []
    exports = []
    for m in re.finditer(r'\[([^\]]+)\]\(([^)]+)\)', content):
        link_target = m.group(2)
        if not link_target.startswith('http'):
            imports.append(link_target)
    for m in re.finditer(r'^#{1,3}\s+(.+)$', content, re.MULTILINE):
        exports.append(m.group(1).strip())
    return imports, exports

def extract_sql_refs(content, filepath):
    """Extract SQL table references."""
    imports = []
    exports = []
    for m in re.finditer(r'(?:FROM|JOIN|INTO|UPDATE|TABLE)\s+(?:IF\s+(?:NOT\s+)?EXISTS\s+)?["\']?(\w+)', content, re.IGNORECASE):
        table = m.group(1).lower()
        if table not in ('select', 'where', 'set', 'values', 'as', 'on', 'and', 'or'):
            imports.append(f"table:{table}")
    for m in re.finditer(r'CREATE\s+TABLE\s+(?:IF\s+NOT\s+EXISTS\s+)?["\']?(\w+)', content, re.IGNORECASE):
        exports.append(f"table:{m.group(1).lower()}")
    return imports, exports

EXTRACTORS = {
    'typescript': extract_imports_js,
    'javascript': extract_imports_js,
    'python': extract_imports_python,
    'go': extract_imports_go,
    'bash': extract_shell_sources,
    'markdown': extract_md_links,
    'sql': extract_sql_refs,
}

def resolve_import(imp, source_file):
    """Try to resolve an import path to a file in the project."""
    if imp.startswith('.'):
        base = os.path.dirname(source_file)
        candidate = os.path.normpath(os.path.join(base, imp))
        for ext in ['', '.ts', '.tsx', '.js', '.jsx', '/index.ts', '/index.tsx', '/index.js']:
            full = os.path.join(target, candidate + ext)
            if os.path.exists(full):
                return os.path.relpath(full, target)
    # Try direct match
    for ext in ['.ts', '.tsx', '.js', '.jsx', '.py', '.sh']:
        candidate = os.path.join(target, imp.replace('.', '/') + ext)
        if os.path.exists(candidate):
            return os.path.relpath(candidate, target)
    return None

# Process files
file_list_path = os.environ.get("_GRAPHIFY_FILE_LIST", "")
if file_list_path and os.path.exists(file_list_path):
    with open(file_list_path) as fl:
        file_list = [f.strip() for f in fl.readlines() if f.strip()]
else:
    file_list = [f.strip() for f in sys.stdin.readlines() if f.strip()]
processed = 0
export_registry = defaultdict(list)  # symbol -> [file_id]

for filepath in file_list:
    abs_path = filepath if os.path.isabs(filepath) else os.path.join(target, filepath)
    if not os.path.exists(abs_path):
        continue

    rel_path = os.path.relpath(abs_path, target)
    file_id = make_id(abs_path)
    lang = detect_language(abs_path)

    try:
        with open(abs_path, encoding='utf-8', errors='replace') as f:
            content = f.read()
    except Exception:
        continue

    line_count = content.count('\n') + 1

    # Create file node
    node = {
        "id": file_id,
        "label": os.path.basename(abs_path),
        "type": "file",
        "file_type": lang,
        "source_file": rel_path,
        "source_location": "L1",
        "metadata": {
            "language": lang,
            "lines": line_count,
            "kind": "file",
        },
    }
    nodes[file_id] = node

    # Directory node
    dir_path = os.path.dirname(rel_path)
    if dir_path:
        dir_id = make_id(os.path.join(target, dir_path))
        if dir_id not in nodes:
            nodes[dir_id] = {
                "id": dir_id,
                "label": os.path.basename(dir_path),
                "type": "directory",
                "file_type": "directory",
                "source_file": dir_path,
                "source_location": "",
                "metadata": {"kind": "directory"},
            }
        edges.append({
            "source": dir_id,
            "target": file_id,
            "relation": "contains",
            "confidence": "EXTRACTED",
            "weight": 1.0,
        })

    # Extract imports and exports
    extractor = EXTRACTORS.get(lang)
    if extractor:
        imports, exports = extractor(content, rel_path)

        # Create export nodes
        for exp in exports:
            exp_id = f"{file_id}__{re.sub(r'[^a-zA-Z0-9]', '_', exp).lower()}"
            kind = "function"
            if lang == 'markdown':
                kind = "heading"
            elif exp.startswith("table:"):
                kind = "table"
                exp = exp[6:]
            elif exp[0:1].isupper() and lang in ('typescript', 'javascript', 'python', 'java'):
                kind = "class"

            nodes[exp_id] = {
                "id": exp_id,
                "label": f"{exp}()" if kind == "function" else exp,
                "type": kind,
                "file_type": lang,
                "source_file": rel_path,
                "source_location": "",
                "metadata": {"kind": kind, "exported": True},
            }
            edges.append({
                "source": file_id,
                "target": exp_id,
                "relation": "exports",
                "confidence": "EXTRACTED",
                "weight": 1.0,
            })
            export_registry[exp.lower()].append(exp_id)

        # Process imports
        for imp in imports:
            resolved = resolve_import(imp, rel_path)
            if resolved:
                target_id = make_id(os.path.join(target, resolved))
                edges.append({
                    "source": file_id,
                    "target": target_id,
                    "relation": "imports",
                    "confidence": "EXTRACTED",
                    "weight": 1.0,
                })
            else:
                # External dependency
                dep_id = f"ext__{re.sub(r'[^a-zA-Z0-9]', '_', imp).lower()}"
                if dep_id not in nodes:
                    nodes[dep_id] = {
                        "id": dep_id,
                        "label": imp,
                        "type": "external",
                        "file_type": "dependency",
                        "source_file": "",
                        "source_location": "",
                        "metadata": {"kind": "external_dependency"},
                    }
                edges.append({
                    "source": file_id,
                    "target": dep_id,
                    "relation": "depends_on",
                    "confidence": "EXTRACTED",
                    "weight": 0.5,
                })

    processed += 1
    if processed % 100 == 0:
        print(f"  Processed {processed}/{len(file_list)} files...", file=sys.stderr)

# Simple community detection (connected components + directory grouping)
adj = defaultdict(set)
for e in edges:
    s, t = e.get("source", ""), e.get("target", "")
    if s in nodes and t in nodes:
        adj[s].add(t)
        adj[t].add(s)

community_id = 0
visited = set()
for nid in nodes:
    if nid in visited:
        continue
    # BFS
    queue = [nid]
    component = []
    while queue:
        cur = queue.pop(0)
        if cur in visited:
            continue
        visited.add(cur)
        component.append(cur)
        for neighbor in adj.get(cur, []):
            if neighbor not in visited:
                queue.append(neighbor)
    for member in component:
        nodes[member]["community"] = str(community_id)
    community_id += 1

# Deduplicate edges
seen_edges = set()
unique_edges = []
for e in edges:
    key = (e.get("source", ""), e.get("target", ""), e.get("relation", ""))
    if key not in seen_edges:
        seen_edges.add(key)
        unique_edges.append(e)

# Compact format strips metadata
if fmt == "compact":
    for nid in nodes:
        if "metadata" in nodes[nid]:
            del nodes[nid]["metadata"]

# Build output
node_list = list(nodes.values())
graph = {
    "nodes": node_list,
    "links": unique_edges,
    "stats": {
        "files_processed": processed,
        "total_nodes": len(node_list),
        "total_edges": len(unique_edges),
        "communities": community_id,
        "version": "graphify-core-1.0.0",
    },
}

with open(graph_file, 'w', encoding='utf-8') as f:
    json.dump(graph, f, ensure_ascii=False)

print(f"  Graph built: {len(node_list)} nodes, {len(unique_edges)} edges, {community_id} communities", file=sys.stderr)
PYEOF

# Record commit hash for incremental builds
if git -C "$TARGET" rev-parse HEAD &>/dev/null 2>&1; then
  git -C "$TARGET" rev-parse HEAD > "$OUT_DIR/.last_build"
fi

NODES=$(jq '.stats.total_nodes' "$GRAPH_FILE" 2>/dev/null || echo 0)
EDGES=$(jq '.stats.total_edges' "$GRAPH_FILE" 2>/dev/null || echo 0)
echo ""
echo "Done: $NODES nodes, $EDGES edges"
echo "Output: $GRAPH_FILE"
