---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAJW2NHM2C96ZJNDZM2
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1n
tags:
  - tests
  - tools
  - xr
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC
    label: runs
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2
    label: runs through
    direction: to
title: "scripts/: how Kenbu is run on the desktop and in VR, tested and built"
created: 2026-11-24T05:59:28.850Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  mark_radius: large
  preview: 01M86368N1C7TK0XXX36TG7FGS
---

<!-- block 01M8626JAKM5VBF0BH8VZMTRCV -->

north: [[did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z]]

<!-- block 01M8626JAKSK332WVREM40GB8Z -->

## The folder

[scripts](code:scripts) holds four Bash scripts: `run-desktop.sh` (`godot --path . --xr-mode off`), `run-vr.sh` (through OpenLoop, [OpenLoop: Kenbu's headset path on a Mac, run in release, and the latency file it shares](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2)), `test.sh` ([scripts/test.sh is the definition of done: every script parsed headless, every test run under a time limit](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355VWZB620MMS5HF60V5V)) and `build-tools.sh` ([build-tools.sh runs each Rust tool's tests and Clippy before installing it, and installs by rename](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635695403T5YT2XH7QFN2S)). They run Godot as `godot` on the `PATH`. On Windows, run the Godot commands they wrap directly or use a Bash such as Git Bash.

<!-- block 01M8902FCZ0WA0QRD4BASPYERQ -->

## What it talks to

- runs through [OpenLoop](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2) — Kenbu's headset path on a Mac: OpenXR runtime and openloopd. `scripts/run-vr.sh:10` `exec "$openloop/scripts/run.sh" --release godot --path "$root" "$@"`
- runs **main.gd** — Builds the menu, the rig and the play, and runs browse -> load -> play -> results with pause and headset focus. `project.godot:14` `run/main_scene=res://main.tscn`; `scripts/run-desktop.sh:3` § scripts/run-desktop.sh \[godot args...\]
