---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TCXV2TKR5DJ7HTYJ8C
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a10
tags:
  - heck
  - licensing
  - maps
  - performance
title: "Heck's easings and point definitions compile once at load, and sampling them allocates nothing"
created: 2026-11-24T06:16:10.828Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368TJWYB8XV4CM4ZA9T8H
---

<!-- block 01M86354TCDK6369R48MYCPKY8 -->

## What it decides

[maps/points.gd](code:maps/points.gd) compiles Heck's point-definition grammar (modifiers and colour base providers folded in, Catmull-Rom, Unity's HSV, short-way slerp) once, when the map loads; [maps/easing.gd](code:maps/easing.gd) holds Heck's easings. Heck's maths lives once and serves the loader, object colours and the tracks of the environment and of Noodle's objects ([Heck tracks are pure functions of song time in packed arrays, so seeking replays and advancing allocates nothing](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8)).

<!-- block 01M86354TDWAKTY93KAF06KXDT -->

## Why compiled

Sampling runs every frame for every animated object, and AI.md requires that per-frame code never allocates in hot paths ([Per-frame code never allocates, and the tests hold the heaviest maps' densest seconds to it, with their cost](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355WSB7K6DGQ3DMP3W0TF)). Compiling at load moves the parsing off the frame.

<!-- block 01M86354TDGYW2WJ7J6M73H8XF -->

## Licence

The functions `rgb_to_hsv`, `_hsv_part` and `hsv_to_rgb` follow `Color.RGBToHSV` and `Color.HSVToRGB` in Unity's C# reference source, which is under Unity's reference-only licence, so THIRD\_PARTY\_NOTICES.md lists them as not covered by Kenbu's MIT licence ([maps/points.gd#rgb\_to\_hsv](code:maps/points.gd#rgb_to_hsv)). See [The files Kenbu's MIT licence does not cover, and what each follows](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356NSGSJSA1B5P1VY590S).

<!-- block 01M8902FCXS40QNEKYX36CCW1J -->

## What it talks to

- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:144` § Chroma and Heck data (`maps/chroma.gd`, `maps/points.gd`, `maps/easing.gd`, `maps/event_boxes.gd`)
- used by **game/arcs.gd**. `game/arcs.gd:22` preloads `res://maps/points.gd`
- used by **game/chroma**. `game/chroma/stage.gd:20` preloads `res://maps/points.gd`; `game/chroma_tint.gd:9` preloads `res://maps/easing.gd`
- used by **game/env**. `game/env/chroma_lights.gd:23` preloads `res://maps/easing.gd`
- used by [game/heck](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8). `game/heck/animation.gd:13` preloads `res://maps/points.gd`; `game/heck/tracks.gd:11` preloads `res://maps/points.gd`
- used by **game/spawner.gd**. `game/spawner.gd:31` preloads `res://maps/points.gd`
- used by **maps/chroma.gd**. `maps/chroma.gd:18` preloads `res://maps/points.gd`; `maps/chroma.gd:19` preloads `res://maps/easing.gd`
- used by **maps/noodle.gd**. `maps/noodle.gd:16` preloads `res://maps/points.gd`
