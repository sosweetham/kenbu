---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356EE3TVP7GXEEH7K4VQ3
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAJW2NHM2C96ZJNDZM2
address: 1n1
tags:
  - known-issue
  - question
  - tools
  - xr
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAJW2NHM2C96ZJNDZM2
    label: constrains
    direction: to
title: "Platforms: tested on one Mac and one Quest 3; Windows, Linux, other runtimes and Android are open"
created: 2026-11-24T06:16:12.494Z
updated: 2026-11-25T09:20:08.612Z
appearance:
  ring_weight: regular
  ring_style: notched
  preview: 01M8636ACVNVXYB85RXW9SGZBC
---

<!-- block 01M86356EFNGZNA7S0VDAT4NEY -->

## Tested

One setup: a MacBook Pro (Apple M3 Max, 36 GB, macOS 27.0.1), a Meta Quest 3 over USB-C through OpenLoop, Godot 4.7.2 standard build, Rust 1.96.1. [scripts/run-desktop.sh](code:scripts/run-desktop.sh) runs `godot --path . --xr-mode off`; `scripts/run-vr.sh` goes through OpenLoop ([OpenLoop: Kenbu's headset path on a Mac, run in release, and the latency file it shares](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2)).

<!-- block 01M86356EFA32XQJKGX1VA02N6 -->

## Open

From README § "Platforms and tested hardware" and § "Help wanted"\:

- [ ] Other Macs, including Intel: not tested.
- [ ] Windows and Linux desktops: not tested; "the game has no macOS-only code", but on Windows the model tools are not found (no `.exe` suffix expected) ([build-tools.sh runs each Rust tool's tests and Clippy before installing it, and installs by rename](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635695403T5YT2XH7QFN2S)).
- [ ] PC VR through SteamVR, Monado or WiVRn: not tested. Swing grace's Automatic gives 0 on any runtime but OpenLoop ([Swing grace: over a streamed headset, a swing timed to what the player saw still cuts](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07)).
- [ ] Standalone headsets: no Android build yet.
- [ ] Steam Frame and Apple Vision Pro through OpenLoop's planned clients: not started.
- [ ] Chroma, Noodle and custom models in a headset: tried in the desktop preview only (README § "Status").

- Deleting a song uses the macOS Trash (`OS.move_to_trash`); behaviour elsewhere is not recorded.

CONTRIBUTING.md § "Reporting hardware test results" says what a report needs.
