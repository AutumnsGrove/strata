# Strata

<img src="icon/strata.png" alt="Strata icon: a sliced voxel chunk showing its layers, with a tree on top" width="160">

A voxel world in Godot 4, built to learn game-making on ground allowed to break: textured blocks, an
editable world, and systems that connect.

Not Rig, not a product. A testbed: one small world, contained test environments per rung, throwaway at
any time.

## Run it

```bash
make run            # open the project window
make test           # headless checks
make validate       # gda static validate + preflight (local tooling)
make check          # test + guard, what the hook and CI run
make textures       # bake textures/**/*.txt to PNG
make icon           # redraw the app icon from the block textures (macOS)
godot -e --path .   # open the editor
```

Requires Godot 4.7.2 (`/opt/homebrew/bin/godot` on this machine). `gda` 0.25.0 is the local Godot CLI
and MCP server.

## Layout

| Path | What lives there |
|---|---|
| `project.godot` | The Godot project, text |
| `textures/` | Textures as 16×16 text grids and their baked PNGs |
| `tools/` | Thin dev-only helper scripts (texture baker, icon drawer, capture) |
| `icon/` | The app icon the running game shows, written by `make icon` |
| `design/icon/` | The square icon masters, including the drafts not chosen |
| `scenes/` | `.tscn` scenes, text and diffable |
| `scripts/` | GDScript |
| `tests/` | Headless `SceneTree` checks, one `*_test.gd` per rung or system |
| `scripts/guard.sh`, `Makefile` | The gate |
| `docs/` | Standards, testing, CI and the decision log |
| `.pi/mcp.json` | The project-scoped Godot MCP server (`gda-mcp`, pointed at this repo) |
| `.agents/skills/gda/` | The gda CLI skill, copied from Rig: how an agent drives Godot headless and live |

Start with [`PLAN.md`](PLAN.md), then [`docs/STANDARDS.md`](docs/STANDARDS.md),
[`docs/TESTING.md`](docs/TESTING.md), [`docs/CI.md`](docs/CI.md) and [`docs/CAPTURES.md`](docs/CAPTURES.md).
