# Testing

## The gate

- `make test` runs every `tests/*_test.gd`, each in its own headless Godot process:
  `godot --headless --path . --script res://tests/<name>_test.gd`, bounded by `timeout 60`
  (`TEST_TIMEOUT`, D62). A script error before `quit()` leaves a headless test alive forever, so
  the bound is what turns a hang into a failure.
- Godot exits 0 on a GDScript parse error, so the loop also checks each test's output and fails
  on any `SCRIPT ERROR` or when the test never printed its `N passed, 0 failed` line (D96).
- `make check` = `make test` + `make guard`. It is what the pre-commit hook, CI and a push require.
- `make validate` = `gda scene validate` + `gda scene preflight` of the main scene, read for its verdict
  (`valid` and `started`), not its exit code. Local tooling only; gda is not installed in CI, where the
  boot test is the gate.

## How a test is written

- Extends `SceneTree`, defers `_run` from `_init`, builds its own contained environment (from code, a
  known seed, or a fixture), checks, prints `ok` / `FAIL` per check, prints a count, and exits non-zero
  if anything failed.
- **Contained by construction.** A test never relies on leftover `user://` state, another test's world,
  or a previous run. Seeded world tests build the chunks they need; save tests use a temp path.
- **No sleeping, no wall clock, no network.** Advance with `await process_frame` / `await physics_frame`.
  Where time matters, inject it rather than waiting.
- **Every boundary gets happy, bad and sad** routes where one exists: a save that loads, a missing
  save, a corrupt or wrong-version save; a chunk inside the world, at the edge, out of range.
- **Test first.** Write the check, watch it fail for the right reason, then write the least code.
- **Deterministic.** Fixed seeds; a change in generated output is a deliberate test change.

## What headless cannot see

Headless runs prove data and state; they do not show pixels or feel. So:

- A rung is not done until it has been **driven windowed and captured at 1:1**, with what it looked
  like written down in `docs/CAPTURES.md`. Captures go in `screenshots/` (gitignored) and are never
  compared in CI — a PNG is only true on the machine that drew it.
- Bound every windowed run: `timeout 20 godot --path . --quit-after 2` or a capture script that quits
  itself. Never leave a window open in an agent loop.
- `gda scene preflight` printing `ready` is not "the scene works": read `diagnostics` too, and the boot
  test still has to run.

## Definition of done for a rung

- [ ] Its tests were seen failing, then green: `make check` passes locally and in CI.
- [ ] It has been driven windowed and captured; what it looked like is recorded.
- [ ] If it was meant to answer a look or feel question, Autumn's verdict is quoted in the repo.
- [ ] Docs and `docs/DECISIONS.md` are updated in the same commits.
- [ ] The tree is clean and pushed.
