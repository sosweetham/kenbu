---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WVX1RQD097AT5ESGFQV
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC
address: 1d2a
tags:
  - architecture
  - ui
  - xr
title: "Kenbu's scene states: main.gd's State machine, and game.gd's Phase inside it"
created: 2026-11-25T17:13:44.574Z
updated: 2026-11-26T04:53:06.027Z
---

<!-- block 01M89V5WVYP4ZAYP2XMTKWJEK7 -->

## main.gd's State: the way through a song

`main.gd` sets its `State` only in `_set_state`. Ellipses are states; the words on an arrow are what moves it.

```canvas
{
  "id": "01M89V5WVGYTHK8MX24FY75ER5",
  "title": "main.gd's State: through a song",
  "nodes": [
    {"id":"nzwa22mrdm9","type":"text","x":272,"y":0,"width":200,"height":80,"text":"Start: build, then scan","shape":"terminal","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nx3cbb91c2g","type":"text","x":272,"y":120,"width":200,"height":96,"text":"BROWSE: the song list","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q","seen":"240d68bc0c5e4e64"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DQVHTZN18Z2TDEMTZFV","seen":"5d30f3d5058d4856"}]},
    {"id":"n7aymxeg11w","type":"text","x":272,"y":256,"width":200,"height":96,"text":"LOADING: map and audio","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P","seen":"ac6870d357271b2e"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DT62EQW0C4SFXMA075F","seen":"1d2f542fa76e5e04"}]},
    {"id":"nyqv3921v6y","type":"text","x":272,"y":392,"width":200,"height":72,"text":"PLAYING","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"nmfjvnmg39j","type":"text","x":544,"y":392,"width":200,"height":72,"text":"RESULTS","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKCDHQ7Y9F11YY7AHTVB","seen":"466e22a0d1327b36"}]},
    {"id":"n8yb9xtx3r8","type":"text","x":272,"y":504,"width":200,"height":72,"text":"PAUSED","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]}
  ],
  "edges": [
    {"id":"n6mkkb9ga5q","fromNode":"n7aymxeg11w","fromSide":"bottom","toNode":"nyqv3921v6y","toSide":"top","toEnd":"arrow","label":"loaded"},
    {"id":"n8rgszxj51q","fromNode":"nzwa22mrdm9","fromSide":"bottom","toNode":"nx3cbb91c2g","toSide":"top","toEnd":"arrow","label":"songs found"},
    {"id":"nnm5v93wsrp","fromNode":"nyqv3921v6y","fromSide":"right","toNode":"nmfjvnmg39j","toSide":"left","toEnd":"arrow","label":"finished"},
    {"id":"ns0ff8wr2d7","fromNode":"n7aymxeg11w","fromSide":"right","toNode":"nx3cbb91c2g","toSide":"right","toEnd":"arrow","label":"failed"},
    {"id":"nytw401v20n","fromNode":"nx3cbb91c2g","fromSide":"bottom","toNode":"n7aymxeg11w","toSide":"top","toEnd":"arrow","label":"Play"},
    {"id":"nzahcsdtvpd","fromNode":"nyqv3921v6y","fromSide":"bottom","fromEnd":"arrow","toNode":"n8yb9xtx3r8","toSide":"top","toEnd":"arrow","label":"pause ⇄ resume"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZCY5HTENRS2AXQVWN3 -->

## Leaving PAUSED and RESULTS

```canvas
{
  "id": "01M8AWXKZC5VV4M4219ESMVKDE",
  "title": "main.gd's State: leaving PAUSED and RESULTS",
  "nodes": [
    {"id":"nmfhdxbse8t","type":"text","x":224,"y":0,"width":200,"height":72,"text":"BROWSE","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q","seen":"240d68bc0c5e4e64"}]},
    {"id":"nktym72rgc1","type":"text","x":0,"y":112,"width":200,"height":72,"text":"PAUSED","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"ntkjpdrn7ca","type":"text","x":448,"y":112,"width":200,"height":72,"text":"RESULTS","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKCDHQ7Y9F11YY7AHTVB","seen":"466e22a0d1327b36"}]},
    {"id":"n14wy22c1t2","type":"text","x":224,"y":224,"width":200,"height":72,"text":"LOADING","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P","seen":"ac6870d357271b2e"}]}
  ],
  "edges": [
    {"id":"nnyhnzfzznv","fromNode":"ntkjpdrn7ca","fromSide":"bottom","toNode":"n14wy22c1t2","toSide":"right","toEnd":"arrow","label":"retry"},
    {"id":"np8653hm6x4","fromNode":"nktym72rgc1","fromSide":"top","toNode":"nmfhdxbse8t","toSide":"left","toEnd":"arrow","label":"quit"},
    {"id":"nqx57gsymaj","fromNode":"nktym72rgc1","fromSide":"bottom","toNode":"n14wy22c1t2","toSide":"left","toEnd":"arrow","label":"restart"},
    {"id":"nwh3751dk22","fromNode":"ntkjpdrn7ca","fromSide":"top","toNode":"nmfhdxbse8t","toSide":"right","toEnd":"arrow","label":"back"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZD6SHF04N6DZWQH6AM -->

## game.gd's Phase, inside PLAYING and PAUSED

```canvas
{
  "id": "01M8AWXKZDSK2EBJY5GQ7W7F6F",
  "title": "game.gd's Phase",
  "nodes": [
    {"id":"nwh26yn8g20","type":"text","x":0,"y":0,"width":200,"height":64,"text":"game.gd: one play","shape":"terminal","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"n52jbtm5eh0","type":"text","x":0,"y":104,"width":200,"height":72,"text":"IDLE","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"n294kcrrdch","type":"text","x":0,"y":216,"width":200,"height":72,"text":"READY","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"n141r9bpvmf","type":"text","x":0,"y":328,"width":200,"height":96,"text":"PLAYING: runs _process","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WPBXQMRNB8G6Z1HKPCR","seen":"878968e25251faad"}]},
    {"id":"n8zcnmye1b9","type":"text","x":0,"y":464,"width":200,"height":72,"text":"DONE","shape":"ellipse","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]}
  ],
  "edges": [
    {"id":"n56pws05fnp","fromNode":"n141r9bpvmf","fromSide":"bottom","toNode":"n8zcnmye1b9","toSide":"top","toEnd":"arrow","label":"energy out, or the end"},
    {"id":"najrq1n45pr","fromNode":"n52jbtm5eh0","fromSide":"bottom","toNode":"n294kcrrdch","toSide":"top","toEnd":"arrow","label":"start"},
    {"id":"nfqw6n8a24c","fromNode":"nwh26yn8g20","fromSide":"bottom","toNode":"n52jbtm5eh0","toSide":"top","toEnd":"arrow"},
    {"id":"ntd3w89gnrh","fromNode":"n294kcrrdch","fromSide":"bottom","toNode":"n141r9bpvmf","toSide":"top","toEnd":"arrow","label":"in the tree"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZDQTMFWW7D25BG6833 -->

## Each move in the code

`enum State { BROWSE, LOADING, PLAYING, PAUSED, RESULTS }` is [main.gd#L6](code:main.gd#L6-L6), set only by [\_set\_state](code:main.gd#L754-L769). `enum Phase { IDLE, READY, PLAYING, DONE }` is [game/game.gd#L35](code:game/game.gd#L35-L35); the game runs inside main.gd's PLAYING and PAUSED.

- **Start → BROWSE.** [\_ready](code:main.gd#L149-L225) builds the rig, the world, the menu and the panels, then [scan()](code:main.gd#L274-L288); `_on_scan_done` → `_show_browse`. BROWSE shows the song list and menu music plays.
- **BROWSE → LOADING.** The menu's Play: [play()](code:main.gd#L333-L344). LOADING reads the beatmap and audio on a worker.
- **LOADING → PLAYING.** [\_start\_game](code:main.gd#L389-L415). **LOADING → BROWSE.** [\_on\_load\_done](code:main.gd#L375-L386) when the map or the music failed.
- **PLAYING → PAUSED.** [\_on\_menu\_pressed](code:main.gd#L572-L577) or [\_on\_focus\_lost](code:main.gd#L592-L595) → `_pause_game`: `game.pause()`, and the pause panel when focused. **PAUSED → PLAYING.** [resume()](code:main.gd#L348-L354), only once focused.
- **PLAYING.** The game runs and the spectator follows the play. **PLAYING → RESULTS.** [\_on\_finished](code:main.gd#L542-L556) on `game.finished`. RESULTS shows the results panel and menu music plays.
- **PAUSED → BROWSE.** [\_on\_quit](code:main.gd#L625-L628). **PAUSED → LOADING.** [\_on\_restart](code:main.gd#L620-L622).
- **RESULTS → BROWSE.** [\_on\_back](code:main.gd#L636-L638). **RESULTS → LOADING.** [\_on\_retry](code:main.gd#L631-L633).
- **IDLE → READY.** [start](code:game/game.gd#L105-L201). **READY → PLAYING.** [\_begin](code:game/game.gd#L322-L330), once in the tree. **PLAYING → DONE.** [\_finish](code:game/game.gd#L333-L338): energy out, or `t ≥ end_time`.
