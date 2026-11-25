---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355KEDEKV3G2PJMBN5XP1
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635573RMT9PEZV0BKQPRC4
address: 1d6a
tags:
  - avatar
  - decision
  - ui
  - xr
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKBCY6TER168BTW2FWG3
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKBCY6TER168BTW2FWG3
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635573RMT9PEZV0BKQPRC4
    label: uses
    direction: to
title: "Body calibration: a guided T-pose whose ways out need a 0.8 s hold, because a T can rest a laser on them"
created: 2026-11-24T06:16:11.630Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369E0XMHJ2265YAAE51RN
  preview_more:
    - 01M86369E1FQ2SF1FRG4KQ472M
  preview_every: 1
---

<!-- block 01M86355KFHEB05FBAQ8K6VE5Z -->

## What it decides

[xr/tpose.gd](code:xr/tpose.gd) checks each tracked frame against a T (headset and both controllers tracked, head level, grips at shoulder height, straight out and equally far from the head, the span 0.85 to 1.15 of standing height, everything still), names the first thing wrong (controllers in the wrong hands before any arm is called left or right), and once the pose has been held 0.5 s counts down 2.4 s and takes the medians of one second: the eye height from the headset, the arm span from the grips.

[ui/calibration.gd](code:ui/calibration.gd) is its screen, on its own panel: the pose with the player's hands drawn against it, four checks, the result in metres and in feet and inches, Use, Try again and Skip. `main.gd` offers it once a launch when a headset is used with the avatar on show, until the player calibrates or holds Don't ask again, and saves `body_eye_height` and `body_arm_span`. A manual height keeps the calibrated span.

<!-- block 01M86355KGTSQHZ4W68B2WCF4S -->

## Why the 0.8 s hold

Its ways out (Skip for now, Cancel, Don't ask again) act only after the trigger has been held on them for 0.8 s while they fill, "because a T can rest a laser on them" (docs/ARCHITECTURE.md § "Avatar"). Held by `tests/calibration_test.gd` and `stature_test.gd`.

<!-- block 01M86355KG6DCNZTGS0N1XYP2P -->

## Picture

The settings page in the headset, with Calibrate body, the measured height and the blade angle stepper\:

![The settings page in a Quest 3: latency, Calibrate body and Measure for the player's height, the blade angle at 20°, with the avatar standing beside it](media/01M86369E1FQ2SF1FRG4KQ472M.jpg)

<!-- block 01M8902FCYTRFQYQF4VF7JM0GJ -->

## What it talks to

- uses **ui/style.gd** — The menu look shared by every screen (palette, type scale, font, minimum sizes) and Lucide icons. `ui/calibration.gd:20` preloads `res://ui/style.gd`; `ui/calibration.gd:21` preloads `res://ui/icons.gd`
- uses [xr/stature.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635573RMT9PEZV0BKQPRC4) — The player's eye height and arm span from tracking, and the guided T-pose measurement. `ui/calibration.gd:19` preloads `res://xr/tpose.gd`; `ui/calibration.gd:127` preloads `res://xr/tpose.gd`
- used by **main.gd**. `main.gd:17` preloads `res://ui/calibration.gd`
- used by **ui/menu.gd**. `ui/settings_screen.gd:21` preloads `res://ui/calibration.gd`
