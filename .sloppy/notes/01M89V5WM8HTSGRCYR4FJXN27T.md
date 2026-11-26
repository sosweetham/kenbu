---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WM8HTSGRCYR4FJXN27T
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JA6BKE47ZATQG2J9H7Z
address: 1o
tags:
  - architecture
  - overview
title: "System map: Kenbu's folders and what flows between them"
created: 2026-11-25T17:13:44.328Z
updated: 2026-11-26T03:40:49.356Z
---

<!-- block 01M89V5WMA90V10JQFQVAXXD6K -->

## Around the scene flow: input, menu, maps

Each box is a folder; the addresses under it are the notes about it. main.gd is the hub: everything that happens outside a song goes through it.

```canvas
{
  "id": "01M89V5WF8G1ARGKH9CDDMRNCJ",
  "title": "System map: around the scene flow",
  "nodes": [
    {"id":"nxj6shgktnw","type":"text","x":288,"y":0,"width":200,"height":80,"text":"OpenXR runtime: OpenLoop on the Mac","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863556RQHNXKYYNFA57QGJ2","seen":"f9eb5f5adc5bcc61"}],"stroke":"dashed"},
    {"id":"n0c4ach64vr","type":"text","x":288,"y":120,"width":200,"height":80,"text":"xr/: the rig and the pointers","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555YXXEQKHKK7TZQ71VM","seen":"7cfd8155d683f03e"}]},
    {"id":"n6y9ty7ce4v","type":"text","x":0,"y":240,"width":200,"height":80,"text":"ui/: menu, settings, best scores","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q","seen":"240d68bc0c5e4e64"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RSRAADWFYSJZV2V9CG","seen":"095a69fc9c9c5740"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKCDHQ7Y9F11YY7AHTVB","seen":"466e22a0d1327b36"}]},
    {"id":"nq8m4x688md","type":"text","x":288,"y":240,"width":200,"height":80,"text":"main.gd: the scene flow","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}],"weight":"heavy"},
    {"id":"nft2v1xvt7r","type":"text","x":576,"y":248,"width":200,"height":64,"text":"game/: one play","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"nnttydb0dt0","type":"text","x":288,"y":360,"width":200,"height":104,"text":"maps/: songs folder, loader, media, BeatSaver","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P","seen":"ac6870d357271b2e"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DQVHTZN18Z2TDEMTZFV","seen":"5d30f3d5058d4856"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DT62EQW0C4SFXMA075F","seen":"1d2f542fa76e5e04"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TPBMM9GCXHQ6HFAM0H","seen":"d5194aaadf1759ee"}]}
  ],
  "edges": [
    {"id":"n0cr94pymvj","fromNode":"nq8m4x688md","fromSide":"right","fromEnd":"arrow","toNode":"nft2v1xvt7r","toSide":"left","toEnd":"arrow","label":"start"},
    {"id":"n0ehxcatz00","fromNode":"nnttydb0dt0","fromSide":"left","toNode":"n6y9ty7ce4v","toSide":"bottom","toEnd":"arrow","label":"downloads"},
    {"id":"nb57wv357fr","fromNode":"n0c4ach64vr","fromSide":"left","toNode":"n6y9ty7ce4v","toSide":"top","toEnd":"arrow","label":"laser input"},
    {"id":"ndsywj943r8","fromNode":"nxj6shgktnw","fromSide":"bottom","fromEnd":"arrow","toNode":"n0c4ach64vr","toSide":"top","toEnd":"arrow","label":"poses ⇄ eyes"},
    {"id":"njeaynhvryr","fromNode":"n0c4ach64vr","fromSide":"bottom","toNode":"nq8m4x688md","toSide":"top","toEnd":"arrow","label":"menu, focus"},
    {"id":"nxgmdy3k79r","fromNode":"nq8m4x688md","fromSide":"bottom","toNode":"nnttydb0dt0","toSide":"top","toEnd":"arrow","label":"scan, load"},
    {"id":"nyw1k7e0nbg","fromNode":"n6y9ty7ce4v","fromSide":"right","toNode":"nq8m4x688md","toSide":"left","toEnd":"arrow","label":"play"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZ6R6XH4C29W0HQQSK4 -->

## During a song: the play and what it drives

```canvas
{
  "id": "01M8AWXKZ6NPX8GQJ97DCJ0FXM",
  "title": "System map: during a song",
  "nodes": [
    {"id":"nj4f9xeg7nm","type":"text","x":0,"y":0,"width":200,"height":80,"text":"spectator/: the desktop camera","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355VENQH3K4E6VRR9DZH1","seen":"4caf3648d37bca37"}]},
    {"id":"nsaawx6szbn","type":"text","x":288,"y":0,"width":200,"height":80,"text":"main.gd: the scene flow","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}],"weight":"heavy"},
    {"id":"n4w2d3mdwkj","type":"text","x":576,"y":8,"width":200,"height":64,"text":"avatar/: the body","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863558EBWD46ZHRWDDV4EQG","seen":"eb34a71c67a93929"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863557HBZ06BT6EDZ7GNJYA","seen":"0005b742764d716a"}]},
    {"id":"nrnwqt00ax1","type":"text","x":0,"y":128,"width":200,"height":64,"text":"xr/: grip poses","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"}]},
    {"id":"nr3y45apy7y","type":"text","x":288,"y":120,"width":200,"height":80,"text":"game/: clock, objects, cuts, score","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN","seen":"bda9d3cfa0207905"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"nkgpmaqjwn1","type":"text","x":0,"y":252,"width":200,"height":80,"text":"maps/: Chroma, Heck, Noodle data","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P","seen":"ac6870d357271b2e"}]},
    {"id":"n4y7wec508j","type":"text","x":288,"y":240,"width":200,"height":104,"text":"Kenbu's world: lights, tracks, scenery","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863554X92FN22N8HNM10881","seen":"99c4303ace7fc2ee"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354XAH4DSG66QXRAR0H5N","seen":"72b2a9e7a375afab"}]},
    {"id":"nv4z5mm29a2","type":"text","x":576,"y":120,"width":200,"height":80,"text":"content/: BeatMods sabers and avatars","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QW0XQX5RGWKBBPCH84","seen":"8d8189ceb4bc7a0c"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863559RS95GHV6AEFK3HDKX","seen":"1feb3bebb25cefde"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355A6ZRJEBR1J7SA89PKH","seen":"6ce1b6a4ce64fd26"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355QFX6SZACB2CEV1EJFG","seen":"a54011a90b0d8d9d"}]}
  ],
  "edges": [
    {"id":"n2w73g9admv","fromNode":"nr3y45apy7y","fromSide":"bottom","toNode":"n4y7wec508j","toSide":"top","toEnd":"arrow","label":"song begins, ends"},
    {"id":"n7js60dmgtc","fromNode":"nrnwqt00ax1","fromSide":"right","toNode":"nr3y45apy7y","toSide":"left","toEnd":"arrow","label":"blades"},
    {"id":"n866pg4hc0b","fromNode":"nsaawx6szbn","fromSide":"bottom","fromEnd":"arrow","toNode":"nr3y45apy7y","toSide":"top","toEnd":"arrow","label":"start ⇄ finished"},
    {"id":"n90qvmnsaym","fromNode":"nsaawx6szbn","fromSide":"left","toNode":"nj4f9xeg7nm","toSide":"right","toEnd":"arrow","label":"playing"},
    {"id":"n9e02dmtx0s","fromNode":"nsaawx6szbn","fromSide":"right","toNode":"n4w2d3mdwkj","toSide":"left","toEnd":"arrow","label":"drive"},
    {"id":"nd6de2jzgw6","fromNode":"nv4z5mm29a2","fromSide":"top","toNode":"n4w2d3mdwkj","toSide":"bottom","toEnd":"arrow","label":"avatar"},
    {"id":"nhrjqn1x1ns","fromNode":"nv4z5mm29a2","fromSide":"left","toNode":"nr3y45apy7y","toSide":"right","toEnd":"arrow","label":"sabers"},
    {"id":"nv7nnn9ad1m","fromNode":"nkgpmaqjwn1","fromSide":"right","toNode":"n4y7wec508j","toSide":"left","toEnd":"arrow","label":"data"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZ79KYQQN9JSANSV11W -->

## What crosses each arrow

- **OpenLoop ⇄ xr/**: poses, focus and `latency.json` come in; the eye images go out.
- **xr/ → main.gd**: `menu_pressed`, `focus_lost` and `focus_gained`. **xr/ → ui/**: laser input through `push_input`.
- **ui/ → main.gd**: `play_requested(song, difficulty)`. main.gd reads `game_options()` from the settings and hands each result to `Scores.record(result)`.
- **main.gd → maps/**: on a worker, `scan` gives the songs, then `load_beatmap` and `load_audio`. **maps/ → ui/**: BeatSaver downloads land as song folders. The menu also asks content/ for the BeatMods catalogue and downloads.
- **main.gd ⇄ game/**: `start(…)`, answered with `finished(result)`. **xr/ → game/**: grip poses for the blades.
- **main.gd → avatar/**: `drive(head, left, right)`, and the avatar's bones take those targets. **main.gd → spectator/**: `set_playing(state)`.
- **maps/ → world**: Chroma, Heck and Noodle data become lights, tracks and scenery. **game/ → world**: the song begins and ends.
- **content/**: a BeatMods Unity bundle goes through kenbu-import; a converted saber goes to the blades, a converted avatar, with its Dynamic Bones, to the body.
