---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b4
tags:
  - cutting
  - decision
  - gameplay
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WKA372FQ50H8YZ747B
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WKA372FQ50H8YZ747B
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: uses
    direction: to
title: "Notes are judged against the game's two hidden boxes turned to the cut direction, not against their drawn shapes"
created: 2026-11-24T06:16:10.863Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368XN69HRD8NXR1WETNA1
---

<!-- block 01M86354VFRPFW3A236KWDZ0BP -->

## What it decides

| | Good-cut box: across × along the cut × deep | Bad-cut box |

|---|---|---|

| Arrow note | 0.8 × 0.5 × 1.0 m, its middle 0.25 m towards the player | 0.4 m cube on the note's middle |

| Dot note | 0.8 × 0.8 × 1.0 m, placed as an arrow's | as an arrow's |

| Chain link | 0.8 × 0.1 × 1.0 m, placed as a note's | 0.4 × 0.08 × 0.4 m |

A good cut counts anywhere in the good-cut box; any other cut (other colour, too slow, against the arrow) counts only in the bad-cut box; elsewhere the blade passes and the object flies on. So a good cut lands up to 0.4 m across the cut from a note's centre (0.15 m past its drawn edge), and a blade whose tip stops 0.75 m short of a note still reaches its box. A bomb is judged against its orb. [game/cutter.gd](code:game/cutter.gd).

<!-- block 01M86354VF0KW8EKX1QM1PG6H7 -->

## Why

The game's notes take only good cuts in the big box and any cut in the small one (`GameNoteController.HandleCut`'s `allowBadCut`: false from the big box, true from the small one, in the decompiled 1.8.0 game per SimSaber's README from BeatLeader's mods; bs-cordl for 1.40.8 has the same methods; ReBeat's `NoteColliderSize.cs` replaces the same arrow box). Maps are made, and players play, against those boxes, so judging against the drawn tile would call real good cuts misses. The game's link boxes are not public (`BurstSliderGameNoteController.SetBigCuttableColliderSize`), so a link's are an arrow's squashed along the cut, as the link's model is the note's cube squashed. Source: [docs/ARCHITECTURE.md § Space](code:docs/ARCHITECTURE.md#L325-L351).

<!-- block 01M86354VGB21AGS5G0GWQW00J -->

## How a sweep is tested

The cutter tests a sweep on planes across the boxes: the note's middle (whose trace gives the accuracy), the faces of both boxes, and between them at most 0.2 m apart. The direction judged is the tip's own motion: [The cut direction is the blade tip's own motion, as the game takes it](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863552J7ATSPSGMDFWNP660). Turned and moved objects: [Turned, moved, scaled and fake objects are judged in their own frame, as the mod's colliders are children of the note](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863553CSTSBSN3F0PCECNF3). Held by `tests/game_test.gd`, which writes each box's sides, top, turned corner and faces out as numbers.

<!-- block 01M8902FCVPNXWG6W6RC4PDZPZ -->

## What it talks to

- uses **game/autoplay.gd** — Desktop autoplay: EXACT for tests, HUMAN for a planned body, in each object's own frame. `game/cutter.gd:44` preloads `res://game/autoplay.gd`
- uses **game/blade.gd** — The blades, and what happens when they touch: haptic knock and sparks. `game/cutter.gd:41` preloads `res://game/blade.gd`; `game/cutter.gd:47` preloads `res://game/clash.gd`
- uses **game/heck** — Heck tracks, Noodle object animation and the player's moving frames, as pure functions of song time. `game/cutter.gd:39` preloads `res://game/heck/animation.gd`
- uses **game/layers.gd** — Kenbu's render layers and each camera's cull mask, one bit per kind of visual. `game/debris.gd:10` preloads `res://game/layers.gd`
- uses **game/looks.gd** — Kenbu's palette and the procedural meshes and materials one play shares across its views. `game/cutter.gd:45` preloads `res://game/looks.gd`; `game/debris.gd:9` preloads `res://game/looks.gd`
- uses [game/rules.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5) — Kenbu's scoring, multiplier, energy and rank rules, and one play's running score. `game/cutter.gd:37` preloads `res://game/rules.gd`; `game/cutter.gd:42` preloads `res://game/score.gd`
- uses **game/sfx.gd** — Synthesised judgement sounds played where each object was. `game/cutter.gd:46` preloads `res://game/sfx.gd`
- uses **game/spawner.gd** — Every note, chain link, bomb and wall of a beatmap and the pooled views that show them in flight. `game/cutter.gd:40` preloads `res://game/spawner.gd`
- uses **the map model: maps/song.gd, maps/difficulty.gd, maps/beatmap.gd** — The shared, version-normalised model of a song folder, its difficulties and their objects. `game/cutter.gd:38` preloads `res://maps/beatmap.gd`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:463` § Swing grace (`game/cutter.gd` `grace`, `xr/stream_latency.gd`); `docs/ARCHITECTURE.md:492` § Turned, moved and fake objects: judging and autoplay (`game/cutter.gd`, `game/autoplay.gd`, `game/autoplay_frames.gd`)
- used by **content/sabers**. `content/sabers/feed.gd:26` preloads `res://game/cutter.gd`
- used by **game/game.gd**. `game/game.gd:17` preloads `res://game/cutter.gd`; `game/game.gd:24` preloads `res://game/debris.gd`
