# Rules

The standing rules for this project, in the order they were set. They are how this project is built,
not style preferences. Where `AGENTS.md` or `CLAUDE.md` disagrees with this file, this file wins and
the other file gets fixed.

## 1. Commit often. Very often.

Commit small, commit always, and commit **during planning too**. A decision, a doc, a rung of the
ladder, a rule, a test seen failing, the least code that makes it pass — each is a commit. Planning is
not a scratchpad that gets committed at the end; it is the work, and it gets the same history as the
code will.

- One commit, one idea. If the subject line needs "and", split it.
- Commit before stopping, **always**. The tree is clean at the end of every session.
- Never rewrite or squash planning history to make it look tidier. One branch per piece, cut from
  `main`, one pull request; she merges in the UI.
- Conventional Commits, per the house rules: `docs(plan): settle the chunk size`.
- Commits pass the fast check before they are made (the pre-commit hook runs `make check-fast`). A
  commit that breaks the check is not a commit yet.
- Never `--no-verify`, never rewrite published history, never commit secrets, build output or engine
  cache.

The reasoning: a game's design history is the most valuable artefact it produces early on, and it is
the only one that cannot be reconstructed later. What was rejected and *when* matters more than what
was decided.
