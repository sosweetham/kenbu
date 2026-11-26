---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK
address: 1e4
tags:
  - architecture
  - avatar
  - spectator
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356REN560GX4H7HB60QDQ
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356REN560GX4H7HB60QDQ
    label: reads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG
    label: calls
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
    label: feeds the planned head
    direction: from
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA
    label: feeds poses
    direction: to
title: "Who drives the avatar: unsmoothed headset and grip poses in VR, autoplay's planned body on the desktop"
created: 2026-11-24T06:16:11.278Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369H8AVA7TVSJGV0WPWD2
---

<!-- block 01M863558E4CD54G68NJ6W25FK -->

## What it decides

[avatar/avatar.gd](code:avatar/avatar.gd) is a humanoid (Kenbu's default CC0 body in `assets/avatar/`, read with GLTFDocument at run time) with its body on the avatar layer and its head on third-person-only. The node itself is the avatar's floor: `main.gd` puts it on the rig's play space every frame, so the feet stay planted while a map carries the player.

`main.gd` drives it at process priority 50: after the game (0) has placed the blades, before the spectator (100), every frame, with poses that are never smoothed. In the headset the head is the headset and the grips are the controllers' grip poses, the same the blades are drawn from. In the desktop preview the grips are the ones autoplay's blades imply and the head is that of the body autoplay planned them for (`Autoplay.body_head`), which also becomes the desktop rig's head, so the first-person view, the listener and the avatar share it. The avatar is hidden until the headset is tracked.

<!-- block 01M863558FH3DDF9M5DBVP0K3N -->

## Never smoothed

The poses are never smoothed (docs/ARCHITECTURE.md § "Avatar"), and the spectator smooths its cameras but "The blades and the avatar are never smoothed" ([Camera smoothing is a critically damped spring solved exactly, so it does not depend on the frame rate](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565DJX169A51KHP31Q0E)), so the hands stay on the blades the window shows ([The avatar's bones are rigid and each hand holds its grip of the same frame exactly](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA)). The avatar is drawn for the desktop window, not in the headset: the headset's camera never draws the player's avatar ([Visual layers are one bit each, and the headset's camera never draws the player's own avatar](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863565X05KZ7023C2MR1ZHQ)).

<!-- block 01M8902FCRRG8QJ95ZM4W1B071 -->

## What it talks to

- reads **assets/avatar** — Quaternius' CC0 body, modified. `avatar/avatar.gd:28` reads `res://assets/avatar/kenbu_avatar.glb`
- feeds poses to [avatar/solver.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA) — the head and both grips each frame. `avatar/avatar.gd:585` `body_solver.set_targets(...)`
- calls **content/avatars** — puts an installed BeatMods avatar on Kenbu's body. `avatar/avatar.gd:210` `Wear.put_on(self, loaded, dir)`
- fed the planned head by [game/autoplay.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW) — on the desktop, the body autoplay planned. `avatar/avatar.gd:574` `head = Autoplay.body_head`
- fed poses by **avatar\:motion**. `avatar/playback.gd:282` `avatar.drive(...)`; `avatar/playback.gd:441` `avatar.drive(...)`
- loaded and fed poses by **main.gd**. `main.gd:173` `_make_part(AVATAR, "Avatar")`; `main.gd:870` `avatar.call(&"drive", head, left, right, delta)`
