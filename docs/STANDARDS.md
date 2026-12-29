# Standards

The house sheet is `homelab/docs/project-start.md`. Strata is a local Godot game, not a homelab service,
so this file writes down what it keeps from the sheet and what it skips on purpose (D3). A later session
should not "restore" a deploy pipeline to a game.

## Kept from the house sheet

- **`PLAN.md` is the source of truth** for what and why. If two docs disagree, stop and fix one.
- **Decisions append to `docs/DECISIONS.md`**; an old entry is never edited.
- **Conventional Commits**, lowercase type and scope, present tense, imperative, subject under 50
  characters, no full stop. Commit as `Autumn Brown <autumn@grove.place>`. **Commit often, very often**,
  including planning.
- **One branch per piece**, cut from `main`, one pull request. She merges in the UI.
- **Test first**, watch the new check fail for the right reason, then the least code.
- **Docs and the code that makes them true** land in the same commit.
- **Public repo rules:** synthetic content only, no secrets, gitleaks in CI, actions pinned by full
  commit SHA, pi-review reads pull requests, never push while it is reading.
- **She/her**, always, in docs, commits, comments and summaries.
- **The tree is clean** at the end of a session: everything committed, nothing half-finished.
- **A rung is driven and seen**, not only compiled and tested (see `docs/TESTING.md`).

## Skipped, and why

Docker, GHCR, compose, the update watcher, systemd units, the Meridian tile, service health checks,
nightly backups, port allocation, Tailscale, Host/Origin guards, SQLite, SvelteKit and the house web
style sheet all exist for a service on the potato answering requests. Strata has no server, no deploy
and one local player. A future multiplayer server would reopen exposure and identity as a new decision,
not by copying them in.

## Engine and language

- **Godot 4.7.2 stable, GDScript only** (D2). No C#, no GDExtension, no custom engine.
- **Text on disk is the contract.** `.tscn`, `.tres`, `.gd` and `project.godot` are hand-editable and
  reviewed in a diff. Keep scenes plain; validate after editing scene text by hand.
- **GDScript style:** tabs for indentation; `snake_case` files, functions and variables; `PascalCase`
  classes; typed variables, parameters and returns wherever Godot can express the type — annotate
  explicitly when an expression touches a `Variant` (`var available: bool = ...`); no unused parameters.
- **The scene tunes, the script owns the rule.** Anything a designer would turn is a typed `@export` on
  the script and set in the scene file; rules and invariants stay in code.
- **Siblings do not reach through each other.** Scenes emit signals; whoever owns the relation wires
  them in the scene or in the one system script that owns it.
- **Instances over copies.** A shared thing is a scene instanced, not nodes duplicated by hand.
- **World data is pure where it can be.** Chunk data, meshing, generation and the save codec are
  functions over data with no node or tree dependency; a thin node renders what they produce. That is
  what makes each system a contained environment a headless test can build and inspect.
- **Seeds are injected.** World generation takes a seed from its caller; nothing in generation calls
  the global RNG. Same seed, same chunk, always.
- **Physics layers are named and used.** World on layer 1, bodies that move on layer 2; characters do
  not collide with each other unless a decision says so (a lesson paid for in Rig's S0).
- **Every tuned number is named.** No magic numbers inside a gameplay expression.

## Saves and data

- Saves live under `user://` only, never in the repo. A test never depends on whatever is in `user://`
  from a previous run: it writes to a temporary path or resets.
- A save carries a version field from its first day (S4).

## Limits and performance

Nothing to measure until the first chunk exists (S2). Then record, in `docs/DECISIONS.md`: chunk
dimensions, faces per chunk, frame budget, and the headless test timeout (default 60 s per run). Do not
guess a number before there is something to measure; once measured, the number is the standard.

## Repository layout

```
project.godot
scenes/          .tscn scenes
scripts/         GDScript
tests/           headless SceneTree checks, *_test.gd
tools/           thin helper scripts (optional, never shipped)
docs/            STANDARDS, TESTING, CI, DECISIONS
scripts/         guard.sh, validate.sh
.github/         ci.yml, pi-review.yml, pi-review.json, dependabot.yml
.githooks/       pre-commit -> make check-fast
.pi/mcp.json     project-scoped Godot MCP server (gda-mcp)
```
