# Notes for agents

`strata`: a voxel world in Godot, built to learn game-making on ground allowed to break. Not a homelab
app and not Rig. The house standard is `homelab/docs/project-start.md`; D3 in `docs/DECISIONS.md`
records which of its rules Strata keeps and which it skips. This file adds what is specific here and
wins over `AGENTS.md` if they disagree.

## Start here, in this order

`RULES.md` (it wins over everything here), then `PLAN.md`, then `docs/STANDARDS.md`, `docs/TESTING.md`,
`docs/CI.md`.

## Hard constraints

- **Godot 4.7.2 and GDScript only.** Never a custom engine, no C#, no GDExtension (D2).
- **Local only.** No network, no accounts, no deploy, no potato, no homelab integration (D3).
- **Text on disk is the contract.** `.tscn`, `.tres`, `.gd` and `project.godot` stay hand-editable and
  diffable. Never commit `.godot/`, built exports or captures.
- **World data is pure where it can be.** Chunk data, meshing and the save codec are functions over
  data, testable headless without a window; nodes render what they produce.
- **The scene tunes, the script owns the rule.** Tuned numbers are typed `@export` or named constants,
  never magic numbers in an expression.
- **Seeds are injected.** No global RNG in world generation.
- **Headless is the gate, the window is the verdict.** `godot --headless --path . --script ...` and
  `make check` gate a change; a look or a feel is hers.
- Public repo: synthetic content only, and no real hostnames, logins or secrets.
- Autumn is she/her, in docs, commits, comments and summaries.
- Commit as `Autumn Brown <autumn@grove.place>`.
- **Commit often, very often**, including while planning — `RULES.md` rule 1. One commit, one idea;
  never squash or rewrite planning history.

## Commands

```bash
make run            # open the project window
make test           # every tests/*_test.gd, headless, one Godot process each
make validate       # gda static validate + preflight of the main scene (local tooling)
make check          # test + guard: what the hook, CI and a push require
make check-fast     # alias of check, what .githooks/pre-commit runs
make gitleaks       # local secret scan
make bench DISTANCE=8  # windowed performance benchmark (D123); keep its window in front
make textures       # bake textures/**/*.txt to PNG (checked by make guard)
godot -e --path .   # open the editor
```

The project-scoped Godot MCP server lives in `.pi/mcp.json` (`gda-mcp`, `GDA_PROJECT` set to this
repo). `gda` commands need `GDA_GODOT=/opt/homebrew/bin/godot` or the MCP environment.

## Traps already paid for

- **2027-01-01 — benchmark with the window in front.** An unfocused window reports different frame
  rates (standing 104–145 fps against a focused 60), so a first baseline had to be thrown away.
  `tools/bench.gd` prints `UNFOCUSED` for a phase that lost focus; do not compare such a phase.
