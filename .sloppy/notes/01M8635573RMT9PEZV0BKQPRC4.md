---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635573RMT9PEZV0BKQPRC4
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG
address: 1d6
tags:
  - avatar
  - xr
title: "The player's size: a passive estimate from tracking, a guided T-pose, and one fingertip rule shared by all of them"
created: 2026-11-24T06:16:11.235Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369DJT8BR24E3QKCPWK6Q
---

<!-- block 01M8635573EFJX7WE4QYHFFNK9 -->

## What it decides

[xr/stature.gd](code:xr/stature.gd) estimates eye height passively (a high percentile of level, tracked head heights over a long window) and arm span (the widest grip distance held for 0.2 s, never under the height nor over 1.08 of it). A span is fingertip to fingertip: the grips apart plus, per hand, 0.068 of standing height (`GRIP_TO_FINGERTIP_PER_HEIGHT`), "used by the guided measure, the passive estimate and the avatar alike, so the palms land on the grips".

The desktop preview uses the height setting and the human span; the headset with "auto" height uses the saved body calibration ([Body calibration: a guided T-pose whose ways out need a 0.8 s hold, because a T can rest a laser on them](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355KEDEKV3G2PJMBN5XP1)), else these passive estimates. The note grid uses the same eye height ([Lanes, row heights and hit sizes are what community maps are played at; the shapes are Kenbu's own](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN)). Source: [docs/ARCHITECTURE.md § Avatar](code:docs/ARCHITECTURE.md#L1681-L1691).

<!-- block 01M8902FCTTRT6HQB40SF8JQ8V -->

## What it talks to

- used by **avatar/avatar.gd**. `avatar/avatar.gd:19` preloads `res://xr/tpose.gd`
- used by **main.gd**. `main.gd:31` preloads `res://xr/stature.gd`
- used by [ui/calibration.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355KEDEKV3G2PJMBN5XP1). `ui/calibration.gd:19` preloads `res://xr/tpose.gd`; `ui/calibration.gd:127` preloads `res://xr/tpose.gd`
