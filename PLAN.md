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
- Limits: set with the first chunk work (S2): chunk dimensions, view distance, frame budget, test-run
  timeout. Nothing to measure yet.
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
| S1 One textured block | A textured block in a lit 3D scene and a camera you can look around; first contact with the texture pipeline and the look | next |
| S2 One chunk | Chunk data and meshing with hidden faces culled; one chunk you can stand on; headless tests over known data | planned |
| S3 A world that connects | Seed-driven generation over several chunks, clean seams, break/place by voxel raycast; fixed seeds as contained test worlds | planned |
| S4 Put it away | Save and load a world: world to bytes and back, round-trip headless test | planned |
| S5 Streaming | Load and unload chunks around the player; a fixed arena as the test world | planned |
| S6 One connected system | Extensibility proof: one system that spans blocks. Pick one with Autumn: water, gravity blocks, a signal, a simple machine or a creature | open |

## Deliberately open

These are Autumn's calls, not the agent's:

- **What "connected world" means first:** clean chunk seams, or blocks that affect their neighbours
  (water, signals, gravity)? S3 only needs the first meaning; S6 waits for the second.
- **The look:** a 320×180 integer-scaled viewport with pixel textures (the Rig sandbox look), or a
  higher-resolution 3D window? S1 settles it.
- **Where textures come from:** generated pixel grids or drawn tiles, and a palette of Strata's own
  (Rig's palette stays Rig's).
- **The view:** first person on foot, or a camera orbiting the world? S1 can try whichever shows the
  look fastest.
- **The ladder itself** (D5): the rungs above are proposed; reorder or cut them freely.

## Status

| Slice | State |
|---|---|
| S0 Skeleton and rules | done — `make check` green, boot test 5/5 |
| S1 One textured block | next |
| S2–S6 | planned, order open |
