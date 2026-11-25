---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863566EC222RBBAQBSPVK6E
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355VENQH3K4E6VRR9DZH1
address: 1h1c
tags:
  - known-issue
  - spectator
title: "Spectator known issues: the shoulder view hides part of the HUD, and stream overshoot shows in the window"
created: 2026-11-24T06:16:12.238Z
updated: 2026-11-24T06:16:48.885Z
appearance:
  ring_weight: hairline
  ring_style: notched
  preview: 01M86369ZM7WNYM3219T65CZW8
---

<!-- block 01M863566E22W11D4EZTRSWTT3 -->

## Known issues

From docs/ARCHITECTURE.md § "Spectator"\:

- Over the shoulder hides about half of the left HUD plate behind the body, and objects despawn at z = 2, the camera's own plane, so missed notes and right-lane walls pass close to it.
- With the avatar off, first person still draws first-person-only (Camera2 hides that layer with the avatar; nothing uses it yet).
- The view keys are the number row's keycodes (not the keypad, nor AZERTY's unshifted row).
- OpenLoop's pose extrapolation overshoot shows in the window as in the headset, since the blades are never smoothed ([Camera smoothing is a critically damped spring solved exactly, so it does not depend on the frame rate](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565DJX169A51KHP31Q0E)).

[tests/spectator\_test.gd](code:tests/spectator_test.gd).
