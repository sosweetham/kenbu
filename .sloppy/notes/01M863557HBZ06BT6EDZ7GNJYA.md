---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK
address: 1e1
tags:
  - avatar
  - decision
  - invariant
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559E2MTH00G9D5EF7KPC
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
    label: uses
    direction: to
title: "The avatar's bones are rigid and each hand holds its grip of the same frame exactly"
created: 2026-11-24T06:16:11.250Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369EK59GRRNTBYXFCK5Q0
---

<!-- block 01M863557JG411WA8D7A0QXVJ0 -->

## The rule

[avatar/solver.gd](code:avatar/solver.gd) (two SkeletonModifier3D nodes, BODY then LIMBS, with a LimitAngularVelocityModifier3D torso guard between them and a BoneTwistDisperser3D for the forearms after) **never changes a bone's length**, and each hand holds its grip of the same frame exactly: the hand takes the grip's full rotation through a fixed hand-in-controller offset, so the blade's angle to the forearm is the wrist's and the forearm's twist, and the elbow is placed to suit the hand by costs (wrist and twist strain that level off, an elbow that hangs instead of climbing, a speed limit that follows the hand's own speed).

<!-- block 01M863557JV0B1M98FEV1QSXJG -->

## Held by

`tests/avatar_test.gd` gates it: bone length within 0.1 mm, hands within 0.5 mm of the grips ([Avatar motion gates: limits set from anatomy before tuning; GATE fails a run, OPEN only prints its gap](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558VPGZA0BRQZVWMYEGD)). Measured in the integrated game, the hands stay on the blades' grips under 0.01 mm and no limb bone changes length (docs/ARCHITECTURE.md § "Avatar"). The torso guard is reset when the body takes its first targets, since until then the skeleton updates in its rest pose.

<!-- block 01M863557KFN4HQ2JBHD0WX4VZ -->

## Reaching

When a grip is out of reach the body moves, not the bones: [A grip beyond reach moves the body as a person's moves: clavicle, chest, lean, step, bend, then shift](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355M1SSK6TZ5W54QSJXTX).

<!-- block 01M8902FCS1AG4WM0SEGYBF5F1 -->

## What it talks to

- uses [avatar/avatar.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG) — The player's humanoid body: model, bones by role, per-avatar settings, the showroom beside the menu. `avatar/solver.gd:25` preloads `res://avatar/humanoid.gd`; `avatar/solver.gd:26` preloads `res://avatar/settings.gd`
- uses **game/autoplay.gd** — Desktop autoplay: EXACT for tests, HUMAN for a planned body, in each object's own frame. `avatar/solver.gd:27` preloads `res://game/autoplay.gd`
- used by [avatar/avatar.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG). `avatar/avatar.gd:17` preloads `res://avatar/solver.gd`
- used by **avatar\:motion**. `avatar/playback.gd:9` preloads `res://avatar/solver.gd`
- used by **content/avatars**. `content/avatars/dynamic_bones.gd:28` preloads `res://avatar/solver.gd`
