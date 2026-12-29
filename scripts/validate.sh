#!/usr/bin/env bash
# Validate and preflight the main scene with gda, and fail unless both are clean.
#
# gda exits 0 on a scene that is invalid or does not start (the verdict is in the JSON), so the
# gate has to read the answer rather than trust the exit code. Local tooling only: gda is not
# installed in CI, where the boot test is the gate.
#
# Run from the repository root: make validate

set -euo pipefail

GDA_BIN="${GDA:-gda}"
SCENE="${1:-res://scenes/main.tscn}"
GODOT_BIN="${GDA_GODOT:-$(command -v godot || true)}"
[ -n "$GODOT_BIN" ] || { echo "validate: no godot on PATH; set GDA_GODOT" >&2; exit 2; }
export GDA_GODOT="$GODOT_BIN"

verdict="$("$GDA_BIN" --json scene validate "$SCENE" | tail -n 1)"
valid="$(printf '%s' "$verdict" | jq -r '.valid // false')"
problems="$(printf '%s' "$verdict" | jq -r '.problems | length')"
if [ "$valid" != "true" ] || [ "$problems" != "0" ]; then
  printf 'validate: %s is not valid (%s problems)\n' "$SCENE" "$problems" >&2
  printf '%s\n' "$verdict" | jq '.problems' >&2
  exit 1
fi
echo "validate: $SCENE valid"

verdict="$("$GDA_BIN" --json scene preflight "$SCENE" | tail -n 1)"
started="$(printf '%s' "$verdict" | jq -r '.started // false')"
diagnostics="$(printf '%s' "$verdict" | jq -r '.diagnostics | length')"
if [ "$started" != "true" ] || [ "$diagnostics" != "0" ]; then
  printf 'validate: %s did not start cleanly (%s diagnostics)\n' "$SCENE" "$diagnostics" >&2
  printf '%s\n' "$verdict" | jq '{status, diagnostics}' >&2
  exit 1
fi
echo "validate: $SCENE started cleanly"
