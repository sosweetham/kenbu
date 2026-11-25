---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355W9KD0MH5WMAQ7WVKZG
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAMNT9WTP013BX7NK1B
address: 1i2
tags:
  - decision
  - licensing
  - tests
title: "Tests read third-party maps, models and replays from local folders named by environment variables, and skip without them"
created: 2026-11-24T06:16:11.913Z
updated: 2026-11-24T06:16:48.920Z
appearance:
  preview: 01M8636A0QSNFYNF8NY8JBZYPZ
---

<!-- block 01M86355W9JDJ8NFBV8P02A8EV -->

## What it decides

| Variable | What it enables |

|---|---|

| `SONGS_DIR` | the map tests load every difficulty in a songs folder |

| `MODELSABER_DIR` | the model tests read a local BeatMods mirror (default `~/projs/modelsaber`) |

| `WALLS_DIR` | the wall checks read `.pixie` files |

| `MOTION_DIR` | real takes for the avatar gates |

| `BEATSAVER_LIVE=1`, `BEATMODS_LIVE=1` | also ask the live APIs |

Without them those checks are skipped. "nothing of the mirror is in the repository." [tests/maps\_test.gd](code:tests/maps_test.gd) is the one that loads a whole library.

<!-- block 01M86355WA469QFBHDMHKEDQ8P -->

## Why

CONTRIBUTING.md § "Content stays out of the repository": "Commit no third-party maps, songs, covers, models, bundles, compiled shaders, replays, or images of them. Tests that need such content read local folders named by environment variables and stop or skip without them. Fixtures are synthetic data or recorded API answers that hold metadata only." And: "Do not commit personal paths … tests and tools take local folders from environment variables." See [Content stays out of the repository: no maps, songs, models, replays or pictures of them; downloads stay with the player](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356PDDXRD4E49J43FRDRQ).
