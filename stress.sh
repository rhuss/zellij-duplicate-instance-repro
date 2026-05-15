#!/bin/bash
# Stress test for duplicate instance detection.
# MUST be run from OUTSIDE Zellij (needs a real TTY).
set -euo pipefail
cd "$(dirname "$0")"

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
DIM='\033[2m'
RESET='\033[0m'

RUNS=${1:-10}
WASM_BIN="target/wasm32-wasip1/release/duplicate_detector.wasm"
ZELLIJ_CACHE=$(zellij setup --check 2>&1 | grep 'CACHE DIR' | sed 's/.*: //')
PLUGIN_CACHE="$ZELLIJ_CACHE/file:$(pwd)/$WASM_BIN/plugin_cache"

if [ -n "${ZELLIJ:-}" ] || [ -n "${ZELLIJ_SESSION_NAME:-}" ]; then
    echo -e "${RED}ERROR:${RESET} Must run outside Zellij (nested sessions don't start a fresh server)."
    echo ""
    echo -e "  Open Terminal.app or iTerm2, then:"
    echo -e "    ${CYAN}cd $(pwd)${RESET}"
    echo -e "    ${CYAN}./stress.sh ${RUNS}${RESET}"
    exit 1
fi

cargo build --release --target wasm32-wasip1 2>&1 | tail -1

echo ""
echo -e "${BOLD}Running $RUNS iterations${RESET} ${DIM}(each starts Zellij, waits 2s, auto-quits)${RESET}"
echo ""

# Clear Zellij env so nested sessions can start
unset ZELLIJ ZELLIJ_SESSION_NAME ZELLIJ_PANE_ID 2>/dev/null || true

DUPES=0
PASSES=0
SKIPS=0
for i in $(seq 1 "$RUNS"); do
    rm -f "$PLUGIN_CACHE"/instance-*.marker "$PLUGIN_CACHE/duplicate-detect.log" 2>/dev/null || true

    # Run Zellij in foreground. Suppress "Bye from Zellij!" on stderr.
    zellij --layout layout-stress.kdl --config-dir . 2>/dev/null || true

    COUNT=$(find "$PLUGIN_CACHE" -name 'instance-*.marker' 2>/dev/null | wc -l | tr -d ' ')
    if [ "$COUNT" -gt 1 ]; then
        echo -e "  ${RED}FAIL${RESET}  run $i/$RUNS  ${DIM}($COUNT instances loaded)${RESET}"
        DUPES=$((DUPES + 1))
    elif [ "$COUNT" -eq 1 ]; then
        echo -e "  ${GREEN}PASS${RESET}  run $i/$RUNS"
        PASSES=$((PASSES + 1))
    else
        echo -e "  ${YELLOW}SKIP${RESET}  run $i/$RUNS  ${DIM}(no markers)${RESET}"
        SKIPS=$((SKIPS + 1))
    fi
done

echo ""
if [ "$DUPES" -gt 0 ]; then
    echo -e "${BOLD}${RED}BUG CONFIRMED:${RESET} $DUPES/$RUNS runs created duplicate instances"
elif [ "$PASSES" -gt 0 ]; then
    echo -e "${BOLD}${GREEN}ALL PASSED:${RESET} $PASSES/$RUNS runs had exactly 1 instance"
else
    echo -e "${BOLD}${YELLOW}NO DATA:${RESET} plugin did not write markers in any run"
fi
[ "$SKIPS" -gt 0 ] && echo -e "${DIM}($SKIPS runs skipped - plugin may need more startup time)${RESET}"
echo ""
