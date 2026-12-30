# `make check` is the one command to remember. The pre-commit hook, CI and a push all run it.
GODOT ?= godot
GDA ?= gda
TEST_TIMEOUT ?= 60
MAIN_SCENE := res://scenes/main.tscn

.PHONY: check check-fast test validate guard run gitleaks textures import

check: test guard ## everything CI requires
check-fast: check ## the pre-commit hook alias

import:
	@$(GODOT) --headless --quiet --path . --import

test: import
	@set -e; for t in tests/*_test.gd; do echo "test: $$t"; timeout $(TEST_TIMEOUT) $(GODOT) --headless --path . --script "res://$$t"; done

validate:
	@bash scripts/validate.sh

guard:
	bash scripts/guard.sh

textures:
	python3 tools/bake_textures.py

run:
	$(GODOT) --path .

gitleaks:
	gitleaks git --no-banner .
