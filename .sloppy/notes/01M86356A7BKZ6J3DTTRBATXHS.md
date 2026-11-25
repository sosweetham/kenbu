---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356A7BKZ6J3DTTRBATXHS
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAF75ZJCXRQM7DQXR4M
address: 1k1
tags:
  - conventions
  - decision
title: "No class_name: scripts preload each other, so every script is checkable headless and can be worked on in parallel"
created: 2026-11-24T06:16:12.359Z
updated: 2026-11-24T06:16:49.052Z
appearance:
  preview: 01M8636A4W23DNFHXH03V190P6
---

<!-- block 01M86356A8FRBC9569SWJX7MEZ -->

## The rule

[AI.md](code:AI.md) § "GDScript (required)": "**No ****`class_name`****.** Scripts reference each other with `const X = preload("res://...")`. This keeps every script checkable headless (`godot --headless --check-only`) without an editor import, and lets several scripts be worked on in parallel without a shared global class cache." Static types on every variable, parameter and return value. Scenes are built in code where simpler; a `.tscn` is then just a root node with its script.

<!-- block 01M86356A8A7BFS0HVMP7W8Z2P -->

## Consequences seen elsewhere

`scripts/test.sh` parses each script alone ([scripts/test.sh is the definition of done: every script parsed headless, every test run under a time limit](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355VWZB620MMS5HF60V5V)); a preload must not shadow a native class (`game/heck/animation.gd` is never preloaded as `Animation`, [Heck tracks are pure functions of song time in packed arrays, so seeking replays and advancing allocates nothing](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8)); `addons/` declares global classes and is therefore not parse-checked.
