---
amends: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
by: did:syr:z6MkvJjVTbt7f9kLx7LnigQHgjt77UxKfd8B5AKVnLKme3rR
at: 2026-12-08T11:11:29.600Z
title: "Desktop autoplay has two styles: EXACT for the tests, HUMAN for a body that plays the preview"
tags:
  - avatar
  - gameplay
  - tests
---

<!-- block 01M86354X18VVZ3JRMTRZ6HAQ6 -->

## What it decides

[game/autoplay.gd](code:game/autoplay.gd) has two styles. **EXACT** (headless, the gameplay tests): straight passes at a fixed tilt on the hit plane. **HUMAN** (in a window, the preview; `KENBU_AUTOPLAY=exact|human` overrides): a body plays. Every swing stays in a plane holding the note's flight axis, so cuts stay centred, but the plane may turn up to 45° towards the hand's shoulder; the forearm swings about the elbow with a later wrist flick; cuts land up to 30 ms early or late; the blades are planned for a still body standing under `stand_in_head` (eyes at the set height, looking a little down, a 2.5 cm sway over 8 s, turned by `body_yaw` where a map turns its passes), so nothing of the body goes after a cut, and the wind-ups and follow-throughs are drawn in past 0.9 of the arm's reach (`_within_reach`) rather than carrying the wrist beyond it (commit d9fc716). A pass the arm does not reach is planned again with a further-turned plane, then made from where the arm ends and counted in `unreached_passes`. `sample` keeps nothing between calls, so the cutter may sample any time, except with `shown`, for the pose a frame shows: only that one's fist rolls on from the last (`_roll_on`, at most 900 degrees a second).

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
- feeds the desktop preview's stand-in head to **main.gd**, which poses the desktop head with it and hands that to the avatar. `main.gd` `_pose_desktop_head`: `game.stand_in_frame() * Autoplay.stand_in_head(...)`
- built by **game/game.gd**. `game/game.gd:144` `_autoplay = Autoplay.new()`
