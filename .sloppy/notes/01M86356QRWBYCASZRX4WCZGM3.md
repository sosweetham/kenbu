---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356QRWBYCASZRX4WCZGM3
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356DJPEY93G1W9R06699H
address: 1m3a
tags:
  - assets
  - audio
  - licensing
title: "Menu music: three CC0 tracks and two CC BY 3.0 tracks, all unmodified"
created: 2026-11-24T06:16:12.792Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M8636AB9QCHS8ZRWC1N52QY3
---

<!-- block 01M86356QRSFZV3S0XYEFCY3N0 -->

## What it records

From THIRD\_PARTY\_NOTICES.md § 1 ([assets/music](code:assets/music))\:

- "Observing The Star" by yd, CC0 1.0.
- "Calm Ambient 1 (Synthwave 4k)" by The Cynic Project, CC0 1.0.
- "Exploration Theme" by Cleyton Kauffman, CC0 1.0.
- "Drifting Through the Nebula (Ambient)" by HitCtrl, **CC BY 3.0**.
- "Chillwave Nightdrive" by Bogart VGM, **CC BY 3.0**.

The two CC BY tracks must be credited with their licence links exactly as their `CREDITS.md` says, on the credits screen ([The credits screen credits the CC BY tracks exactly as their licence asks, and says the game sounds are Kenbu's own](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355SPRRCRRT0TBMFD43YQ)). How they are played: [Menu music: a crossfaded rotation levelled per track, ducked under previews, silent in play](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355T2YW9Z3J3D0JFQ5FPQ).

<!-- block 01M8902FD0G7YYHZHE665EPJGD -->

## What it talks to

- read by **tests**. `tests/beatsaver_test.gd:662` reads `res://assets/music/observing_the_star.ogg`; `tests/beatsaver_test.gd:952` reads `res://assets/music/observing_the_star.ogg`
- read by [ui/music.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355T2YW9Z3J3D0JFQ5FPQ). `ui/music.gd:11` reads `res://assets/music/`
