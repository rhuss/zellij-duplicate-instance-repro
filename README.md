# Zellij Duplicate Instance Reproducer

Minimal reproducer for a Zellij bug where `load_plugins` creates two WASM instances of the same background plugin.

## The Bug

When a plugin is configured in `load_plugins` (config.kdl), Zellij creates two independent WASM instances on startup. Both receive `load()` and `PermissionRequestResult(Granted)`. The second instance overwrites the first in Zellij's internal plugin map, but the first keeps running as an orphan.

This happens because of a race between background plugin loading (before the event loop starts) and the `AddClient` event (first event in the loop). The `AddClient` handler does not check whether the plugin was already loaded for that client.

## How This Reproducer Works

The plugin writes a uniquely-named marker file to `/cache/` on each `load()` call. Since each WASM instance has its own linear memory (statics are not shared), file counting is the only reliable way to detect duplicates across instances.

## Requirements

- Zellij 0.44.x
- Rust with `wasm32-wasip1` target (`rustup target add wasm32-wasip1`)

## Usage

```bash
make run       # build, clean previous markers, start Zellij
# ... Zellij starts with a terminal pane ...
# In a second terminal (or after exiting Zellij):
make check     # show marker count and detection log
```

## Expected vs. Actual

**Expected (1 instance):**
```
=== Marker files (one per load() call) ===
  instance-1234567890.marker

RESULT: PASS - exactly 1 instance
```

**Actual (bug present, 2 instances):**
```
=== Marker files (one per load() call) ===
  instance-1234567890.marker
  instance-1234567891.marker

RESULT: FAIL - 2 instances detected (expected 1)
```

## Environment

- Tested on Zellij 0.44.1 (macOS and Fedora 41)
- zellij-tile 0.44
