<h1 align="center">Graphify Toolkit</h1>

<p align="center">
  Multi-repo knowledge graph orchestration for codebases.<br>
  Build, merge, query, and analyze impact across repositories.
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="MIT License"></a>
  <a href="https://github.com/FvdHMBAI/graphify-toolkit/stargazers"><img src="https://img.shields.io/github/stars/FvdHMBAI/graphify-toolkit?style=social" alt="GitHub Stars"></a>
</p>

## What it does

Graphify Toolkit extends [graphify](https://github.com/Apple/graphify) with scripts that work across multiple repositories:

| Script | Purpose |
|--------|---------|
| `graphify-build.sh` | Build knowledge graphs for one or many repos |
| `graphify-merge.sh` | Merge per-repo graphs into one system-wide graph |
| `graphify-query-all.sh` | Query across all repos at once |
| `graphify-impact.sh` | Show blast radius of a file change (affected nodes, depth control) |
| `graphify-auto-rebuild.sh` | Watch for changes and rebuild automatically |

## Quick start

```bash
git clone https://github.com/FvdHMBAI/graphify-toolkit.git
cd graphify-toolkit

# Set your repos (colon-separated)
export GRAPHIFY_REPOS="/path/to/repo-a:/path/to/repo-b"

# Build graphs for all repos
bin/graphify-build.sh

# Merge into a system graph
bin/graphify-merge.sh

# Query across everything
bin/graphify-query-all.sh "Which modules handle authentication?"

# Check impact before changing a file
bin/graphify-impact.sh src/auth/login.ts
bin/graphify-impact.sh --diff   # analyze all uncommitted changes
```

## Impact analysis

The killer feature. Before you touch a file, see what breaks:

```
$ bin/graphify-impact.sh src/api/routes.ts

  Impact analysis: src/api/routes.ts
  Depth: 2

  Direct dependencies (depth 1):
    -> AuthMiddleware (src/middleware/auth.ts)
    -> RateLimiter (src/middleware/rate-limit.ts)
    -> UserController (src/controllers/user.ts)

  Transitive (depth 2):
    -> SessionStore (src/services/session.ts)
    -> ProfileService (src/services/profile.ts)

  5 nodes affected. Review before committing.
```

Use `--diff` to analyze all files changed in your working tree at once.

## System graph

`graphify-merge.sh` detects cross-repo links automatically by matching shared function signatures, import paths, and API endpoints. The merged graph lives at `$GRAPHIFY_SYSTEM_DIR/graph.json` (default: `./system-graph/graph.json`).

## Claude Code integration

Graphify Toolkit includes a Claude Code skill for interactive graph queries:

```bash
# Copy the skill to your Claude Code config
cp -r skill/graphify ~/.claude/skills/

# Then in Claude Code, use:
# /graphify "How does the auth flow work across services?"
```

## Environment

| Variable | Default | Description |
|----------|---------|-------------|
| `GRAPHIFY_REPOS` | *(none)* | Colon-separated list of repo paths to process |
| `GRAPHIFY_SYSTEM_DIR` | `./system-graph` | Where the merged system graph is written |

## Requirements

- bash 4+, jq
- [graphify](https://github.com/Apple/graphify) installed and on PATH
- Linux or macOS

## License

MIT. See [LICENSE](LICENSE).

---

<p align="center">
  Built by <a href="https://promptandbuild.de">Prompt & Build</a>.<br>
  Used in production to orchestrate knowledge graphs across 5 repositories and 15+ applications.
</p>
