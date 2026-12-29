# Security

Strata is a local, single-player Godot game and a learning testbed. It runs in a window on one machine:
there is no server, no account, no network call and no secret. This file says how to report a problem
and what the model actually is, so a report lands in the right place.

## Reporting

**Do not open a public issue for a vulnerability.** This repository is public. Report privately through
GitHub's [private vulnerability reporting](../../security/advisories/new), which goes only to the
maintainer.

Please include what you did, what happened, what you expected, and the smallest project or save that
reproduces it.

There is no bounty. This is one person's practice project, and a clear report is thanks enough.

## The model, in one paragraph

Nothing here is exposed and nothing is secret. The game opens a window, reads its own files and (from
S4) writes saves under `user://`. The only durable risks are the ordinary ones of a public repository:
a key accidentally committed, or a pull request that rewrites the reviewer's own instructions. The
repository guards against the first with gitleaks in CI and against the second by keeping review
instructions on the base commit.

## What is a vulnerability here

- A secret or key committed, logged or included in a test, fixture or capture.
- A save file or world seed that makes the game read or write outside its own files, or hang on load.
- A pull request or workflow that can run with more than the read-only token.

## What is not

- Cheating in a single-player world, or a hand-edited save. It is your save.
- "No authentication" or "no encryption": that is the design, and it is documented, not overlooked.

## Supported versions

Only the current `main`. There are no maintenance branches.
