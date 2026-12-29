# Decisions

New decisions are appended. An old entry is never edited; if one changes, a new entry says so and
supersedes it. `[proposed]` marks a call the agent made that Autumn has not ruled on yet.

## D1 — Strata is its own repo, not a Rig sandbox

**2026-12-29.** Strata is a standalone public repository (`AutumnsGrove/strata`) at
`~/Documents/Projects/strata`, with its own docs, rules and history. It is a practice ground for
making a game, not a Rig sandbox and not part of Rig. Rig declined voxel terrain on purpose (Rig D44),
so keeping Strata separate stops practice from looking like a proposal.

## D2 — Godot 4.7.2 with GDScript

**2026-12-29.** The voxel testbed is built in Godot 4.7.2 with GDScript. The reasoning:

- The agent loop is already proven on Godot in Rig: text scenes and scripts, `gda` static validation
  and headless preflight, headless `SceneTree` tests, windowed captures.
- GDScript is the path the agent tooling can close a loop on (Rig TECH.md §4). No build step, no C#.
- Everything learned transfers directly back to Rig: scene structure, signals, physics layers, input,
  saving, camera.

Considered and not chosen:

- **Pure Rust** (wgpu or Bevy): the better project if the point were learning renderer/engine
  internals, but weeks of renderer, input, physics and UI work before the first block is placed.
- **Go**: no mature 3D game engine (Ebitengine is 2D, G3N is immature). Genuinely good for a headless
  authoritative server if Strata ever grows multiplayer, but wrong for the client.

## D3 — House repo standards apply; the web-service stages do not

**2026-12-29.** `homelab/docs/project-start.md` is the house standard. Strata keeps its repo rules:
`PLAN.md` as source of truth, decisions log, required docs, Conventional Commits, one branch per piece
with a pull request, commit often, docs in the same commit as code, tests first, public-repo rules,
gitleaks, SHA-pinned actions, pi-review, she/her, `Autumn Brown <autumn@grove.place>`, clean tree.

It skips the stages that exist for a service on the potato: Docker, GHCR, compose, watcher, systemd,
Meridian, health checks, backups, port allocation, Tailscale, Host/Origin guards, SQLite, SvelteKit and
the house web style. Strata has no server, no deploy and no accounts. A future multiplayer server
reopens exposure and identity as a new decision.

## D4 — Headless checks gate; a driven window is the verdict

**2026-12-29.** `[proposed]` Every system gets a headless `SceneTree` test under `tests/`, run by
`make test` / `make check`. gda validate/preflight is an extra local check. But no rung is done on
headless output alone: it is driven windowed, captured at 1:1 into `screenshots/` (gitignored), and
where it answers a look or feel question, Autumn's verdict is the gate. Screenshot baselines never run
in CI.

## D5 — The ladder: S0 to S6

**2026-12-29.** `[proposed]` The ladder in `PLAN.md`: S0 skeleton, S1 one textured block, S2 one chunk
(data + meshing), S3 connected world (seeded generation, seams, break/place), S4 save/load, S5
streaming, S6 one connected system. Each rung leaves a contained environment a test can build. The
rungs and their order are Autumn's to change.

## D6 — World data is pure and seeded

**2026-12-29.** `[proposed]` Chunk data, meshing, generation and the save codec are functions over data
with no node or tree dependency, and generation takes its seed from the caller. Nodes render what they
produce. This is what makes a chunk — or a fixed arena — a contained environment that tests and demos
can construct without a window.
