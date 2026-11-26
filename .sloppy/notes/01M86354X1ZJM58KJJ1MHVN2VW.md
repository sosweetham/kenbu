---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b11
tags:
  - avatar
  - gameplay
  - tests
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80
    label: feeds blade poses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z
    label: reads
    direction: to
title: "Desktop autoplay has two styles: EXACT for the tests, HUMAN for a body that plays the preview"
created: 2026-11-24T06:16:10.913Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  ring_weight: hairline
  ring_style: open
  preview: 01M863694G4D2Q79627ZNSWZRQ
---

<!-- block 01M86354X18VVZ3JRMTRZ6HAQ6 -->

## What it decides

[game/autoplay.gd](code:game/autoplay.gd) has two styles. **EXACT** (headless, the gameplay tests): straight passes at a fixed tilt on the hit plane. **HUMAN** (in a window, the preview; `KENBU_AUTOPLAY=exact|human` overrides): a body plays. Every swing stays in a plane holding the note's flight axis, so cuts stay centred, but the plane may turn up to 45° towards the hand's shoulder; the forearm swings about the elbow with a later wrist flick; cuts land up to 30 ms early or late; the body (`body_head`) leans and shifts ahead of time. A pass no body reaches is made from where the arm ends and counted in `unreached_passes`.

Autoplay aims at real, interactable notes only, and where a map turns or moves objects both styles plan each pass in its target's frame ([Turned, moved, scaled and fake objects are judged in their own frame, as the mod's colliders are children of the note](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863553CSTSBSN3F0PCECNF3)). Autoplay never gets swing grace.

<!-- block 01M86354X2AXE7PW43BGE3JFS3 -->

## Why two

The tests need a player that cuts every note dead centre, to hold scoring and judging exact; the preview is meant to show a body playing the map (README § "Why Kenbu exists": "The desktop preview plays a map by itself, with a body swinging the blades"). The desktop avatar is driven from HUMAN autoplay's blades and head ([Who drives the avatar: unsmoothed headset and grip poses in VR, autoplay's planned body on the desktop](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG)).

<!-- block 01M86354X2TWH8CTX2YXWFDXW7 -->

## Known gap

HUMAN autoplay is calm but slower than a player (hand speed p50 0.7 to 1.15 m/s against 1.7 to 4.7 in replays), not centred on every pass of dense maps (540 passes of Jingo Jungle ExpertPlus beyond the planned body's reach), and `tests/game_test.gd` run with `KENBU_AUTOPLAY=human` fails ([Avatar known issues, deferred: real play misses hard gates, wrists past range, and no check on a real player yet](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559E2MTH00G9D5EF7KPC)).

<!-- block 01M8902FCTEYC8N1N2T5JRVT43 -->

## What it talks to

- feeds blade poses to **game/blade.gd** under autoplay. `game/game.gd:296` `blade.place(_autoplay.out_pose, _autoplay.out_velocity)`
- reads **game/spawner.gd** — the objects it plans the blades through. `game/autoplay.gd:311` `_njs = spawner.njs`; `game/autoplay.gd:313` `spawner.kinds.size()`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:492` § Turned, moved and fake objects: judging and autoplay (`game/cutter.gd`, `game/autoplay.gd`, `game/autoplay_frames.gd`)
- feeds the planned head to **avatar/avatar.gd**. `avatar/avatar.gd:574` `head = Autoplay.body_head`
- built by **game/game.gd**. `game/game.gd:144` `_autoplay = Autoplay.new()`
