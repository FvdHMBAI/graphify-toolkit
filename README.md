<h1 align="center">Graphify Toolkit</h1>

[![Part of AgentStack](https://img.shields.io/badge/Part%20of-AgentStack-blue?style=flat-square)](https://github.com/FvdHMBAI/agent-stack)

<p align="center">
  <strong>Turn any codebase into a queryable knowledge graph.</strong><br>
  One command. Zero cloud dependencies. Works offline.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
  <a href="https://github.com/FvdHMBAI/graphify-toolkit/actions"><img src="https://github.com/FvdHMBAI/graphify-toolkit/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/FvdHMBAI/graphify-toolkit/stargazers"><img src="https://img.shields.io/github/stars/FvdHMBAI/graphify-toolkit?style=social" alt="GitHub Stars"></a>
</p>

---

<p align="center">
  <img src="demo/demo.gif" alt="Graphify Toolkit Demo" width="700">
</p>

---

I needed to know: if I change this one function, what breaks?

`grep` found 3 references. Graphify found 47 -- across 5 repos.

That was the moment I stopped guessing about my codebase and started querying it. One shell command turns your source code into a JSON knowledge graph. No SaaS account. No API keys. Just `bash`, `jq`, and `python3`. Every dependency you already have.

## Quick Start

```bash
# Install
git clone https://github.com/FvdHMBAI/graphify-toolkit.git
cd graphify-toolkit && bash install.sh

# Build a graph
graphify-core.sh /path/to/your/project

# Query it
graphify-query.sh search "auth"
graphify-query.sh impact "src/auth/middleware.ts"
graphify-query.sh path "login" "database"
graphify-query.sh god-nodes --top 10
```

**Three commands from zero to a fully queryable knowledge graph.**

## What It Does

Graphify extracts nodes (files, functions, classes, tables, headings) and edges (imports, exports, contains, depends_on) from your codebase:

```
your-project/
  src/auth/middleware.ts    →  [file] middleware.ts
    export authMiddleware   →    [function] authMiddleware()
    import verifyToken      →    [edge] imports → jwt.ts
  src/utils/jwt.ts          →  [file] jwt.ts
    export verifyToken      →    [function] verifyToken()
```

Output: `graphify-out/graph.json` -- a portable JSON file you can query, merge, visualize, or feed into any tool.

## Supported Languages

| Language | Extraction |
|----------|-----------|
| TypeScript / JavaScript | imports, exports, require() |
| Python | import/from, def/class |
| Go | imports, exported functions |
| Bash | source/. commands, function definitions |
| SQL | CREATE TABLE, FROM/JOIN references |
| Markdown | links, headings |
| YAML / JSON / TOML | structure |
| Dockerfile / Terraform | structure |

## Query Commands

### Search

Find nodes matching a term:

```
$ graphify-query.sh search "auth"

Found 6 nodes matching 'auth':

  [file        ] middleware.ts                             src/auth/middleware.ts
  [function    ] authMiddleware()                          src/auth/middleware.ts
  [function    ] requireAdmin()                            src/auth/middleware.ts
  [class       ] AuthContext                               src/auth/middleware.ts
  [directory   ] auth                                      src/auth
```

### Impact Analysis

The killer feature. Before you touch a file, see what breaks:

```
$ graphify-query.sh impact "middleware.ts"

  File: middleware.ts
  Direct nodes: 4
  Affected (depth 2): 16
    [directory] api, docs, utils, auth
    [file] jwt.ts, users.ts, architecture.md
    [function] createToken(), verifyToken(), listUsers(), createUser(), getUserById()
    [heading] Security, Data flow, Architecture, Overview

  WARNING: HIGH IMPACT — 16 affected nodes!
```

Or check all uncommitted changes at once:

```bash
graphify-query.sh impact --diff
```

### Shortest Path

Trace how two concepts are connected:

```
$ graphify-query.sh path "middleware" "jwt"

Path from 'middleware.ts' to 'jwt.ts' (2 hops):

     middleware.ts                              (file)
  -> authMiddleware()                           (function) [exports]
  -> jwt.ts                                     (file) [imports]
```

### God Nodes

Find the most connected modules -- your architectural bottlenecks:

```
$ graphify-query.sh god-nodes --top 5

=== Top 5 most connected nodes ===

    8 connections  [file      ]  middleware.ts            src/auth/middleware.ts
    6 connections  [file      ]  users.ts                src/api/users.ts
    5 connections  [file      ]  jwt.ts                  src/utils/jwt.ts
```

### Statistics

```
$ graphify-query.sh stats

=== Graph Statistics ===

  Nodes:       22
  Edges:       23
  Communities: 1

  Node types:
    function                 8
    file                     5
    directory                4

  Edge types:
    exports                 13
    contains                 5
    imports                  5
```

## Multi-Repo Support

Build graphs across multiple repositories and merge them into one system-wide graph:

```bash
# Set your repos
export GRAPHIFY_REPOS="/path/to/api:/path/to/frontend:/path/to/shared-lib"

# Build all + merge
graphify-build.sh

# Query across everything
graphify-query-all.sh "Which services call the payment API?"
```

The merge engine detects when two repos share function signatures (e.g., an API client calling an API server) and creates `shares_implementation` edges automatically -- revealing architectural dependencies no single-repo analysis can surface.

## In Production

This is not a side project. Graphify runs 24/7 in a production infrastructure managing 15+ applications:

- **System graph merges 5 repositories** into a single queryable knowledge graph. Auth service, community platform, booking system, admin tools, monitoring -- all connected, all traversable.
- **Daily rebuild at 04:00 via cron.** Every morning, the graph reflects last night's commits. No manual intervention.
- **MCP server integration.** Every AI agent in the stack -- Claude Code, Gemini, custom automation -- queries the same graph via Model Context Protocol. Ask any agent "what depends on the auth middleware?" and it answers from the graph, not from guessing.
- **Impact analysis as a pre-commit gate.** A hook catches commits with >20 affected nodes before they ship. Developers see the blast radius before the code leaves their machine.

When you manage a codebase across multiple repos, multiple teams, and multiple AI agents, `grep` stops being enough. Graphify is how we made the architecture queryable.

## CI/CD Integration

### Pre-Commit Impact Gate

Block commits that affect too many nodes:

```bash
cp examples/ci-integration.sh .git/hooks/pre-commit
export GRAPHIFY_IMPACT_THRESHOLD=15
```

### Incremental Builds

Only re-extract changed files (uses git diff internally):

```bash
graphify-core.sh /path/to/project --update
```

### Nightly Cron

```cron
0 4 * * * graphify-build.sh /path/to/repo1 /path/to/repo2 >> /var/log/graphify.log 2>&1
```

### GitHub Actions

```yaml
- name: Build knowledge graph
  run: |
    sudo apt-get install -y jq
    ./graphify-toolkit/core/graphify-core.sh .
    ./graphify-toolkit/core/graphify-query.sh stats
```

## Claude Code Skill

Graphify Toolkit includes a drop-in [Claude Code](https://docs.anthropic.com/en/docs/claude-code) skill for interactive graph exploration:

```bash
# Install the skill
cp -r skill/* ~/.claude/skills/graphify/

# Then in Claude Code:
/graphify                              # build graph for current directory
/graphify query "How does auth work?"  # query the graph
/graphify path "AuthModule" "Database" # shortest path
```

## Architecture

```
graphify-toolkit/
  core/
    graphify-core.sh         # Graph builder: code → graph.json (standalone)
    graphify-query.sh        # Query engine: search, path, impact, stats, god-nodes
  bin/
    graphify-build.sh        # Multi-repo build orchestrator
    graphify-merge.sh        # Cross-repo graph merger (auto cross-links)
    graphify-impact.sh       # Standalone impact analysis
    graphify-query-all.sh    # Cross-repo query
    graphify-auto-rebuild.sh # Incremental rebuild (cron/hook)
  examples/
    sample-project/          # Working example with TS + Markdown
    output/                  # Example graph.json
    ci-integration.sh        # Pre-commit hook example
  tests/
    test-graphify.sh         # Test suite (31 tests)
  skill/
    SKILL.md                 # Claude Code skill integration
```

## Graph Format

```json
{
  "nodes": [
    {
      "id": "src_auth_middleware_ts",
      "label": "middleware.ts",
      "type": "file",
      "file_type": "typescript",
      "source_file": "src/auth/middleware.ts",
      "metadata": { "language": "typescript", "lines": 18, "kind": "file" },
      "community": "0"
    }
  ],
  "links": [
    {
      "source": "src_auth_middleware_ts",
      "target": "src_utils_jwt_ts",
      "relation": "imports",
      "confidence": "EXTRACTED",
      "weight": 1.0
    }
  ],
  "stats": { "total_nodes": 22, "total_edges": 23, "communities": 1 }
}
```

Compatible with D3.js, Gephi, Neo4j, Obsidian Canvas, or any tool that reads JSON graphs.

## How It Compares

| Feature | Graphify Toolkit | Sourcegraph | GitHub Code Search | grep |
|---------|-----------------|-------------|-------------------|------|
| Self-hosted | Yes | Enterprise only | No | Yes |
| Dependencies | bash + jq + python3 | Docker + infra | N/A | None |
| Knowledge graph | Full (nodes + edges + communities) | Code Intel (limited) | No | No |
| Impact analysis | Depth-configurable, pre-commit gate | Limited | No | No |
| Multi-repo merge | Auto cross-repo edge detection | Yes | Yes | Manual |
| Offline | Yes | No | No | Yes |
| Cost | Free | $$$ | Free (limited) | Free |
| Setup time | 30 seconds | Hours | N/A | N/A |

## Optional: Semantic Enrichment

The standalone core uses pure AST extraction (free, no API key). For richer semantic analysis, install the [graphify](https://github.com/safishamsi/graphify) Python package:

```bash
pip install graphifyy
export GEMINI_API_KEY="..."  # optional: enables semantic extraction
graphify-build.sh /path/to/project  # uses graphify if available, falls back to core
```

## Environment Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `GRAPHIFY_GRAPH` | Auto-detected | Path to graph.json for queries |
| `GRAPHIFY_PROJECT` | Current directory | Project root |
| `GRAPHIFY_REPOS` | -- | Colon-separated repo paths for multi-repo |
| `GRAPHIFY_SYSTEM_DIR` | `./system-graph` | Merged graph output directory |
| `GRAPHIFY_IMPACT_THRESHOLD` | 20 | Impact warning threshold |
| `GEMINI_API_KEY` | -- | Optional: semantic extraction via Gemini |

## Requirements

- Bash 4+
- `jq`
- Python 3.8+ (stdlib only, no pip packages)
- Linux or macOS

## Part of the AgentStack Ecosystem

Graphify is one piece of a larger open-source stack for building autonomous, governed AI systems:

| Tool | What it does |
|------|-------------|
| **[GuardRail](https://github.com/FvdHMBAI/guardrail)** | Pre-commit hooks and runtime gates that enforce code quality, security, and compliance rules before AI-generated code ships |
| **[Model Router](https://github.com/FvdHMBAI/model-router)** | Intelligent model selection -- routes prompts to the right LLM based on task complexity, cost tier, and capability requirements |
| **[Night Shift](https://github.com/FvdHMBAI/nightshift)** | Autonomous overnight agent orchestration -- queues tasks, runs them while you sleep, reports results in the morning |
| **[Autonomie-OS](https://github.com/FvdHMBAI/autonomie-os)** | The operating system that ties it all together -- agent lifecycle, memory, permissions, and governance in one framework |

Each tool works standalone. Together, they form **AgentStack** -- infrastructure for teams that run AI agents in production, not just in demos.

For teams that need the full governance stack (GuardRail Pro + Compliance Shield + priority support), see [AgentStack Pro](https://github.com/FvdHMBAI/agent-stack/blob/main/BUNDLE.md) (EUR 79/dev/month).

## Built by

**Frederik von der Heyden** -- Solo-Founder building AI-native infrastructure for the German golf industry and beyond. Graphify started as a personal tool to keep a growing multi-repo architecture under control. Now it runs in production every day, queried by humans and AI agents alike.

- Learn about KI-Governance: [lernen.promptandbuild.de](https://lernen.promptandbuild.de)
- Newsletter: [promptandbuild.de](https://promptandbuild.de)

## License

[MIT](LICENSE)

---

<p align="center">
  Used in production to orchestrate knowledge graphs across 5 repositories and 15+ applications.<br>
  If Graphify Toolkit helps you understand your codebase, consider giving it a <a href="https://github.com/FvdHMBAI/graphify-toolkit">star</a>. It helps others find it.
</p>
