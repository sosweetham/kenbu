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
updated: 2026-11-26T04:02:10.859Z
---

<!-- block 01M89V5WR0GJFZM5870AX6Q7KT -->

## Steps 1–5: from Play to the game starting

```canvas
{
  "id": "01M89V5WQ9PPZ22MB6DXXZ3M5F",
  "title": "A song, steps 1–5",
  "nodes": [
    {"id":"ns796wghyy0","type":"text","x":0,"y":0,"width":200,"height":80,"text":"1 · Press Play in the menu","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355RC8CMAYE0Z8YFP487Q","seen":"240d68bc0c5e4e64"}]},
    {"id":"n3n32v99zjy","type":"text","x":0,"y":120,"width":200,"height":80,"text":"2 · main.gd: state LOADING","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nkwsyryafbr","type":"text","x":0,"y":240,"width":200,"height":80,"text":"3 · Read map and audio on a worker","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAHF5434DQPCFWVHH0P","seen":"ac6870d357271b2e"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DT62EQW0C4SFXMA075F","seen":"1d2f542fa76e5e04"}]},
    {"id":"n08mrp53wkv","type":"text","x":0,"y":360,"width":200,"height":112,"text":"4 · Map and audio both loaded?","shape":"decision"},
    {"id":"nnzq30ptjgp","type":"text","x":248,"y":376,"width":200,"height":80,"text":"Notice, back to the song list","shape":"terminal","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nkr3d679dkv","type":"text","x":0,"y":512,"width":200,"height":104,"text":"5 · Start the game: options, grace, avatar size","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]}
  ],
  "edges": [
    {"id":"n5mr9e3p7qs","fromNode":"n3n32v99zjy","fromSide":"bottom","toNode":"nkwsyryafbr","toSide":"top","toEnd":"arrow"},
    {"id":"n6r1jcbqsd7","fromNode":"n08mrp53wkv","fromSide":"right","toNode":"nnzq30ptjgp","toSide":"left","toEnd":"arrow","label":"no"},
    {"id":"nf0sqgx5655","fromNode":"ns796wghyy0","fromSide":"bottom","toNode":"n3n32v99zjy","toSide":"top","toEnd":"arrow"},
    {"id":"ngy48twa6pe","fromNode":"n08mrp53wkv","fromSide":"bottom","toNode":"nkr3d679dkv","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"nv0zxs9ykfy","fromNode":"nkwsyryafbr","fromSide":"bottom","toNode":"n08mrp53wkv","toSide":"top","toEnd":"arrow"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZ9HFF46SY6DVGDGBDV -->

## Steps 6–10: the play, and how a cut lands

```canvas
{
  "id": "01M8AWXKZ9ERWMWTZK4620KYXG",
  "title": "A song, steps 6–10",
  "nodes": [
    {"id":"nad3xptz0vh","type":"text","x":248,"y":0,"width":200,"height":104,"text":"6 · game.start: spawner, blades, cutter, clock","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"}]},
    {"id":"n8a33ywzbtr","type":"text","x":248,"y":144,"width":200,"height":80,"text":"7 · Each frame: t, spawn what is due","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"}]},
    {"id":"nfvcx0jnxk0","type":"text","x":248,"y":264,"width":200,"height":80,"text":"8 · Place objects, sweep the blades","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"n1nv9ekqr04","type":"text","x":248,"y":384,"width":200,"height":104,"text":"9 · Try the cut: colour, speed, direction","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"n9ytb5vqzqy","type":"text","x":0,"y":568,"width":200,"height":64,"text":"Good cut: points","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"n9f17na72yh","type":"text","x":248,"y":528,"width":200,"height":144,"text":"10 · Inside the good-cut box, all three right?","shape":"decision"},
    {"id":"nm2ewchwx8x","type":"text","x":496,"y":560,"width":200,"height":80,"text":"Bad cut, in the smaller box","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]}
  ],
  "edges": [
    {"id":"n62g9w8g6ns","fromNode":"n9f17na72yh","fromSide":"left","toNode":"n9ytb5vqzqy","toSide":"right","toEnd":"arrow","label":"yes"},
    {"id":"n7g40tbhr9h","fromNode":"nfvcx0jnxk0","fromSide":"bottom","toNode":"n1nv9ekqr04","toSide":"top","toEnd":"arrow"},
    {"id":"na8k1s702k9","fromNode":"nad3xptz0vh","fromSide":"bottom","toNode":"n8a33ywzbtr","toSide":"top","toEnd":"arrow"},
    {"id":"neamp3z6292","fromNode":"n9f17na72yh","fromSide":"right","toNode":"nm2ewchwx8x","toSide":"left","toEnd":"arrow","label":"no"},
    {"id":"nfbm082bxqh","fromNode":"n1nv9ekqr04","fromSide":"bottom","toNode":"n9f17na72yh","toSide":"top","toEnd":"arrow"},
    {"id":"nnafadgtaw1","fromNode":"n8a33ywzbtr","fromSide":"bottom","toNode":"nfvcx0jnxk0","toSide":"top","toEnd":"arrow"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZA6P3T8X9GZ8R99YHY -->

## Steps 11–13: the end test and the saved score

```canvas
{
  "id": "01M8AWXKZAM3P7TDME45B3XJWX",
  "title": "A song, steps 11–13",
  "nodes": [
    {"id":"nak4bgzcp5k","type":"text","x":0,"y":24,"width":200,"height":56,"text":"A good or a bad cut","shape":"terminal"},
    {"id":"nm5z3nn2z5g","type":"text","x":248,"y":20,"width":200,"height":64,"text":"No: next frame, back to 7","shape":"terminal"},
    {"id":"n59zn74eedr","type":"text","x":496,"y":0,"width":200,"height":104,"text":"Missed: not cut by its time + 0.15 s + grace","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"nnxg7es1a9g","type":"text","x":248,"y":144,"width":200,"height":96,"text":"Energy out, or the song over?","shape":"decision"},
    {"id":"ng7mcda0v3v","type":"text","x":248,"y":280,"width":200,"height":104,"text":"11 · Finish: clock stops, finished(result)","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"nhaxda6znar","type":"text","x":248,"y":424,"width":200,"height":80,"text":"12 · main.gd: RESULTS panel","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]},
    {"id":"nf125vn356b","type":"text","x":248,"y":544,"width":200,"height":104,"text":"13 · Kept if it counts and beats the best","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863PKCDHQ7Y9F11YY7AHTVB","seen":"466e22a0d1327b36"}]}
  ],
  "edges": [
    {"id":"n3hp3pr0fk3","fromNode":"nnxg7es1a9g","fromSide":"bottom","toNode":"ng7mcda0v3v","toSide":"top","toEnd":"arrow","label":"yes"},
    {"id":"nn26vp9abfv","fromNode":"nnxg7es1a9g","fromSide":"top","toNode":"nm5z3nn2z5g","toSide":"bottom","toEnd":"arrow","label":"no"},
    {"id":"nnqr5r8aa2j","fromNode":"nhaxda6znar","fromSide":"bottom","toNode":"nf125vn356b","toSide":"top","toEnd":"arrow"},
    {"id":"ntejxyn7sx2","fromNode":"ng7mcda0v3v","fromSide":"bottom","toNode":"nhaxda6znar","toSide":"top","toEnd":"arrow"},
    {"id":"nxe6sfere8w","fromNode":"n59zn74eedr","fromSide":"bottom","toNode":"nnxg7es1a9g","toSide":"right","toEnd":"arrow"},
    {"id":"ny190zk1b1x","fromNode":"nak4bgzcp5k","fromSide":"bottom","toNode":"nnxg7es1a9g","toSide":"left","toEnd":"arrow"}
  ],
  "ink": []
}
```

<!-- block 01M8AWXKZA7X0ARFEVFJTD7S1M -->

## Each step in the code

1. **Play.** [ui/menu.gd#play](code:ui/menu.gd#L579-L584) stops the preview and emits `play_requested(song, difficulty)`.
2. **Loading.** [main.gd#play](code:main.gd#L333-L344) frees any game, sets the state to LOADING and adds the task `_load_level`.
3. **Reading.** [main.gd#\_load\_level](code:main.gd#L361-L363) calls `Loader.load_beatmap` ([maps/loader.gd](code:maps/loader.gd#L225-L324)) and `Media.load_audio` ([maps/media.gd](code:maps/media.gd#L9-L24)) on the worker.
4. **Done.** `_process` ([main.gd#L228-L246](code:main.gd#L228-L246)) sees the task done and calls [\_on\_load\_done](code:main.gd#L375-L386). If either failed it shows “Could not load the map / music” and goes back to BROWSE ([main.gd#L379-L384](code:main.gd#L379-L384)).
5. **Start.** [main.gd#\_start\_game](code:main.gd#L389-L415) reads `game_options`, sets an Automatic swing grace from `rig.input_lag()`, sizes the avatar, and calls `Game.new().start(...)`.
6. **game.start.** [game/game.gd#start](code:game/game.gd#L105-L201) sets up the spawner ([game/spawner.gd#setup](code:game/spawner.gd#L258-L352)), the blades, the cutter and the clock; `_begin` ([game/game.gd#L322-L330](code:game/game.gd#L322-L330)) starts the clock.
7. **Each frame.** [game/game.gd#\_process](code:game/game.gd#L277-L319): `t = clock.now()`, then `spawner.spawn_due(t)` ([game/spawner.gd#L390-L407](code:game/spawner.gd#L390-L407)) sets due objects FLYING.
8. **Place and sweep.** `spawner.place(t)` ([game/spawner.gd#L419-L470](code:game/spawner.gd#L419-L470)), then `cutter.update(before, t)` ([game/cutter.gd#L260-L283](code:game/cutter.gd#L260-L283)) in sub-steps of at most 1/120 s.
9. **Try the cut.** `_sweep` ([game/cutter.gd#L399-L407](code:game/cutter.gd#L399-L407)) → `_try_cut` ([L480-L490](code:game/cutter.gd#L480-L490)) → `_cut_at` ([L495-L557](code:game/cutter.gd#L495-L557)): the saber's colour, a tip speed of at least 1.5 m/s, and a direction within the arrow's angle.
10. **How it lands.** All three right inside the good-cut box: `_apply_hits` ([game/cutter.gd#L834-L883](code:game/cutter.gd#L834-L883)) → `Rules.cut_score` → `score.good` ([game/score.gd#L34-L40](code:game/score.gd#L34-L40)). Otherwise, inside the smaller box: `score.bad_cut` ([game/score.gd#L50-L54](code:game/score.gd#L50-L54)). A note not cut by its time + 0.15 s + grace is missed: `_judge_misses` ([game/cutter.gd#L989-L1007](code:game/cutter.gd#L989-L1007)) → `score.miss`.
11. **Finish.** When energy is at zero or `t ≥ end_time` ([game/game.gd#L318](code:game/game.gd#L318-L318)), `_finish` ([game/game.gd#L333-L338](code:game/game.gd#L333-L338)) stops the clock and emits `finished(score.result)` ([game/score.gd#L77-L94](code:game/score.gd#L77-L94)).
12. **Results.** [main.gd#\_on\_finished](code:main.gd#L542-L556) calls `Scores.record`, sets RESULTS and shows the results panel.
13. **Saved.** [ui/scores.gd#record](code:ui/scores.gd#L23-L35) keeps the score only when it counts and beats the best.
