---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAPA3CFAJ4GH3S3FFKG
address: 1d5
tags:
  - openloop
  - protocol
  - xr
title: "OpenLoop: Kenbu's headset path on a Mac, run in release, and the latency file it shares"
created: 2026-11-24T06:16:11.224Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369CZK3NSM7C53EF3ZZ0F
---

<!-- block 01M863556SA66NX135AF7N0Y46 -->

## What it decides

On a Mac Kenbu reaches a Meta Quest 3 through OpenLoop, a macOS OpenXR runtime developed alongside it (`~/projs/openloop/openloop`). [scripts/run-vr.sh](code:scripts/run-vr.sh) runs OpenLoop's `scripts/run.sh --release godot --path <kenbu>`: "Optimized runtime and openloopd: a rhythm game needs every frame on time." It builds the runtime with optimisations, makes sure OpenLoop's service is running, and points OpenXR at it. Sound plays in the headset once OpenLoop's audio capture is set up; until then it plays on the Mac (README § "VR on a Mac, with OpenLoop").

<!-- block 01M863556S5TXWQGCSHY2QB27E -->

## The latency file

OpenLoop learns its display latency from the headset and keeps how far its poses can lag the picture, `pose_lag_ms`, in a latency file it rewrites every second. Kenbu reads it only if `XRRuntimeName` begins with "OpenLoop", the file is a version 1 `openloop-latency` file, and it was written in the last 5 s ([xr/stream\_latency.gd](code:xr/stream_latency.gd)); otherwise it falls back to the 56 ms measured on a Quest 3 over USB at 90 Hz. That number becomes Automatic swing grace ([Swing grace: over a streamed headset, a swing timed to what the player saw still cuts](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07)). The file's path is OpenLoop's own (`openloop_control::latency_path`), moved by `OPENLOOP_LATENCY`.

<!-- block 01M863556SK9KHM3DM5ARJNGVA -->

## Known gaps

OpenLoop's pose extrapolation overshoot shows in the window as in the headset, since the blades are never smoothed ([Spectator known issues: the shoulder view hides part of the HUD, and stream overshoot shows in the window](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863566EC222RBBAQBSPVK6E)). Every XR check of the avatar so far used OpenLoop's fake headset, whose controllers stand still ([Avatar known issues, deferred: real play misses hard gates, wrists past range, and no check on a real player yet](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559E2MTH00G9D5EF7KPC)). Steam Frame and Apple Vision Pro through OpenLoop's planned clients are not started ([Platforms: tested on one Mac and one Quest 3; Windows, Linux, other runtimes and Android are open](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356EE3TVP7GXEEH7K4VQ3)).

<!-- block 01M8902FCY100R980JCK5YR58V -->

## What it talks to

- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:463` § Swing grace (`game/cutter.gd` `grace`, `xr/stream_latency.gd`)
- run by [scripts/run](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAJW2NHM2C96ZJNDZM2). `scripts/run-vr.sh:10` `exec "$openloop/scripts/run.sh" --release godot --path "$root" "$@"`
- read by **xr/rig.gd**. `xr/rig.gd:112` `StreamLatency.lag(runtime, StreamLatency.read(), ...)`
