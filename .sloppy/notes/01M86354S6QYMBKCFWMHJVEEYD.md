---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354S6QYMBKCFWMHJVEEYD
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a4
tags:
  - format
  - gameplay
  - maps
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
    label: constrains
    direction: to
title: "Chain links lie on ArcViewer's quadratic Bézier, and a head within 40° of its tail snaps onto the line"
created: 2026-11-24T06:16:10.790Z
updated: 2026-11-25T09:20:07.715Z
appearance:
  preview: 01M86368Q8QJYWV6ZCJDSNVYPY
---

<!-- block 01M86354S770K0DT2V5ZZBP8AE -->

## What it decides

The game's chain reconstruction is not public, so chain links use ArcViewer's: a quadratic Bézier with `P0` the head, `P2` the tail and `P1 = P0 + arrow * |P2 - P0| / 2`; link i sits at `u = i / (sc - 1) * s` (squish 0 reads as 1), beats evenly spaced from head to tail. `arrow` is the chain's own cut direction with no angle offset (a dot chain points down), unless the head note snaps: when the note's bare arrow lies within 40° of the head-tail line, either way, the game turns note and chain onto the line, so the chain is straight. All 898 chains with links in the library snap.

The model holding them is [maps/beatmap.gd](code:maps/beatmap.gd); the rule is in [docs/ARCHITECTURE.md § Format rules the loader follows](code:docs/ARCHITECTURE.md#L101-L106).

<!-- block 01M86354S76VB52C1YKB60HKPJ -->

## Why ArcViewer

"ArcViewer's reconstruction; the game's is not public" (docs/ARCHITECTURE.md § "Format rules the loader follows"). ArcViewer is GPL-3.0, so it is read for behaviour and formulas only ([Where code may come from: MIT may be adapted with a citation, copyleft and closed code only read for behaviour, nothing decompiled](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356N2HJPCX3A0H0DFJ3J7)); the arc curve that follows its code more closely is listed as not covered by Kenbu's licence ([Arcs follow ArcViewer's reconstruction, are guides only and never scored](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WBXF37MYATNGX2NNK4)).
