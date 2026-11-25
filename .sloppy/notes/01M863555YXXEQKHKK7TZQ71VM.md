---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555YXXEQKHKK7TZQ71VM
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG
address: 1d3
tags:
  - decision
  - ui
  - xr
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKBCY6TER168BTW2FWG3
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ
    label: uses
    direction: to
title: Panels stand at one fixed spot of the play space and pointers cast their own ray
created: 2026-11-24T06:16:11.198Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369C1K862N9BJM63TCDNW
---

<!-- block 01M863555YKEQK6152VNW7BK3E -->

## What it decides

[xr/panel.gd](code:xr/panel.gd) shows a Control in a SubViewport on a quad. In VR a laser from either aim pose drives it with `push_input` (trigger clicks, thumbstick scrolls); on the desktop the Control is shown on a CanvasLayer and the mouse works natively.

Panels stand at one fixed spot (`main.gd` `_panel_place`): ahead of the play space's centre along -Z, the way notes arrive, at the eye height first seen, "so every screen appears in the same place". Only a recenter moves them. In a song the spot is taken in the game's lane frame, so the pause panel appears ahead of a player the map has carried or turned.

<!-- block 01M863555Z2MKXD751Z350086X -->

## Why their own ray

Physics picking is off in stereo, so pointers cast their own ray; `push_input` is main-thread only ([Godot 4.7.2 engine facts Kenbu's XR relies on, verified](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556EJ8JJV2GQZ1R4Y5DQ)). UI screens are sized for a 1600×1000 canvas and used directly on the desktop and inside a panel in VR ([The menu: one 1600×1000 canvas used directly on the desktop and inside a panel in the headset](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q)).

<!-- block 01M8902FCZKK1AARN0HNA0R31B -->

## What it talks to

- uses **game/layers.gd** — Kenbu's render layers and each camera's cull mask, one bit per kind of visual. `xr/panel.gd:9` preloads `res://game/layers.gd`
- uses [ui/style.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKBCY6TER168BTW2FWG3) — The menu look shared by every screen (palette, type scale, font, minimum sizes) and Lucide icons. `xr/notice.gd:7` preloads `res://ui/style.gd`
- uses **xr/rig.gd** — The player's head and hands; the headset renders in its own SubViewport. `xr/panel.gd:8` preloads `res://xr/rig.gd`
- used by **main.gd**. `main.gd:32` preloads `res://xr/panel.gd`; `main.gd:33` preloads `res://xr/notice.gd`
