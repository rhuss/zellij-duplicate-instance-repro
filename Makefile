WASM_TARGET = wasm32-wasip1
WASM_BIN = target/$(WASM_TARGET)/release/duplicate_detector.wasm

# Zellij maps /cache/ to this host directory for the plugin
CACHE_DIR = $(HOME)/.local/share/zellij/plugins/duplicate_detector.wasm/cache

.PHONY: build run check clean

build:  ## Build the WASM plugin
	cargo build --release --target $(WASM_TARGET)
	@ls -lh $(WASM_BIN)

run: build clean  ## Build, clean markers, and start Zellij
	zellij --layout layout.kdl --config-dir .

check:  ## Show the detection log
	@echo ""
	@echo "=== Marker files (one per load() call) ==="
	@ls -1 "$(CACHE_DIR)"/instance-*.marker 2>/dev/null || echo "  (none found)"
	@echo ""
	@echo "=== Detection log ==="
	@cat "$(CACHE_DIR)/duplicate-detect.log" 2>/dev/null || echo "  (no log yet)"
	@echo ""
	@COUNT=$$(ls -1 "$(CACHE_DIR)"/instance-*.marker 2>/dev/null | wc -l | tr -d ' '); \
	if [ "$$COUNT" -gt 1 ]; then \
		echo "RESULT: FAIL - $$COUNT instances detected (expected 1)"; \
	elif [ "$$COUNT" -eq 1 ]; then \
		echo "RESULT: PASS - exactly 1 instance"; \
	else \
		echo "RESULT: no markers found (plugin may not have started yet)"; \
	fi

clean:  ## Remove marker files and log
	@rm -f "$(CACHE_DIR)"/instance-*.marker "$(CACHE_DIR)/duplicate-detect.log" 2>/dev/null || true
