# Zellij Duplicate Instance Reproducer

Minimal reproducer for a Zellij bug where `load_plugins` creates two WASM instances of the same background plugin on startup.

## The Bug

When a plugin is configured in `load_plugins` (config.kdl), Zellij sometimes creates two independent WASM instances. Both receive `load()` and `PermissionRequestResult(Granted)`. The second instance overwrites the first in the internal plugin map, but the first keeps running as an orphan.

This is a race between background plugin loading (before the event loop) and the `AddClient` event (first event in the loop). The bug is timing-dependent and does not trigger on every startup.

## How It Works

The plugin writes a uniquely-named marker file to `/cache/` on each `load()` call. Each WASM instance has separate linear memory, so file counting is the only reliable way to detect duplicates.

## Requirements

- Zellij 0.44.x
- Rust with `wasm32-wasip1` target: `rustup target add wasm32-wasip1`

## Usage

### Interactive (from inside or outside Zellij)

```bash
make run       # builds, cleans old markers, starts Zellij
```

Zellij opens with a plain terminal. Exit Zellij (Ctrl-q), then:

```bash
make check     # shows marker count and verdict
```

### Stress test (from outside Zellij only)

Open Terminal.app or iTerm2 (not a Zellij pane), then:

```bash
./stress.sh 10     # run 10 iterations, auto-start/stop Zellij
```

## Example Output

### `make check` (bug triggered)

```
=== Marker files (one per load() call) ===
  instance-1778832043278890000.marker
  instance-1778832043280184000.marker

=== Detection log ===
LOAD marker=/cache/instance-1778832043278890000.marker
LOAD marker=/cache/instance-1778832043280184000.marker

RESULT: FAIL - 2 instances detected (expected 1)
```

### `./stress.sh 10` (race condition, ~10% trigger rate)

```
Running 10 iterations (each starts Zellij, waits 2s, auto-quits)

  PASS  run 1/10
  PASS  run 2/10
  PASS  run 3/10
  FAIL  run 4/10  (2 instances loaded)
  PASS  run 5/10
  PASS  run 6/10
  PASS  run 7/10
  PASS  run 8/10
  PASS  run 9/10
  PASS  run 10/10

BUG CONFIRMED: 1/10 runs created duplicate instances
```

When the bug is fixed, all runs should show `PASS` and the summary should read `ALL PASSED`.

## Environment

- Tested on Zellij 0.44.1 (macOS, Fedora 41)
- zellij-tile 0.44
