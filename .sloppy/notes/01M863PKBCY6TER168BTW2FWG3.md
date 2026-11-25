---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKBCY6TER168BTW2FWG3
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q
address: 1g1a
tags:
  - invariant
  - ui
  - xr
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAAB3JDFZZ7N6EQ0Z5Z
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356S0CS46XB1D3HN8QPQD
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAAB3JDFZZ7N6EQ0Z5Z
    label: reads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356S0CS46XB1D3HN8QPQD
    label: reads
    direction: to
title: "No menu text under 22 px and no target under 56 px, because in the headset the canvas is a panel at arm's length"
created: 2026-11-24T06:25:42.764Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M863PWXK48BQK0ZA4MDZJT3Q
---

<!-- block 01M863PKBEMY030NYB2CZ1B66F -->

## The rule

[ui/style.gd](code:ui/style.gd) holds Kenbu's menu look for every screen in `ui/`, sized for the 1600×1000 design canvas ([The menu: one 1600×1000 canvas used directly on the desktop and inside a panel in the headset](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q)). It sets two floors: `CAPTION`, 22 px, the smallest type, and `MIN_TARGET`, 56 px, the least height of anything the player presses ([MIN\_TARGET](code:ui/style.gd#MIN_TARGET)).

<!-- block 01M863PKBF7E536FS2TC9SZ8VB -->

## Why

The file's header: "Sizes are for the 1600x1000 design canvas; in the headset that canvas is a panel at arm's length, so no text is under 22 px and no target is under 56 px tall." The panel and the pointer that presses it: [Panels stand at one fixed spot of the play space and pointers cast their own ray](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555YXXEQKHKK7TZQ71VM).

<!-- block 01M863PKBGCD3NC5WHAF2BYFDQ -->

## Held by

`tests/ui_test.gd` `_check_sizes`: every visible button on the screens it builds is at least `Style.MIN_TARGET` tall, and every label, button and text field uses at least `Style.CAPTION`.

<!-- block 01M8902FCTKSM5YK9MXX6587N6 -->

## What it talks to

- reads **addons/lucide** — The Lucide icon set, data only. `ui/icons.gd:9` reads `res://addons/lucide/icons/`
- reads **assets/ui** — The menu font, under the SIL OFL. `ui/style.gd:53` reads `res://assets/ui/fonts/Outfit.ttf`
- used by **avatar/avatar.gd**. `avatar/showroom.gd:17` preloads `res://ui/style.gd`
- used by **spectator**. `spectator/spectator.gd:13` preloads `res://ui/style.gd`
- used by **ui/beatsaver\_tab.gd**. `ui/beatsaver_tab.gd:15` preloads `res://ui/style.gd`; `ui/beatsaver_tab.gd:16` preloads `res://ui/icons.gd`
- used by **ui/calibration.gd**. `ui/calibration.gd:20` preloads `res://ui/style.gd`; `ui/calibration.gd:21` preloads `res://ui/icons.gd`
- used by [ui/menu.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q). `ui/menu.gd:30` preloads `res://ui/style.gd`; `ui/menu.gd:31` preloads `res://ui/icons.gd`
- used by **ui/models\_tab.gd**. `ui/models_tab.gd:24` preloads `res://ui/style.gd`; `ui/models_tab.gd:25` preloads `res://ui/icons.gd`
- used by **ui/music.gd**. `ui/credits.gd:5` preloads `res://ui/style.gd`; `ui/credits.gd:6` preloads `res://ui/icons.gd`
- used by [xr/panel.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555YXXEQKHKK7TZQ71VM). `xr/notice.gd:7` preloads `res://ui/style.gd`
