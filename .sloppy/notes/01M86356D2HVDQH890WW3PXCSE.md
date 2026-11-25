---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356D2HVDQH890WW3PXCSE
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JACREJ33JG9R95F0179
address: 1m2
tags:
  - assets
  - licensing
  - ui
title: "Kenbu's icon: crossed ember and tide blades, the menu's own emblem, drawn for this project"
created: 2026-11-24T06:16:12.450Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M8636AA8BMDSXA8CJC28WXDB
---

<!-- block 01M86356D2G4VTB69NQVVQ2WEW -->

## What it is

[assets/icon/icon.svg](code:assets/icon/icon.svg) is Kenbu's own emblem, the crossed blades of `ui/menu.gd` and `ui/models_preview.gd`, drawn for this project ([assets/icon/CREDITS.md](code:assets/icon/CREDITS.md)). `icon.png` is it at 1024 px (`sips -s format png icon.svg --out icon.png`) and `icon.icns` the macOS icon built from it with `iconutil`. The blades wear Kenbu's left and right colours, ember and tide ([Visual identity: Kenbu's palette, shapes and HUD are its own, and the cut-direction mark is the player's chosen design](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XJC76GQV0Z3RD8QXAP)).

![Kenbu's icon: two crossed blades, ember and tide](media/01M8629KTB317KC6FXG6HYPPPT.png)

<!-- block 01M86356D3AXGG1N7Y1P5QHKX1 -->

## Why its own

Kenbu never uses Beat Saber's logo or art ([Kenbu is its own game: it reads the map format for compatibility and copies nothing of Beat Saber](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356M6YXCHKG7X4C8XMJ3K)); the emblem comes from Kenbu's own menu. This is also the picture this graph's root note wears.

<!-- block 01M8902FCYYEXNM4965A0QG0AD -->

## What it talks to

- read by **main.gd**. `main.gd:51` reads `res://assets/icon/icon.png`
