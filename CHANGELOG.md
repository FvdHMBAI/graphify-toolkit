# Changelog

## [1.0.0] - 2026-08-02

### Added

- **Standalone core** (`core/graphify-core.sh`): Build knowledge graphs without any external dependencies. Supports TypeScript, JavaScript, Python, Go, Bash, SQL, Markdown, and more.
- **Query engine** (`core/graphify-query.sh`): Search, shortest path, impact analysis, god-nodes, neighbors, and statistics — all from the terminal.
- **Test suite**: 31 tests covering graph building, querying, impact analysis, multi-repo merge, and error handling.
- **GitHub Actions CI**: Automated testing on push and PR.
- **Sample project**: Working TypeScript + Markdown example with pre-built graph output.
- **CI integration example**: Pre-commit hook that warns about high-impact changes.
- Incremental builds via `--update` flag (uses git diff).
- Community detection (connected components).
- Compact output format via `--format compact`.

### Changed

- Graphify Toolkit is now **fully standalone** — no external `graphify` package or API key required.
- The `graphify` Python package is optional for semantic enrichment.
- Updated README with comprehensive documentation, real query examples, and comparison table.

## [0.1.0] - 2026-07-25

### Added

- Initial release with multi-repo orchestration scripts.
- `graphify-build.sh`: Multi-repo graph builder.
- `graphify-merge.sh`: Cross-repo graph merger with automatic edge detection.
- `graphify-impact.sh`: Impact analysis with configurable depth.
- `graphify-query-all.sh`: Cross-repo querying.
- `graphify-auto-rebuild.sh`: Incremental rebuild with lockfile protection.
- Claude Code skill for interactive graph exploration.
