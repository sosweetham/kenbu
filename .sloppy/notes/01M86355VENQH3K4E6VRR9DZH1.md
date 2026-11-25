---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355VENQH3K4E6VRR9DZH1
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAKTBN34G6N13YVX1TZ
address: 1h1
tags:
  - decision
  - spectator
  - xr
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAKTBN34G6N13YVX1TZ
    label: constrains
    direction: to
title: "The desktop window never draws the headset's view; it has its own camera, modelled on Camera2"
created: 2026-11-24T06:16:11.887Z
updated: 2026-11-25T09:20:08.347Z
appearance:
  preview: 01M86369Y35TCAGREJWF5RWMKF
---

<!-- block 01M86355VF5W6PFS9W2VW521WH -->

## What it decides

With a headset, XR renders in a SubViewport the rig owns and the Mac window never draws the headset's view: the root viewport has `disable_3d` and no listener, and shows [spectator/spectator.gd](code:spectator/spectator.gd)'s one camera (a SubViewport sized to the window's pixels times the render scale, on CanvasLayer -1, process priority 100, running while paused). Views: smoothed first person, Over the shoulder, Behind, Side, Follow; Automatic picks Over the shoulder while playing, first person in VR menus, Behind in desktop menus. Keys 1-5 pick a view, 0 Automatic. The fixed views ride with the play space and swing round with turned lanes ([Rotation and the play frame: the lanes turn, Kenbu's world stays put, because a fixed horizon keeps turning comfortable](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WTDR4E9V5GDMWD6QQY)).

<!-- block 01M86355VFCTGBR08VEDKAKCAD -->

## Its own settings

The window shows the player's avatar (which the headset never draws), steadier cameras and its own settings (`[spectator]`: view, fov, smoothing, keep\_level, avatar, blades, hud, walls, scale, msaa, frame\_rate); the resizable window and fullscreen keys are there "for recording gameplay" (docs/ARCHITECTURE.md § "UI"). Modelled on the Camera2 mod (MIT; THIRD\_PARTY\_NOTICES.md § 3).

In XR the window is redrawn every n-th frame, n the smallest that keeps the screen 1.25 times faster than the redraws (90 Hz on a 60 Hz screen: 2), "so the window's vsync never holds the headset back"; the XR viewport renders every frame.
