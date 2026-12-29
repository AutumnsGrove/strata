# CI

One workflow, `.github/workflows/ci.yml`, on push to `main` and every pull request, with superseded runs
cancelled. `permissions: contents: read` by default; only the jobs that need more ask for it.

## Jobs

| Job | What it runs |
|---|---|
| `godot` | Installs the pinned Godot 4.7.2 stable Linux build (checksum verified), then `make check`: every headless test plus the guard |
| `guard` | gitleaks on the pushed range, then `make guard` |

`make validate` (gda) is local tooling and deliberate not in CI: gda needs Python 3.13 and adds a
network install for something the boot test already exercises. The agent loop runs it before a push.

## Rules

- **Godot is pinned by version and SHA-256** in the workflow `env`, not fetched by a moving tag, so the
  engine CI runs is the engine on the laptop (4.7.2 stable).
- **Actions are pinned by full commit SHA** with the version beside it (`make guard` enforces it). The
  one exception is the pi-review reusable workflow: it is first-party and deliberately runs from
  `@main`, so a fix reaches this repository without a commit here.
- **No self-hosted runners, no `pull_request_target`, no stored secrets** beyond the read-only token.
- **Public repo means public logs:** only synthetic fixtures; no real saves, hostnames or keys in a
  test, a log or an artifact.
- **gitleaks** runs in CI and locally with `make gitleaks`. One scanner, one version.
- **pi-review** reviews every pull request from `.github/pi-review.json`. Edit the JSON, never the
  generated workflow. Do not push while it is reading; a push cancels the review in flight.

## Local parity

```bash
git config core.hooksPath .githooks   # once: pre-commit runs make check-fast
make check                            # what CI runs
make validate                         # extra local static + boot validation with gda
```
