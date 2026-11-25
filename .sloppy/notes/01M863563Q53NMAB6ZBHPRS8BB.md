---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863563Q53NMAB6ZBHPRS8BB
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JCC145797T56T47D3S
address: 1c3b
tags:
  - chroma
  - gameplay
  - heck
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355HSQ8NQZKRKGMRXTK8X
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355HSQ8NQZKRKGMRXTK8X
    label: constrains
    direction: to
title: "Object colours: Chroma colours and Heck colour paths on notes, walls, arcs and the blade that cuts them"
created: 2026-11-24T06:16:12.151Z
updated: 2026-11-25T09:20:08.414Z
appearance:
  preview: 01M863699WR0N4BJRTHJ92BGVN
---

<!-- block 01M863563QFMZXG4MBDNZ5AQ37 -->

## What it decides

Notes, links (their chain's), bombs, walls and arcs take their Chroma `color` through `set_tint` and instance uniforms. Each frame an object on Heck tracks or with a colour path of its own takes [game/chroma\_tint.gd](code:game/chroma_tint.gd)'s colour (AnimateTrack and AssignPathAnimation on `color`, combined as AnimationHelper.GetColorOffset), at its path time mapped onto Kenbu's flight. Cut halves, sparks and a bomb's burst take the object's colour; `disableDebris` leaves the halves out. A blade takes the colour of each note of its own colour it cuts, as NoteColorizerManager.ColorizeSaber does. A map without Chroma gets no tint and looks as it did before Chroma was read.
