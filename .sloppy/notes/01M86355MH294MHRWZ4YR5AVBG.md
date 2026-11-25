---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355MH294MHRWZ4YR5AVBG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557VC430MB39PXMCQ9RV
address: 1e2a
tags:
  - avatar
  - decision
  - ui
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG
    label: constrains
    direction: to
title: The avatar height setting exists because a centimetre under the calibrated height bends straight knees a lot
created: 2026-11-24T06:16:11.665Z
updated: 2026-11-25T09:20:08.211Z
appearance:
  preview: 01M86369G6AWR61DAZ73R5XRGN
---

<!-- block 01M86355MHQJDSP98V5PN4W61N -->

## The finding

With the eyes estimated right, a body stands with its knees about 8° from straight at the eye height it is sized for, and a straight leg is so near its length that every centimetre the headset sits under that height bends the knees a lot: 1 cm 16°, 2 cm 24°, 3 cm 30°, 5 cm 38° (Chocola and Miku V3, at the player's calibrated 1.664 m). A player standing a little lower than they calibrated (a T-pose is taken standing tall) sees their avatar crouch.

<!-- block 01M86355MJN3824M4SXD6WMC9V -->

## What it decides

The avatar height setting (`ui/settings.gd` `avatar_height`, per avatar by its MD5, `own` for Kenbu's own) is the share of the player's eye height the avatar's standing eyes are sized to: 90% to 110% in steps of 0.5% (about 8 mm), 100% Automatic. `main.gd` sizes the worn avatar for the player's eye height times it, in the headset only, between songs; the note grid keeps the player's height. The settings page's Avatar height row sets it, and the avatar beside the menu takes it at once, so in the mirror the player sees the crouch go as they step it down ([The avatar beside the menu: Standing or Mirror, because the player never sees their own body](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635584NPQFJDBXV308YTXG)). A hand-edited value that is no number reads as Automatic; [avatar/settings.gd](code:avatar/settings.gd).

<!-- block 01M86355MJRFJ6C08CQ56EN8Q7 -->

## Held by

`tests/avatars_test.gd` holds every avatar to knees within 12° standing, shows the setting stands Chocola and Miku V3 straight for a head 3 cm low, and shows Miku V3 in the mirror with knees within 12° every frame from 3 s after the player lowers their arms.
