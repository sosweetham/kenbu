---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b13
tags:
  - decision
  - gameplay
  - licensing
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355AGDDJQ6V7NWJP4YFVR
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355AGDDJQ6V7NWJP4YFVR
    label: loads
    direction: to
title: "Visual identity: Kenbu's palette, shapes and HUD are its own, and the cut-direction mark is the player's chosen design"
created: 2026-11-24T06:16:10.930Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M8636961924V181WA84RMRK7
---

<!-- block 01M86354XJH31Z2AT5N03XV5F6 -->

## What it decides

[game/palette.gd](code:game/palette.gd): left blade "ember" `#ff6b35`, right blade "tide" `#2ec4ff`, walls "veil" `#c9b8ff`, bombs "void" `#1a1022` with a `#ff2e88` core, background deep indigo `#0b0e1a`. Map colour overrides replace the blade and wall colours; bombs and grips always keep Kenbu's own.

Notes are blocks with every edge and corner smoothly beveled (7 cm, `Meshes.beveled_box`) and a rim light. The cut-direction mark is "the player's chosen design (keep it)": a flat, wide, plain white isosceles triangle, 0.6 × 0.2 of the tile, on the half of the face away from the cut, pointing the way to swing; "any" notes show a white disc 0.3 of the tile across. Walls are one glass box with glowing edges; blades are light rods with a pointed tip, a guard, a glow and a trail. The HUD is two plates beside the runway and an energy line across the floor.

<!-- block 01M86354XJ1E7EM90WK2J1VY4H -->

## Why

"Kenbu's own look; nothing is taken from any other game" ([docs/ARCHITECTURE.md § Visual identity](code:docs/ARCHITECTURE.md#L774-L797)), and AI.md: "Default colours, models and effects are Kenbu's own." The sizes follow what maps are played at; the shapes are Kenbu's ([Lanes, row heights and hit sizes are what community maps are played at; the shapes are Kenbu's own](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354V9FN6KB0G3NBMKZFWN)). The mark is pinned by `tests/marks_test.gd`. The game icon wears the same two colours: [Kenbu's icon: crossed ember and tide blades, the menu's own emblem, drawn for this project](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356D2HVDQH890WW3PXCSE).

<!-- block 01M8902FCT5909HBVTB6GJY4CG -->

## What it talks to

- built by **game/game.gd**. `game/game.gd:122` `_looks = Looks.new(difficulty, options)`
- loads **content/notes** — the custom note set and wall a play shows. `game/looks.gd:277` `NoteSet.cached(folder)`; `game/looks.gd:320` `WallSet.cached(folder)`
