---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DNFZVHQ4RHS99C37MK0
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b15
tags:
  - gameplay
  - ui
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN
    label: uses
    direction: to
title: "game/hud.gd: the play's read-outs, standing beside the runway and clear of the lanes"
created: 2026-11-25T09:19:59.151Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M8902DQ2WG2MCBZG55V6S4DA
---

<!-- block 01M8902DNFP2VVNCVSSHNJ03RW -->

## What it is

[game/hud.gd](code:game/hud.gd) is what a player reads during a play: on the left a plate with the multiplier over a row of pips, the combo and the energy bar; on the right the score, the accuracy with its rank and the song's progress. Both plates stand low beside the runway, outside the outer lanes (`SIDE_X` 2.35 m against lanes that end 2 × `space.gd` `LANE` from the middle), turned towards the player, and the energy also runs as a line of light across the floor under the notes ([game/hud.gd#L1-L7](code:game/hud.gd#L1-L7)).

<!-- block 01M8902DNG2JB5EY19HXBS78MV -->

## What it does

- `setup(eye_height, energy_color, length, scored)` builds the plates; a play with no notes (a light show) shows the song's progress alone ([game/game.gd#L152-L155](code:game/game.gd#L152-L155)).
- `show_state(score, combo, energy, accuracy, seconds, delta)` is called once a frame by [game/game.gd](code:game/game.gd) and changes a text only when its value does, so the read-out allocates nothing per frame.
- The multiplier pips are drawn by one shader, [game/fx/gauge.gdshader](code:game/fx/gauge.gdshader); colours come from the palette in `game/palette.gd`, the rank colours are its own `RANK_COLORS`.

<!-- block 01M8902FCYWABF51CQGQSDEMJ2 -->

## What it talks to

- uses **game/layers.gd** — Kenbu's render layers and each camera's cull mask, one bit per kind of visual. `game/hud.gd:11` preloads `res://game/layers.gd`
- uses **game/looks.gd** — Kenbu's palette and the procedural meshes and materials one play shares across its views. `game/hud.gd:13` preloads `res://game/palette.gd`
- uses **game/rules.gd** — Kenbu's scoring, multiplier, energy and rank rules, and one play's running score. `game/hud.gd:10` preloads `res://game/rules.gd`
- uses **game/space.gd** — Where the grid sits in the world, cut-direction vectors, and how far ahead objects spawn. `game/hud.gd:12` preloads `res://game/space.gd`
- used by **game/game.gd**. `game/game.gd:19` preloads `res://game/hud.gd`
