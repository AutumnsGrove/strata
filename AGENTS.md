# Workflow

`RULES.md` is the standing rules and wins over this file.

- **Commit often, very often**, including while planning (`RULES.md` rule 1). One commit, one idea;
  commit before stopping, the tree clean.
- One branch per piece, cut from `main`, one pull request. She merges in the UI.
- Test first: watch it fail for the right reason, then the least code. Every boundary gets happy, bad
  and sad routes where it has one.
- `git config core.hooksPath .githooks` once. `make check` before a push.
- Conventional Commits, small, tests beside the code. Never `--no-verify`.
- Docs change in the same commit as the code. Decisions are appended to `docs/DECISIONS.md`, never
  edited in place.
- Do not push while pi-review is reading.
- A rung is not done until it has been driven windowed and captured, not only tested headless.
