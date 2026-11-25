---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354THB0BZ30GXJAB55SMB
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a11
tags:
  - gameplay
  - maps
  - ui
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SKMVEHSBRATGZH5M91
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354SKMVEHSBRATGZH5M91
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: uses
    direction: to
title: "Difficulty stats use the same rules as the game, so the menu's max score is the score a play can reach"
created: 2026-11-24T06:16:10.833Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368V24CVPJ6Q54739VBFW
---

<!-- block 01M86354TJE69EC5K8YE9M5QKA -->

## What it decides

[maps/stats.gd](code:maps/stats.gd) `compute(song, difficulty, beatmap)` gives notes, bombs, obstacles, chain links, arcs, NPS, BPM range, NJS, offset, half jump, jump distance, reaction time, light events, max score, requirements, unsupported features and warnings. The numbers behind scoring and `max_score` live in [game/rules.gd](code:game/rules.gd), which both the game and `maps/stats.gd` use, so the two can never disagree ([Scoring, energy and rank are Kenbu's own rules, written once in game/rules.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5)).

Six difficulties in the library have no notes (not only Lightshow ones): stats and the game handle 0 notes.

<!-- block 01M8902FCZ68WP8Y52ZAESG7KE -->

## What it talks to

- uses [game/rules.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5) — Kenbu's scoring, multiplier, energy and rank rules, and one play's running score. `maps/stats.gd:11` preloads `res://game/rules.gd`
- uses **game/space.gd** — Where the grid sits in the world, cut-direction vectors, and how far ahead objects spawn. `maps/stats.gd:10` preloads `res://game/jump.gd`
- uses **maps/tempo.gd** — Piecewise-linear beat <-> seconds for one difficulty from the tempo source each form uses. `maps/stats.gd:9` preloads `res://maps/tempo.gd`
- uses [the map model: maps/song.gd, maps/difficulty.gd, maps/beatmap.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P) — The shared, version-normalised model of a song folder, its difficulties and their objects. `maps/stats.gd:6` preloads `res://maps/song.gd`; `maps/stats.gd:7` preloads `res://maps/difficulty.gd`
- used by [ui/menu.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q). `ui/menu.gd:27` preloads `res://maps/stats.gd`
