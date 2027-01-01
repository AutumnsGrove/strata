# Plan

## Intake

The house intake sheet is `homelab/docs/project-start.md` §4. Strata is not a web service, so the server
lines are answered "none" on purpose (D3); the repo lines still apply.

- Name: Strata
- One sentence: A voxel world in Godot, built to learn game-making on ground allowed to break — textured
  blocks, an editable world, and systems that connect.
- Homelab doc: none. Not a homelab app: nothing runs on the potato, there is no server and no port.
- Port: none (no service)
- Engine: Godot 4.7.2 with GDScript
- Frontend: the game window (no web frontend)
- Data: local saves under `user://` from S4; regenerable from a seed. Nothing irreplaceable lives here.
- Backup: none. The repository history is the only thing worth keeping.
- Exposure: none. No network, no accounts, no telemetry.
- Identity lock: none needed; single local player.
- Outbound calls: none.
- Secrets: none.
- Models/providers: none at runtime. `gda` (local dev tool) and pi-review (CI reader) are the only
  models anywhere near the project, and neither is part of the game.
- Irreversible actions in the UI: none at S0. Reset world confirms once a world exists.
- Limits: set with the first chunk work (S2) — chunk dimensions, faces per chunk, frame budget and
test timeout measured in D62 and corrected in D65; view distance stays D40's 8 chunks.
- Mockups: none; it is 3D first.
- Meridian: none.
- Installable app: no.
- Post-boot check: none on a box; `make check` is the local and CI gate.
- Cloudflare Worker: no.
- Licence: MIT.

## What it is

A practice ground for making a 3D game, in the shape of a voxel world: rendered block textures, a world
you can change, and a world that connects. Each rung of the ladder is a small system with a contained
environment a test can build, inspect and throw away.

## What it is not

- **Not Rig, and not the game.** Rig declined voxel terrain on purpose (Rig D44); nothing here is a
  proposal for Rig. Strata can be deleted without consequence to anything else.
- **Not a product.** No deploy, no accounts, no network, no homelab integration (D3).
- **Not a custom engine.** Godot and GDScript, never an engine we write (D2).

## What it must prove

1. **Render.** A textured block in lit 3D, at a look Autumn calls good.
2. **Edit.** Pick a block, break it, place another, and the world is what changed.
3. **Connect.** Chunks seam without holes or faces where they meet; later, one system that spans blocks.
4. **Extend.** A new block, texture or mechanic is data and a small script, not a rewrite.
5. **Put away.** Save a world, load it, and get the same world back.

## The ladder

One slice at a time. A slice is done when its checks pass, it has been driven windowed and captured,
the docs are current, and — where it was meant to answer a look or feel question — Autumn has given a
verdict.

| Slice | What it proves | State |
|---|---|---|
| S0 Skeleton and rules | Repo, docs, rules, a Godot project that boots headless, and a green `make check` | **done** |
| S1 One textured block | Classic earth tiles from text grids in a lit 3D scene with a moving sun; first person with a third-person toggle and a fly switch; first contact with the texture pipeline, camera and light (D7, D10, D14, D15, D17, D19) | **done** |
| S2 One chunk | Chunk data and meshing with hidden faces culled; one chunk you can stand on; headless tests over known data | **done** |
| S3 A world that connects | Seeded hills, lakes and trees streamed in an 8-chunk radius around the player with clean seams; break/place by voxel raycast with the D29 hotbar and palette; fixed seeds as contained test worlds (D66) | **done** |
| S4 Put it away | Save and load a world: world to bytes and back, round-trip headless test | **done** |
| S5 Streaming | Folded into S3 — chunks load and unload around the player there (D66) | absorbed |
| S6 One connected system | Extensibility proof: water flow — sources, levels, falling and spreading, touching neighbouring blocks (D21) | **done** |
| S7 Dimensions | The overworld and one dark dimension joined by portals linking matching coordinates; more as data later (D12) | **done** |
| S8 Structures and villages | Structure templates and a deterministic cell placer; S7's ruins on it; villages (with planks and path tiles) in the overworld, plus swimming and the underwater look (D111, D112, D113) | **done** |
| S9 Survival pass | The survival layer over the creative base: mobs, hunger, health, crafting, mechanics (D8). First slice (items, inventory, mode switch, pause screen, UI scaling) done and accepted; pixel-art HUD, sound effects and weather ride along (D115); feature work pauses for a performance hill-climbing pass before the next slice (D121) | **in progress** |

Settled by the Q&A on 2026-12-29:

- D7 native-resolution 3D, 16×16 textures, nearest filtering
- D8 creative first, then full survival
- D9 seamless chunks first, dimensions later; D12 two dimensions joined by portals first
- D10 textures authored as text grids and baked to PNG
- D11 open seeded world
- D13 survival wishlist: mobs, hunger & health, crafting & tools, world mechanics, day/night & weather
- D14 classic earth blocks first
- D15 bright classic daylight
- D16 dedicated server far out, hosted like Outpost; D20 it is Godot headless
- D17 first person with a third-person toggle
- D18 rolling hills & caves default, cliffs & floating islands as an option
- D19 day/night cycle early
- D21 water flow is the first neighbour system (S6)

## Deliberately open

These are Autumn's calls, not the agent's — mostly for later slices:

- **The ladder itself** (D5): the rungs above are proposed; reorder or cut them freely.
- **Slice-level details** (palette hexes, recipes, creature designs, ore names) are decided with Autumn
  as each slice is built, not before.
- **Far out:** a Distant Horizons-style LOD far terrain (D41), the dedicated server (D16, D20),
  dimensions (D12, D26, D27).

The coarse Q&A is done on 2026-12-29: D7–D47. The plan and the decision log are the record.

Technical calls (chunk dimensions, save format, block size) are made in code and recorded in
`docs/DECISIONS.md` when the slice that needs them is built.

## Status

| Slice | State |
|---|---|
| S0 Skeleton and rules | done — `make check` green, boot test 5/5 |
| S1 One textured block | done — `make check` green, four shots in `docs/CAPTURES.md`, Autumn's verdict in D54 |
| S2 One chunk | done — `make check` green, five shots in `docs/CAPTURES.md`, Autumn's verdict in D63 |
| S3 A world that connects | done — `make check` green, eight shots in `docs/CAPTURES.md`, Autumn's verdict in D78, held item and smoother streaming in D80/D81 |
| S4–S7 | done |
| S8 Structures and villages | done — `make check` green (35 tests), nine shots in `docs/CAPTURES.md`, Autumn's verdict in D113 |
| S9 Survival pass | first slice accepted (D116–D120); paused for a performance hill-climbing pass (D121) |
