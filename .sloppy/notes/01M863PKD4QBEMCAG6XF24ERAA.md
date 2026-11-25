---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKD4QBEMCAG6XF24ERAA
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG
address: 1f5a
tags:
  - avatar
  - content
  - decision
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG
    label: constrains
    direction: to
title: "A BeatMods avatar's VRIK settings are taken only where their meaning is one of Kenbu's body rules; the rest are left out, each with why"
created: 2026-11-24T06:25:42.820Z
updated: 2026-11-25T09:20:08.703Z
appearance:
  preview: 01M863PWYY855F2Y8NNWJ8BTEB
---

<!-- block 01M863PKD4QVRY3KME115TWAS3 -->

## What it decides

[content/avatars/ik.gd](code:content/avatars/ik.gd) reads the IK settings an avatar carries for Kenbu's solver (`avatar/settings.gd`, which keeps VRIK's meanings). CustomAvatars gives Final IK's VRIK the values of the avatar's embedded VRIK, then those of its IKManagerAdvanced (the old plugin's copy) and its VRIKManager (the new plugin's mirror of every VRIK field, BeatSaberCustomAvatars@2ae7621b `Scripts/VRIKManager.cs`), so the last of those an avatar has wins; `solvers` reads them in that order.

Taken (`NUMBERS`, plus the hand axes): spine body position and rotation stiffness, neck stiffness, rotate chest by hands, chest clamp weight, move body back when crouching, max root angle; arm shoulder rotation weight and swivel offset; leg bend-to-target weight; locomotion foot distance, step threshold, angle threshold, max velocity, velocity factor and step height; `wristToPalmAxis` and `palmToThumbAxis` as the hand's axes for a hand without finger bones.

<!-- block 01M863PKD51FHBMW9H20ESWVW4 -->

## Why the rest are left out

`UNUSED` gives each its reason, from the file\:

- `minHeadHeight`: "nearly every avatar keeps VRIK's 0.8 m, which would hold the head above a duck; Kenbu's body goes down with its player".
- Head, pelvis, chest and bend-goal targets and weights: "Kenbu follows exactly a headset and two grips" (no pelvis or foot trackers; the elbow follows Kenbu's costs).
- Stretch curves and length multipliers: "bones never change length" ([The avatar's bones are rigid and each hand holds its grip of the same frame exactly](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA)).
- Shoulder rotation mode and twist weight: Kenbu's clavicle rules; root speed, step speed, heel height, centre-of-mass multiplier, offset, plantFeet and the footstep events: Kenbu's own step rules ([A grip beyond reach moves the body as a person's moves: clavicle, chest, lean, step, bend, then shift](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355M1SSK6TZ5W54QSJXTX)).

<!-- block 01M863PKD6WKXHPN19VFTXSEG3 -->

## Held by

`tests/avatars_test.gd` checks that VRIK settings an avatar sets off VRIK's defaults reach the solver and that `minHeadHeight` does not, and prints what was taken and what was left out.
