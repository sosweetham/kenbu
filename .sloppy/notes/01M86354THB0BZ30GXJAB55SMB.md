---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354THB0BZ30GXJAB55SMB
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a11
tags:
  - gameplay
  - maps
  - ui
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5
    label: calls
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

- calls **game/rules.gd** — the game's own max score for the difficulty. `maps/stats.gd:41` `Rules.max_score(beatmap, ...)`
- called by **ui/menu.gd**. `ui/menu.gd:2188` `Stats.compute(song, difficulty, beatmap)`
