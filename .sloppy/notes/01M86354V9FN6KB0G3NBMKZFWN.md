---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b3
tags:
  - decision
  - gameplay
title: "Lanes, row heights and hit sizes are what community maps are played at; the shapes are Kenbu's own"
created: 2026-11-24T06:16:10.857Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368X6SWM6775NZQZC77XE
---

<!-- block 01M86354V9DXEF5EDS05DF0K8J -->

## What it decides

Metres, Godot axes: the player stands at the rig origin facing -Z, the floor is y = 0. Community maps are built for 0.6 m lanes and hit heights of 0.85 / 1.40 / 1.90 m for rows 0 / 1 / 2 (a 1.8 m player), so Kenbu uses them, shifting the grid for the player's eye height ([game/space.gd](code:game/space.gd)). A wall's face is 0.6 m per lane, bottom 0.1 + 0.6·y, capped at 3.1 m; walls with no area (zero or negative width, height or duration occur in vanilla maps) are skipped.

Objects are the size maps are played at, with Kenbu's own depths: a note is a 0.5 m tile 0.3 m deep, a chain link 0.5 × 0.1 m and 0.2 m deep (the game's note is a 0.5 m cube; lanes stay 0.6 m apart, `kNoteLinesDistance` in bs-cordl for 1.40.8). A bomb is a 0.18 m orb, the game's hit sphere (SimSaber; BeatSaberPlus's NoteTweaker), with spikes to 0.32 m that never hit.

<!-- block 01M86354V9P81MFZ5DKDH197B2 -->

## Why

docs/ARCHITECTURE.md § "Space": "Community maps are built for 0.6 m lanes and hit heights of 0.85 / 1.40 / 1.90 m … so Kenbu uses them", and "The drawn sizes stay what community maps are played at"; the shapes are Kenbu's because Kenbu never copies the game's models ([Kenbu is its own game: it reads the map format for compatibility and copies nothing of Beat Saber](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356M6YXCHKG7X4C8XMJ3K)). The judging boxes, which are not the drawn sizes, are [Notes are judged against the game's two hidden boxes turned to the cut direction, not against their drawn shapes](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C).

<!-- block 01M86354VAGTSJ5FGF6YRN31GJ -->

## Noodle heights

Every note, bomb and link of a Noodle map rests at Noodle's row height (`space.noodle_row_height`: 0.525·row + 0.858 m plus the player's shift, SpawnDataManager.cs), so scenery built of notes and walls lines up; a Noodle wall keeps its bottom below the floor and its `size` height uncapped.

<!-- block 01M8902FCXGW443YCNHQRDFDZM -->

## What it talks to

- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:275` § Jump (`game/jump.gd`); `docs/ARCHITECTURE.md:300` § Space (`game/space.gd`)
- used by **game/arcs.gd**. `game/arcs.gd:18` preloads `res://game/space.gd`; `game/arcs.gd:23` preloads `res://game/jump.gd`
- used by **game/autoplay.gd**. `game/autoplay.gd:34` preloads `res://game/space.gd`; `game/autoplay_frames.gd:14` preloads `res://game/space.gd`
- used by **game/game.gd**. `game/game.gd:12` preloads `res://game/space.gd`
- used by **game/hud.gd**. `game/hud.gd:12` preloads `res://game/space.gd`
- used by [game/looks.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP). `game/track.gd:6` preloads `res://game/space.gd`
- used by **game/spawner.gd**. `game/spawner.gd:23` preloads `res://game/jump.gd`; `game/spawner.gd:24` preloads `res://game/space.gd`
- used by **game/world.gd**. `game/world.gd:13` preloads `res://game/space.gd`
- used by **maps/loader.gd**. `maps/loader.gd:12` preloads `res://game/space.gd`
- used by **maps/stats.gd**. `maps/stats.gd:10` preloads `res://game/jump.gd`
