---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TPBMM9GCXHQ6HFAM0H
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P
address: 1a12
tags:
  - beatsaver
  - licensing
  - maps
  - protocol
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DQVHTZN18Z2TDEMTZFV
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354R6T4H8EE2Y70NBM7M5
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DQVHTZN18Z2TDEMTZFV
    label: writes
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354R6T4H8EE2Y70NBM7M5
    label: constrains
    direction: to
title: "BeatSaver client: no account, throttled requests, a generic User-Agent, and installs named like the library"
created: 2026-11-24T06:16:10.838Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86368VME30QBKFCA2THPMJM
---

<!-- block 01M86354TQRVCMCYC0Q37FFX8T -->

## What it decides

[maps/beatsaver.gd](code:maps/beatsaver.gd) talks to BeatSaver's public API (https://api.beatsaver.com/docs; read it before changing the client): `/search/text/{page}`, `/maps/id/{id}` and the CDN URLs in their answers. No login. Requests are throttled to at most 2 at once and at least 250 ms apart, and carry a generic `User-Agent: Kenbu/0.1`.

Downloads unzip into the songs folder as `<id> (<song name> - <mapper>)`, the naming the library already uses, and the new song joins the library without a restart. The install writes `metadata.json` with `addedDate` (local time), as the library's download tool does, so "date added" sorting places new maps; a song without one takes its info file's modification time ([maps/loader.gd](code:maps/loader.gd)).

<!-- block 01M86354TQK3EF65PC0MG9VP66 -->

## Why

BeatSaver documents no rate limit; the throttle is Kenbu being a light user of a community service (README § "Content policy": "Requests are spaced out, carry a generic `User-Agent: Kenbu/0.1`, and need no account. Kenbu sends no telemetry."). Maps are never redistributed, per BeatSaver's terms ([docs/ARCHITECTURE.md § BeatSaver browser](code:docs/ARCHITECTURE.md#L1252-L1254)). Zip safety is [Downloaded maps are untrusted: paths stay inside the song folder and files are sniffed, not trusted by extension](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354RTZCWWFBAX3RH6JKNR).

<!-- block 01M86354TQCNENXXN3XASDBEHG -->

## Held by

`tests/beatsaver_test.gd` runs the client and tab offline against recorded answers; `BEATSAVER_LIVE=1` also asks the live API (search and one map, no download). See [The BeatSaver and BeatMods tests run offline against recorded answers; live calls are opt-in](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635683S5ADK320CSK7HRDX).

<!-- block 01M8902FCXVN7YF7T5PM8P8DAJ -->

## What it talks to

- writes **The songs folder** — Custom-level folders the library lists, the loader reads and BeatSaver installs into. `maps/beatsaver.gd:276` `if _songs_dir.is_empty() or DirAccess.make_dir_recursive_absolute(_songs_dir) != OK:`; `maps/beatsaver.gd:567` `if message.is_empty() and DirAccess.rename_absolute(part, target) != OK:`
- loaded by **main.gd**. `main.gd:828` `_make_part(BEATSAVER_CLIENT, "BeatSaver")`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:1227` § BeatSaver browser (`maps/beatsaver.gd`, `ui/`)
- called by [ui/beatsaver\_tab.gd](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355TZ4CS94M9RB6GHMY89). `ui/beatsaver_tab.gd:461` `_client.set_songs_dir(songs_dir)`
