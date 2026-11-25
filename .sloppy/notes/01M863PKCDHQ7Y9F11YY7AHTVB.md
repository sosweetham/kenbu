---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKCDHQ7Y9F11YY7AHTVB
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM
address: 1g8
tags:
  - gameplay
  - ui
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: uses
    direction: to
title: "Best scores are kept on this machine per song, characteristic and difficulty; failed and autoplayed runs never count"
created: 2026-11-24T06:25:42.798Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M863PWYCCS251BXSHBBMB619
---

<!-- block 01M863PKCEP52WG21CCCGWTJAD -->

## What it decides

[ui/scores.gd](code:ui/scores.gd) keeps one best result per song id, characteristic and difficulty name in `user://scores.json`. A run is stored only when it beats the stored score, and only when it may count at all: [counts](code:ui/scores.gd#counts) refuses a failed run and an autoplayed one, so the desktop preview ([Desktop autoplay has two styles: EXACT for the tests, HUMAN for a body that plays the preview](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW)) never sets a best. The numbers themselves are the game's own rules ([Scoring, energy and rank are Kenbu's own rules, written once in game/rules.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5)). Everything is static so every screen shares one copy, read on first use, main thread only; integer keys are turned back into integers because JSON hands every number back as a float.

<!-- block 01M863PKCFC3892B7JD2XBB97H -->

## Where it lives

README § "Where Kenbu keeps its data": settings, scores, BeatMods downloads and converted models are in Godot's user data folder for Kenbu (on macOS `~/Library/Application Support/Godot/app_userdata/Kenbu/`); maps stay in the songs folder. Nothing is sent anywhere.

<!-- block 01M863PKCFHRFM6C95AA07WAKT -->

## Held by

`tests/flow_test.gd` points `Scores.path` at a scratch file in `user://` and removes it afterwards, so a test run never touches the player's scores.

<!-- block 01M8902FCZN4QK3FHJ0EZR4NWB -->

## What it talks to

- uses **the map model: maps/song.gd, maps/difficulty.gd, maps/beatmap.gd** — The shared, version-normalised model of a song folder, its difficulties and their objects. `ui/scores.gd:6` preloads `res://maps/song.gd`; `ui/scores.gd:7` preloads `res://maps/difficulty.gd`
- used by **main.gd**. `main.gd:12` preloads `res://ui/scores.gd`
- used by **ui/menu.gd**. `ui/menu.gd:29` preloads `res://ui/scores.gd`; `ui/results.gd:13` preloads `res://ui/scores.gd`
