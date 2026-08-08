<h1 align="center">
  <br>
  <img src="https://img.shields.io/badge/%F0%9F%95%B8%EF%B8%8F-Graphify%20Toolkit-blue?style=for-the-badge&labelColor=0d1117&color=06b6d4" alt="Graphify Toolkit" height="40">
  <br>
  Turn any codebase into a queryable knowledge graph.
  <br>
</h1>

<p align="center">
  <a href="https://github.com/FvdHMBAI/graphify-toolkit/actions"><img src="https://github.com/FvdHMBAI/graphify-toolkit/actions/workflows/ci.yml/badge.svg" alt="CI"></a>&nbsp;
  <a href="https://github.com/FvdHMBAI/graphify-toolkit/stargazers"><img src="https://img.shields.io/github/stars/FvdHMBAI/graphify-toolkit?style=social" alt="GitHub Stars"></a>&nbsp;
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
</p>

<p align="center">
  <a href="#the-story">Story</a> · 
  <a href="#quick-start">Quick Start</a> · 
  <a href="#query-commands">Queries</a> · 
  <a href="#supported-languages">Languages</a> · 
  <a href="#the-agentstack-ecosystem">Ecosystem</a>
</p>

---

## The Story

We had 13 applications, 5 repositories, and a question: "Which apps break if we rename this database column?"

grep found 4 matches. The knowledge graph found 11. Seven of them were indirect: a function that called a function that used the column. grep doesn't follow call chains. Graphify does.

Three commands from zero to a fully queryable knowledge graph. No SaaS account. No API keys. Just `bash`, `jq`, and `python3`.

```
  ┌──────────────────────────────────────────────────────────────┐
  │  $ graphify-core.sh /path/to/your/project                   │
  │                                                              │
  │  Scanning 847 files...                                       │
  │  Extracted 2,341 nodes and 4,128 edges.                      │
  │  Graph saved to graphify-out/graph.json (1.2 MB)             │
  │                                                              │
  │  $ graphify-query.sh impact "src/auth/middleware.ts"          │
  │                                                              │
  │  11 files affected:                                          │
  │    src/api/login.ts (direct import)                          │
  │    src/api/register.ts (direct import)                       │
  │    src/middleware.ts (re-export)                              │
  │    src/app/layout.tsx (via middleware.ts)                     │
  │    ... 7 more                                                │
  └──────────────────────────────────────────────────────────────┘
```

<p align="center">
  <img src="demo/demo.gif" alt="Graphify Toolkit Demo" width="700">
</p>

---

<table>
  <tr>
    <td align="center"><strong>3,472</strong><br><sub>RAG Chunks in Production</sub></td>
    <td align="center"><strong>17,169</strong><br><sub>Vault Files Indexed</sub></td>
    <td align="center"><strong>5</strong><br><sub>Repos Merged into System Graph</sub></td>
    <td align="center"><strong>0</strong><br><sub>Cloud Dependencies</sub></td>
  </tr>
</table>

<p align="center"><sub>Numbers from a live system. Graphify indexes 5 repos nightly into a single system graph.</sub></p>

---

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

## What It Does

Graphify extracts nodes (files, functions, classes, tables, headings) and edges (imports, exports, contains, depends_on) from your codebase:

```
your-project/
  src/auth/middleware.ts    ->  [file] middleware.ts
    export authMiddleware   ->    [function] authMiddleware()
    import verifyToken      ->    [edge] imports -> jwt.ts
  src/utils/jwt.ts          ->  [file] jwt.ts
    export verifyToken      ->    [function] verifyToken()
```

Output: `graphify-out/graph.json`. A portable JSON file you can query, merge, visualize, or feed into any tool.

## Query Commands

### Search

Find nodes matching a term:

```bash
graphify-query.sh search "auth"
# [file] src/auth/middleware.ts (12 connections)
# [function] authMiddleware (8 connections)
# [function] verifyToken (5 connections)
```

### Impact Analysis

See what breaks when you change a file:

```bash
graphify-query.sh impact "src/auth/middleware.ts"
# 11 files affected (3 direct, 8 transitive)
```

### Shortest Path

How does module A connect to module B?

```bash
graphify-query.sh path "login" "database"
# login -> authMiddleware -> verifyToken -> dbQuery -> database
```

### God Nodes

Find architectural bottlenecks (nodes with the most connections):

```bash
graphify-query.sh god-nodes --top 5
# 1. src/lib/utils.ts          (47 dependents)
# 2. src/auth/middleware.ts     (23 dependents)
# 3. src/components/Layout.tsx  (19 dependents)
```

### Community Detection

Find clusters of tightly connected code:

```bash
graphify-query.sh communities
# Community 1: auth (middleware.ts, jwt.ts, session.ts)
# Community 2: api (routes/*, handlers/*)
# Community 3: ui (components/*, pages/*)
```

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

## Multi-Repo System Graph

Graphify can merge graphs from multiple repositories into a single system graph:

```bash
# Build individual graphs
graphify-core.sh /path/to/repo-1
graphify-core.sh /path/to/repo-2
graphify-core.sh /path/to/repo-3

# Merge into one system graph
graphify-merge.sh /path/to/output/system-graph.json \
  /path/to/repo-1/graphify-out/graph.json \
  /path/to/repo-2/graphify-out/graph.json \
  /path/to/repo-3/graphify-out/graph.json
```

Query across all repos at once. Find cross-repo dependencies. See the full picture.

## MCP Integration

Graphify ships with an MCP server that lets AI agents query your knowledge graph directly:

```bash
graphify-mcp-server.sh /path/to/system-graph.json
```

Available MCP tools: `query_graph`, `get_node`, `get_neighbors`, `shortest_path`, `god_nodes`, `get_community`, `get_pr_impact`.

Your AI agent can now answer "What would this change break?" before making it.

## Use Cases

| Scenario | Command | What you learn |
|----------|---------|----------------|
| **Before a refactor** | `impact "src/auth/middleware.ts"` | Every file that depends on this module |
| **New to a codebase** | `god-nodes --top 10` | The 10 most important files to understand first |
| **PR review** | `get_pr_impact` (via MCP) | Which subsystems a PR touches |
| **Architecture audit** | `communities` | Natural module boundaries vs. actual code organization |
| **Dependency tracking** | `path "A" "B"` | How two seemingly unrelated modules connect |

## In Production

Graphify runs as a nightly cron job across our infrastructure:

| Metric | Value |
|--------|-------|
| Repos indexed | **5** |
| System graph nodes | **3,472+** |
| Nightly rebuild | **04:00 via cron** |
| Query latency | **< 50ms** |

## Configuration

Edit `graphify-config.json`:

```json
{
  "exclude_dirs": ["node_modules", ".git", "dist", ".next"],
  "exclude_files": ["*.min.js", "package-lock.json"],
  "max_file_size_kb": 500,
  "extractors": ["typescript", "python", "bash", "sql", "markdown"]
}
```

## The AgentStack Ecosystem

Graphify is one of five open-source tools for AI governance:

| Tool | What it does |
|---|---|
| **[GuardRail](https://github.com/FvdHMBAI/guardrail)** | Pre-execution security. 172 guards, 96% enforcement rate. |
| **[Model Router](https://github.com/FvdHMBAI/model-router)** | Shell-native LLM routing. One config, every model. |
| **[NightShift](https://github.com/FvdHMBAI/nightshift)** | Overnight code improvement. Lint, types, security, docs. |
| **Graphify Toolkit** | Codebase knowledge graph (you are here). |
| **[Autonomie OS](https://github.com/FvdHMBAI/autonomie-os)** | Self-improving agent framework. Learns from every session. |

Each tool works standalone. Together, they form a governance layer for AI-assisted development.

**Learn the principles behind this stack:** [18 free lessons on KI-Governance](https://lernen.promptandbuild.de)

## Requirements

- bash 4+, jq, python3
- Optional: Ollama or Claude API key (for LLM-enhanced extraction)

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). Browse [good first issues](https://github.com/FvdHMBAI/graphify-toolkit/issues?q=is%3Aissue+is%3Aopen+label%3A%22good+first+issue%22).

## License

MIT. See [LICENSE](LICENSE).

---

<p align="center">
  Built by <a href="https://promptandbuild.de">Prompt & Build</a>.<br>
  Part of <a href="https://github.com/FvdHMBAI/agent-stack">AgentStack</a>: the complete governance layer for AI agents.
</p>
