---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558VPGZA0BRQZVWMYEGD
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK
address: 1e5
tags:
  - avatar
  - test-gate
  - tests
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355952GMC0HZF086GG2FK
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355952GMC0HZF086GG2FK
    label: constrains
    direction: to
title: "Avatar motion gates: limits set from anatomy before tuning; GATE fails a run, OPEN only prints its gap"
created: 2026-11-24T06:16:11.291Z
updated: 2026-11-25T09:20:08.120Z
appearance:
  preview: 01M86369HRYRSAJWX72FVH1PGJ
---

<!-- block 01M863558VYP1EW3B7NMSCMPR7 -->

## What it decides

[avatar/metrics.gd](code:avatar/metrics.gd) measures every frame inside the skeleton's update. [tests/avatar\_test.gd](code:tests/avatar_test.gd) holds the limits, "set from anatomy and motion before tuning (its header lists each with its source)"\:

- `GATE` fails the run: bone length within 0.1 mm, hands within 0.5 mm of the grips, foot slide, flips, knee speed, head within 6 cm at p99, lurches, standing knees and heels, hiked and akimbo elbows, and more.
- `OPEN` limits (wrist range, forearm twist, crouch wrists, elbow jitter) are measured at their anatomical values and printed as `GAP` lines without failing the run, "because Kenbu's own takes do not all meet them yet".

`MOTION_DIR=<folder of .bsor/.json>` adds real takes to the same gates. `tools/motion_eval.gd` prints the metrics of takes.

<!-- block 01M863558W5QG5Q9DVH9NQ0W2X -->

## Why limits before tuning

docs/ARCHITECTURE.md § "Avatar": the limits were "set from anatomy and motion before tuning", and OPEN limits print rather than fail "because Kenbu's own takes do not all meet them yet". The cost is recorded as a known issue: in effect the gates are loosened until Kenbu's own takes meet them ([Avatar known issues, deferred: real play misses hard gates, wrists past range, and no check on a real player yet](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559E2MTH00G9D5EF7KPC)).
