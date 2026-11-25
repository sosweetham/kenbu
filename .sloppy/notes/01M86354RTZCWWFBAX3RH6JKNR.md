---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354RTZCWWFBAX3RH6JKNR
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a2
tags:
  - beatsaver
  - invariant
  - maps
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DT62EQW0C4SFXMA075F
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DT62EQW0C4SFXMA075F
    label: constrains
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TPBMM9GCXHQ6HFAM0H
    label: constrains
    direction: to
title: "Downloaded maps are untrusted: paths stay inside the song folder and files are sniffed, not trusted by extension"
created: 2026-11-24T06:16:10.778Z
updated: 2026-11-25T09:20:07.669Z
appearance:
  preview: 01M86368P50Q66EXJ60JWGZ87P
---

<!-- block 01M86354RVJWPXCD9KHRFP1B88 -->

## The rule

Every file an info names (audio, cover, difficulty, lightshow, audio data, contributor and characteristic icons) resolves inside the song's own folder; a name that leaves it (`../`) is treated as missing. [maps/media.gd](code:maps/media.gd) loads audio and images by sniffing their content, never by the extension: 5 covers in the library carry the wrong one, and covers are not always square. Image decoding is safe on a worker thread; `ImageTexture.create_from_image` happens on the main thread.

The BeatSaver installer applies the same rule to zips: entries that would leave the folder (`..`, absolute paths) are refused, and a download without an info file is removed and reported as failed ([maps/beatsaver.gd](code:maps/beatsaver.gd)).

<!-- block 01M86354RV363X5PV1MP7465A6 -->

## Why

docs/ARCHITECTURE.md § "Format rules the loader follows" says it outright: "downloaded maps are untrusted". CONTRIBUTING.md § "Content stays out of the repository" makes it a ground rule for all of Kenbu: "Treat downloaded maps and models as untrusted input: paths in them must not leave their folder, and a malformed file must become an error, never a crash." The same rule governs models: [BeatMods client: one request at a time, a catalogue cached for a day and searched locally, conversions staged and killable](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QW0XQX5RGWKBBPCH84).
