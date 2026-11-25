---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635584NPQFJDBXV308YTXG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAD7C9S5CY7BRMXXXEK
address: 1e3
tags:
  - avatar
  - decision
  - ui
  - xr
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG
    label: constrains
    direction: to
title: "The avatar beside the menu: Standing or Mirror, because the player never sees their own body"
created: 2026-11-24T06:16:11.268Z
updated: 2026-11-25T09:20:08.096Z
appearance:
  preview: 01M86369GPHH8WRJJDFGJSERG5
  preview_more:
    - 01M86369GPV4BQKHXTWWX9N4P3
  preview_every: 1
---

<!-- block 01M8635585YRM1BTGHJ5JKSH4K -->

## What it decides

"the player never sees their own body", so while the menu shows the Avatars tab or the settings page, a second `avatar.gd` stands on a disc to the right of the menu panel ([avatar/showroom.gd](code:avatar/showroom.gd#place_beside)), headset only (`KENBU_SHOWROOM=1` shows it without one), wearing the avatar that page picks. Its parts go on `Layers.PREVIEW`, which every camera draws, less what Unity kept for the wearer's own eyes.

- **Standing** (`ui/settings.gd` `avatar_preview`): it faces the player, hands at rest, turning once in 24 s.
- **Mirror**: it is driven by the player's head and grips reflected in the plane halfway between where the player stood when the panels were placed and its spot (`reflect_in`: the axes reflected, then left and right swapped so frames stay right-handed), the left grip driving its right hand.

It is sized as the player wears it (eye height times that avatar's height setting, at once when it changes), hidden and not processed on every other page, and kept loaded to show again at once. Choosing to wear it is still Use or the settings' picker.

<!-- block 01M8635585517E558G018PYNYD -->

## Picture

The Models page in a Quest 3 through OpenLoop, the Avatars tab's details panel showing "In the headset: Standing / Mirror", with the mirrored avatar beside the panel\:

![The Models page in a Quest 3 through OpenLoop: the Avatars tab, In the headset Standing or Mirror, and the mirrored avatar beside the panel](media/01M86369GPV4BQKHXTWWX9N4P3.jpg)

`tools/showroom_shot.gd` pictures both ways. The screenshot shows a BeatMods avatar, which is third-party work (see the README's content policy).
