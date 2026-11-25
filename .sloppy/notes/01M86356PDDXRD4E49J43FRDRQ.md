---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356PDDXRD4E49J43FRDRQ
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86356CF62H3RF19K2HBNDW6
address: 1l4
tags:
  - content
  - invariant
  - licensing
  - tests
title: "Content stays out of the repository: no maps, songs, models, replays or pictures of them; downloads stay with the player"
created: 2026-11-24T06:16:12.749Z
updated: 2026-11-24T06:16:49.191Z
appearance:
  preview: 01M8636A9728QZ0P6T4NQDPAQR
---

<!-- block 01M86356PD50E4P77PYCB5P30Q -->

## The rule

README § "Content policy": "Kenbu ships no one else's content. No maps, songs, covers, models or replays come with it, and none are in this repository." "You download, Kenbu reads": maps from BeatSaver and models from BeatMods stay on the player's machine and are never redistributed; conversions stay local; Kenbu talks only to BeatSaver and BeatMods and sends no telemetry.

[CONTRIBUTING.md](code:CONTRIBUTING.md) § "Content stays out of the repository": commit no third-party maps, songs, covers, models, bundles, compiled shaders, replays, or images of them; capture output that shows third-party work stays outside the repository, and pictures for the README show Kenbu's own content only; treat downloads as untrusted input.

<!-- block 01M86356PET44G2K2HN0NF1JDM -->

## Where it shows

Tests read such content from local folders ([Tests read third-party maps, models and replays from local folders named by environment variables, and skip without them](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355W9KD0MH5WMAQ7WVKZG)); replays are "local only, never committed" ([Recorded motion and BeatLeader replays drive the avatar headlessly; replays stay local and are never committed](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355952GMC0HZF086GG2FK)); captures stay out ([Capture tools run with their own settings file, never the player's, and what shows third-party work stays out of the repository](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863568KNP7Y33H6VPTX7SNG)); conversion happens on the player's machine ([Kenbu reads BeatMods' Unity bundles itself and converts them on the player's machine; it never redistributes them](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX)); downloaded paths never leave their folder ([Downloaded maps are untrusted: paths stay inside the song folder and files are sniffed, not trusted by extension](sloppy:did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354RTZCWWFBAX3RH6JKNR)).

The headset screenshots in these notes show BeatMods avatars, which is third-party work; they are kept out of git by `.sloppy/.gitignore` for that reason and live only in the local copy of the notes.
