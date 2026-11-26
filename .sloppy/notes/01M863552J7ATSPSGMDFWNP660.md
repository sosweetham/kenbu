---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863552J7ATSPSGMDFWNP660
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
address: 1b4a
tags:
  - cutting
  - gameplay
  - invariant
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863553CSTSBSN3F0PCECNF3
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
    label: constrains
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863553CSTSBSN3F0PCECNF3
    label: constrains
    direction: to
title: "The cut direction is the blade tip's own motion, as the game takes it"
created: 2026-11-24T06:16:11.090Z
updated: 2026-11-25T09:20:07.810Z
appearance:
  preview: 01M86368Y7V7YWW2CKWY6QY6FC
---

<!-- block 01M863552M88SQTJ4Q8TQZHCVF -->

## The rule

The direction of a cut, which decides whether it is with or against the arrow, is the motion of the blade's **tip** over the frame ([game/cutter.gd](code:game/cutter.gd), `_aim`), as the game's `Cutter.Cut` passes the blade top's movement. Not the trace the blade leaves across the note.

<!-- block 01M863552N91H9TV1C51F89XFX -->

## Why not the trace

A trace across a flying note also slides along a blade that leans into the swing or points sideways, by up to NJS × tan(lean), which would judge good swings against the arrow and some swings against it as good (docs/ARCHITECTURE.md § "Space"). In a map that carries or spins the player, the tip velocity is measured against the play frame (`carried`), so the speed and direction judged are the hand's own, as Noodle rates swings in the player's space (SaberPlayerMovementFix.cs; [Rotation and the play frame: the lanes turn, Kenbu's world stays put, because a fixed horizon keeps turning comfortable](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WTDR4E9V5GDMWD6QQY)).

<!-- block 01M863552P8MD9TV55PMFHDWR4 -->

## Where the pieces go

A cut's halves take the object's frame and its speed down its path ([game/debris.gd](code:game/debris.gd)). `tests/game_test.gd` checks that a cut's direction is the tip's own motion however the blade leans.
