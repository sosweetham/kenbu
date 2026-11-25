---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863562DRWCR67CMYMRP5JXT
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355HSQ8NQZKRKGMRXTK8X
address: 1c2a
tags:
  - chroma
  - decision
  - lighting
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355HSQ8NQZKRKGMRXTK8X
    label: constrains
    direction: to
title: "Worlds a map builds are drawn wherever it puts them: the geo shaders write their own depth"
created: 2026-11-24T06:16:12.109Z
updated: 2026-11-25T09:20:08.370Z
appearance:
  preview: 01M863698B6SDKBJVPJSH4F8B2
---

<!-- block 01M863562F5A9S1K1V4ZF9YBH3 -->

## What it decides

The geo shaders ([game/chroma/far.gdshaderinc](code:game/chroma/far.gdshaderinc)) keep every vertex in the clip volume and write each fragment's depth themselves, the engine's up to four fifths of the far plane and falling off as 1/distance beyond, so a wall 900 m away is neither clipped nor mis-sorted. Nothing whose nearest part may lie past 5000 m is drawn: maps park what they hide there, and a wall ten kilometres wide centred five away still ends beside the player, as 38591's shutters do. A placed moon is drawn however far (`moon.gdshader` `far`; 38591 raises one 400 m across at 890 m behind its skyline). A flat axis (scale 0) is drawn paper-thin; on a light it keeps a visible width, as a light with no size still glows in the game.

<!-- block 01M863562HMYNFVQKX6N96RQ4F -->

## Why

docs/ARCHITECTURE.md § "Chroma environments" gives the reason in the rule itself: "Worlds built this way are drawn where the map puts them, however far", "so a wall 900 m away is neither clipped nor mis-sorted"; and maps "park what they hide" past 5000 m.
