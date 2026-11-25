---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WQZ2JXR2E13WC5T6YMZ
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b17
tags:
  - gameplay
  - maps
  - ui
title: "Flow: a song, from the menu's Play to the saved score"
created: 2026-11-25T17:13:44.447Z
updated: 2026-11-25T17:13:44.448Z
---

<!-- block 01M89V5WR0GJFZM5870AX6Q7KT -->

```canvas
{
  "id": "01M89V5WQ9PPZ22MB6DXXZ3M5F",
  "nodes": [
    {"id":"n8t5w5epbqg","type":"group","x":0,"y":896,"width":568,"height":160,"label":"ui/scores.gd"},
    {"id":"nc0qhrwcrv5","type":"group","x":608,"y":896,"width":1408,"height":1592,"label":"game/"},
    {"id":"n2t1easpawy","type":"group","x":2056,"y":896,"width":848,"height":200,"label":"maps/ (on a worker thread)"},
    {"id":"n6a3b12p975","type":"group","x":280,"y":272,"width":1264,"height":544,"label":"main.gd"},
    {"id":"nbt5c6xdrgq","type":"group","x":560,"y":0,"width":568,"height":200,"label":"ui/menu.gd"},
    {"id":"nyntcfret0r","type":"file","x":584,"y":72,"width":240,"height":88,"file":"notes/01M86355RC8CMAYE0Z8YFP487Q.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q","seen":"240d68bc0c5e4e64"},
    {"id":"nb62e5ysvjf","type":"text","x":864,"y":48,"width":240,"height":128,"text":"1 · Play: menu.gd play L579-L584 stops the preview and emits play_requested(song, difficulty)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q","seen":"240d68bc0c5e4e64"}]},
    {"id":"n41vqgx2ck5","type":"file","x":584,"y":328,"width":240,"height":88,"file":"notes/01M863555HXD62E52EDZW1TXRC.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"},
    {"id":"njv5ej7nfzn","type":"text","x":864,"y":320,"width":240,"height":104,"text":"2 · main.gd play L333-L344: frees any game, state LOADING, add_task(_load_level)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nmgdh8fwydb","type":"text","x":1224,"y":328,"width":240,"height":88,"text":"4 · _process L228-L246 sees the task done → _on_load_done L375-L386","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"n88qx6p53y6","type":"text","x":1184,"y":488,"width":320,"height":96,"text":"Beatmap and audio both loaded?","shape":"decision"},
    {"id":"nz9dem7s6aj","type":"text","x":992,"y":648,"width":240,"height":88,"text":"Notice 'Could not load the map / music', state BROWSE (L379-L384)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"n2vqbg9g6hw","type":"text","x":1272,"y":648,"width":240,"height":144,"text":"5 · _start_game L389-L415: game_options, Automatic swing grace from rig.input_lag(), size the avatar, Game.new().start(...)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nnzzak8c5eh","type":"text","x":304,"y":320,"width":240,"height":104,"text":"12 · _on_finished L542-L556: Scores.record, state RESULTS, results panel","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nn11s5dh3g3","type":"file","x":2360,"y":960,"width":240,"height":88,"file":"notes/01M8626JAHF5434DQPCFWVHH0P.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P","seen":"ac6870d357271b2e"},
    {"id":"n3t9c0cchyy","type":"file","x":2080,"y":960,"width":240,"height":88,"file":"notes/01M8902DT62EQW0C4SFXMA075F.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DT62EQW0C4SFXMA075F","seen":"1d2f542fa76e5e04"},
    {"id":"n5dhkgj9bm7","type":"text","x":2640,"y":944,"width":240,"height":128,"text":"3 · _load_level L361-L363: Loader.load_beatmap (loader.gd L225-L324) and Media.load_audio (media.gd L9-L24)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P","seen":"ac6870d357271b2e"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DT62EQW0C4SFXMA075F","seen":"1d2f542fa76e5e04"}]},
    {"id":"nc58hp6m3d0","type":"file","x":1472,"y":968,"width":240,"height":88,"file":"notes/01M8902DJPR9P0WY0J2YPYTD7B.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},
    {"id":"n7c57ycrw59","type":"file","x":1752,"y":968,"width":240,"height":88,"file":"notes/01M86354W4JJ2RY6JCA5EYJ53Z.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"},
    {"id":"nf5qrfyqdkf","type":"file","x":912,"y":968,"width":240,"height":88,"file":"notes/01M86354VFR9AXK4BPS7T5BY4C.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},
    {"id":"nse77f8ccam","type":"file","x":632,"y":968,"width":240,"height":88,"file":"notes/01M86354VYND8FK099MAM2YTY5.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"},
    {"id":"n84waxk0rqx","type":"text","x":1192,"y":944,"width":240,"height":144,"text":"6 · game.gd start L105-L201: Spawner.setup (spawner.gd L258-L352), blades, Cutter, Clock; _begin L322-L330 starts the clock","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"}]},
    {"id":"n0dy5eggame","type":"text","x":1192,"y":1152,"width":240,"height":144,"text":"7 · each frame, _process L277-L319: t = clock.now(); spawner.spawn_due(t) (spawner.gd L390-L407) sets due objects FLYING","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"}]},
    {"id":"n4743mqhkvz","type":"text","x":1232,"y":1360,"width":240,"height":128,"text":"8 · spawner.place(t) L419-L470, then cutter.update(before, t) L254-L277 in sub-steps of at most 1/120 s","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"nq475asqdke","type":"text","x":1232,"y":1552,"width":240,"height":144,"text":"9 · _sweep L393-L401 → _try_cut L474-L484 → _cut_at L489-L551: saber colour, tip speed ≥ 1.5 m/s, direction within the arrow's angle","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"nh8tgbvbdzp","type":"text","x":1192,"y":1760,"width":320,"height":160,"text":"Blade crossed the note's good-cut box with all three right?","shape":"decision"},
    {"id":"nkeyrcm0sf1","type":"text","x":752,"y":1984,"width":240,"height":128,"text":"Good: _apply_hits L824-L872 → Rules.cut_score → score.good (score.gd L34-L40)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"n42dg8qs721","type":"text","x":1032,"y":2000,"width":240,"height":88,"text":"Bad cut inside the smaller box: score.bad_cut (score.gd L50-L54)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"nn2hjp6mcwn","type":"text","x":1312,"y":2000,"width":240,"height":88,"text":"Not cut by its time + 0.15 s + grace: _judge_misses L975-L993 → score.miss","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"nnqn9x8gft4","type":"text","x":960,"y":2176,"width":320,"height":120,"text":"Energy at zero, or t ≥ end_time? (game.gd L318)","shape":"decision"},
    {"id":"nxzjkbh4q72","type":"text","x":1000,"y":2360,"width":240,"height":104,"text":"11 · _finish L333-L338: clock stops, finished.emit(score.result) (score.gd L77-L94)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"nfqcje496vt","type":"file","x":24,"y":944,"width":240,"height":88,"file":"notes/01M863PKCDHQ7Y9F11YY7AHTVB.md","label":"","note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKCDHQ7Y9F11YY7AHTVB","seen":"466e22a0d1327b36"},
    {"id":"ns2c07vjspv","type":"text","x":304,"y":944,"width":240,"height":88,"text":"13 · Scores.record L23-L35: kept only when it counts and beats the best","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKCDHQ7Y9F11YY7AHTVB","seen":"466e22a0d1327b36"}]}
  ],
  "edges": [
    {"id":"n292z2289x2","fromNode":"nnqn9x8gft4","fromSide":"bottom","toNode":"nxzjkbh4q72","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"n3c7zsws95r","fromNode":"n0dy5eggame","fromSide":"bottom","toNode":"n4743mqhkvz","toSide":"top","toEnd":"arrow"},
    {"id":"n3wgsgr06gq","fromNode":"nkeyrcm0sf1","fromSide":"bottom","toNode":"nnqn9x8gft4","toSide":"top","toEnd":"arrow"},
    {"id":"n6cj9m5dtzr","fromNode":"n4743mqhkvz","fromSide":"bottom","toNode":"nq475asqdke","toSide":"top","toEnd":"arrow"},
    {"id":"n6pd5kex494","fromNode":"nq475asqdke","fromSide":"bottom","toNode":"nh8tgbvbdzp","toSide":"top","toEnd":"arrow"},
    {"id":"n6phx10h6t9","fromNode":"nh8tgbvbdzp","fromSide":"bottom","toNode":"n42dg8qs721","toSide":"top","toEnd":"arrow","label":"bad"},
    {"id":"nbwd7jewtzf","fromNode":"n84waxk0rqx","fromSide":"bottom","toNode":"n0dy5eggame","toSide":"top","toEnd":"arrow"},
    {"id":"nepmvn8v54r","fromNode":"n42dg8qs721","fromSide":"bottom","toNode":"nnqn9x8gft4","toSide":"top","toEnd":"arrow"},
    {"id":"nfh6qjf7myg","fromNode":"n5dhkgj9bm7","fromSide":"right","toNode":"nmgdh8fwydb","toSide":"right","toEnd":"arrow"},
    {"id":"nfkm8q4fhcd","fromNode":"nh8tgbvbdzp","fromSide":"bottom","toNode":"nn2hjp6mcwn","toSide":"top","toEnd":"arrow","label":"missed"},
    {"id":"nhjqa7nhyxd","fromNode":"njv5ej7nfzn","fromSide":"top","toNode":"n5dhkgj9bm7","toSide":"top","toEnd":"arrow"},
    {"id":"njx3fb2qcc7","fromNode":"nn2hjp6mcwn","fromSide":"bottom","toNode":"nnqn9x8gft4","toSide":"top","toEnd":"arrow"},
    {"id":"nmefpwp1z18","fromNode":"nxzjkbh4q72","fromSide":"left","toNode":"nnzzak8c5eh","toSide":"left","toEnd":"arrow"},
    {"id":"nnbdmwryede","fromNode":"n88qx6p53y6","fromSide":"bottom","toNode":"nz9dem7s6aj","toSide":"top","toEnd":"arrow","label":"no"},
    {"id":"nnhx0f5b43x","fromNode":"n2vqbg9g6hw","fromSide":"bottom","toNode":"n84waxk0rqx","toSide":"top","toEnd":"arrow"},
    {"id":"nnzee2ck7gm","fromNode":"nmgdh8fwydb","fromSide":"bottom","toNode":"n88qx6p53y6","toSide":"top","toEnd":"arrow"},
    {"id":"npkfnndwvb4","fromNode":"nnqn9x8gft4","fromSide":"bottom","toNode":"n0dy5eggame","toSide":"top","toEnd":"arrow","label":"no · next frame","stroke":"dashed"},
    {"id":"ntpxtsry0yy","fromNode":"nh8tgbvbdzp","fromSide":"bottom","toNode":"nkeyrcm0sf1","toSide":"top","toEnd":"arrow","label":"good"},
    {"id":"nwtmnks2zbd","fromNode":"n88qx6p53y6","fromSide":"bottom","toNode":"n2vqbg9g6hw","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"nwzmwqzzq98","fromNode":"nnzzak8c5eh","fromSide":"bottom","toNode":"ns2c07vjspv","toSide":"top","toEnd":"arrow"},
    {"id":"nx65j6vpbw5","fromNode":"nb62e5ysvjf","fromSide":"bottom","toNode":"njv5ej7nfzn","toSide":"top","toEnd":"arrow"}
  ],
  "ink": []
}
```
