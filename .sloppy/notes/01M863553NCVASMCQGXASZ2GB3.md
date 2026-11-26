---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863553NCVASMCQGXASZ2GB3
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
address: 1b4d
tags:
  - decision
  - gameplay
  - xr
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80
    label: constrains
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
    label: constrains
    direction: to
title: "Haptics: a slice is felt for as long as the blade is in the note, walls and arcs buzz, and clashing blades knock"
created: 2026-11-24T06:16:11.125Z
updated: 2026-11-25T09:20:07.946Z
appearance:
  preview: 01M86368ZR48GBVM856BXSWHE0
---

<!-- block 01M863553P7NE3185CX1Z8RGP2 -->

## What it decides

- **Cuts.** A good cut leaves a haptic copy of the note's good-cut box flying on down its path for `GHOST_SECONDS` (0.3 s), until it is past the player; a blade inside one buzzes its controller (notes 0.6, chain links 0.35). Bad cuts and bombs keep their own pulses, and a stronger buzz starts at once instead of waiting for a weaker one to run out ([game/cutter.gd](code:game/cutter.gd#GHOST_SECONDS)).
- **Walls and arcs.** A blade passing through a wall buzzes its controller (tested against each wall's box, in a Noodle wall's own frame), and an arc buzzes its colour's controller lightly from its head's time to its tail's while its head note has not been missed.
- **Clashes.** Blades touching (axes within 3 cm) or passing through each other between two frames knock both controllers (amplitude 0.9) and buzz (0.35) while they stay together, through 80 ms pulses renewed every 60 ms; one-blade maps and autoplay have none ([game/clash.gd](code:game/clash.gd)). Clash sparks come from one fixed 160-shard MultiMesh whose flight runs on the GPU from song time.

<!-- block 01M863553PK8JX72BMZJ6GGS83 -->

## Why

Commit 3fa1f58 ("Keep a cut note's haptic box flying so the slice is felt"): "A good cut used to give a 0.04 s pulse as the note vanished", and now "the buzz lasts as long as the blade is in the note". Commit e638d97 ("Buzz the controllers inside walls and along arcs") adds the wall and arc buzz "as the game does". Each buzz is a short pulse renewed before it ends, because `trigger_haptic_pulse` takes a duration ([Godot 4.7.2 engine facts Kenbu's XR relies on, verified](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556EJ8JJV2GQZ1R4Y5DQ)).
