---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881
address: 1c4
tags:
  - chroma
  - heck
  - invariant
  - noodle
  - performance
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TCXV2TKR5DJ7HTYJ8C
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: uses
    direction: to
title: "Heck tracks are pure functions of song time in packed arrays, so seeking replays and advancing allocates nothing"
created: 2026-11-24T06:16:11.613Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369ACNNX667CSY4E0W424
---

<!-- block 01M86355JZWWKBEPJG98KX5NV7 -->

## What it decides

[game/heck/tracks.gd](code:game/heck/tracks.gd) holds named tracks with AnimateTrack values and AssignPathAnimation paths, numbered as `Beatmap.Property`: Heck's five transform properties, Chroma's colour, the fog and tube-light floats, and Noodle's object properties. AnimateTrack stops where a frame's eased time first reaches the curve's last point, as Heck does; a path assignment blends from the previous path over its duration, and nothing blends to or from a null (PointDefinitionInterpolation.cs). For an object on several tracks, TransformController's rule: positions add, scales and rotations multiply, local values win. Each reader (the stage, object colours, Noodle objects and frames) builds its own instance with the events it reads.

[game/heck/animation.gd](code:game/heck/animation.gd) combines an object's own animation with its tracks as AnimationHelper.GetObjectOffset does. Its preload must not be named `Animation`, a native class.

<!-- block 01M86355JZKVM3PDESBV8DFDK3 -->

## Why pure functions of time

"Every value is a pure function of song time held in packed arrays, so seeking replays and advancing allocates nothing" ([docs/ARCHITECTURE.md § Chroma environments](code:docs/ARCHITECTURE.md#L1100-L1109)). Seeks and restarts need no history, and the frame never allocates ([Per-frame code never allocates, and the tests hold the heaviest maps' densest seconds to it, with their cost](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355WSB7K6DGQ3DMP3W0TF)). `tests/noodle_heck_test.gd` runs 600 frames of 300 animated objects without allocating.

<!-- block 01M86355K04YMSK6MQVYFRBF2J -->

## A deliberate divergence

With one track, Noodle loses the track's interactable path to a v2 alias lookup; Kenbu reads it as with several tracks, "as heckdocs documents" (docs/ARCHITECTURE.md § "Heck tracks").

<!-- block 01M8902FCW3W77TGXAFYZ2E39D -->

## What it talks to

- uses [maps/points.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TCXV2TKR5DJ7HTYJ8C) — Compiled Heck point definitions and easings, sampled without allocation. `game/heck/animation.gd:13` preloads `res://maps/points.gd`; `game/heck/tracks.gd:11` preloads `res://maps/points.gd`
- uses **the map model: maps/song.gd, maps/difficulty.gd, maps/beatmap.gd** — The shared, version-normalised model of a song folder, its difficulties and their objects. `game/heck/animation.gd:12` preloads `res://maps/beatmap.gd`; `game/heck/frames.gd:12` preloads `res://maps/beatmap.gd`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:969` § Chroma (`maps/chroma.gd`, `game/env/`, `game/chroma/`, `game/heck/`); `docs/ARCHITECTURE.md:1090` § Chroma environments (`game/chroma/`, `game/heck/`)
- used by **game/arcs.gd**. `game/arcs.gd:24` preloads `res://game/heck/animation.gd`; `game/arcs.gd:25` preloads `res://game/heck/frames.gd`
- used by **game/autoplay.gd**. `game/autoplay.gd:39` preloads `res://game/heck/frames.gd`; `game/autoplay_frames.gd:15` preloads `res://game/heck/frames.gd`
- used by **game/chroma**. `game/chroma/stage.gd:19` preloads `res://game/heck/tracks.gd`
- used by **game/cutter.gd**. `game/cutter.gd:39` preloads `res://game/heck/animation.gd`
- used by **game/game.gd**. `game/game.gd:23` preloads `res://game/heck/frames.gd`
- used by **game/play\_frame.gd**. `game/play_frame.gd:16` preloads `res://game/heck/frames.gd`
- used by **game/spawner.gd**. `game/spawner.gd:32` preloads `res://game/heck/animation.gd`; `game/spawner.gd:33` preloads `res://game/heck/frames.gd`
