# Stack

Every dependency Strata takes, with its version, licence, why it is here and what it costs. Standard
library first: if a sentence here cannot explain why Godot or GDScript alone was not enough, the
dependency does not belong.

## Runtime

| Dependency | Version | Licence | Why | Cost |
|---|---|---|---|---|
| Godot Engine | 4.7.2-stable | MIT | The engine: 3D rendering, input, physics, scene tree, text scenes on disk, headless runs. Pinned to this version locally and in CI (checksummed) | About 100 MB installed. Upgrading is a deliberate commit, never automatic |
| GDScript | built into Godot | MIT (with Godot) | The language the agent tooling closes a loop on; no build step; text scripts | Slower than native code for heavy per-frame loops. Measure before optimising; if that day comes, it is a new decision |

## Dev tools (never shipped, never in the game)

| Tool | Version | Licence | Why | Cost |
|---|---|---|---|---|
| `gda` (with `gda-mcp`) | 0.25.0 | MIT | Agent-facing Godot CLI and the project-scoped MCP server: structured scene validate/preflight, project info, headless iteration. Local only; needs Python 3.13 | A Python install on the dev machine; not needed on CI |
| `pi-review` (`AutumnsGrove/pi-extensions`) | `@main` | first-party house tool | Reads every pull request from `.github/pi-review.json` | CI minutes; do not push while it reads |
| `gitleaks` | action v3.0.0 | MIT | Secret scan on the pushed range in CI and with `make gitleaks` locally | CI minutes |
| Python 3 | 3.13 (local) | PSF | Thin local helper scripts in `tools/` when a rung needs one (generating textures, capturing a window). Never imported by the game | Dev-only |

No game runtime dependency is added without a row here, a reason the engine alone was not enough, and
a note in `docs/DECISIONS.md`.
