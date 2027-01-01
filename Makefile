# `make check` is the one command to remember. The pre-commit hook, CI and a push all run it.
GODOT ?= godot
GDA ?= gda
TEST_TIMEOUT ?= 60
DISTANCE ?= 8
BENCH_TIMEOUT ?= 420
MAIN_SCENE := res://scenes/main.tscn

.PHONY: check check-fast test validate guard run gitleaks textures icon import bench

check: test guard ## everything CI requires
check-fast: check ## the pre-commit hook alias

import:
	@$(GODOT) --headless --quiet --path . --import

test: import
	@set -e; for t in tests/*_test.gd; do \
		echo "test: $$t"; \
		out="$$(timeout $(TEST_TIMEOUT) $(GODOT) --headless --path . --script "res://$$t" 2>&1)" \
			|| { printf '%s\n' "$$out"; echo "test: $$t exited non-zero or timed out" >&2; exit 1; }; \
		printf '%s\n' "$$out"; \
		if printf '%s\n' "$$out" | grep -q 'SCRIPT ERROR'; then \
			echo "test: $$t has script errors" >&2; exit 1; \
		fi; \
		if ! printf '%s\n' "$$out" | grep -q 'passed, 0 failed'; then \
			echo "test: $$t did not report a clean pass" >&2; exit 1; \
		fi; \
	done

validate:
	@bash scripts/validate.sh

guard:
	bash scripts/guard.sh

textures:
	python3 tools/bake_textures.py

icon: ## macOS only: redraw the app icon
	PYTHONDONTWRITEBYTECODE=1 python3 tools/make_icon.py

bench: import ## windowed performance benchmark (D123); DISTANCE=8
	timeout $(BENCH_TIMEOUT) $(GODOT) --path . --script res://tools/bench.gd -- --distance=$(DISTANCE)

run:
	$(GODOT) --path .

gitleaks:
	gitleaks git --no-banner .
