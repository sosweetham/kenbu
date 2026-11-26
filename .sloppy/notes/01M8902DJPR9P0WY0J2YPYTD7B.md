---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b14
tags:
  - architecture
  - gameplay
  - timing
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DNFZVHQ4RHS99C37MK0
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WTDR4E9V5GDMWD6QQY
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WKA372FQ50H8YZ747B
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DNFZVHQ4RHS99C37MK0
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WTDR4E9V5GDMWD6QQY
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WKA372FQ50H8YZ747B
    label: builds
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z
    label: builds, feeds the beatmap
    direction: to
title: "game/game.gd: the root of one play, built in code and run off the song clock"
created: 2026-11-25T09:19:59.062Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M8902DMNR4VYZMRGTXCVHZ87
---

<!-- block 01M8902DJRV27M8DV15NMJGCDF -->

## What it is

[game/game.gd](code:game/game.gd) is the root of one play: [main.gd](code:main.gd) hands it a song, a difficulty, a beatmap, the decoded audio, the rig and an options dictionary through `start(...)`, and it answers with `finished(result)` once the play is over and `judged(id, kind, hand)` for every note, chain link and bomb as the score takes it ([game/game.gd#start](code:game/game.gd#L105-L200)). The environment around the play is [game/world.gd](code:game/world.gd)'s; the rig stays the caller's. Its API and rules are written down in [docs/ARCHITECTURE.md § Gameplay](code:docs/ARCHITECTURE.md#L415-L461).

<!-- block 01M8902DJT2WB9EPS4Z68EHYFP -->

## What it does

- **Builds its children in code** in `start`: the looks, the spawner, the play frame with the track and the HUD on its lane, the debris, autoplay when asked, the score, one or two blades on the rig's grips, the cutter, the judgement sounds, and an `AudioStreamPlayer` on the `Music` bus that the clock follows ([game/game.gd#L105-L200](code:game/game.gd#L105-L200)).
- **Runs each frame off the song clock** in `_process`: the play frame and rig ride first, then the blades take their poses (autoplay's, through the play frame when the map moves the player), then spawn, place, judge, draw, the head-in-wall check, haptics and the HUD read-out ([game/game.gd#\_process](code:game/game.gd#L277-L320)).
- **Ends the play** when energy runs out or song time passes `_end_time`, which is the song's length plus the time the last object takes to be judged; objects placed after the music has ended are left unplayed, because BeatSaver's validator only accepts beats up to the song's length (comment at [game/game.gd#L193-L198](code:game/game.gd#L193-L198)).
- **Pauses** with the scene tree or on request, and only the clock pauses the music (`process_mode` always on the player).

<!-- block 01M8902FCY3E7B8YSE0JYGP4JJ -->

## What it talks to

- builds **game/autoplay.gd** — only when the options ask for autoplay. `game/game.gd:144` `_autoplay = Autoplay.new()`
- builds **game/blade.gd** — one blade per hand, on the rig's grips. `game/game.gd:164` `var blade := Blade.new()`
- builds **game/clock.gd** — song time from the audio hardware clock. `game/game.gd:185` `_clock = Clock.new(_player)`
- builds **game/cutter.gd** — handed the spawner, the blades and the score. `game/game.gd:169` `_cutter = Cutter.new()`; `game/game.gd:170` `_cutter.setup(_spawner, _blades, _score, ...)`
- builds **game/hud.gd** — on the play frame's lane. `game/game.gd:152` `_hud = Hud.new()`
- builds **game/looks.gd** — the palette, meshes and materials one play shares. `game/game.gd:122` `_looks = Looks.new(difficulty, options)`
- builds **game/play\_frame.gd** — where the play stands and faces. `game/game.gd:128` `_play_frame = PlayFrame.new()`
- builds **game/score.gd** — the play's running score under Kenbu's rules. `game/game.gd:158` `_score = Score.new(_perfect_run(), no_fail)`
- builds **game/sfx.gd** — the judgement sounds the cutter plays. `game/game.gd:174` `var sfx := Sfx.new()`
- builds **game/spawner.gd** and feeds it the beatmap. `game/game.gd:123` `_spawner = Spawner.new()`; `game/game.gd:125` `_spawner.setup(beatmap, difficulty, _looks, ...)`
- fed the beatmap and audio by **main.gd**. `main.gd:405` `game.start(_song, _difficulty, beatmap, audio, rig, _options)`; `main.gd:404` `game.finished.connect(_on_finished)`
