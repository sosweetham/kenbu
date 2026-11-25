---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863553CSTSBSN3F0PCECNF3
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
address: 1b4c
tags:
  - cutting
  - decision
  - heck
  - noodle
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C
    label: constrains
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW
    label: constrains
    direction: to
title: "Turned, moved, scaled and fake objects are judged in their own frame, as the mod's colliders are children of the note"
created: 2026-11-24T06:16:11.116Z
updated: 2026-11-25T09:20:07.897Z
appearance:
  preview: 01M86368Z8BVTM7EJ18N4GCS2S
---

<!-- block 01M863553CY03N3T66G8W6D5ES -->

## What it decides

In [game/cutter.gd](code:game/cutter.gd), an object the spawner poses itself (`FRAMED`: lane or world rotation, local rotation or scale, animation, definite position, held path time, track parent) is judged where it is drawn. Over each step of a sweep the blade's ends go through the inverse of the object's pose (between the spawner's last two poses: origin lerped, rotation slerped, scale lerped), and the plain tests run on the object standing still at the origin: its boxes or a bomb's orb turn, move and scale with it, and the blade's thickness scales with it. The cut direction is the tip's motion turned into that frame; the distance from the centre is given in world metres, as the game measures it (NoteCutInfo.cutDistanceToCenter). Objects further than 2.5 m times their largest scale are not tested; every other object keeps the analytic test.

<!-- block 01M863553D9KDJKRBMD2Z4MPZJ -->

## Why

The game's colliders are children of the note's transform (heckdocs: `scale` "will affect the hitboxes"), and NoteBasicCutInfoHelper.GetBasicCutInfo takes the note's transform. Kenbu follows Heck `3bbcaf67` (MIT); the files cite the classes they follow ([docs/ARCHITECTURE.md § Turned, moved and fake objects](code:docs/ARCHITECTURE.md#L492-L546)).

<!-- block 01M863553D2G6M40295PQKW49H -->

## Who is judged

- A fake never scores, sounds, buzzes or misses; an interactable fake is cut for show only (FakeNotePatches.cs).
- Nothing with `interactable` under 1 is touched, and a real note that cannot be is still missed, as the game counts it.
- `disableBadCutDirection/Speed/SaberType`: a cut that fails a check the map switched off is no cut, and the note flies on (GameNoteCutNoodlifier.cs SkipBadCuts).
- `link`: cutting a note cuts every note of its link in flight with the same outcome (NoteLinker.cs).
- A note whose track holds its path time is missed only when that time runs past its beat by the miss window (NoteJumpNoodlifier.cs).

Autoplay plans each pass in its target's frame too: [game/autoplay\_frames.gd](code:game/autoplay_frames.gd), see [Desktop autoplay has two styles: EXACT for the tests, HUMAN for a body that plays the preview](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW). Held by `tests/noodle_cut_test.gd`, which also plays every rotated and Noodle library map by autoplay at 90 Hz to a full combo at maximum score.
