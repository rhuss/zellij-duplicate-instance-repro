WASM_TARGET = wasm32-wasip1
WASM_BIN = target/$(WASM_TARGET)/release/duplicate_detector.wasm

# Zellij maps WASI /cache/ to this host directory.
# The path includes the plugin URL as used in config.kdl.
ZELLIJ_CACHE = $(shell zellij setup --check 2>&1 | grep 'CACHE DIR' | sed 's/.*: //')
PLUGIN_CACHE = $(ZELLIJ_CACHE)/file:$(CURDIR)/$(WASM_BIN)/plugin_cache

STRESS_RUNS ?= 10

.PHONY: build run check clean stress

build:  ## Build the WASM plugin and generate config
	cargo build --release --target $(WASM_TARGET)
	@sed 's|__WASM_PATH__|$(CURDIR)/$(WASM_BIN)|' config.kdl.in > config.kdl
	@ls -lh $(WASM_BIN)

run: build clean  ## Build, clean markers, and start Zellij
	zellij --layout layout.kdl --config-dir .

check:  ## Show the detection log and pass/fail verdict
	@echo ""
	@echo "=== Marker files (one per load() call) ==="
	@ls -1 "$(PLUGIN_CACHE)"/instance-*.marker 2>/dev/null || echo "  (none found)"
	@echo ""
	@echo "=== Detection log ==="
	@cat "$(PLUGIN_CACHE)/duplicate-detect.log" 2>/dev/null || echo "  (no log yet)"
	@echo ""
	@COUNT=$$(ls -1 "$(PLUGIN_CACHE)"/instance-*.marker 2>/dev/null | wc -l | tr -d ' '); \
	if [ "$$COUNT" -gt 1 ]; then \
		echo "RESULT: FAIL - $$COUNT instances detected (expected 1)"; \
	elif [ "$$COUNT" -eq 1 ]; then \
		echo "RESULT: PASS - exactly 1 instance"; \
	else \
		echo "RESULT: no markers found (plugin may not have started)"; \
	fi

clean:  ## Remove marker files and log from previous runs
	@rm -f "$(PLUGIN_CACHE)"/instance-*.marker "$(PLUGIN_CACHE)/duplicate-detect.log" 2>/dev/null || true

stress:  ## Run stress test (must be run OUTSIDE Zellij)
	@./stress.sh $(STRESS_RUNS)
