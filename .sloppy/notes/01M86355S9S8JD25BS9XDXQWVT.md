---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355S9S8JD25BS9XDXQWVT
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPSXXHBVSTSRRKHBKM
address: 1g3
tags:
  - beatmods
  - content
  - decision
  - ui
title: "The Models page: Kenbu's own model is always the first card, and a model goes into use as soon as it is installed"
created: 2026-11-24T06:16:11.817Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369VEBCVRJP6QAJHVBNSY
---

<!-- block 01M86355SAJ43RHY531RPG6STP -->

## What it decides

[ui/models\_tab.gd](code:ui/models_tab.gd): a tab per kind, Installed, search, tag filters, sorts, a grid of cards and a details panel with Get, Use, Stop using and Delete (a labelled button of its own row, which asks before it deletes). "Kenbu's own model is the first card on every view (Installed and BeatMods' listing alike), so going back to it is one press away." A model the player gets goes into use as soon as it is installed. Using a model writes `saber_model`, `note_model` or `wall_model` in `ui/settings.gd`. On the Avatars tab in the headset the panel also offers Standing or Mirror for the avatar beside the menu ([The avatar beside the menu: Standing or Mirror, because the player never sees their own body](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635584NPQFJDBXV308YTXG)).

Previews: stills whole (up to 32 MB), GIFs by their first 6 MB ([ui/models\_gif.gd](code:ui/models_gif.gd) decodes them; a frame the range cut is left out), cached as WebP. The menu's crossed-blades emblem is drawn in [ui/models\_preview.gd](code:ui/models_preview.gd) and `ui/menu.gd` ([Kenbu's icon: crossed ember and tide blades, the menu's own emblem, drawn for this project](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356D2HVDQH890WW3PXCSE)).

<!-- block 01M86355SAMCHNXSGHCHP70YT8 -->

## Captures

`tools/models_shot.gd` and the other model shots render the page beside BeatMods previews; "Their output shows third-party work and stays outside the repository."
