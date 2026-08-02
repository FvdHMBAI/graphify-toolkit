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

Graphify Toolkit extends [graphify](https://github.com/safishamsi/graphify) with scripts that work across multiple repositories:

| Script | Purpose |
|--------|---------|
| `graphify-build.sh` | Build knowledge graphs for one or many repos |
| `graphify-merge.sh` | Merge per-repo graphs into one system-wide graph with cross-repo edge detection |
| `graphify-query-all.sh` | Query across all repos at once |
| `graphify-impact.sh` | Show blast radius of a file change (affected nodes, depth control) |
| `graphify-auto-rebuild.sh` | Incremental rebuild via cron or post-push, with lockfile protection |

## Quick start

```bash
# Install graphify first
pip install graphifyy
# or: uv tool install graphifyy

# Clone the toolkit
git clone https://github.com/FvdHMBAI/graphify-toolkit.git
cd graphify-toolkit
chmod +x bin/*.sh

# Set your repos (colon-separated)
export GRAPHIFY_REPOS="/path/to/repo-a:/path/to/repo-b"

# Build graphs for all repos + merge into system graph
bin/graphify-build.sh

# Query across everything
bin/graphify-query-all.sh "Which modules handle authentication?"

# Check impact before changing a file
bin/graphify-impact.sh src/auth/login.ts
bin/graphify-impact.sh --diff   # analyze all uncommitted changes
```

## Impact analysis

The killer feature. Before you touch a file, see what breaks:

```
$ bin/graphify-impact.sh src/auth/middleware.ts

  File: src/auth/middleware.ts
  Direct nodes: 3
  Affected nodes (depth 2): 47
    [function] validateToken, refreshSession, checkPermissions
    [api-route] /api/users, /api/admin, /api/bookings
      ... and 12 more
    [component] LoginForm, ProtectedRoute, AdminPanel
      ... and 8 more
  WARNING: HIGH IMPACT — 47 affected nodes!
```

Use `--diff` to analyze all files changed in your working tree at once.

## Cross-repo merge

`graphify-merge.sh` detects cross-repo links automatically by matching shared function signatures. If `AuthService.validateToken()` exists in both your API and your frontend, the merge creates a `shares_implementation` edge between them.

This reveals architectural dependencies no single-repo analysis can surface.

The merged graph lives at `$GRAPHIFY_SYSTEM_DIR/graph.json` (default: `./system-graph/graph.json`).

## Claude Code skill

Graphify Toolkit includes a drop-in Claude Code skill for interactive graph exploration:

```bash
# Install the skill
cp -r skill/* ~/.claude/skills/graphify/

# Then in Claude Code:
/graphify                          # build graph for current directory
/graphify query "How does auth work?"   # query the graph
/graphify path "AuthModule" "Database"  # shortest path
/graphify explain "PaymentService"      # explain a node
```

The skill handles code, docs, PDFs, images, and videos. It uses AST extraction for code (free, no API key) and optional Gemini for semantic enrichment of documents.

## CI/CD integration

### Cron (nightly rebuild)

```cron
0 4 * * * GRAPHIFY_REPOS=/path/a:/path/b /opt/graphify-toolkit/bin/graphify-build.sh >> /var/log/graphify.log 2>&1
```

### Git post-commit hook

```bash
#!/bin/bash
graphify-auto-rebuild.sh "$(git rev-parse --show-toplevel)" &
```

### GitHub Actions

```yaml
- name: Update knowledge graph
  run: |
    pip install graphifyy
    ./graphify-toolkit/bin/graphify-auto-rebuild.sh .
```

## Environment

| Variable | Default | Description |
|----------|---------|-------------|
| `GRAPHIFY_REPOS` | *(none)* | Colon-separated list of repo paths |
| `GRAPHIFY_BIN` | `graphify` | Path to graphify binary |
| `GRAPHIFY_SYSTEM_DIR` | `./system-graph` | Output dir for merged system graph |
| `GRAPHIFY_LOG` | `/var/log/graphify-auto-rebuild.log` | Log file for auto-rebuild |
| `GEMINI_API_KEY` | *(none)* | API key for semantic extraction (optional) |

## Requirements

- Bash 4+, Python 3.8+
- [graphify](https://github.com/safishamsi/graphify) installed and on PATH
- Linux or macOS

## License

MIT. See [LICENSE](LICENSE).

---

<p align="center">
  Built by <a href="https://promptandbuild.de">Prompt & Build</a>.<br>
  Used in production to orchestrate knowledge graphs across 7 repositories and 15+ applications.
</p>
