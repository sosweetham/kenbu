---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WTDR4E9V5GDMWD6QQY
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b10
tags:
  - decision
  - gameplay
  - noodle
  - xr
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: uses
    direction: to
title: "Rotation and the play frame: the lanes turn, Kenbu's world stays put, because a fixed horizon keeps turning comfortable"
created: 2026-11-24T06:16:10.906Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M863693DWHFKH4FCHMT3GZY6
---

<!-- block 01M86354WT8HXZS7PYGANEF9SJ -->

## What it decides

[game/play\_frame.gd](code:game/play_frame.gd) answers, as pure functions of song time, where a map has the player (Noodle `AssignPlayerToTrack`) and which way its lanes face (360Degree, 90Degree, rotation events, `worldRotation`). A map with neither builds nothing and stays at identity.

- **Lane yaw.** The lane target is the heading of the latest of the map's own objects in flight, set as it appears, half a jump before its time, which is what lets the player turn in time. Fakes never lead; an object steeper than 70° has no heading; each target is unwrapped the short way. The yaw is the target's mean over the last 0.4 s (`LANE_SECONDS`, from prefix sums built at setup), so a step of any size is one turn at constant speed.
- **What turns.** The runway and the HUD (children of `PlayFrame/Lane`), the fixed spectator cameras and the panels. Kenbu's world and a Chroma stage stay where they are.

<!-- block 01M86354WT698VXD446R9WQ6ZT -->

## Why the world stays still

"a fixed horizon is what keeps turning comfortable" ([docs/ARCHITECTURE.md § Rotation and the play frame](code:docs/ARCHITECTURE.md#L703-L708)). The headset player turns their body, as maps expect; "Bring the lanes to me" (`turn_lanes`, headset only, off by default) turns the rig instead for a player who never turns.

<!-- block 01M86354WVDVBZWBSZJPW2E98Z -->

## Held by

`tests/play_frame_test.gd`: lane yaw from made-up lanes and from That's Life 360 and 90, Golden Hour and the built-in 360; the player's frame in each ride setting; and through `game.gd` and `main.gd`, everything given back when the play ends, and a plain map's frames exactly identity. The ride itself: [Ride with the map: the player's track is filtered by a comfort setting, and what rides with the player stays with them](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635548K5G5Y0A6KTHVNH9E).

<!-- block 01M8902FCWWKJ1YKG3AYRZMX81 -->

## What it talks to

- uses **game/heck** — Heck tracks, Noodle object animation and the player's moving frames, as pure functions of song time. `game/play_frame.gd:16` preloads `res://game/heck/frames.gd`
- uses **game/layers.gd** — Kenbu's render layers and each camera's cull mask, one bit per kind of visual. `game/play_frame.gd:17` preloads `res://game/layers.gd`
- uses **game/spawner.gd** — Every note, chain link, bomb and wall of a beatmap and the pooled views that show them in flight. `game/play_frame.gd:15` preloads `res://game/spawner.gd`
- uses **the map model: maps/song.gd, maps/difficulty.gd, maps/beatmap.gd** — The shared, version-normalised model of a song folder, its difficulties and their objects. `game/play_frame.gd:14` preloads `res://maps/beatmap.gd`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:685` § Rotation and the play frame (`game/play_frame.gd`)
- used by **game/game.gd**. `game/game.gd:22` preloads `res://game/play_frame.gd`
