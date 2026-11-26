---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QW0XQX5RGWKBBPCH84
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAEXG90AV9D701TQ75E
address: 1f6
tags:
  - beatmods
  - content
  - protocol
links:
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
  - did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG
edges:
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX
    label: calls
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355N2M5YT8ZZ04NF7J8DV
    label: reads
    direction: to
  - to: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG
    label: selects avatars through
    direction: to
title: "BeatMods client: one request at a time, a catalogue cached for a day and searched locally, conversions staged and killable"
created: 2026-11-24T06:16:11.772Z
updated: 2026-11-25T09:26:55.801Z
appearance:
  preview: 01M86369SSXAR19VRZ9EEMBMWY
---

<!-- block 01M86355QWGMRN88DWHGF6WCTB -->

## What it decides

[content/beatmods.gd](code:content/beatmods.gd) asks only `GET /api/v3/assets?type=&page=&limit=100` and the file URLs in its answers, on beatmods.com only, one request at a time with pauses, as `Kenbu/0.1`. "The API has no search or sort", so a kind's whole listing is kept for a day in `user://beatmods/` and searched, sorted and filtered locally. A type is read page after page until the pages hold the answer's `total`; a page with no new id (a server ignoring `page`) and 80 pages end it. The whole catalogue is 34 requests.

Downloads are checked against the listing's MD5 and converted by `Loader.install`. A `.whacker` whose `altFormat` is a listed `.saber` is that saber's card; NSFW models are hidden by default and the count says so.

<!-- block 01M86355QXTGFCH2TRGYT40XGV -->

## Conversions

Conversions run the importer and translator as child processes that `Loader.stop_conversions()` kills; the client calls it when it leaves the tree, again and again until each task has ended, "so a quit mid-conversion ends at once". Each conversion stages in its own hidden `.incoming-<md5>` folder and moves in only when whole; staging folders an hour old are removed at start ([docs/ARCHITECTURE.md § BeatMods browser](code:docs/ARCHITECTURE.md#L1398-L1441)).

<!-- block 01M86355QX26WCJ7THSHAAH71C -->

## Dates

A model moved from ModelSaber has its old id, which is its upload time to the second; its `createdAt` is that time read with a 12-hour clock, up to 12 hours off, so the id wins. Only a placeholder old date (three avatars, 2001) falls back to the move ("On BeatMods since 24 Oct 2026").

<!-- block 01M86355QYE5BAS3W0YDAZNYRD -->

## Held by

`tests/beatmods_test.gd` runs offline against recorded answers served by a local server ([The BeatSaver and BeatMods tests run offline against recorded answers; live calls are opt-in](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635683S5ADK320CSK7HRDX)); `BEATMODS_LIVE=1` also lists every kind on beatmods.com and installs three models of each file type.

<!-- block 01M8902FCVJHM9KCRCCN2NKKTE -->

## What it talks to

- reads **the converted content folder, user://content** — A converted model: model.gltf, textures, sidecar.json, shaders.json. `content/beatmods.gd:891` `"md5": md5, "dir": dir, "installed_at": int(FileAccess.get_modified_time(dir.path_join("sidecar.json"))),`
- calls **content/loader.gd** — checks the importer and stops conversions. `content/beatmods.gd:202` `Loader.remove_stale_staging()`; `content/beatmods.gd:220` `Loader.stop_conversions()`; `content/beatmods.gd:359` `Loader.importer_version()`
- documented in **docs/ARCHITECTURE.md**. `docs/ARCHITECTURE.md:1398` § BeatMods browser (`content/beatmods.gd`, `ui/models_*.gd`)
- selects avatars through **content/avatars** — makes an installed avatar the one the player wears. `content/beatmods.gd:500` `kind == Avatars.KIND`; `content/beatmods.gd:501` `Avatars.use(_settings, md5)`
