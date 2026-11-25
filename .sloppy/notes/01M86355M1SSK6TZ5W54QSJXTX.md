---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355M1SSK6TZ5W54QSJXTX
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA
address: 1e1a
tags:
  - avatar
  - decision
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355952GMC0HZF086GG2FK
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA
    label: constrains
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355952GMC0HZF086GG2FK
    label: constrains
    direction: to
title: "A grip beyond reach moves the body as a person's moves: clavicle, chest, lean, step, bend, then shift"
created: 2026-11-24T06:16:11.649Z
updated: 2026-11-25T09:20:08.187Z
appearance:
  preview: 01M86369F3WW95ASKWTGNX9PXE
---

<!-- block 01M86355M2D2MDE3J6B4MJWBS0 -->

## The order

1. The clavicle swings forward and up inside anatomical limits (the shoulder joints are carried under the ears, measured from the rig).
2. The chest turns and bends sideways under a still head.
3. The upper body leans after the hand (at most 0.8 m/s, released over 1 s), carrying the hips.
4. Once the weight leaves the feet they step (a squared sine lift, landing where the weight will be, alternating, never sliding once planted).
5. What reach is still missing in a frame is made up by bending from the waist (at most 25°) and, past that, moving the whole body (at most 0.25 m). The head leaves the headset only by the lean, the bend and that shift.

A grip further than all of them (lost tracking, a controller put down) is left behind, the arm pointing at it. All in [avatar/solver.gd](code:avatar/solver.gd).

<!-- block 01M86355M2CE69SDHTKXDGS3C2 -->

## The hung hand

A hand hanging still out of reach under its shoulder is the arm's alone (`_hung`): held under 0.3 m/s it eases in over 0.5 s, and the body's reach takes the wrist as raised straight up; nothing lowers a standing body for it. The moment the hand moves faster it is the body's to reach after again, so a swing is held exactly. Why: an avatar whose shoulders sit higher under its eyes than its player's cannot hang its hands as low (Miku V3's shoulders are 16 cm under her eyes at a 1.64 m eye height, a person's 24), and a player standing with controllers at their sides saw her squat in the mirror, knees bent 30 to 50°; she now stands straight with her hands some 6 cm above the grips.

<!-- block 01M86355M3XKQP616Q557TX4HP -->

## Guards

Glitches are not followed: the body goes after guarded copies of the head (4 m/s) and of each hand (30 m/s; a grip that jumps is held until it is back or 0.5 s have passed). Ducks: the hips descend with the head, a planted ankle bends at most 38°, knees never point inward of the hip-ankle line. Recorded takes are [avatar/take.gd](code:avatar/take.gd) (head and grips per frame).
