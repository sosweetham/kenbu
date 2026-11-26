---
ref: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M89V5WPBXQMRNB8G6Z1HKPCR
parent: did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8626JAGH8M8GVQXSCPVM4RG
address: 1b16
tags:
  - architecture
  - gameplay
title: "The gameplay loop: one frame of game/game.gd _process"
created: 2026-11-25T17:13:44.395Z
updated: 2026-11-26T03:40:49.357Z
---

<!-- block 01M89V5WPCZNA2PBTB5FG3JT64 -->

## Steps 1–4: time, rig, blades, objects

```canvas
{
  "id": "01M89V5WNQMRECKV2PBZ187DG8",
  "title": "One frame, steps 1–4",
  "nodes": [
    {"id":"nxjavktd7dz","type":"text","x":248,"y":0,"width":200,"height":64,"text":"1 · Read song time t","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354TWWBXAXWWABKPG2WVN","seen":"bda9d3cfa0207905"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DJPR9P0WY0J2YPYTD7B","seen":"c03b9be8d8715ed6"}]},
    {"id":"n1mb1h41sct","type":"text","x":248,"y":104,"width":200,"height":80,"text":"2 · Turn the play frame, place the rig","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WTDR4E9V5GDMWD6QQY","seen":"b040ea93e766090e"}]},
    {"id":"n318bnz1qp6","type":"text","x":0,"y":232,"width":200,"height":64,"text":"In VR: the grip poses","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"}]},
    {"id":"n3z1ebbw8jm","type":"text","x":248,"y":232,"width":200,"height":64,"text":"3 · Pose the blades","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VQK5C07T049DQMEN80","seen":"021ef188f7027243"}]},
    {"id":"nn7nzrqk6bn","type":"text","x":496,"y":224,"width":200,"height":80,"text":"On the desktop: autoplay","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354X1ZJM58KJJ1MHVN2VW","seen":"93a5089ab971acad"}]},
    {"id":"n03wvj2k111","type":"text","x":0,"y":344,"width":200,"height":80,"text":"Heck track values at t","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86355JXBE1V2X9SMC3WDWS8","seen":"1bd502d8a7e9232b"}]},
    {"id":"nafq04tb25r","type":"text","x":248,"y":344,"width":200,"height":80,"text":"4 · Spawn and place the objects","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354W4JJ2RY6JCA5EYJ53Z","seen":"4df90def4cc6976a"}]},
    {"id":"nc6c4b9rc8g","type":"text","x":496,"y":356,"width":200,"height":56,"text":"On to 5 · judge","shape":"terminal"}
  ],
  "edges": [
    {"id":"ncr09vv7wfd","fromNode":"n3z1ebbw8jm","fromSide":"bottom","toNode":"nafq04tb25r","toSide":"top","toEnd":"arrow"},
    {"id":"ndz90172246","fromNode":"nafq04tb25r","fromSide":"right","toNode":"nc6c4b9rc8g","toSide":"left","toEnd":"arrow"},
    {"id":"nhaxhpqn26d","fromNode":"n03wvj2k111","fromSide":"right","toNode":"nafq04tb25r","toSide":"left","toEnd":"arrow"},
    {"id":"nn76b52hkxa","fromNode":"nn7nzrqk6bn","fromSide":"left","toNode":"n3z1ebbw8jm","toSide":"right","toEnd":"arrow"},
    {"id":"np1vtmjxbz0","fromNode":"nxjavktd7dz","fromSide":"bottom","toNode":"n1mb1h41sct","toSide":"top","toEnd":"arrow"},
    {"id":"nz3nqp51rgh","fromNode":"n1mb1h41sct","fromSide":"bottom","toNode":"n3z1ebbw8jm","toSide":"top","toEnd":"arrow"},
    {"id":"nzkmfpvy116","fromNode":"n318bnz1qp6","fromSide":"right","toNode":"n3z1ebbw8jm","toSide":"left","toEnd":"arrow"}
  ],
  "ink": []
}
```

<!-- block 01M8AWGFG9FKCDWPCW359F4D3X -->

## Steps 5–8: judge, score, show, end

```canvas
{
  "id": "01M8AWGFG9BKVRPYP0NG19TQ5G",
  "title": "One frame, steps 5–8",
  "nodes": [
    {"id":"nb2t4fc4n0y","type":"text","x":0,"y":0,"width":200,"height":80,"text":"Swing grace: rewound copies","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635530M3JB4N8GRHJ1CN07","seen":"52aa605468519950"}]},
    {"id":"n902cdcxw2z","type":"text","x":248,"y":8,"width":200,"height":64,"text":"5 · Judge each cut","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VFR9AXK4BPS7T5BY4C","seen":"88e7e225f5f09b99"}]},
    {"id":"n5bwhrws5hw","type":"text","x":496,"y":0,"width":200,"height":80,"text":"Haptics, sounds, split pieces","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8635557FXZSN2EG71M5KSWJ","seen":"c90baf7f47db0898"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354WKA372FQ50H8YZ747B","seen":"344c42025d7064de"},{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863552J7ATSPSGMDFWNP660","seen":"5a86c5a2889c7729"}]},
    {"id":"nwy5fwmdn4f","type":"text","x":248,"y":120,"width":200,"height":80,"text":"6 · Score: good, bad, miss, bomb","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M86354VYND8FK099MAM2YTY5","seen":"5030430ab9383531"}]},
    {"id":"nw6majv36fw","type":"text","x":248,"y":240,"width":200,"height":80,"text":"7 · Show score, combo, energy","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M8902DNFZVHQ4RHS99C37MK0","seen":"ef2467331b341745"}]},
    {"id":"nfgqq127kyr","type":"text","x":0,"y":384,"width":200,"height":64,"text":"Next frame: back to 1","shape":"terminal"},
    {"id":"n8wx6xpds80","type":"text","x":248,"y":360,"width":200,"height":112,"text":"8 · Energy out, or the song over?","shape":"decision"},
    {"id":"n9fwea1dzfs","type":"text","x":496,"y":376,"width":200,"height":80,"text":"End the play: finished(result)","shape":"terminal","cites":[{"note":"did:syr:z6MkmJAjWU9HLfNc7fuJhNHCwEyPLTzPnnm3Ps31VZvBvrhP/01M863555HXD62E52EDZW1TXRC","seen":"e4f4f616a4ef232b"}]}
  ],
  "edges": [
    {"id":"n023ydtrm4h","fromNode":"nw6majv36fw","fromSide":"bottom","toNode":"n8wx6xpds80","toSide":"top","toEnd":"arrow"},
    {"id":"n3rhfsg79sc","fromNode":"n902cdcxw2z","fromSide":"bottom","toNode":"nwy5fwmdn4f","toSide":"top","toEnd":"arrow"},
    {"id":"n6dak51ypg1","fromNode":"nb2t4fc4n0y","fromSide":"right","toNode":"n902cdcxw2z","toSide":"left","toEnd":"arrow"},
    {"id":"n76k3en0jpk","fromNode":"nwy5fwmdn4f","fromSide":"bottom","toNode":"nw6majv36fw","toSide":"top","toEnd":"arrow"},
    {"id":"nes27xh49zv","fromNode":"n8wx6xpds80","fromSide":"left","toNode":"nfgqq127kyr","toSide":"right","toEnd":"arrow","label":"no"},
    {"id":"nkxv7fpjk9n","fromNode":"n902cdcxw2z","fromSide":"right","toNode":"n5bwhrws5hw","toSide":"left","toEnd":"arrow"},
    {"id":"nyv7mgnm3z2","fromNode":"n8wx6xpds80","fromSide":"right","toNode":"n9fwea1dzfs","toSide":"left","toEnd":"arrow","label":"yes"}
  ],
  "ink": []
}
```

<!-- block 01M8AWGFGA7SFXPD71J8V7WWMB -->

## Each step in the code

Every rendered frame while the play's phase is PLAYING, [game/game.gd#\_process](code:game/game.gd#L277-L319) runs these in order.

1. **Song time.** `clock.now()` gives `t` from the audio clock ([game/clock.gd#now](code:game/clock.gd#L101-L115)).
2. **Play frame and rig.** The play frame takes `update(t)`, and the rig is placed in it.
3. **Blades.** In VR each blade follows its grip pose through `blade.follow` ([game/blade.gd#follow](code:game/blade.gd#L130-L136)); on the desktop autoplay samples its plan and places the blades at exact poses.
4. **Objects.** `spawner.spawn_due(t)` and `spawner.place(t)`, with each object's Heck track values at `t`.
5. **Judging.** The cutter sweeps each blade's base and tip against the objects' poses now and a frame before; under swing grace it also tries rewound copies. A judgement sends haptics, plays a judgement sound, and splits or bursts the object.
6. **Score.** `good(points)`, `bad_cut`, `miss` or `bomb` on the running score.
7. **Read-outs.** `hud.show_state(score, combo, energy)`.
8. **End test.** Energy at zero (`score.failed`) or `t ≥ end_time` ([game/game.gd#L318-L319](code:game/game.gd#L318-L319)): yes calls `_finish`, which emits `finished(result)` for main.gd; no waits for the next frame.
