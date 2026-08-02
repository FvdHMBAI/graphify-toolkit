#!/usr/bin/env bash
# Test suite for graphify-toolkit core
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
CORE="$ROOT_DIR/core/graphify-core.sh"
QUERY="$ROOT_DIR/core/graphify-query.sh"
SAMPLE="$ROOT_DIR/examples/sample-project"

PASS=0
FAIL=0
ERRORS=""

assert() {
  local desc="$1"
  local result="$2"
  local expected="$3"
  if echo "$result" | grep -qE "$expected"; then
    PASS=$((PASS + 1))
    echo "  PASS: $desc"
  else
    FAIL=$((FAIL + 1))
    ERRORS="${ERRORS}\n  FAIL: $desc\n    expected: $expected\n    got: $(echo "$result" | head -3)"
    echo "  FAIL: $desc"
  fi
}

assert_exit() {
  local desc="$1"
  local cmd="$2"
  local expected_code="$3"
  eval "$cmd" >/dev/null 2>&1
  local actual=$?
  if [[ "$actual" -eq "$expected_code" ]]; then
    PASS=$((PASS + 1))
    echo "  PASS: $desc"
  else
    FAIL=$((FAIL + 1))
    ERRORS="${ERRORS}\n  FAIL: $desc (exit $actual, expected $expected_code)"
    echo "  FAIL: $desc"
  fi
}

# Clean up any previous test output
rm -rf "$SAMPLE/graphify-out" 2>/dev/null

echo "=== graphify-toolkit test suite ==="
echo ""

# ─── Test 1: Graph Building ───
echo "--- Core: Graph Building ---"

OUTPUT=$("$CORE" "$SAMPLE" 2>&1)
assert "graphify-core runs successfully" "$OUTPUT" "Done:"
assert "graph reports nodes" "$OUTPUT" "[0-9]+ nodes"
assert "graph reports edges" "$OUTPUT" "[0-9]+ edges"

# Check output file
assert "graph.json exists" "$(ls "$SAMPLE/graphify-out/graph.json" 2>&1)" "graph.json"

# Check graph content
NODES=$(python3 -c "import json; print(len(json.load(open('$SAMPLE/graphify-out/graph.json'))['nodes']))")
EDGES=$(python3 -c "import json; print(len(json.load(open('$SAMPLE/graphify-out/graph.json'))['links']))")
assert "graph has nodes" "$NODES" "^[1-9]"
assert "graph has edges" "$EDGES" "^[1-9]"

# Check node structure
NODE_KEYS=$(python3 -c "
import json
n = json.load(open('$SAMPLE/graphify-out/graph.json'))['nodes'][0]
print(' '.join(sorted(n.keys())))
")
assert "nodes have id field" "$NODE_KEYS" "id"
assert "nodes have label field" "$NODE_KEYS" "label"
assert "nodes have type field" "$NODE_KEYS" "type"

# Check that imports are detected
IMPORT_EDGES=$(python3 -c "
import json
edges = json.load(open('$SAMPLE/graphify-out/graph.json'))['links']
print(sum(1 for e in edges if e.get('relation') == 'imports'))
")
assert "import edges detected" "$IMPORT_EDGES" "^[1-9]"

# Check exports detected
EXPORT_EDGES=$(python3 -c "
import json
edges = json.load(open('$SAMPLE/graphify-out/graph.json'))['links']
print(sum(1 for e in edges if e.get('relation') == 'exports'))
")
assert "export edges detected" "$EXPORT_EDGES" "^[1-9]"

# Check specific nodes
HAS_MIDDLEWARE=$(python3 -c "
import json
nodes = json.load(open('$SAMPLE/graphify-out/graph.json'))['nodes']
print('found' if any('middleware' in n.get('label','').lower() for n in nodes) else 'missing')
")
assert "middleware node found" "$HAS_MIDDLEWARE" "found"

HAS_JWT=$(python3 -c "
import json
nodes = json.load(open('$SAMPLE/graphify-out/graph.json'))['nodes']
print('found' if any('jwt' in n.get('label','').lower() for n in nodes) else 'missing')
")
assert "jwt node found" "$HAS_JWT" "found"

echo ""

# ─── Test 2: Incremental Build ───
echo "--- Core: Incremental Build ---"

# Run again — should work in incremental mode if git is available
OUTPUT2=$("$CORE" "$SAMPLE" --update 2>&1)
assert "incremental build runs" "$OUTPUT2" "Done:|No source files"

echo ""

# ─── Test 3: Query - Search ───
echo "--- Query: Search ---"

export GRAPHIFY_GRAPH="$SAMPLE/graphify-out/graph.json"

SEARCH_RESULT=$("$QUERY" search "auth" 2>&1)
assert "search finds auth nodes" "$SEARCH_RESULT" "auth"
assert "search shows node type" "$SEARCH_RESULT" "\[.*\]"

SEARCH_EMPTY=$("$QUERY" search "nonexistent_xyz_12345" 2>&1)
assert "search returns empty for garbage" "$SEARCH_EMPTY" "No nodes matching"

echo ""

# ─── Test 4: Query - Stats ───
echo "--- Query: Stats ---"

STATS=$("$QUERY" stats 2>&1)
assert "stats shows node count" "$STATS" "Nodes:"
assert "stats shows edge count" "$STATS" "Edges:"
assert "stats shows node types" "$STATS" "Node types:"
assert "stats shows edge types" "$STATS" "Edge types:"

echo ""

# ─── Test 5: Query - God Nodes ───
echo "--- Query: God Nodes ---"

GODS=$("$QUERY" god-nodes --top 5 2>&1)
assert "god-nodes returns results" "$GODS" "connections"

echo ""

# ─── Test 6: Query - Impact ───
echo "--- Query: Impact ---"

IMPACT=$("$QUERY" impact "middleware.ts" 2>&1)
assert "impact finds middleware" "$IMPACT" "middleware"
assert "impact shows affected count" "$IMPACT" "Affected"

echo ""

# ─── Test 7: Query - Path ───
echo "--- Query: Path ---"

PATH_RESULT=$("$QUERY" path "middleware" "jwt" 2>&1)
assert "path finds route" "$PATH_RESULT" "hop|Path"

echo ""

# ─── Test 8: Query - Neighbors ───
echo "--- Query: Neighbors ---"

NEIGHBORS=$("$QUERY" neighbors "middleware" 2>&1)
assert "neighbors returns results" "$NEIGHBORS" "Neighbors|Total"

echo ""

# ─── Test 9: Multi-repo Merge ───
echo "--- Multi-repo Merge ---"

MERGE_SCRIPT="$ROOT_DIR/bin/graphify-merge.sh"
if [[ -x "$MERGE_SCRIPT" ]]; then
  # Create a second tiny project
  SAMPLE2=$(mktemp -d)
  mkdir -p "$SAMPLE2/src"
  cat > "$SAMPLE2/src/index.ts" << 'EOF'
import { authMiddleware } from 'shared-auth'
export function main() { console.log('hello') }
EOF
  "$CORE" "$SAMPLE2" >/dev/null 2>&1

  export GRAPHIFY_SYSTEM_DIR=$(mktemp -d)
  "$MERGE_SCRIPT" "$SAMPLE" "$SAMPLE2" 2>&1 | tail -3
  MERGE_RESULT=$?

  if [[ -f "$GRAPHIFY_SYSTEM_DIR/graph.json" ]]; then
    MERGED_NODES=$(python3 -c "import json; print(json.load(open('$GRAPHIFY_SYSTEM_DIR/graph.json'))['stats']['totalNodes'])")
    assert "merged graph has nodes from both" "$MERGED_NODES" "^[1-9]"
  else
    assert "merge creates graph.json" "missing" "graph.json"
  fi

  rm -rf "$SAMPLE2" "$GRAPHIFY_SYSTEM_DIR"
else
  echo "  SKIP: graphify-merge.sh not found"
fi

echo ""

# ─── Test 10: Help / Error handling ───
echo "--- Error Handling ---"

assert_exit "core --help exits 0" "'$CORE' --help" 0
assert_exit "core --version exits 0" "'$CORE' --version" 0
assert_exit "query --help exits 0" "'$QUERY' --help" 0
assert_exit "query bad command exits 1" "'$QUERY' badcmd" 1

echo ""

# ─── Cleanup ───
rm -rf "$SAMPLE/graphify-out" 2>/dev/null
unset GRAPHIFY_GRAPH GRAPHIFY_SYSTEM_DIR

# ─── Summary ───
echo "=== Results ==="
echo "  PASS: $PASS"
echo "  FAIL: $FAIL"
if [[ $FAIL -gt 0 ]]; then
  echo -e "\nFailures:$ERRORS"
  exit 1
fi
echo ""
echo "All tests passed."
exit 0
