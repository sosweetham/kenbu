---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355AGDDJQ6V7NWJP4YFVR
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E
address: 1f3
tags:
  - content
  - gameplay
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355P36936EWGPB1E23VQ4
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355A6ZRJEBR1J7SA89PKH
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355P36936EWGPB1E23VQ4
    label: uses
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355A6ZRJEBR1J7SA89PKH
    label: uses
    direction: both
title: "Custom notes and walls follow CustomNotes and CustomWalls; hit volumes, timing, scoring and debris stay Kenbu's"
created: 2026-11-24T06:16:11.344Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369PZVA3M673HN8V9B8Y9
---

<!-- block 01M86355AGREB6MAGKD2CZD69G -->

## What it decides

- [content/notes/note\_set.gd](code:content/notes/note_set.gd): a `.bloq` as CustomNotes 2.6.9 shows it: one prefab child per variant (arrow, dot, chain head, link, bomb) with the mod's fallbacks, at 0.4 × the note size, `<game material>_replace` swapped for Kenbu's note body, mark and bomb shell.
- [content/walls/wall\_set.gd](code:content/walls/wall_set.gd): a `.pixie` as CustomWalls 1.6.4 uses it, inside Kenbu's frame or as an overlay.
- `game/spawner.gd` sizes one pool per variant to the map's peak in flight, so a play allocates nothing. Headset-only notes go on HEADSET\_ONLY with Kenbu's on SPECTATOR\_ONLY. "Hit volumes, timing and scoring read none of this."
- Debris stays Kenbu's: CustomNotes has no debris of its own, so a cut custom note leaves the game's halves in the note colour.
- A wall's material is mapped by the core's own UVs; a material that does not tile by scale stretches with a long wall, as MysticalSnowWalls' noise does, because the mod changes no UVs either.

<!-- block 01M86355AHGCXSMFCFKMWZ2N0Z -->

## Held by

`tests/notes_test.gd`, including a play that scores the same with and without custom notes and walls. One note set and one wall stay loaded for retries; nothing static keeps a GPU resource past the RenderingServer.

<!-- block 01M8902FCV4QYQKFYBE2JPEK56 -->

## What it talks to

- uses **content/loader.gd** — Runs kenbu-import/kenbu-shader on BeatMods bundles and loads the converted model in Unity's space. `content/notes/note_set.gd:31` preloads `res://content/loader.gd`; `content/notes/note_set.gd:33` preloads `res://content/model.gd`
- uses **content/materials.gd** — Kenbu materials rebuilt from the sidecar: hand ports, SDK families, translated programs, marked guesses. `content/notes/note_set.gd:32` preloads `res://content/materials.gd`; `content/notes/note_set.gd:38` preloads `res://content/shaders.gd`
- uses **content/sabers** — Custom sabers as CustomSabersLite 1.0.3 shows them: asset, events, trail, shader ports. `content/notes/note_set.gd:37` preloads `res://content/sabers/shader_ports.gd`; `content/walls/wall_set.gd:28` preloads `res://content/sabers/shader_ports.gd`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:1374` § Notes and walls (`content/notes/`, `content/walls/`)
- used by **content/sabers**. `content/sabers/shader_ports.gd:19` preloads `res://content/notes/shader_ports.gd`
- used by **game/looks.gd**. `game/looks.gd:11` preloads `res://content/notes/note_set.gd`; `game/looks.gd:12` preloads `res://content/walls/wall_set.gd`
- used by **game/spawner.gd**. `game/spawner.gd:28` preloads `res://content/notes/note_set.gd`; `game/object_view.gd:12` preloads `res://content/notes/note_set.gd`
