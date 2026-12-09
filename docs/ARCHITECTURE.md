# Kenbu architecture

Kenbu plays custom maps (BeatSaver layout: one folder per song with an info file, one file per
difficulty, an Ogg song and a cover) in VR through OpenLoop, or on the desktop with autoplay.
This document is the contract between the folders; each folder's scripts implement the API
written here. Research notes with sources: the map-format, timing and engine findings that this
design rests on are summarised where they matter and cited inline in the code.

## Layout

| Path | Owns |
|---|---|
| `main.tscn`, `main.gd` | Scene flow: browse → load → play → results; pause; settings |
| `maps/` | Model (`song.gd`, `difficulty.gd`, `beatmap.gd`, `tempo.gd`), reading (`loader.gd`, `library.gd`, `media.gd`), `stats.gd`, map videos (`cinema.gd`, `video_fetch.gd`) |
| `game/` | `game.gd` (root of a play), `clock.gd`, `space.gd`, `jump.gd`, `rules.gd`, spawning, object views, `arcs.gd` and `arc_curve.gd` (arcs), blades, cutting, `sfx.gd` and `sfx_synth.gd` (judgement sounds and their synthesis), scoring, HUD, autoplay, `world.gd` (the environment), `cinema/` (a map's video on its screen), `vivify/` (what a Vivify map builds from its own bundle) |
| `ui/` | Control scenes: the menu (songs, BeatSaver, models, settings and credits pages), results, pause, the on-panel keyboard, the body calibration (`calibration.gd`), the song page's video card (`video_card.gd`); `settings.gd`, `scores.gd`, `music.gd`, `art.gd` (cover art and accents), `icons.gd` |
| `xr/` | `rig.gd` (the headset's viewport or a desktop head, controllers, focus), `panel.gd` (a Control in the world, with a laser pointer), `stature.gd` and `tpose.gd` (the player's eye height and arm span) |
| `spectator/` | The Mac window's camera: views, smoothing (`spring.gd`) |
| `avatar/` | The player's body: the solver, sizing, recorded motion and its metrics |
| `content/` | BeatMods models: the client (`beatmods.gd`), importing and loading (`loader.gd`, `model.gd`), materials (`materials.gd`, `shaders.gd`, `translated/`), Dynamic Bone (`dynamic_bone.gd`), and what each mod does with a model (`sabers/`, `notes/`, `walls/`, `avatars/`) |
| `assets/` | `music/` (menu music, credited in its `CREDITS.md`), `ui/` (the Outfit font and its licence) |
| `addons/lucide/icons/` | Lucide icon SVGs and their ISC licence, read at runtime by `ui/icons.gd`; data only, no plugin code |
| `tests/` | Headless checks run by `scripts/test.sh` |
| `tools/` | Window captures and movies for visual checks, each with its own settings file, never the player's. `kenbu-import/` and `kenbu-shader/` are the Rust tools `scripts/build-tools.sh` builds into `tools/bin/` |

No script uses `class_name`; dependencies are `const X = preload("res://...")`. Scenes are built
in code where that is simpler than hand-written `.tscn` files; a `.tscn` is then just a root
node with its script.

## Scene flow (`main.gd`)

States: `BROWSE`, `LOADING`, `PLAYING`, `PAUSED`, `RESULTS`.

1. Start: read settings (`ui/settings.gd`), build the rig (`xr/rig.gd`), the world
   (`game/world.gd`), the window's spectator (`spectator/spectator.gd`), the player's avatar
   (`avatar/avatar.gd`), the menu music (`ui/music.gd`), the BeatSaver client (`maps/beatsaver.gd`)
   and the menu (`ui/menu.gd` inside an `xr/panel.gd`). Scan the songs folder on a
   `WorkerThreadPool` task (`maps/library.gd`), then hand the songs to the menu; an empty or
   missing folder still opens the menu. `menu.song_installed(folder)` (a BeatSaver download)
   loads that one folder (`main.add_song`) and adds it without a rescan.
2. `menu.play_requested(song, difficulty)`: hide the menu, load the beatmap, the audio and (once a
   run) the judgement sounds on a worker (`maps/loader.gd`, `maps/media.gd`, `game/sfx.gd`
   `make_streams`), a Cinema video's details (`game/cinema/decoder.gd` `video_option`, ffprobe) and a
   Vivify map's bundle (`game/vivify/bundle.gd` `prepare`) on a worker, while the chosen custom
   notes, walls and sabers are read on workers and finished over frames (`cache_async`,
   `load_async`), as is the Vivify bundle once read (`_finish_vivify`), then instance `game/game.gd` and
   `start_over_frames(...)`: one build step a frame, autoplay planned on a worker, the play hidden
   until it begins (`built`), the loading notice up meanwhile. No step of loading holds a frame
   for long: in the headset a long frame is a frozen picture. `tools/hitch_probe.gd` measures it.
3. `game.finished(result)`: `main.gd` adds `autoplay: bool` to the result (autoplayed runs are
   shown but never become bests), saves the score (`ui/scores.gd`), shows `ui/results.gd`.
   `results.retry` restarts the same difficulty; `results.back` returns to the browser.
4. Pause: the left controller's menu button (or Escape on the desktop) pauses a running game and
   shows `ui/pause.gd` (resume, restart, quit). When OpenXR reports the session VISIBLE (a system
   or OpenLoop menu took input focus) the game pauses too; on FOCUSED it shows the pause panel
   rather than resuming by itself, so the player is never thrown back into a song.

## Map model (`maps/`)

- `song.gd`, `difficulty.gd`, `beatmap.gd`, `tempo.gd`: the shared model. Read their headers.
- `loader.gd`
  - `static func load_song(folder: String) -> Song` (null if the folder is not a level).
  - `static func load_beatmap(song: Song, difficulty: Difficulty, event_boxes: bool = false) -> Beatmap`
    (null on failure; tolerated problems go to `Beatmap.warnings`). Safe on a worker thread.
    `event_boxes` also decodes the base game's group lighting into `Beatmap.boxes` (see "Chroma and
    Heck data").
  - `reader.gd` (lenient field access and counted problems), `chroma.gd` (Chroma and Heck custom
    data), `noodle.gd` (Noodle Extensions object data and player tracks), `event_boxes.gd` (v3 and
    v4 event boxes; `read_v3` / `read_v4` also serve callers that loaded a map without them),
    `easing.gd` and `points.gd` (Heck's easings and point definitions) are its helpers.
- `library.gd`: `static func scan(songs_dir: String) -> Array[Song]`, sorted by title. Safe on
  a worker thread.
- `media.gd`: `static func load_audio(path: String) -> AudioStream` and
  `static func load_image(path: String) -> Image`, both sniffing the content, never trusting the
  extension (5 covers in the user's library carry the wrong one). Image decoding is safe on a
  worker; `ImageTexture.create_from_image` happens on the main thread.
- `stats.gd`: `static func compute(song: Song, difficulty: Difficulty, beatmap: Beatmap) -> Dictionary`
  with keys `notes`, `bombs`, `obstacles`, `chain_links`, `arcs`, `nps`, `mapped_seconds`,
  `duration`, `bpm_min`, `bpm_max`, `njs`, `offset`, `half_jump_beats`, `jump_distance`,
  `reaction_ms`, `light_events`, `max_score`, `requirements`, `unsupported`, `warnings`.

### Format rules the loader follows

From the map-format research (BSMG wiki, BeatSaver's validator, SongCore, ChroMapper, JSMap,
checked against all 422 difficulties in the user's library):

- The info file is looked up case-insensitively (30 folders use `info.dat`).
- Difficulty dispatch: a top-level `version` with major 4 → v4, any other `version` → v3,
  otherwise v2 (including files with no version key). Files with both keys are read as v3.
- Omitted fields default to 0 (3.3.0 and 4.x omit freely; the first `bpmEvents` entry often has
  no `b`). JSON numbers arrive as floats: cast with `int()` before using one as an index or enum.
- Fakes never count: v3 `customData.fake*` arrays are ignored, v2 objects with
  `_customData._fake == true` are skipped, unless the difficulty requires Noodle Extensions, which
  draws them from their own lists (see "Noodle Extensions and lane rotation").
- Chains: the chain head is an ordinary colour note; a chain adds `sc - 1` links.
- v2 obstacles: `_type` 1 = crouch (y 2, h 3), any other `_type` below 1000 = full height (y 0,
  h 5). The game reads no `_lineLayer` / `_height` from a v2 file (its 1.40.8 v2 obstacle data
  has neither field), so the wiki's 2.6.0 "free" type 2 stands full height too, with a warning.
- Mapping Extensions precision values (|v| ≥ 1000) are thousandths, decoded per the mod's code
  where it differs from its README: lanes and widths `v/1000 - 1`, and `v/1000 + 1` from -1000
  down (so ±1000 is lane 0); rows `v/1000 - 1` for both signs (row -1000 is row -2); wall heights
  `h/1000 - 1`, and `(h + 2000)/1000` from -1000 down. v2 wall `_type` encodings are decoded too.
- Colour overrides: per-difficulty `_colorLeft` / `_colorRight` / `_obstacleColor` (v4 without
  the underscore), or an info colour scheme selected with `useOverride` / `overrideNotes`.
- Never gate parsing on the declared version: files carry keys from later versions.
- Two difficulty entries may share one file (`11fa3` Easy and Normal).
- A pre-2.5.0 type-100 event carries its BPM in `_value`.
- Chain links lie on a quadratic Bézier (ArcViewer's reconstruction; the game's is not public):
  `P0` head, `P2` tail, `P1 = P0 + arrow * |P2 - P0| / 2`, link i at `u = i / (sc - 1) * s`
  (squish 0 reads as 1), beats evenly spaced from head to tail. `arrow` is the chain's own cut
  direction with no angle offset (a dot chain points down), unless the head note snaps: when the
  note's bare arrow is within 40° of the head-tail line, either way, the game turns note and chain
  onto the line, so the chain is straight. All 898 chains with links in the user's library snap.
- Arcs (`Beatmap.Arc`) come from v2.6.0 `_sliders`, v3 `sliders` and v4 `arcs`. A v4 arc takes its
  ends from `colorNotesData` (`hi`, `ti`) and its curve from `arcsData` (`ai`; an index past the
  list reads as defaults). They are guides only and are never scored. Per arc the loader keeps:
  - head and tail beat, time, position, cut direction and angle (a Mapping Extensions angle, plus
    the v4 entry's `a`);
  - the control-point multipliers (`_headControlPointLengthMultiplier` /
    `_tailControlPointLengthMultiplier`, `mu` / `tmu`, arcsData `m` / `tm`);
  - the mid-anchor mode (`_sliderMidAnchorMode`, `m`, arcsData `a`: 0 straight, 1 clockwise,
    2 counter-clockwise; any other value reads as straight, with a warning);
  - the head's colour;
  - what its ends land on. An end lands on an object at the same time (within the game's
    `kTimeRowEpsilon`, 0.001 s) and position, whatever its colour: a head on a colour note
    (`head_note` is its index in `Beatmap.notes`), a bomb or a chain's tail; a tail on a colour
    note or a bomb (`head_on_note`, `tail_on_note`). A tail landing on a note of its own cut
    direction takes the note's angle, as the game's time-row processor sets an arc tail's offset
    (Noodle Extensions mirrors it); a head keeps its own.
  The library has 9,866 arcs in 121 difficulties (none in v2 files); 7,497 heads land on a note
  and 40 on a chain's tail, and 7,032 tails land on a note.
- Lighting: v2 `_events`, v3 `basicBeatmapEvents` and v4 lightshow `basicEvents` of types 0-4,
  6-13 and 16-19 become `Beatmap.lights` (type 10 was a BPM change before game 1.18.0 and is a
  light since). Type 5, v3 `colorBoostBeatmapEvents` and v4 `colorBoostEvents` become `boosts`.
  Brightness is `_floatValue` (1 before 2.5.0) or `f` (0 when omitted), times the alpha of a
  Chroma colour (read only when the difficulty declares Chroma); Chroma legacy RGB values
  (≥ 2000000000) colour the later events of their type in any map, as Chroma before game 1.37.1
  switched itself on for them. `light_event_count` is every basic event other than types 5, 14, 15
  and 100, plus one per event-box group. Environment colours: an info colour scheme with
  `useOverride` / `overrideLights` wins outright, else the difficulty's `_envColor*` (v4 without the
  underscore).
- Every file an info names (audio, cover, difficulty, lightshow, audio data, contributor and
  characteristic icons) resolves inside the song's folder; names that leave it (`../`) are treated
  as missing, since downloaded maps are untrusted.
- Six difficulties have no notes (not only Lightshow ones): stats and the game handle 0 notes.
- Covers are not always square, and 5 carry the wrong extension.
- Characteristics: OneSaber uses only the right blade (colour 1); NoArrows maps are all dot
  notes; 360Degree / 90Degree maps turn their lanes (see "Noodle Extensions and lane rotation" and
  "Rotation and the play frame").

### Chroma and Heck data (`maps/chroma.gd`, `maps/points.gd`, `maps/easing.gd`, `maps/event_boxes.gd`)

Read as Chroma and Heck read it (github.com/Aeroluna/Heck at 3bbcaf67, MIT; the research's
`semantics.md` gives every key with its source line):
- The gate: only v2 and v3 files of a difficulty whose requirements or suggestions name `Chroma`
  or `Chroma Lighting Events` (`Difficulty.chroma`; FeaturesModule.cs), under a v2 info; mods read
  no custom data from v4 files or infos (CustomJSONData README). Heck's part (tracks, point
  definitions, AnimateTrack, AssignPathAnimation, AssignTrackParent) is read under Noodle
  Extensions too (`Difficulty.heck()`), Chroma's own (colours, light ids, environment, materials,
  AnimateComponent, AssignFogTrack, the `color` property) only under Chroma: a map that requires
  Noodle and does not name Chroma (4a2b3 Lawless ExpertPlus) keeps its tracks and counts the rest as
  "Chroma data ignored". Otherwise no field below is filled and the warnings say what was ignored.
  `Difficulty.unsupported_requirements()` no longer lists Chroma. `Difficulty.environment` is v2.1
  `_environmentNames[_environmentNameIdx]` or v4 `environmentNames[environmentNameIdx]`, else the
  song's.
- Everything is converted when it loads: Unity positions `(x, y, z)` to Godot `(x, y, -z)`, v2
  positions times 0.6 (lanes), Unity Euler angles to Godot quaternions (`Points.unity_euler`:
  Godot's YXZ order with x and y negated), beat durations to seconds at the tempo of the event's
  beat. Colours keep HDR values and alpha.
- Events: a light with Chroma data is a `Beatmap.ChromaLightEvent` (`event as
  Beatmap.ChromaLightEvent`, null for the others): `light_ids` (an explicitly empty list is
  `[NO_LIGHT]`, ids rounded half to even), `easing`, `lerp_hsv`, `gradient` (v2 `_lightGradient`),
  `motion` (laser, ring and movement keys). The colour stays in `LightEvent.color`, its alpha in
  `brightness`. A value Chroma cannot read drops the event's Chroma data, as ChromaEventData throws.
  The subclass keeps each of the library's 1.3 million plain events small to create.
- Objects: notes, bombs, walls, arcs and chain links (which take their chain's data) carry `tint` /
  `has_tint`, `tracks` (indices into `track_names`) and `path_color` (index into `Beatmap.points`);
  notes, bombs and links also `spawn_effect` and `no_debris`. Fake objects are objects only under
  Noodle Extensions (their own lists, Chroma data and all), but the tracks they name always exist.
- `environment` (`EnvCommand`, file order; v2 `_environmentRemoval` becomes hiding Contains
  lookups), `materials` (`GeoMaterial`, named then inline), `track_names` / `track_uses` (what each
  track holds: `TRACK_*` bits), `track_events` (`TrackEvent`: AnimateTrack, AssignPathAnimation,
  AnimateComponent, AssignFogTrack, sorted by time; events on tracks nothing creates, with only
  Noodle Extensions properties outside Noodle maps, or that Heck rejects are dropped). Point definitions compile once
  (`points.gd`: Heck's grammar, modifiers and colour base providers folded in, Catmull-Rom, Unity's
  HSV, short-way slerp; sampling allocates nothing).
- Event boxes: `Beatmap.boxes` (`EventBoxes`, one packed array per field, v3 and v4 alike), decoded
  only when `load_beatmap` is asked to: nothing but the event-box lights needs them and decoding the
  library's 310,000 box events costs about 1.1 s a full pass. Their groups always count in
  `light_event_count`.
- Warnings: one line per kind of ignored data with counts (Noodle Extensions data outside Noodle
  maps and what Kenbu has no motion for in them, what of Vivify is not played, unknown keys, entries
  Chroma skips),
  never one per occurrence.
- Measured over the whole library (424 files, three passes each, CPU time on this Mac, before and
  after runs alternated): the loader with all Chroma data takes 3 to 13% less than before it read
  any, as its hot loops read fields inline (plain maps load about 18% faster, Chroma maps about 10%
  slower); decoding event boxes adds about 1.1 s.

### Noodle Extensions and lane rotation (`maps/noodle.gd`, `maps/loader.gd`)

Read as Noodle Extensions and the base game read them (Heck at 3bbcaf67, MIT; the research's
`noodle/semantics.md` gives every key with its source line, `tests/fixtures/noodle` its vectors):
- The gate: "Noodle Extensions" among a difficulty's requirements (`Difficulty.noodle`; a suggestion
  does nothing, FeaturesModule.cs), in a v2 or v3 file under a v2 info (`Beatmap.noodle`). It also
  switches Heck's part on (see "Chroma and Heck data"). `Difficulty.unsupported_requirements()` no
  longer lists it, nor Vivify ("Vivify" below).
- Each object's keys (`maps/noodle.gd`; `chroma.gd` hands them over instead of counting them) go into
  the object, converted: `coordinates` / v2 `_position` and `tailCoordinates` into its own lane and
  row (lane = x + 2, Noodle counting lanes from the centre; a missing or null entry keeps the
  vanilla value), so arc ends, chain heads and stats meet the final place; a wall's `size` / v2
  `_scale` into its width and height (lanes, rows) and `Noodle.length` (metres). The rest is a
  `Beatmap.Noodle` on the object, null where there is none: `worldRotation` / `_rotation` (a number
  is a yaw; it replaces the lane rotation, `WORLD_ROTATED`), `localRotation`, `scale` (v3), per-object
  NJS (m/s) and spawn offset (beats), `uninteractable` / `_interactable: false`, `disableBadCut*`,
  `link` (an index into `Beatmap.links`), a height given by `size` (`SIZED_HEIGHT`, not capped at the
  ceiling) and the object's own `animation` paths (`Noodle.paths`: a `Beatmap.points` index per
  `Beatmap.Path`). Offsets and definite positions are lanes in both versions (× 0.6, z mirrored),
  rotations Godot quaternions. v2 `_cutDirection` turns a note into a down note at that angle (a dot
  stays a dot). A chain's links share what links take of its data (not its place, `scale`, `link` or
  bad-cut flags). Bombs read what notes read (`link`, `_cutDirection`, the bad-cut flags), arcs and
  chains what slider data reads. Each object is read as Noodle's constructors read it
  (CustomDataTypes.cs): NoodleObjectData's keys in source order (`worldRotation`, `_fake`,
  `localRotation`, `track`, `animation`, `uninteractable`, `coordinates`, `scale`, NJS, offset), then
  the note, wall or slider data's own, each in its own try: a value one of them cannot read ends that
  one with a counted problem and keeps what it read before. Values convert as CustomJSONData does (a
  number is a flag, a null rotation entry is 0, `true` and numbers written as text convert);
  `disableNoteGravity` (v2 `_disableNoteGravity`) sets `Noodle.NO_GRAVITY` (a chain's links take
  it) and is counted as not played: Heck starts such a note at its own row's height and still raises
  it to its jump height, a shorter rise Kenbu does not fly; `disableNoteLook` and `flip` are read and
  counted, as Kenbu's notes have no gravity, look or flip motion.
- Fakes (v3 `fakeColorNotes`, `fakeBombNotes`, `fakeObstacles`, `fakeBurstSliders`; v2 `_fake`, true
  or a number other than 0) go into `fake_notes`, `fake_bombs`, `fake_obstacles` and
  `fake_chain_links` with all their data; `fake_count` still counts them and they never count,
  score or judge. A fake chain's head is looked for among the fake notes first.
- Custom events: AnimateTrack keeps Noodle's track properties (`OFFSET_POSITION`,
  `OFFSET_WORLD_ROTATION`, `DISSOLVE`, `DISSOLVE_ARROW`, `INTERACTABLE`, `TIME`), AssignPathAnimation
  its paths (and `DEFINITE_POSITION`); a v2 `_position` or `_rotation` is two entries sharing one
  compiled definition, Heck's property and Noodle's offset. AssignPlayerToTrack becomes
  `Beatmap.player_tracks` (`target` Root when absent; Head and the hands are kept and counted as not
  played); AssignTrackParent stays `track_parents`.
- Lane rotation is the base game's, read in every file form and characteristic (Golden Hour turns a
  Standard map): v2 events 14 (early) and 15 (late) with values 0..7 for -60..60 degrees, and
  Mapping Extensions' 1000..1720 for value - 1360 where it is required in a 360Degree map; v3
  `rotationEvents` (`e` 0 early); v4 each object's `r` (arcs and chains `hr` / `tr`; 4.0.0's
  `spawnRotations` are not read). An object's lane is the sum of every event before its beat plus the
  early ones on it, each a whole number of degrees, unwrapped (a wall takes its start's, an arc and a
  chain's links their head's): `rotation` on every object, `tail_rotation` on arcs. `Beatmap.rotates`
  says some object turns, by lane or by a world rotation other than none.
- Measured over the whole library (two passes each, alternated): 17.4 s with Noodle Extensions read
  against 16.4 s without, the 37 Noodle difficulties 3.6 s against 2.8 s
  (`tests/noodle_maps_test.gd` measures it on every run).

## Timing

### Song clock (`game/clock.gd`)

Song time comes from the audio hardware clock, never from summed frame deltas:
`t = player.get_playback_position() + AudioServer.get_time_since_last_mix() - output_latency + user_offset`,
clamped so it never decreases between frames (Godot "Sync the gameplay with audio and music").
Facts measured on this Mac with Godot 4.7.2 that shape it:
- `AudioServer.get_output_latency()` is always 0 on macOS, so speaker, Bluetooth and OpenLoop
  video latency are uncompensated: the settings carry a user calibration offset. How late the
  player's motion reaches the judging over a stream is swing grace's (see Swing grace).
- `AudioStreamPlayer.seek()` does nothing while paused; resume a seek with `play(t)`.
- Pausing the tree pauses the music unless the player keeps processing.
- `playing` reads false while paused.
- Movie Maker mode renders off real time on the Dummy driver, which mixes one frame's sound per
  frame: the monotonic clock then counts frames, of `Clock.frame_seconds` when it is set
  (tools/chroma_movie.gd) and else of the movie's frame time, so the song, the lights and the
  notes keep step with the movie.

Where the music cannot be the time source (a silent lead-in, the Dummy driver) a monotonic clock
that honours `Engine.time_scale` stands in; under Godot's movie writer it counts movie frames, so
a recorded movie is in step with its song however fast it renders.

### Beats to seconds (`maps/tempo.gd`)

| Map form | Tempo source |
|---|---|
| v2 info + v2 difficulty | info BPM, plus type-100 events (`_floatValue` = BPM, 2.5.0+). Custom `_BPMChanges` are an editor grid only and are ignored; event type 10 is a light, never a tempo change. |
| v2 info + v3 difficulty | info BPM, plus `bpmEvents` (`b`, `m`) |
| v4 info + v4 difficulty | the audio-data file's `bpmData` regions (`si`, `ei`, `sb`, `eb` at `songFrequency`); info BPM outside them |

### Jump (`game/jump.gd`)

An object appears a half jump duration before its time (`jump.half_jump_seconds(njs, song.bpm,
start_offset)`, using the **info BPM for the whole map**, not the tempo at the object) and moves
towards the player at the note jump speed (NJS, m/s). Its depth is
`space.depth_at(object_time, now, njs)` = `HIT_Z - (object_time - now) * njs`: it reaches the hit
plane `space.HIT_Z` (0.9 m in front of the player) exactly at its time, which is when a player
cuts it, and keeps going past the player. A note not cut by its time + 0.15 s is a miss
(the game's `kMissedTimeOffset`), later by the play's swing grace. Kenbu may add its own appear effect; the depth law above is
what keeps cuts in time with the music.

Test values (timing research §10): 120 BPM, NJS 16, offset -0.5 → HJD 1.5 beats, reaction time
750 ms, jump distance 24 m; 142 BPM, NJS 18, offset -0.5 → 1.5 beats, 633.8 ms, 22.817 m.

In a Noodle Extensions map an object with its own NJS or spawn offset has its own jump, the map's
value filling the other, at the info BPM (NoodleMovementDataProvider.cs `InitObject`): the spawner
keeps each object's `half_jumps`, `speeds` and `spawn_times` (time − half jump), and objects spawn in
that order (NoodleObjectsCallbacksManager.cs), however far ahead: Lagtrain's offsets of 150 beats give
62 s half jumps, so its train car is in flight before the song starts and the first frame places it
mid-path. Such an object lives by its own path time `u` (`(t − spawn) / 2h`; a wall's over `2h +
duration`), 0 as its jump starts, 0.5 at its time and 1 at its jump's end, when it goes; a track's
`time` (AnimateTrack) holds `u` instead of the clock, and an object held so goes at the latest a jump
after its jump would have ended. A map's own note or link goes only once judged. The lead-in and the
end of play follow the map's own objects only (`first_spawn`, `last_time`).

## Space (`game/space.gd`)

Metres, Godot axes: the player stands at the rig origin facing −Z, the floor is y = 0. Community
maps are built for 0.6 m lanes and hit heights of 0.85 / 1.40 / 1.90 m for rows 0 / 1 / 2 (a
1.8 m player), so Kenbu uses them: `space.grid_to_world(x, y, z, eye_height)` places a lane x
(0..3 from the left) and row y (0..2 from the bottom; fractional or out-of-grid rows interpolate)
and shifts the grid for the player's height. `space.wall_rect(x, y, w, h, eye_height)` gives a
wall's face (left, bottom, width, height): 0.6 m per lane, bottom 0.1 + 0.6·y, capped at 3.1 m;
walls whose rect has no area (zero or negative width, height or duration occur in vanilla maps)
are skipped. Cut directions map to unit vectors in the XY plane (0 up, 1 down, 2 left, 3 right,
4 up-left, 5 up-right, 6 down-left, 7 down-right, 8 any), rotated counter-clockwise by a note's
`angle`.

A map's lane rotation (360Degree, 90Degree, and rotation events in any characteristic: see "Noodle
Extensions and lane rotation") turns an object's whole path about the player's origin
(`space.lane_turn(degrees)`, clockwise seen from above as maps count): it flies in along its lane and
meets the player `HIT_Z` from the origin, wherever the lane points.

Objects are the size community maps are played at (`game/looks.gd`), with Kenbu's own depths: a
note is a 0.5 m tile 0.3 m deep and a chain link 0.5 × 0.1 m, 0.2 m deep, as the game's note is a
0.5 m cube and its link a 0.5 m slice about 0.1 m thick (ArcViewer's and ChroMapper's models of
them; lanes stay 0.6 m apart, `kNoteLinesDistance` in bs-cordl for 1.40.8). A bomb is a 0.18 m orb,
the game's bomb hit sphere (SimSaber; BeatSaberPlus's NoteTweaker), with spikes to 0.32 m that
never hit, as the game's do not; `game/cutter.gd` judges a blade against that orb.

Notes and chain links are judged as the game judges them, against two hidden boxes turned to the
object's cut direction rather than against their drawn shapes (SimSaber's README, from BeatLeader's
mods; ReBeat's `NoteColliderSize.cs` replaces the same arrow box):

| | Good-cut box: across × along the cut × deep | Bad-cut box |
|---|---|---|
| Arrow note | 0.8 × 0.5 × 1.0 m, its middle 0.25 m towards the player: from 0.25 m behind the note's middle to 0.75 m in front of it | 0.4 m cube on the note's middle |
| Dot note | 0.8 × 0.8 × 1.0 m, placed as an arrow's | as an arrow's |
| Chain link | 0.8 × 0.1 × 1.0 m, placed as a note's | 0.4 × 0.08 × 0.4 m on its middle |

A good cut (see Gameplay) counts anywhere in the good-cut box; any other cut, of the other colour,
too slow or against the arrow, counts only in the bad-cut box; elsewhere the blade passes and the
object flies on. The game's notes take only good cuts in the one box and any cut in the other
(`GameNoteController.HandleCut`'s `allowBadCut`: false from the big box, true from the small one in
the decompiled 1.8.0 game; bs-cordl for 1.40.8 has the same methods). So a good cut lands up to
0.4 m across the cut from a note's centre (0.15 m past its drawn edge), and a blade whose tip stops
0.75 m short of a note's middle still reaches its box; the other colour can clip a drawn tile
between 0.2 and 0.25 m from its centre without a bad cut. The game's link boxes are set in its
assets and are not public (`BurstSliderGameNoteController.SetBigCuttableColliderSize`), so a link's
are an arrow's squashed along the cut as the link's model is the note's cube squashed (0.1 of 0.5
m), at a note's depths. The cutter tests a sweep on planes across the boxes: the note's middle,
whose trace (when the blade reaches it) gives the accuracy, the faces of both boxes, and between
them at most 0.2 m apart. The cut direction is the tip's own motion, as the game takes it (its
`Cutter.Cut` passes the blade top's movement over the frame): a trace across a flying note also
slides along a blade that leans into the swing or points sideways, by up to NJS × tan(lean), which
would judge good swings against the arrow and some swings against it as good. The drawn sizes stay
what community maps are played at.

Blades (`game/blade.gd`) are 1 m light rods from 8 cm ahead of the grip pose, as the game's sabers
are 1 m (ArcViewer's model; SimSaber's tip is the hand pose plus 1 m). A blade follows the
controller's grip pose turned lower about the grip's X axis by the player's `blade_angle` (default
20°). The grip's -Z runs through the fist (OpenXR 1.1, "Standard pose identifiers"), which on Touch
controllers is 60° above the aim pose, where the controller points: Meta's offsets as SteamVR uses
them are aim -39.4° and grip +20.6° about X from the controller's raw pose, and grip forward
measures (0, 0.866, 0.5) in aim space in Unity. The game holds its sabers 20° below the grip on
Touch controllers: 40° above the legacy Oculus controller pose (its Oculus offset
`Euler(-40, 0, 0)` with 5.5 cm along the saber, as BeatSaberMultiplayer and EasyOffset reproduce
it), which is the OpenXR grip turned down 60° (BeatSaberOffsetMigrator); on SteamVR its 1.29.1
offset (-4.3°) puts the saber 16.3° below the grip. These numbers are Quest 2 Touch's; Touch Plus
has not been measured, hence the setting. At 60° a blade points where the controller does.

### Objects in flight (`game/spawner.gd`)

Every object lives in the spawner's arrays by id: the map's own notes (in beatmap order, so a note's id
is its index in `Beatmap.notes`), links, bombs and walls, then the fakes (`real_count` is where they
start; `flags` has FAKE). Per object it keeps its jump, its rest place (`rests`: a note's grid place at
depth 0, a wall's front face's bottom centre, its pivot), static world and local rotation and scale, its
own Noodle paths (`path_first`, `path_slots`), Heck tracks and `flags` (FAKE, UNINTERACTABLE, ANIMATED,
DEFINITE, FRAMED, APPEARS, the NO_BAD_* cuts, LINKED, TIMED, PARENTED, DISSOLVES, ARROW_DISSOLVES).
Each frame runs `spawn_due(t)`, `place(t)` (every pose), the cutter, then `draw(t)` (views and
releases), so a cut object is never drawn once more; `move(t)` is `place` then `draw`.

- **Straight flight.** An object without a rotation, scale, animation, parent or held time flies as
  in any map: at its centre on the hit plane, moved to `depth(id, t)`. Plain maps run only this.
- **Pose** (`_solve`, FRAMED objects; NoteUpdateNoodlifier.cs, ObstacleUpdateNoodlifier.cs,
  AnimationHelper.cs): the rest place plus the flight's depth (`HIT_Z − (1 − 2u)·h·njs` for a note; a
  wall's front face likewise over its jump and duration), plus its offset (its own and its tracks'
  `offsetPosition`, `game/heck/animation.gd`); a definite position replaces the flight, measured from
  the player's origin; then the world rotation (Noodle's `worldRotation` replaces the lane's) times
  its offset rotation turns place and object about the player's origin; the local rotation and the
  scale turn and size the object about its rest place; a track parent's frame (`game/heck/frames.gd`)
  carries it all. `pose_origin`, `pose_x`, `pose_y`, `pose_z` hold the result and `prev_*` the frame
  before (the cutter sweeps between them); the pose leaves out the cut direction's roll (`rolls`) and
  Kenbu's appear effect. `pose(id)` and `previous_pose(id)` serve every object, `pose_at(id, t)` and
  `hit_pose(id)` any time on a planning copy of the tracks (autoplay), `flight_axis(id)` the way a path
  runs, `dissolves`, `arrow_dissolves` and `cuttable` (interactable 1 or more) this frame's values.
- **Rest heights.** Every note, bomb and link of a Noodle map rests at Noodle's row height
  (`space.noodle_row_height`: 0.525·row + 0.858 m plus the player's shift, SpawnDataManager.cs), so
  scenery built of notes and walls lines up; a Noodle wall (`space.noodle_wall`) keeps its bottom below
  the floor and its `size` height uncapped, and may reach the other way for a negative size.
- **Cost.** What only its flight moves takes a multiply a frame, a definite position that never moves
  is placed once, a dissolve only its own path drives is sampled straight from it; the rest go through
  `animation.gd`. At Lagtrain's densest second (281 objects, 276 of them fakes) placing and drawing
  take about 0.75 ms a 90 Hz frame on this Mac, headless. Pools are sized from every object's life,
  fakes included, warmed at setup (each view meets every look and value once, so the renderer never
  makes room in play), and never resize.
- **Look.** Kenbu's appear effect (unfold, swell, rise, flare) plays only for what the map does not
  stage itself: not for fakes, dissolving or definite objects, or `spawnEffect: false`. A note's flare
  runs on its own clock (`born` against the material's `now`), so it plays in any direction.
  Dissolve is Kenbu's own: a noise cutout with a thin glowing rim on notes and bombs
  (`note.gdshader`, `bomb.gdshader`, `glow.gdshader`), the arrow's on its own mark material
  (`Looks.mark_cutout`); walls and arcs fade. A dissolve reaches the shaders only when it moves by
  more than 1/255 or reaches an end, and a part dissolved away is not drawn.
- **Fakes** fly and are drawn, never judged; one alive before the song starts flies from the first
  frame, and `skip_to(t)` leaves the map's objects due before `t` unplayed but still flies the fakes
  alive then (Bad Habits' moon).
- **Lane yaw** (`lane_target`, `lane_yaw`, `lane_times`, `lane_targets`, `headings`): see "Rotation and
  the play frame".
- Not reproduced: the game's gravity rise, the note's turn towards the player, `flip`, the move-in.
  Every note, bomb and link flies at its rest height, with or without `disableNoteGravity`
  (`Noodle.NO_GRAVITY`, whose shorter rise from the note's own row is not played either).

## Gameplay (`game/`)

`game.gd` (Node3D):
- `func start(song: Song, difficulty: Difficulty, beatmap: Beatmap, audio: AudioStream, rig: Node3D, options: Dictionary) -> void`
  with `options` keys `autoplay: bool`, `no_fail: bool`, `latency_offset: float` (seconds),
  `player_height: float` (metres, eye height), `blade_angle: float` (degrees the blades point below
  the grip poses, 0 when absent; see Space), `hit_volume: float` (0..1, the judgement sounds;
  `Sfx.DEFAULT_VOLUME` 0.8 when absent), `reduce_flashing: bool` (the world's lights and the arcs'
  flow), `ride: int` (one of `game/heck/frames.gd` `Ride`, `FULL` when absent), `turn_lanes: bool`
  and `ride_fade: bool` (see Rotation and the play frame), `swing_grace: float` (seconds, see Swing
  grace; 0 when absent or negative, at most `Cutter.MAX_GRACE`, never under autoplay).
- `func start_over_frames(...)`, the same arguments, with the game in the tree: the same play built
  one step a frame (the looks, the spawner's plans, its views, the play frame, a Vivify map's
  scene, autoplay, the HUD, the blades, the cutter, then the world's `begin_song` on a frame of its
  own). The spawner's and the arcs' plans and the scores of a perfect run are worked out on a worker
  (`_plan_play`: data only, the arcs' node made out of the tree), and so is autoplay's plan (it reads
  only the spawner's plans, which nothing changes until the play begins); the step after each waits
  for it. On Paradise ExpertPlus (1267 arcs) the plans took 16 ms and the HUD step 9 ms of a frame;
  now no step takes over 5 ms. The game stays hidden until it begins, then `signal built`.
  `is_building()`.
- `func play_frame() -> Transform3D`, `func lane_frame() -> Transform3D`, `func lane_yaw() -> float`:
  where the map has the player, that frame turned to the lanes, and the turn alone (world space,
  radians about up); identity and 0 in a map that neither moves the player nor turns its lanes.
- `func pause() -> void`, `func resume() -> void`, `func is_paused() -> bool`.
- `signal finished(result: Dictionary)` when the song ends or energy runs out, with keys
  `score`, `max_score`, `accuracy` (0..1), `rank` (`"S"`, `"A"`, `"B"`, `"C"`, `"D"`, or `"F"` when
  failed), `max_combo`, `hits`, `misses`, `bad_cuts`, `bombs_hit`, `failed`, `full_combo`.
- `signal judged(id: int, kind: int, hand: int)` for every note, chain link and bomb judged, in the
  order the score takes them and after it has: the spawner's object id, a `game/cutter.gd`
  `Judgement` (`GOOD`, `BAD`, `MISS`, `BOMB`) and the blade that cut (0 left, 1 right, -1 for a
  miss). The cutter reports through its `judged` Callable, which the game points at the signal.
- `func song_time() -> float`, `func score() -> Score` (`game/score.gd`, to read), `func beatmap()
  -> Beatmap`. The blades get the play's `options` in `setup` (a custom saber's `saber_dir`).

Rules (Kenbu's own; the numbers and `max_score` live in `game/rules.gd`, which both the game and
`maps/stats.gd` use):
- A good cut: the blade of the note's colour passes through the note's good-cut box (see Space)
  fast enough (tip speed ≥ 1.5 m/s), the tip moving within 60° of the arrow (any direction for dot
  notes and chain links). Any other cut is a bad cut only inside the note's smaller bad-cut box.
- Score per good cut out of 100: 60 for the cut, up to 25 for swing speed, up to 15 for how
  close the blade passed to the note's centre, none from 0.3 m (the game's
  `kMaxDistanceForDistanceToCenterScore`). Chain links score 20 each.
- Multiplier ×1, ×2 from 4 in a row, ×3 from 12, ×4 from 24; any miss, bad cut or bomb resets
  the run and the multiplier.
- Energy 0..1, starting at 0.5: good cut +0.01, miss −0.10, bad cut −0.08, bomb −0.15, head
  inside a wall −1.0 per second. Zero energy fails the song unless `no_fail`.
- Rank by score / max score: S ≥ 0.9, A ≥ 0.8, B ≥ 0.65, C ≥ 0.5, else D.
- Blades touching each other (axes within 3 cm, `game/clash.gd`), or passing through each other
  between two frames (caught from the two poses, as the cutter sweeps them), knock both
  controllers (amplitude 0.9) and buzz (0.35) while they stay together, through 80 ms pulses
  renewed every 60 ms; one-blade maps and autoplay have none.
- Clash sparks (`game/sparks.gd`, `game/fx/clash_spark.gdshader`): a burst where the blades meet or
  cross (9-24 shards by closing speed, at most one burst per 0.15 s) and a stream while they stay
  together (60/s, 120/s while grinding), white-hot cooling to a colour between the two blades, from
  one fixed 160-shard MultiMesh whose flight runs on the GPU from song time; fewer and softer
  under `reduce_flashing`.

### Swing grace (`game/cutter.gd` `grace`, `xr/stream_latency.gd`)

Streamed to a headset, the picture the player cuts at is older than the poses the blades get. OpenXR
hands the game poses predicted for the frame's display time, but over OpenLoop they are extrapolated
from a tracking sample tens of milliseconds older than that moment, so a swing timed to what the
player saw reaches the cutter late; at NJS 18, 56 ms is a metre of flight, enough for the note's
good-cut box to be past the blade's base. Measured on a Quest 3 over USB networking at 90 Hz:
frame start to encoded about 28 ms, decode 10 to 11 ms, frames shown about 24 ms after the 40 ms
OpenLoop then predicted, tracking samples about 11 ms old on arrival and stamped about 19 ms ahead.
OpenLoop now learns its display latency from the headset (its docs, "Time") and keeps how far its
poses can lag the picture, `pose_lag_ms` (about 56 ms there), in a latency file.

The cutter takes `grace` seconds (0..`MAX_GRACE`, 0.15 s, the miss window): a swing that misses a
note or link where it is may cut it as it stood up to `grace` earlier. After the object itself, copies
of it taken back along its flight by up to `grace` (at most `GRACE_SPACING`, 0.25 m, apart; a framed
object's pose moved back along its flight axis at its speed) are tested, first hit wins, for good cuts
only: a swing that would be a bad cut, and every bomb, are judged where the object is, so grace never
costs the player. The cut scores as usual and its pieces fly from where the object is drawn. A real
note or link is missed `MISS_SECONDS + grace` after its time, and the play runs that much longer after
its last object. The head is inside a wall only while it is inside both the wall and its copy `grace`
earlier, so inside the whole way between. With `grace` 0, judging is exactly as without it.

The settings' "Swing grace" (`swing_grace_ms`) is Automatic by default or 0 to 150 ms by hand.
Automatic is resolved at each song's start by `main.gd` through `rig.input_lag()`: 0 on the desktop
and on any runtime but OpenLoop (`XRRuntimeName`; a runtime that renders where it tracks predicts
poses for when they are seen); on OpenLoop, the latency file's `pose_lag_ms` when it is a version 1
`openloop-latency` file written in the last 5 s (`OPENLOOP_LATENCY`, else `~/Library/Application
Support/OpenLoop/latency.json` on macOS and `$XDG_STATE_HOME/openloop/latency.json`, default
`~/.local/state`, elsewhere), at most 0.15 s, else the 56 ms measured above.

### Turned, moved and fake objects: judging and autoplay (`game/cutter.gd`, `game/autoplay.gd`, `game/autoplay_frames.gd`)

Noodle Extensions and lane rotation, judged and played as the mod and the game do (Heck `3bbcaf67`,
MIT; the files cite the classes they follow):
- **Each object in its own frame.** An object the spawner poses itself (`FRAMED`: a lane or world
  rotation, a local rotation or scale, an animation, a definite position, a held path time, a track
  parent) is judged where it is drawn. Over each step of a sweep, the blade's ends at either end of
  the step go through the inverse of the object's pose then (between the spawner's last two `place`
  poses: origin lerped, rotation slerped, scale lerped) and the plain tests run on the object at the
  origin, standing still: its good- and bad-cut boxes or a bomb's orb turn, move and scale with it,
  as the game's colliders are children of the note's transform (heckdocs: `scale` "will affect the
  hitboxes"), and the blade's thickness scales with it. The cut direction is the tip's motion turned
  into that frame, scale and all (NoteBasicCutInfoHelper.GetBasicCutInfo takes the note's
  transform); the speed is the tip's own; the distance from the centre is given in world metres, as
  the game measures it (NoteCutInfo.cutDistanceToCenter): the distance in the frame divided by how
  much the frame's scale across the face stretches the cut plane's normal. An object further from
  the blade than 2.5 m times its largest scale is not tested. Every other object keeps the analytic
  test, judgement for judgement as before. A cut's pieces take the object's frame and its speed down
  its path (`game/debris.gd`).
- **Who is judged.** A fake (`Spawner.FAKE`, ids from `real_count`) never scores, sounds, buzzes or
  misses; an interactable fake note, link or bomb is cut for show, its halves or burst and nothing
  else (FakeNotePatches.cs). Nothing whose `interactable` is under 1 now (`Spawner.cuttable`, which a
  static `uninteractable` sets) is touched, and a real note or link that cannot be is still missed,
  as the game counts it. The head meets only real walls that are neither uninteractable nor under 1
  `interactable` (FakePatchesManager.BoundsNullCheck, ManagedActiveObstacleTracker.cs); a framed wall
  in its own frame, its box `[-w/2, w/2] x [0, h] x [-length, 0]` from its pivot (the front face's
  bottom centre), the head's 0.1 m reach scaled with it; a negative size reaches the other way.
- **Noodle's other rules.** `disableBadCutDirection`, `disableBadCutSpeed`, `disableBadCutSaberType`:
  a cut that fails a check the map switched off is no cut, whatever else it fails, and the note
  flies on (GameNoteCutNoodlifier.cs SkipBadCuts). `link`: cutting a note cuts every note of its link in
  flight with the same outcome, speed and direction (NoteLinker.cs), scored in time order. `time`: a
  real note whose track holds its path time is missed only when that time has run past its beat by
  the miss window (NoteJumpNoodlifier.cs NoteMissedTimeAdjust); `Cutter.setup`'s `beatmap` gives the
  cutter the map's track animation for it.
- **Autoplay** aims at real notes and links that are not uninteractable. `autoplay_frames.gd` takes
  each one's pose at its beat (`Spawner.hit_pose`, in the play frame's space then) and works out the
  yaw its pass is planned along: the yaw its flight comes in along (a flight steeper than 70 degrees
  keeps the yaw before it), or the yaw its face looks out along when that is more than half a degree
  off its static flight (a track's `offsetWorldRotation`, a local yaw, a ride that turns the player
  under notes it does not carry), so the pass meets the boxes square; and its centre, depth and cut
  direction in the frame turned by that yaw (`plan_centres`, `plan_cuts`, `plan_depths`); objects due
  together for one hand take the first one's yaw. `autoplay.gd` plans on
  those numbers exactly as on a plain map's places, each pass at its target's depth. Its output is
  turned back by `frame(hand, t)`: the pass's yaw (between passes the yaw eases with smoothstep as the
  hand eases), after the target's motion beyond the straight flight the plan assumes, F(t) F(T)^-1
  T(-axis speed (t - T)) with the axis it was planned along, sampled at setup every 10 ms over the
  80 ms either side of the beat for targets that are turned, animate, hang under a parent or ride and
  move there (every fourth sample is looked at
  first: most animated notes only dissolve), so a note the map moves through its beat (Lagtrain's LU2
  notes hop 0.15 m on every beat) is still met dead centre. `body_turn(t)` is the
  circular mean of where `frame` turns each hand with passes, for a body that follows them. With the beatmap
  (`Autoplay.setup`'s `beatmap` and `ride`), a map that moves the player is planned in the play
  frame's space: `sample` gives poses in that space, and `play_frame(t)` takes them into the game's,
  where the game places the drawn blades and the cutter judges them. A map that neither turns nor
  moves anything is planned and played as before.

### Arcs (`game/arcs.gd`, `game/arc_curve.gd`, `game/fx/arc.gdshader`)

The spawner builds `arcs` at setup and drives it from `spawn_due` and `move`. Arcs are not in its
id arrays, so the cutter and autoplay never see them. Notes are added first and in beatmap order,
so a note's spawner id is its index in `Beatmap.notes`, which is how an arc follows its head note.
- Path (`arc_curve.gd`): ArcViewer's reconstruction (ArcManager.cs, AllPoland/ArcViewer@a7b2d984);
  the game's curve code is not public.
  - A cubic Bézier from head to tail. The head's control point lies 2.5 m × its multiplier along
    the head's direction, and the tail's 2.5 m × its multiplier against the tail's direction, each
    at its own end's depth, so the curve leaves the head and enters the tail across the track. A
    dot end pulls nowhere.
  - The tail lies (tail time − head time) × NJS further down the track.
  - An end on an object starts 0.225 m from its centre along the swing (half the game's note size,
    `kDefaultGameNoteSize` 0.45): past the head note in its cut direction, short of the tail note.
  - An arc whose tail comes first runs from its tail.
  - Mid-anchor: when head and tail share a lane and their directions lie on one line, the curve
    passes through a middle point 2.5 m out, a quarter turn from the head's direction (clockwise
    or counter-clockwise as the player sees it; no offset from a dot). It is two cubic halves whose
    middle controls reach 0.15 of the length along the track, and 0.25 of the control spread across
    unless the end controls reach alike. One library arc has one that takes effect.
  - Every path is kept as two cubic halves sharing their middle point, seven points in all;
    without an anchor it is the cubic split at its middle. `arc_curve.gd` and the shader evaluate
    it the same way.
  - Kept above the ground: the game stands the player on a platform raised over open space, so
    its arcs swing down below the platform in view, but Kenbu's ground (`game/world.gd`) lies at
    the player's feet and would cut them off. A path whose spine would dip under
    `FLOOR_CLEARANCE` (0.15 m: the ribbon's half width and a margin) has every point's height
    drawn towards the straight line between its ends by the one share that brings its lowest
    point (64 samples) to it, or to its lower end when that lies lower. Heights are linear in the
    points, so the dip only gets shallower: ends, sideways course and depths are kept, and it still
    leaves and enters its ends the same way. A Noodle Extensions map's paths are left as built (it
    moves their frames). As the reconstruction builds them, 2,991 of the library's 9,989 arcs
    reach below 0.15 m, and 2,464 of the 6,370 outside Noodle maps (39%) dip under the ground
    itself, as far as 1.9 m; `tests/arcs_test.gd` holds every library arc clear of it.
- Motion:
  - An arc moves as one piece, its earlier end at `space.depth_at` of that end's time, so both
    ends ride with their notes (which never move sideways: they unfold in place).
  - It appears with its earlier end, half a jump early. Parts further than 0.8 of the half jump
    distance ahead of the hit plane are hidden (ArcViewer's fade distance), fading in over 2 m,
    which covers the stretch where notes are still unfolding.
  - It fades out over 0.3 m past the hit plane and is then released.
  - An arc whose head lands on an object shows as it arrives, brightening from 45% as its head
    comes in. An arc with nothing at its head stays hidden until its head passes the hit plane,
    then fades in over a quarter of its length (ArcViewer; the game's `SliderIntensityEffect.Init`
    takes a `startVisible` flag).
  - An arc whose head note is missed dissolves over 0.25 s (the game's
    `SliderController.HandleNoteWasMissed`; its duration is not public).
- Drawing: one shared strip (2 × 48 segments) per play. Per arc, a pooled `MeshInstance3D` whose
  instance uniforms carry the seven points, the colour and the fade state, with a `custom_aabb`
  from the points (a cubic stays in its points' hull). The vertex shader bends the strip along the
  path and turns it to face the main camera (`MAIN_CAM_INV_VIEW_MATRIX`, the same for both eyes).
  The pool is sized at setup to the most arcs ever in flight plus 4; each frame sets one position
  per arc in flight and the material's song time, and allocates nothing. At the library's densest
  arc map (Paradise ExpertPlus, 1,267 arcs, up to 45 in flight, 49 ribbons) the arcs take 1.6 µs of
  CPU per 90 Hz frame on average.
- `reduce_flashing`: `arcs.reduce_flashing` stops the light flowing along the ribbons. `game.gd`
  sets it from its options; arcs built without a game read the player's setting from the world
  (`game/world.gd` `reduce_flashing`) when they enter the tree.
- Noodle Extensions (SliderInitNoodlifier.cs, SliderUpdateNoodlifier.cs): an arc's ends rest at
  Noodle's row heights and take their `coordinates` / `tailCoordinates`; its own NJS and offset time
  its jump and set how far apart its ends lie. An arc turned by its lane or a world rotation, or moved
  by its own or its tracks' animation or a parent, is placed in its own frame: the parent's, the world
  rotation (with its offset), its offset and the earlier end's depth, then its local rotation and
  scale; a definite position places that frame unturned. Its path time is Noodle's, over 0.75 of its
  jump and its length. Its fades go by its flight (the shader's `flight`: the earlier end's depth),
  not its turned world depth; a dissolve fades it. An arc whose ends lie on different lanes (v4 `tr`)
  is drawn in its head's.
- Not reproduced: the game's control-point length scaling with the notes' distance (its value is
  not public; ArcViewer's constant 2.5 m is used), the pull of an arc onto the blade, and the dip in
  brightness when the head is cut. The appear and pass fades keep the map's jump for an arc with its
  own.

### Judgement sounds (`game/sfx.gd`, `game/sfx_synth.gd`)

Every judgement is heard, at the place it was made. The sounds are Kenbu's own, synthesised once
per run from sines and filtered seeded noise (`sfx_synth.gd`: `samples(kind) -> PackedFloat32Array`,
`stream(kind) -> AudioStreamWAV`, 44.1 kHz 16-bit mono); nothing is sampled or recorded, so there is
no licence to record, and the credits page says so.

| `Sfx.Kind` | When | Sound |
|---|---|---|
| `PERFECT` | a good note cut scoring ≥ `Sfx.PERFECT_SCORE` (95 of 100) | bright knock under a short glassy ring, 0.40 s |
| `GOOD` | a good note cut scoring 80 to 94 | dry tick over a falling knock, 0.14 s |
| `WEAK` | a good note cut scoring < `Sfx.WEAK_SCORE` (80): a badly made cut | the knock alone, lower and muffled, no tick, 0.16 s |
| `BAD` | a bad cut of a note or link (the wrong colour, against the arrow, too slow) | dull detuned buzz, 0.28 s |
| `MISS` | a note or link passes uncut | soft low breath that swells in, 0.36 s, the quietest |
| `LINK` | a good chain-link cut | tiny high tick, 0.06 s |
| `BOMB` | a blade touches a bomb | thump with a falling rumble, 0.60 s |

- `Sfx.cut_kind(points)` maps `Rules.cut_score` to `PERFECT`, `GOOD` or `WEAK`. 95 points is a
  full-speed swing (tip ≥ 4 m/s) within about 0.11 m of the note's centre, or a centred swing of at
  least 3.5 m/s. Under 80 is less than half of the 40 points speed and accuracy add: a slow swing
  that also passed off the centre (2 m/s and 0.2 m off scores 70); a full-speed swing is never weak.
- `game.gd` creates one `Sfx` (a Node3D child) per play, sets `volume` from `options["hit_volume"]`
  and assigns it to `cutter.sfx`. The cutter calls `sfx.play(kind, at, song_time)` once per
  judgement in the same step it scores, autoplay included; a null `sfx` judges in silence.
- Playback: a fixed pool of `Sfx.VOICES` (16) `AudioStreamPlayer3D`, the newest sound taking the
  oldest voice; nothing is created after startup. Distance attenuation and the distance low-pass
  are off, so a judgement is equally loud anywhere and its place is heard as panning. Each play is
  detuned by up to 3%. A second miss within `MISS_GAP` (0.07 s of song time) is silent, so a row or
  chain going by is one breath.
- Bus: `SFX` (`Sfx.ensure_bus()`, created on demand, sends to Master, with a hard limiter at
  -1 dB), separate from `Music`, so the environment's spectrum never hears the hits. `Sfx.volume`
  (0..1) is the bus volume; 0 mutes it and plays nothing.

## UI (`ui/`)

Control scenes sized for a 1600×1000 canvas, used directly on the desktop and inside an
`xr/panel.gd` in VR. The Mac window is resizable and scales its 2D content with it
(`canvas_items` stretch, `expand` aspect) while 3D renders at the window's resolution; F11 or
Control-Command-F (and the window's green button) toggle fullscreen, for recording gameplay.
- `menu.gd`: a top bar switching five pages (`PAGES`: songs, BeatSaver, models, settings, credits;
  `show_page`). The songs page: the song list (cover, title, artist, mapper; search; sort by title,
  artist, mapper, BPM, length or date added) and the selected song's details: the cover as a hero
  and as a blurred backdrop, an accent colour taken from the cover (`ui/art.gd`, on a worker) that
  tints the page, contributors with their icons, custom characteristic labels and icons,
  characteristic and difficulty pickers, the full stats, requirement badges, the best score, Play,
  and Delete, which asks "Move … to the Trash?" in place of Play before it emits
  `song_delete_requested(song)`; `main.gd` `delete_song` moves the folder to the macOS Trash
  (`OS.move_to_trash`, only a folder inside the songs folder), drops it with `remove_song` (the
  next song in the list is selected) and has the BeatSaver client reread what is installed.
  Titles step down through `TITLE_SIZES` to fit one line; Japanese, Chinese and Korean text falls
  back to system fonts that have the glyphs; the details scroll without a visible bar. Previews the
  song from its preview start. API: `set_songs(songs)`, `add_song(song)` (replaces one with the same
  id and keeps the selection), `set_music(music)`, `set_beatsaver(client, songs_dir)` (called again
  after every scan), `set_xr(xr)`, `remove_song(song)`, `previewed_avatar()`, `preload_pages()`
  (`main.gd` calls it after a scan: the BeatSaver page's, the models page's and the BeatMods
  client's scripts are read on loader threads, so opening a page does not compile them in its
  frame, and a page opened before its script is read is built once it is); signals
  `play_requested(song, difficulty)`, `song_installed(folder)`, `settings_changed`,
  `songs_dir_changed`, `song_delete_requested(song)`, `avatar_preview_changed`.
- `results.gd`: `func show_result(song, difficulty, result: Dictionary, best: Dictionary) -> void`;
  `signal retry`, `signal back`.
- `pause.gd`: `signal resume`, `signal restart`, `signal quit`.
- `settings.gd` (`user://settings.cfg`): `songs_dir`, `latency_offset_ms`, `player_height`,
  `blade_angle`, `no_fail`, `autoplay_desktop`, `reduce_flashing`, `music_volume`, `hit_volume`
  (0..1, default 0.8, the judgement sounds; passed to the game as `hit_volume`), `last_song`,
  `last_characteristic`, `last_difficulty`, `song_sort`; `game_options(xr)` builds the game's
  options. `latency_offset_ms` is added to song time: a positive value makes notes arrive earlier
  (for the stream's video delay in the headset), a negative one later (for wireless audio).
  `blade_angle` (degrees, default 20, -30 to 80 on the settings page in 1° steps) turns the blades
  lower than the grip poses (see Space), for the player to tune in the headset.
  `swing_grace_ms` (`SWING_GRACE_AUTO` -1 for Automatic, the default, else 0 to 150; the settings
  page's "Swing grace" stepper `SwingGrace` goes Automatic, 0, then 10 ms steps) is passed as
  `swing_grace` in seconds, negative for Automatic, which `main.gd` resolves (see Swing grace).
- `settings_screen.gd`, `credits.gd`: the settings and credits pages. Under Sound the settings page
  has a "Hit sounds" slider (`HitVolume`, `set_hit_volume(value)`, 5% steps, "Off" at 0) beside the
  menu music's; a change applies from the next play.
- `scores.gd` (`user://scores.json`): best result per song id, characteristic and difficulty.
- `icons.gd`: Lucide icons from `addons/lucide/icons`, rasterised at runtime (no editor import).

### Rotation and the play frame (`game/play_frame.gd`)

A map can turn its lanes around the player (360Degree, 90Degree, rotation events in any
characteristic, Noodle `worldRotation`) and can move the player through its world (Noodle
`AssignPlayerToTrack`). `play_frame.gd` (Node3D `PlayFrame`, a child of the game) answers both, as
pure functions of song time: seeking and restarts need nothing, and a map with neither builds
nothing and stays at identity.

- **Lane yaw.** The spawner works it out from its objects (`spawner.gd` `lane_target`, `lane_yaw`):
  the lane target is the heading of the latest of the map's own objects in flight, its lane or the
  heading of its Noodle world rotation, set as the object appears, half a jump (its own, when Noodle
  gives it one) before its time, which is what lets the player turn in time. Fakes never lead, an
  object flying steeper than 70° has no heading, and each target is unwrapped against the one
  before (the short way round). The lane yaw is the target's mean over the last 0.4 s
  (`LANE_SECONDS`), from prefix sums built at setup: a step of any size becomes one turn at constant
  speed, and a stream swept round note by note one smooth turn. `play_frame.gd` reads it each
  frame; `lane_yaw()` is Godot's (radians about up), `lane_degrees()` counts as maps do (clockwise
  seen from above).
- **What turns.** The runway and the HUD are children of `PlayFrame/Lane`, which takes the lane yaw.
  The fixed spectator cameras and the panels stand in the same frame. Kenbu's world and a Chroma
  stage stay where they are: a fixed horizon is what keeps turning comfortable. The headset player
  turns their body, as the maps expect; with "Bring the lanes to me" (`turn_lanes`, headset only,
  off by default) the rig takes the lane yaw instead and the world swings round a player who never
  turns. The desktop preview's stand-in head looks down the runway.
- **The ride.** The player's frame is `frames.gd`'s (`PlayerTrack.cs`, v2 and v3) under the setting
  "Ride with the map": Full (the desktop preview always), Without turns (the headset's default: the
  frame's place without its rotation) or Off. The `PlayFrame` node sits at that frame; each frame,
  before the blades take their grips, the game hands it to the rig (`set_play_frame`), and gives the
  play space back when the play ends. What the map hangs on the player's track rides with the
  filtered frame (`frames.gd` `correction`), so it stays with the player in every setting; the game
  passes the setting to the spawner's own `frames`.
- **Swings.** A blade's tip velocity is measured against the play frame (`carried`): however the map
  carries or spins the player, the speed and direction judged are the hand's own, as Noodle rates
  swings in the player's space (`SaberPlayerMovementFix.cs`). Contact is tested in the world.
  Autoplay's blade poses are planned in the play frame (the game gives `Autoplay.setup` the beatmap
  and the ride) and drawn through it, as the cutter judges them.
- **Fade.** With `ride_fade` (headset only, on by default) a dark shell around the eyes, on the
  headset-only layer, covers a frame that jumps more than 5 m at once and fades in while it moves
  faster than 20 m/s. It is centred on the eyes after the rig has taken this frame's place
  (`cover_eyes`): the head rides with the rig, so before that it is still where the last frame left
  it. A pause lifts it at once, as nothing moves to clear it and the pause panel would stand behind
  it.

Settings (`ui/settings.gd`, section "Comfort" of the page): `ride`, `ride_fade`, `turn_lanes`.

Tools: `tools/noodle_shot.gd` pauses the autoplay preview (`main.gd`) at song times and saves stills in
the spectator's views and two of its own that stay level with the world (`top`, `high`), printing per
moment the objects in flight (the map's own and fakes), the lane yaw, the play frame, the spawner's
place and draw time and the score; a stretch `a..b` plays on, and under Movie Maker mode leaves a
movie (`tools/chroma_movie.gd` serves the same purpose for Chroma).

## XR (`xr/`)

- `rig.gd` (Node3D): with OpenXR initialised it builds a SubViewport (`use_xr`, updated every
  frame, the 3D listener) holding `XROrigin3D` + `XRCamera3D` (cull mask `Layers.HEADSET_MASK`) +
  two `XRController3D` (trackers `left_hand` / `right_hand`, pose `grip` for blades, which point
  lower than it by the blade angle; see Space) plus two aim nodes (pose `aim`) for pointing, and
  copies the root-only rendering settings onto it (MSAA, screen-space AA, TAA, debanding,
  occlusion culling, LOD threshold, VRS mode, the positional shadow atlas). Otherwise the head is
  a camera-less Node3D that `main.gd` poses (`pose_head`) and the hands are fixed nodes; the
  window's picture is always the spectator's (see Spectator). API:
  `is_xr()`, `head()`, `head_height()`, `pose_head(pose)`, `origin()` (the play space),
  `set_play_frame(frame)` (puts the play space at a world transform for a map that moves or turns
  the player; head, hands, the player's measure and a recentre work inside it and are untouched),
  `grip(hand)`, `aim(hand)`, `controller(hand)`, `has_tracking(hand)`, `refresh_rate()`,
  `xr_viewport()`, `haptic(hand, amplitude, seconds)`, `input_lag()` (seconds of Automatic swing
  grace, see Swing grace; it reads a file, so between songs only); signals `focus_lost`, `focus_gained`,
  `menu_pressed`, `recentered`. `refresh_rate()` falls back to the period xrWaitFrame reports when the runtime
  has no XR_FB_display_refresh_rate (OpenLoop: 90 Hz). Recentres with
  `XRServer.center_on_hmd(RESET_BUT_KEEP_TILT, true)` on `pose_recentered` (Stage reference
  space); Godot emits that after posing the XR nodes, so the rig poses the head and controllers
  again before it emits `recentered`, and listeners see the recentred frame.
- The UI is told whether it is in a headset (`menu.set_xr`), it never reads `root.use_xr`.
- `panel.gd` (Node3D): shows a Control in a SubViewport on a quad. In VR a laser from either aim
  pose drives it with `push_input` (trigger = click, thumbstick = scroll); on the desktop the
  Control is shown on a CanvasLayer and the mouse works natively.
- Panels stand at one fixed spot of the play space (`main.gd` `_panel_place`): ahead of its centre
  along -Z, the way notes arrive, at the eye height first seen, so every screen appears in the same
  place. Only a recenter, which moves the play space onto the player, moves them. In a song the
  spot is taken in the game's lane frame, so the pause panel appears ahead of a player the map has
  carried or whose lanes it has turned.

Engine facts this relies on (Godot 4.7.2, verified): pose names `aim` / `grip` and trackers
`left_hand` / `right_hand`; `trigger_haptic_pulse` needs all five arguments; `is_button_pressed`
on a float action is true for any non-zero value, so triggers are thresholded; physics picking
is off in stereo, so pointers cast their own ray; `push_input` is main-thread only; OpenXR can
only start at launch, and `xr/openxr/startup_alert` is off so a failed start never blocks on a
dialog. On Metal the Mobile renderer aborts (a 2D view of a multisample array texture) when it
copies the depth texture of a multiview MSAA picture, and once any shader has read the depth
texture it copies it every frame; `depth_msaa_guard.gd` turns MSAA off on the headset's viewport
from the first such shader on (`content/shaders.gd` and Vivify's depthTextureMode report them).
In a multiview pass each eye's PROJECTION_MATRIX carries its offset from the views' shared camera,
so kenbu-shader measures the near and far planes from the eye. `tools/vr_shot.gd` renders a song
through a stand-in two-view headset (`tools/stereo_xr.gd`) to catch such faults on the desktop.

## Visual identity

Kenbu's own look; nothing is taken from any other game:
- Palette: left blade "ember" `#ff6b35`, right blade "tide" `#2ec4ff`, walls "veil" `#c9b8ff`,
  bombs "void" `#1a1022` with a `#ff2e88` core, background deep indigo `#0b0e1a`. Map colour
  overrides replace the blade and wall colours.
- Notes are blocks (0.5 m across, 0.3 m deep) with every edge and corner smoothly beveled
  (7 cm, `Meshes.beveled_box`; chain links 3.5 cm) and a rim light. The cut-direction mark is
  the player's chosen design (keep it): a flat, wide, plain white isosceles triangle, 0.6 x 0.2 of
  the tile, on the half of the face away from the cut, its apex 0.05 of the tile short of the
  centre, pointing the way to swing; "any" notes show a filled white disc 0.3 of the tile across; notes and links unfold from a sliver as they
  arrive, bombs swell, walls rise from a slit. Chain links are slim slivers (0.5 × 0.1 m); bombs are
  dark orbs (0.18 m radius) with spikes; walls are a single glass box with glowing edges; blades are 1 m
  light rods with a pointed tip, a guard, a glow and a trail, held below the line of the fist by
  the blade angle. Sizes follow what community maps are played at (see Space); the shapes are
  Kenbu's. A cut leaves smaller halves, a slash of light, a burst of sparks and a dust
  of motes that falls for about a second.
- Arcs are soft ribbons 18 cm wide in their note's colour (the map's overrides apply): a
  translucent band with soft edges and a white-hot spine, drawn additively and softening at both
  ends, with a gentle light flowing from head to tail.
- The world: a night runway under an eclipsed moon, with fans of light behind it, halo arcs,
  standing blades of light on either side, floating crystal shards and an aurora, all lit by the
  map's light show and moving with the music (see Environment).
- The HUD: two plates beside the runway (multiplier steps, combo and energy on the left; score,
  accuracy, rank and time on the right) and an energy line across the floor.

## Tests

`scripts/test.sh` parses every script headless, then runs each `tests/*.gd`:
- `maps_test.gd`: loads every map in `SONGS_DIR` (default `~/projs/bs-levels`); every difficulty
  must load; counts match BeatSaver's definitions and every object's time matches an independent
  timing implementation; plus synthetic odd v2, v3 and v4 files.
- `lights_test.gd`: lighting and environment colours, from library maps and synthetic files.
- `chroma_maps_test.gd`: Chroma and Heck data as the loader reads it: the research's vectors (every
  Heck easing, point definition, Unity HSV and Euler conversion, and the AnimateTrack, light, laser,
  ring, environment and event-box inputs parsed to their documented values), odd v2, v3 and v4 files
  with their warnings, values read by hand from the library, and every library difficulty against an
  independent reading of its raw custom data (`CHROMA_COUNTS_OUT=<file>` writes those counts for
  comparing with the research census).
- `noodle_maps_test.gd`: Noodle Extensions data and lane rotations as the loader reads them: odd v2,
  v3 and v4 files (every key with partial, null and bad values and their warnings, fakes both ways,
  player tracks, Noodle's track and path properties, rotation events of every form); the research's
  rotation, flag, wall, jump and player-spin vectors; values read by hand from the library (Lagtrain,
  Golden Hour, That's Life, the built-in 360 and 90, Turret Orchestra); every difficulty's lanes and
  every Noodle difficulty's places against an independent reading of its raw file; and the library's
  loading time with Noodle read and not.
- `chroma_lights_test.gd`: the research's vectors run through the code (13 Chroma light scenarios,
  Unity's HSV, laser rates, ring propagation for prop 1, 2.5 and 0.5 and the approach, zoom, event-box
  filters, beat steps, distributions, the worked colour box and the base game's easings); Chroma's
  tables and RegisterIndex (Fatal's copied tubes); a chase in 33321 through the loader; Magic's event
  boxes; track and path colours; a tinted note and a blade taking its colour; reduce_flashing on a
  Chroma strobe; a boost at a light event's own beat, a gradient of no length, the halo's ring-by-ring
  arcs (Dragons' 62); no frame waiting for Fatal's own lights or Collider's event boxes; 600 frames
  of 33321's densest second without allocating, with their cost; and no script error in the run.
- `env_presets_test.gd`: environment presets: Kenbu's load cleanly within budget (30 draws,
  120 000 triangles, 6 additive) with their previews and portals, are open, and no kind shader
  reads depth or screen; a player's portal is kept far and still, hidden when nearer than 200 m,
  doubled or of another kind, its drives left out; the portal's feed keeps its rates, flow, swirl
  and colours and its material holds the sight line's caps, the outer one lowered under
  reduce_flashing; a preset takes Eclipse's roles and gives them
  back; a platform's flags hide its holders; ring spins, zooms, laser speeds, light sides, the beat
  and the bands move it, reduce_flashing slower, calmly at idle; 600 frames in play allocate
  nothing; a player's preset is found, one in the runway, of an unknown format or missing a light
  type is refused with a reason; the settings keep the choice and read an unknown one as Eclipse.
- `chroma_env_test.gd`: the Chroma stage: the research's AnimateTrack vectors through
  `game/heck/tracks.gd`, the multi-track rule, Heck's early stop and path colours; the role of every
  environment id in the library; primitive sizes and facing; the shader of each material; light
  registration against every table; made-up maps through the loader into a stage on a real world
  (hiding and restoring scenery, batching, parenting, a cleared stage with its moon on a track, the
  song's lighting lighting a map-built light); the library's worlds by hand-read values (40087,
  3833c, 3e2ed, 425d4, the maps that remove everything); and 600 advances of 3833c without
  allocating.
- `noodle_heck_test.gd`: Heck for Noodle's objects and frames (`game/heck/`): track paths of every
  kind and their blends, worked by hand; an object's offsets against the research's notes and walls
  vectors and with several tracks; `time`; v2 and v3 player and parent transforms against
  `parent_player.json` and by hand, nesting, which parent an object hangs under; the comfort filter,
  and v2 objects on the player's own track riding with it; 600 frames of 300 animated objects without
  allocating, with their cost; and, through the loader, Lagtrain's player spin, LU2 hops, GO's `time`
  hold, V1's dissolve and PPP's notes facing ahead on a frame without turns, Lifelike's 100 m ride with
  its notes and Turret Orchestra's 10 m lift.
- `vivify_test.gd`: Vivify's reader on events worked by hand (kinds, times, Godot space, properties,
  what is skipped, which note prefab a note takes); Vivify counted as supported; the library's two
  Vivify maps through the loader: what each asks for, Lifelike's missing bundle, Turret Orchestra's
  bundle converted (needs `tools/bin`), refused under a wrong checksum, its prefabs shown and removed
  at their times and lifted by their track, a global property animated and put back, and its note
  prefabs pooled; the post-processing events read by hand, a translated pass rewritten as blit GLSL
  and its block written, the blits planned in Unity's order over song time with screen textures and
  culling, and Lifelike's warm filter built from its bundle and run for its 160 beats.
- `play_frame_test.gd`: the lane yaw from made-up lanes worked by hand and from That's Life 360 and
  90, Golden Hour and the built-in 360; the player's frame in each ride setting for Lifelike,
  Lagtrain and Turret Orchestra, with what the map hangs on the player; the comfort fade and the
  settings; and, through `game.gd` and `main.gd` on a made-up map that carries and turns the player,
  the rig, the runway and the HUD, a blade's speed during the ride, autoplay's blades (drawn where
  the cutter judges them), the fixed spectator cameras, the pause panel's place, the desktop head
  and the avatar, all given back when the play ends; a plain map's frames exactly identity; the
  veil round a head that rides the rig on a jump's frame and all through a 40 m/s ride, lifted by a
  pause; the perfect run the accuracy is measured against without Noodle's fakes (a made-up map and
  Lagtrain's 16 fake notes).
- `noodle_spawn_test.gd`: objects in flight in Noodle and rotated maps: every case of the research's
  note, wall and arc vectors written as a map, loaded and flown (its pose, turn, scale, dissolves and
  life, the vectors' 0.65 m hit plane and gravity rise put back to Kenbu's), the spawn order and a seek;
  fakes, lanes and the lane target, a track parent, dissolves sent only when they move, the appear
  effect; Lagtrain's objects in flight against its jumps (281 at its densest), its car's wall art and
  GO's held notes, and its densest second without allocating, with its cost; Bad Habits' moon; Golden
  Hour's hit places against the rotation vector; That's Life's late lanes.
- `tempo_test.gd`: beat and second conversions against hand-computed cases.
- `game_test.gd`: plays `game.gd` headless with autoplay and with a replayed player (its blades
  held at the default blade angle), and checks scoring, that objects are drawn at their sizes, that
  notes and links are judged against the game's hidden boxes with the numbers written out (each
  good-cut box's sides, top, turned corner and front and back faces; the bad-cut box for the other
  colour, against the arrow and too slow, next to a drawn tile's edge; a link's thinner boxes) and
  bombs against their orb, that a cut's direction is the tip's own motion however the blade leans,
  the blade angle, the environment hooks and `reduce_flashing`; that `judged` reports each cut,
  bomb and miss with its blade; and the same map's perfect run from turned lanes, and as a Noodle
  map with a fake note (never counted) and an uninteractable one (missed).
- `grace_test.gd`: swing grace: late swings through a note's old place cut it within the grace
  and not beyond it, plain and in a turned lane, scoring as on time; bad cuts and bombs get none;
  misses wait for it; the head meets a wall only once inside it and its earlier copy; the game's
  option, cap, autoplay and end of play; Automatic from OpenLoop's latency file (fresh, stale,
  broken, foreign, capped) and its fallbacks; and the setting's save.
- `noodle_cut_test.gd`: judging and autoplay with turned, moved and fake objects: notes turned 90 degrees by
  `worldRotation` and by a lane and one rolled by `localRotation` (good from the arrow side, bad against it,
  the turned boxes' sides and front), a scaled note's boxes and accuracy (in metres, evenly scaled or not), a
  definite position met at its place and not at the hit plane; fakes (cut for show, silently, never missed)
  and uninteractable notes and bombs (never touched; a real note missed); walls fake, uninteractable, rolled,
  scaled and of negative height against the head; `disableBadCut*` reason by reason; a `link`; a held `time`
  (cut a second late, missed only once the time runs on); autoplay on a note hopping sideways through its
  beat, on faces turned off their flight at their beat (a track turned 90 degrees, a local yaw of 90 degrees,
  a ride turning the player) and on a 40 m ride with notes riding along and standing in the world; and every
  library map with lane rotation or Noodle Extensions (That's Life 360 and 90, the built-in 360 and 90, Golden
  Hour, Viva La Vida, Paradise, Simple And Clean, Bad Habits, Turret Orchestra, Lagtrain, and the rides of
  Lifelike and Turret Orchestra) played by autoplay at 90 Hz to a full combo at the maximum score with every
  target reached, with the setup's and the frame's cost, and on a second play nothing allocated.
- `arcs_test.gd`: arc fields from synthetic v2.6.0, v3.2.0 and v4.1.0 files with odd data (and
  their warnings) and from arcs read by hand in the library; curve points at known parameters
  worked out by hand (plain, on notes, turned, mid-anchored both ways, from a dot, backwards,
  without extent); a path that would dip into the ground lifted to the clearance with its ends,
  course and depths kept, one clear of it and a Noodle map's left as built, and an end under the
  ground holding the path no lower; through the spawner frame by frame at 90 Hz, both ends of an arc on their notes'
  edges, its spawn and release times, a pool that never grows and is reused, the dissolve of an arc
  whose head note is missed, and `reduce_flashing`; an arc in a Noodle map on a turned lane riding
  its notes' edges at their own jump and row heights, its fades following its flight; every library
  arc's path, each clear of the ground; and the arcs' cost per frame at the densest map. `maps_test.gd` also checks every library arc's times, beats,
  colour, multipliers and mid-anchor mode against the raw file.
- `sfx_test.gd`: the sounds' waveforms (length, peak, attack, band energy), the SFX bus, the
  perfect and weak rules, that the cutter reports each judgement once and where, the setting and
  its slider, volume and mute, the fixed voice pool, and an autoplayed play that is heard.
  `SFX_DUMP=<folder>` also writes each sound as a WAV.
- `marks_test.gd`: the triangle mesh and its place on the face, that the roll points it along each
  of the 8 cut directions, and that dots keep their disc and links their bar.
- `ui_test.gd`, `flow_test.gd`: every menu screen for all songs, and `main.gd`'s scene flow.
- `cinema_test.gd`: map videos (see Map videos): every key of `cinema-video.json` with its default,
  range and conversion, bad values, the library's maps that carry one, the sync between song and
  video time (offsets either way, speed, loop, end, fades), the screen's curve, where a video is
  found, the downloader against stand-in yt-dlp programs (progress, a failure and its reason, cancel,
  a program that cannot start), and, with ffmpeg installed, the decoder on a generated video whose
  frames carry their number (the frame due at a time, held while paused, seeks back and forward, the
  end).
- `spectator_test.gd`: the spring against a 1000 Hz reference, snaps, keep level, the view and
  present tables, every layer and mask, the settings round trip, and `main.gd`'s wiring (the
  window draws no 3D, keys, the avatar driven once a frame with the blades' grips).
- `avatar_test.gd`: the solver's gates on Kenbu's synthetic takes (and on real takes with
  `MOTION_DIR`); see Avatar. Also: a fist rolled once round turns no arm joint more than 20
  degrees in a frame; the desktop autoplay's HUMAN style over a minute of random notes hands the
  avatar no fist roll over 15 degrees a frame and no grip over 25 m/s, and its own head sways at
  under 0.05 m/s; and the preview's avatar under the stand-in head moves its hips, chest, head,
  knees and feet with the notes by at most 0.03 m/s (the speed's correlation with how near a note
  is, times its spread), where the same avatar under a head that goes after each cut is caught at
  over 0.1 m/s. `stature_test.gd` and `calibration_test.gd`: the passive estimate,
  the guided T-pose and its screen, and when `main.gd` sizes the avatar.
- `content_test.gd`: the importer and loader on the sample models (needs `tools/bin/kenbu-import`).
- `beatsaver_test.gd`: the BeatSaver client and tab offline, against recorded answers; with
  `BEATSAVER_LIVE=1` it also asks the live API (search and one map, no download).
- `beatmods_test.gd`: the BeatMods client and the models page offline, against recorded answers
  (`tests/fixtures/beatmods/`) served by a local server: listings, previews and the GIF decoder,
  downloads with their checksum, conversion, selection through `ui/settings.gd`, the page and its
  menu and settings hooks. With the mirror: the whole catalogue (`catalog.json`) served page by
  page and listed from every page, the sabers page's count, every model's upload date and the date
  sorts, and conversions stopped midway (by `Loader.stop_conversions`, and by the client leaving the
  tree while one runs or still waits for a worker).
  `BEATMODS_LIVE=1` also lists every kind on beatmods.com and installs three models of each file
  type.
- `shaders_test.gd`: the translator's Godot side (render state to shader header, stencil, draw
  order by queue, completion of a pass) and 11 real models translated, compiled and built.
- `sabers_test.gd`: custom sabers. Events (from a game's `judged` signal and score) and filters,
  the trail's mesh, DynamicBone, sample sabers read and attached, and plays with a custom saber
  (autoplay and a replayed player judged exactly as with Kenbu's blades; a second play on the same
  game). `SABERS_ALL=1` converts, loads and plays every saber in the mirror.
- `notes_test.gd`: custom notes and walls. The settings, CustomNotes' variant table and fallbacks,
  placement, colours, marks, headset-only layers, pools that never grow during a play, the four
  CustomWalls walls (`WALLS_DIR`), and a play that scores the same with and without them.
  `NOTES_ALL=1` installs and builds every note set in the mirror.
- `platforms_test.gd`: Kenbu's raised stand, the saved choice, and five platforms (Timbaland V2,
  SynthWave, Helix, Backstreet Graffiti, LiveStar Alpha) built and run: hide flags and the world
  parts they hide, placement and layers, light kinds and colours, rings, spectrograms, handlers,
  rotators, camera visibility, and the start state back after a song.
  These four read models from the local BeatMods mirror (`MODELSABER_DIR`, default
  `~/projs/modelsaber`) and skip those checks without it; nothing of the mirror is in the
  repository.

## Environment (`game/world.gd`, `game/env/`)

`world.gd` is Kenbu's own world (built by `main.gd`), with an idle menu look and a song look. Its
own scenery is the environment called Eclipse; an environment preset (next section) can stand in
for it. Nothing in it copies another game's environments; map lighting data drives Kenbu's own
lights.
- The player stands on a raised stand (`Stand`, `game/env/stand.gdshader`): a column 4.4 x 3.2 m
  whose top is y = 0, the player's feet, reaching down to the ground `GROUND_DROP` (10 m) below,
  where the floor, the standing blades and the ground strips are. Its top is a lit deck, lighter
  than the ground, whose grid is drawn at `FLOOR_GRID` (0.65) of its strength; its upright edges
  carry a line fading down the drop. At 3 m, with the same grid on the top and the ground, it read
  from the eyes as a mat on one floor and from behind as a low crate. In play a runway deck of the same
  look runs from the stand's front edge down the lanes (`game/track.gd`, under the track so it turns
  with rotated lanes). Both are on the platform layer and in the `kenbu_platform` group, so a Chroma
  map that removes the player's place and a custom platform's `hideDefaultPlatform` /
  `hideHighway` hide them. The drop is Kenbu's choice, below where BeatMods platforms put their
  ground (most at 0 to 3.5 m below the player's feet), so their floors stand above Kenbu's ground
  rather than through it; a custom platform is placed with its own y = 0 at the same feet (see
  Platforms).
- `func begin_song(beatmap: Beatmap, difficulty: Difficulty, song_time: Callable, options: Dictionary) -> void`:
  `song_time` returns the current song time in seconds (`game.song_time`); `options` is the
  game's options (`reduce_flashing: bool`, `song_length: float` in seconds). `game.gd` calls it from
  `start` (finding the world through the node group `kenbu_world`) and calls `end_song()` when the
  song ends or is torn down.
- `func end_song() -> void`: back to the idle menu look. `func pulse(strength: float) -> void`
  remains for callers that only want a beat pulse; the world follows `beatmap.tempo` itself.
- `var reduce_flashing: bool`: the player's setting, set by `main.gd`, for the menus' look; a
  song's options carry it too.
- Light groups (`game/env/lights.gd`): types 0 fans behind the moon, 1 halo arcs, 2 / 3 standing
  blades left / right, 4 floor and horizon glow, 6 / 7 crystal shards, 10 / 11 aurora; 8 kicks the
  arcs' spin, 9 toggles their zoom, 12 / 13 set the blades' sway speed. Values follow the formats
  research (off, on, flash, fade, transition in the right, left or white colour), with the event's
  brightness and Chroma colour; boosts cross-fade. Colours come from the difficulty's environment
  colours, else its note colours, else the Kenbu palette. Groups a map never lights follow a
  related group at 60%. A Chroma map plays through Chroma's own lighting instead, and a map lit by
  event boxes through those (next section).
- A map with fewer than 24 basic light events or fewer than 2 lit groups gets Kenbu's auto show,
  built from its notes, walls and beats, for the whole song, unless its event boxes light Kenbu's
  lights (environments in `game/env/light_boxes.gd` GROUPS: Weave, Pyro, TheSecond, Lizzo, Dragons2,
  TheRollingStones and the v4 Britney, Collider, Monstercat2). Lightshow difficulties (no notes)
  play as a show to watch.
- Audio: `game/env/spectrum.gd` creates the `Music` bus with an `AudioEffectSpectrumAnalyzer` when
  missing. The song, the menu music and both previews play on it, so the look follows whatever
  plays: bass swells the moon's corona and its path on the floor, mids open the fans, treble
  drives the stars and motes.
- `reduce_flashing`: no flash overshoot, slower fades, brightness capped at 0.7 and its changes
  rate-limited, and beat pulses, spin kicks and the music-driven brightness at 35%.

### Environment presets (`game/env/presets/`)

The world around the runway is chosen in the settings (`ui/settings.gd` `[world] environment`, the
World section's stepper with a 512 x 288 preview): Eclipse, the default, is `world.gd`'s own
scenery; the others are presets, a glTF scene with a `preset.json` sidecar in a folder. Kenbu's are
in `assets/environments/<id>/` (ids `kenbu/<folder>`); a player's go in `user://environments/<folder>/`
(ids `user/<folder>`). `catalog.gd` lists, describes and loads them (`load_async` reads and checks the
scene on a worker); `main.gd` stands the choice between songs only (`world.set_preset`), and an
unknown or broken one leaves Eclipse standing, the settings saying why.

- Roles. Everything that hides or moves scenery by its role goes through `world.part(name)`: a
  Chroma map's environment commands (removal hides, the moon moves), a platform's hide flags, a
  video screen. While a preset stands, its holders answer for Moon, Fans, Halo, BladesLeft,
  BladesRight, Strips, ShardsLeft, ShardsRight and the preset-only Aurora, Spectrum, SmallRings,
  Decor, Shell (a hall's walls, roof and floor: static and dark, allowed to stand in the view
  ahead) and Portal (the lit disc at the lanes' end, below); `scenery_parts()` lists them for a clearing map. Eclipse's own parts are hidden while it
  stands, except those it keeps (`keep`: `moon`, `aurora`, `motes`). The stand, runway, mirror,
  cinema screen, platforms, Vivify and spectator layers are untouched; a Chroma map's moon scale is
  measured against the preset's `focal_size`.
- Drawing (`gltf_preset.gd`). The scene is read with `GLTFDocument` and flattened: each node a part
  row names is an element with a rest pose relative to the element above it in the same holder.
  One `MultiMeshInstance3D` draws each (holder, mesh), its custom data the element's light in
  linear colour; a frame writes one buffer per moving draw (`RenderingServer.multimesh_set_buffer`)
  and allocates nothing. Materials are drawn by kind (`kinds/`, all unshaded, none reading depth
  or screen textures, so they run on GLES and in the headset's passes): `body` dark machinery with
  a rim and a spill of its light, `light` a lamp, `glow` an additive billboard, `beam` additive
  crossed quads fading along their length, `panel` a lit front and a dark back, `portal` the
  portal's disc (below). A `light` material with `flow` (0 to 1) runs bands along its strips, one
  a bar locked to the song's beat (`flow_duty` their share lit); a `body` material with
  `portal_glow` takes the portal's light on the faces turned to it (`glow_from`, falling off over
  1.8 portal radii). Distant vertices are pulled inside the far plane (`far`); everything Kenbu's
  presets draw lies within 450 m of the eye, inside the sky's dome.
- Signals (`signals.gd`, filled by `world.gd` each frame). Light colours per type, per light ID
  when the map plays IDs, crossed with the idle look in the menus; ring spins (8) and spacing (9)
  and laser speeds (12, 13) through a `game/env/chroma_motion.gd` fed with the map's events (Kenbu's
  auto show's when it has none, Chroma's own motion for Chroma maps); the song's beat and bar; bass,
  mids, treble and the 64 narrow bands; reduce_flashing.
- Drives (`drives.gd`): up to 8 per row, each `{channel: rotate|translate|scale|light|visible,
  axis, source, gain, offset, shape: sin|tri|abs, range, clamp, spread (per element), flash,
  ratio: alternate|index|centered|<number>, mirror: x, integrate, spring, max_rate, bar_accent,
  idle}`.
  Sources: `clock`, `beat_phase`, `bar_phase`, `beat_slam` (a press: down on the beat, back up
  over it), `pulse`, `bass`, `mids`, `treble`, `band:spread` (each element its own band), `level`
  (its light's brightness), `ring:spin` and `ring:zoom` (the element's ring), `laser` and
  `laser_rate` (its side's speed). Rotation is capped at 90°/s and 30°/s under reduce_flashing,
  flashes are dropped there, and `idle` is a calmer drive the menus cross into.
- Sidecar (`sidecar.gd`, format 1): `name`, `author`, `about`, `scene`, `preview`, `keep`,
  `focal_size`, `far_wall` (metres ahead of a hall's far wall: a video screen standing at or past
  it hides the Shell nodes named `FarWall*`), `atmosphere` (`background`, `zenith`, `haze`, `fog`
  [begin, end], `floor_line`, `floor_base`, `floor` (false takes Kenbu's floor away, for space),
  `floor_react` (0 to 1, how much the floor ripples and pulses with the show; Eclipse's is 1),
  `clear_cone` (default true: the sky's veil and pulse and the motes leave the view ahead clear;
  the sky then wears `sky_lane.gdshader`, Eclipse keeping its own `sky.gdshader` untouched)),
  `portal` (`{style` 0 to 3, `light: {core, rim}` the light types its interior and rim follow,
  `flow: bar|beat`, `swirl` degrees a second up to 4, `shape` the hole's outline: `round`,
  `octagon`, `lancet` or `squircle`, `corner` its chamfer share, arch radius or exponent`}`,
  `screen_hides` (the parts a video screen hides, default Portal and Halo);
  values of the wrong kind are read as their defaults or left out, with a warning),
  `attachments` (fixings for tools and tests, below), `materials` (glTF material name to `{kind, gain, rest, rim, rim_color, tone, spill,
  ...}`) and `parts`: rows of `{nodes` (a name pattern, or a path pattern with `/`), `part`
  (`"A"` or `"Left|Right"`, split by side), `rings`, `per_ring`, `light: {type` (one type or
  `[left, right]`), `ids` (`element` or `group`), `order` (`name` or `near`)`}`, `drives}`. Types 0
  to 4, 6 and 7 must each be shown somewhere. A `light` material with `shade` (0 to 1) and `sun`
  ([x, y, z]) is a lit globe: that share of its light falls off over a terminator away from the
  sun and towards its limb. The `preview` is a PNG in the folder, reached through no link, of at
  most 4 MiB and 1024 pixels a side (read from its header, so a bigger one is never decoded); the
  settings read a sidecar again only when it changes.
- Coordinates: glTF metres, -Z ahead, the player's feet at the origin, the ground 10 m below.
  Limits: 32 MiB a folder, 2000 nodes, 200 000 triangles drawn, 48 draws (a surface of each mesh
  in each holder), 4096 elements, 64 parts and materials (in the sidecar and in the scene). A
  `.gltf`'s buffers and images must be data: URIs or files inside the folder reached through no
  link, so they count in its bytes. A preset over them, or with an unknown format, is refused with
  the reason (`gltf_preset.gd` `prepare`, off the main thread). Kenbu's
  own keep to 30 draws, 120 000 triangles and 6 additive draws (the tests hold them to it).
- Portal (`kinds/portal.gdshader`, `gltf_preset.gd` `_feed_portal`). At the lanes' end a lit disc
  the notes seem to come out of: the one exception to the sight line. Only the portal-kind surfaces
  of one part row in the Portal holder may stand in the view, every point at least 200 m deep
  (notes appear within about 40 m), in at most 2 draws of 4096 triangles; they stand still (any
  drives are left out with a warning), and a second portal row, a nearer disc or another kind
  there is hidden like any intrusion, the warning saying why. The Portal holder may also hold the
  lip's lights (still, their light driven), which are kept out of the view like any part. The
  shader works in the eye's angles and holds its light, in linear units before the linear tonemap
  (glow starts at 1.0), under caps set from `sight_line.gd`: where notes appear (8° either side, 5°
  up, 9° down) at most 0.15 and 0.47 of the darker note colour's luminance (Kenbu's default notes
  stand out about twice as bright), and saturated (as shown, 8-bit) at most 0.5 within 30° of a
  note colour's hue, easing to 0.85 past 55° (`notes_saturation`; the world hands the note colours
  over, `set_note_colours`), so a note never sits on its own colour while the throat keeps hues far
  from both vivid; elsewhere in the promised view 0.26 and in the guard 0.34. At that light only
  low-luminance hues read clean (gold, amber, green and every pale tint turn ochre, olive or grey),
  so every throat is in the hues between Kenbu's red and blue notes: violet, magenta, indigo,
  rose. Its light is a share of the cap held so the throat's colour keeps its brightest channel
  under 0.92 (a deep hue stays deep rather than paling), set from the style's own colours, not the
  map's, so a change of the lights never moves it. The caps follow the hole, not those boxes, so
  no box shows in it: an ellipse round where notes appear (its corners on the box, a little dimmer
  still at its middle) easing to the view's cap over 8°, and the view's and the guard's caps held
  over rounded regions (superellipses through the boxes' corners); within 5° of the lip the cap
  rises towards 0.51 (and 0.60, 0.35 with reduce_flashing, on the last 0.4°) where those allow, so
  outside the guard the band burns in the style's hot hue (gold, gold, amber, cyan) to a white core
  on the lip. Its colour blends in OKLCh, the hue turning the short way with its chroma kept (never
  through grey): from a deep hue in the middle to the style's own outwards. Its pattern lives only
  in the hole's outer band, round where notes appear: rings the shape of the hole, flowing out to
  the lip as the frames of a tunnel rushing past, that only add to the light, and whose crests turn
  sharp-edged to the style's second hue at the same light, so they read crisp without moving it.
  Inside the view no pattern finer than 4°, none moving faster than 4°/s or above a quarter of the
  level, radial streaks gone within 7° of the axis, brightness changing by at most 0.10 a second
  and 0.035 a degree; a fixed dither of under one 8-bit step breaks banding. Styles: 0 a furnace's
  rings (Foundry, magenta to hot pink with violet rings, gold lip), 1 a nebula's eye of three
  spiral arms (Orrery, indigo to violet with pink arms, gold lip), 2 a rose window's sixteen
  petals (Nave, purple to rose with violet petals, amber lip), 3 warp rings rushing out (Transit,
  indigo to blue-violet with magenta rings, cyan lip). The feed eases the level (0.2 a second), the breath with the bass (0.2 deep, 0.067
  with reduce_flashing), the colours round the colour wheel the short way (never through grey) over
  0.6 s, a rim flash when the rim light rises, the flow (one band a bar, the period doubling until
  at most one a second, locked to the beat) and the swirl (with the mids, at most 4°/s, 2 with
  reduce_flashing); calm in the menus. The hole's outline is drawn by the same function in
  GDScript and the shader (`sight_line.gd` `aperture_radius`, the shape and size `gltf_preset.gd`
  `_place_portal` reads from the disc's bounds about its pivot); each style's hues turn 5% of the
  way round the colour wheel to the map's lights' (keeping their saturation; not at all as the
  lights' hue nears the far side of the wheel), so every portal keeps its own colours. Its light
  falls on the bodies about it (`portal_glow`, 0.2 of its level), and a light material with
  `portal_glow` (each gate's frames and lip) never shows less than 0.35 of the portal's level in
  the rim light's colour, fading in only as its own light falls below that, so when the map's
  lights go dark the frames stay lit with the throat and read as one machine rather than a decal.
  `tools/env_shot.gd --portal-meter` measures every pixel of the view on screen, two captures
  0.1 s apart, against the caps, the saturation where notes appear (against `notes_saturation` for
  each pixel's hue and Kenbu's note colours), the rate and the gradient over a degree; with `--turn=<degrees>` along turned lanes.
- Turned lanes. While a 90 or 360 degree map turns the lanes, the world hands the turn
  (`begin_song` option `lane_yaw`, `signals.gd` `lane_turn`) to every material of the preset and to
  the lane sky. What stands in the turned view, the portal too, fades into exactly what the sky
  shows there (`kinds/lane_end.gdshaderinc`: the sky's gradient from haze to zenith and, round the
  turned lanes' end, a soft still glow of the portal's hue, pale, under the cap where notes appear,
  with a brighter ring past the view's corners), feathered over 12° measured round the guard's
  corners, so no edge or box shows and the notes still come out of light. The body and panel kinds
  take the world's depth fog themselves (`kind_air`, its linear begin and end from `set_air`) so a
  faded surface ends exactly at the sky's colour; the sky's own clear view feathers the same 12°. Lamps, glows and beams within 6° outside the (turned) guard
  are held under the glow threshold (`kind_bloom`), so the world's glow does not carry their light
  into the view.
- Openness (`tools/env_presets.gd` `openness`, Kenbu's own only). Every preset feels vast, by rays
  from the eye every 5°, all round and from 10° under the horizon to 85° up: nothing within 25 m
  (O1); overhead nothing within 60 m and at least half the rays open past 150 m (O2); around, a
  median distance of at least 120 m (O3); ahead, a quarter of the rays open past 300 m (O4). Nothing
  but the stand and runway stands within 25 m across the ground from 6 m under the feet to 60 m up. Structures stand 80 to 400 m
  off, decks fall away into a chasm down the lanes (`floor: false`), and the portal shows whole
  over it.
- Sight line (`sight_line.gd`). The view down the lanes stays clear: nothing but the floor, the
  runway and stand, the sky and a preset's dark static Shell may stand within 18° either side of
  straight ahead, 14° up and 12° down from the eye (1.7 m up), out to the far plane. A frame may
  surround it (a ring whose hole holds the whole view). The check is data, not pictures: a guard
  pyramid a little wider than that promise, its apex just behind the eye, cut by the ground, and
  the spaces kept clear around the player and the notes (KEEP_OUT: the runway corridor |x| < 3.5 m,
  -1 to 4 m up, out to 45 m; the stand; the platform room). Every drawn node is placed over its
  motion: each drive's `extent` (`drives.gd`: the values its source, shape, range, clamp, ratio and
  idle drive can give) is sampled, endless turns all the way round, combined with the drives of
  the elements it rides on (every pose, or the extremes and a spread of others past 512 for a
  player's, 4096 for the generator); its triangles are clipped against the guard. A Shell surface
  counts as dark when its tone and rim are no brighter than 1.25 times the haze (at least 0.035
  linear luminance). A part that slides or grows without end cannot be placed and fails too. On a
  player's preset whatever reaches in is hidden with what rides on it, the load warns naming it,
  and the settings say how many parts were hidden (a preset with nothing left is refused); past
  600 000 triangle tests the rest are judged by their bounds. Kenbu's own are checked exactly by
  their generator, which writes nothing while anything reaches in, and in play by the tests.
- Mechanisms. Nothing just ends: a piston slides in a sleeve and drives something, an arm ends in a
  joint, a cap or a tool. `attachments` declares it: `[{node, point [x, y, z] in node's space, in
  (another node), box [x, y, z, width, height, depth] in that one's space}]`; the generator and the
  tests force every drive to 0, ¼, ½, ¾ and 1 of its travel (`drives.gd` `force`) and require each
  point to stay in its box. The game does not read them.
- Kenbu's four are original designs, authored reproducibly by `tools/env_presets.gd` (meshes from
  `tools/env_builder.gd`; it checks each one's sight line, portal, fixings, reach and openness and
  writes nothing on a problem). Each stands the player on a pier over a chasm, with a machine at
  the lanes' end framing its own portal, each hole its own shape with a tunnel of lit frames
  receding into it whose light runs out towards the player on the beat: Foundry (a forge
  megastructure: steel decks flaring along a chasm of molten iron, terraced walls with furnace
  stacks, gear wheels and pinions turning on ring spins, flues glowing with the bands, crane bridges
  with trolleys on the lasers, a flywheel and governor behind; the Crucible Gate, an octagonal throat
  receding 135 m from its refractory lip to the heat, its seven lit frames closing in towards it on
  rails, on spokes to an open truss ring with an iris ring turning slowly behind), Orrery (deep
  space: five shaded planets on lattice arms wheeling round the sun's armillary cage high overhead,
  ten masts on a 680 m hoop below with lanterns, rings and lasers, band columns glowing on the hoop, two astrolabe
  wheels; the Armillary Aperture's three graduated rings in gimbals, rolling on ring spins and
  tipping on zooms, round a nebula), Nave (a cyber cathedral over still water: a pointed rib vault
  330 m high with light flowing along its ribs, an organ's pipes rising with the bands,
  searchlights crossing the vault, tracery wheels and hanging coronas
  on ring spins, the west rose behind; the Rose Iris, a lancet arch of tracery ringed by 24 petals
  turning on ring spins, round a rose window of light) and Transit (a skyport over a night city: shuttles running
  the maglev viaducts, signal gantries overhead with lamps, rings and lasers, the city's towers
  rising with the bands; the Launch Ring, a near-round ring of coils with prongs, round warp rings
  of light). `tools/env_shot.gd` renders them and writes their previews (`--keepout` outlines the
  promised view on the eye shots, `--extremes` forces every drive to both ends, `--wide` looks from
  far off to judge their scale, `--portal-meter` measures the light in the view);
  `SHOT_ENVIRONMENT` picks one in `game_shot`, `vr_shot`, `platforms_shot` and `chroma_shot`.

## Chroma (`maps/chroma.gd`, `game/env/`, `game/chroma/`, `game/heck/`)

Chroma (github.com/Aeroluna/Heck, beside Heck and Noodle Extensions) lets a map colour lights per
event and per light, colour its notes, bombs, walls, arcs and chains, steer lasers and rings, change
the environment, build its own from geometry, materials and lights, and animate all of it on Heck's
tracks. Kenbu plays it as the mod's own code does, at Heck `3bbcaf67` (MIT; files cite the classes
they follow). Kenbu's rule holds: nothing of Beat Saber's scenery is copied, so a command aimed at
one of the game's own objects acts on the part of Kenbu's world with the same role, and what a map
builds from its own geometry and lights is reproduced as written.

- When it applies: a v2 or v3 difficulty file whose info entry names `Chroma` or `Chroma Lighting
  Events` among its requirements or suggestions (`Beatmap.chroma`). v4 files carry no mod data.
  Legacy RGB event values colour lights in any map. A map without Chroma gets no stage, no per-light
  drawing and no tint, and looks as it did before Chroma was read.
- Data (`maps/`, "Chroma and Heck data" above): the loader reads everything once, on its worker,
  into `Beatmap`, already in Godot's frame and in seconds: `lights` (`ChromaLightEvent`), object
  `tint` / `tracks` / `path_color`, `environment`, `materials`, `track_events`, `track_parents`,
  `points`, and the base game's `boxes`. Nothing in `game/` reads a map file but
  `game/env/light_boxes.gd`, for event boxes the loader was not asked for.
- Play, all from `world.begin_song(beatmap, difficulty, …)` on the main thread before the music
  starts: the stage (`game/chroma/stage.gd`) builds the map's environment from the beatmap; the
  song's lighting (`game/env/lights.gd`, `chroma_lights.gd`) is set up with the lights the stage
  registered, so their keys are the map's; the stage takes its lights' colours from
  `Lights.slot_color`. Each frame the world advances the lights, then the stage, with the song
  clock. Object colours are the spawner's (`game/chroma_tint.gd`). The two sections below give each
  side.
- Heck's maths lives once: `maps/easing.gd` and `maps/points.gd` (compiled point definitions) serve
  the loader, the object colours and `game/heck/tracks.gd` (the tracks of the environment).
- Tools: `tools/chroma_movie.gd` plays a stretch of a map in the autoplay preview and, in Movie Maker
  mode, writes a movie of it (the song clock then counts frames, "Song clock"); it counts engine
  errors and prints what the stage built. `tools/chroma_shot.gd` and `tools/chroma_lights_shot.gd`
  render the world alone at song times.
- Tests: `chroma_maps_test.gd` (data), `chroma_lights_test.gd` (lights, IDs, boxes, colours),
  `chroma_env_test.gd` (stage, tracks, geometry, materials), with the research's vectors in
  `tests/fixtures/chroma/`.
- Noodle Extensions, which shares Heck's tracks, has its own sections ("Noodle Extensions and lane
  rotation", "Objects in flight", "Rotation and the play frame"). So has Vivify, which builds from the
  map's own Unity bundle ("Vivify" below).

### Chroma lights, event boxes and object colours (`game/env/`, `game/chroma_tint.gd`)

Sources: Chroma at github.com/Aeroluna/Heck `3bbcaf67` (MIT; the files cite the classes they port),
Chroma's light ID tables, KivalEvan/BeatSaber-JSMap's event-box group sizes (MIT), and the research's
`semantics.md` with its test vectors (`tests/fixtures/chroma/`).
- Lighting (`chroma_lights.gd`), for `Beatmap.chroma`: ChromaLightSwitchEventEffect, ChromaIDColorTween and
  ChromaGradientController per light. An event first sets its type's colour (a gradient it starts,
  else its own colour, which cancels a running gradient, else, with no gradient running, the
  scheme's), then refreshes the lights it addresses: off, on and transition hold a colour; flash
  (0.6 s, easeOutCubic) and fade (1.5 s, easeOutExpo) run from the highlight, with the event's own
  easing and lerp type (Unity's HSV, no hue wrap); after an off, on or transition a light whose next
  event (the next without `lightID`, or naming its key) is a transition tweens into it with this
  event's easing; white values never take a Chroma colour. A boost switch and each frame of a gradient
  repaint every light of a type from its last event, keeping its timing, and stop at the first light
  that never had an event, as Chroma's Refresh returns there; a boost at a light event's own beat
  plays first (`Beatmap.boosts` holds single precision times, so the two are compared at it), and a
  gradient of no length gives its end colour once without repainting. Kenbu has no colour
  multipliers: a highlight is the colour at 1.5 times its brightness (white none, as the game's).
  An independent port of Chroma's C# run on the library's own files gives the same colour for every
  light at every sample (15 Hz, 23 maps) but where the alpha folding below shows (2f522's one boost).
- Light IDs (`light_ids.gd`): Chroma's tables for all 23 environments it has. An ID k addresses list
  index `table[k]`, else index k itself, and nothing past the list; Kenbu's lights follow the table
  IDs (ID k is light k - 1), then the map's own lights, which register as `RegisterIndex` does (the
  requested key moved up past taken ones; each light of an object asks for the same key, so Fatal's
  copied tubes take 10-11, 12-13, 14-15...). Without a table Kenbu's lights are the raw indices, each
  answering to key 0 (Chroma's reverse lookup gives none). A type no event addresses by ID stays one
  light drawn as Kenbu's group.
- Drawing (`world.gd`), for each type a map addresses one by one, N lights with an even share of
  instances each: fans (side `s % 2`, row `s / 2` from the innermost rib out, the fan's width kept),
  the halo as the environment's rings (`Halo`, a part of its own just behind the moon: ring i at
  Chroma's zoom depth z shows at radius 87 · 13.6 / (13.6 + z) m, four quarter arcs a ring clockwise
  from the top; ID k is arc k - 1, so IDs 4k-3..4k are one ring and Dragons' and Panic's 62 leave two
  arcs dark, while fewer than 9 lights share the least 3 rings), the blades (nearest to farthest), the ground as low bars of light
  across the ground beside the runway (`Strips`; standing, since a strip lying flat 50 m out is less
  than a pixel), the shards crystal by crystal (nearest first) and the aurora in panels (10 the left
  half, 11 the right, from straight ahead out). Instance colours and fixed shader tables carry the
  lights, both linear as a `source_color` uniform is (Godot passes instance colours as written, so
  beam, halo and strip shaders linearise them); a frame allocates nothing. `Lights.slot_color(type, key)`, `group_color(type)` and
  `set_slot_hidden(type, key, hidden)` serve the stage.
- Rings and lasers (`chroma_motion.gd`): RingRotationChromafier and ChromaRingsRotationEffect (a
  rotation sent down the rings `prop` per fixed tick, each ring easing to its destination by
  `speed · tick`), RingStepChromafier (ring i to `i · step`) and LightRotationChromafier (`speed`
  else the value, 20° a second each, `direction`, `lockRotation`, a random start unless locked). The
  game's spawner values, fixed step and random draws are not public: Kenbu's are constants there
  (0.02 s ticks) and draws fixed by each event's place in the map. A laser's turn sways the blades
  as fast as the same plain beam speed does.
- Event boxes (`light_boxes.gd`): the base game's v3 and v4 colour groups on Kenbu's lights, from
  `Beatmap.boxes` or, when the loader skipped them, read from the file; either way set up on a worker
  thread at song start (Collider's take 0.6 s; Kenbu's own show or the basic events stand in until
  then). Index filters, chunks, limits, beat and brightness distributions and
  per-light timelines follow ChroMapper's reconstruction (semantics.md §12); a newer group cuts an
  older one's keys on a light from where it starts there. Each environment's colour groups go to
  Kenbu's types by a fixed rule: equal neighbouring groups in pairs to the blades, the shards and the
  aurora, single groups to the halo, the fans and the ground, the rest to the type with fewest lights.
  The strobe is the reconstruction's guess; random orders are seeded, not the game's.
- Map-built lights: the stage (`game/chroma/stage.gd`) is built first and lists the lights the map
  made (`lights_wanted()`: `[type, key, 1]` each); Chroma's lighting is set up with them registered
  under those keys and the stage reads each light's colour from `Lights.slot_color(type, key)`. All
  of it happens in `begin_song`, before the music starts (33321: about 0.1 s).
- Object colours: notes, chain links (the chain's), bombs, walls and arcs take their Chroma `color`
  (its hue, an HDR colour scaled to 1; a wall's alpha is its edges' glow), through `set_tint` on
  `ObjectView` and `WallView` and instance uniforms (`game/fx/note|wall|bomb|glow.gdshader`). Each frame
  an object on Heck tracks or with a colour path of its own takes `game/chroma_tint.gd`'s colour
  (AnimateTrack and AssignPathAnimation on `color`, combined as AnimationHelper.GetColorOffset: the
  tracks' colours times the path colour, the object's own path before its tracks'), at its path time
  mapped onto Kenbu's flight (a note's jump fraction, a wall's time over its jump and length, an arc's
  over its jump, three quarters of a jump more and its length). Cut halves, sparks and a bomb's burst
  take the object's colour; `disableDebris` leaves the halves out and `spawnEffect: false` the
  materialise flare. A blade takes the colour of each note of its own colour it cuts (the note's own
  for one without), as NoteColorizerManager.ColorizeSaber does.
- `reduce_flashing`: no highlight, fades twice as long, every light capped at 0.7 and its changes
  rate-limited, the rings at 35% of their speed.
- Not reproduced: the colour of an event Chroma could not read (the loader drops its data, so it
  clears a type's colour where Chroma would keep it); a Chroma colour's alpha where Chroma uses the
  type's latest colour instead of the event's: the loader folds it into the event's brightness, so a
  boost or gradient repaint keeps each light's own alpha (at 2f522's boost, 180.3 s, the ring lights
  its alpha-0 events had turned off stay dark for up to 0.8 s, where Chroma relights all 60 at the
  latest colour's 0.87),
  and a white value is dimmed by a colour's alpha Chroma ignores (none in the library); v2 `_propID`;
  `_counterSpin` (Kenbu's halo is the big rings); event-box rotation, translation and FX; the strobe
  and random orders exactly.

### Chroma environments (`game/chroma/`, `game/heck/`)

A map with environment commands, materials or a fog track (`Stage.wanted`) gets a stage
(`game/chroma/stage.gd`) for the song: `world.begin_song` builds it from the loaded beatmap,
`_process` advances it with the song clock after the lights, `end_song` ends it and Kenbu's scenery
is back as it was. Sources: Chroma and Heck at github.com/Aeroluna/Heck `3bbcaf67` (MIT); the files
cite the classes they follow.
- The stage reads `Beatmap.environment` (commands in file order), `materials`, `track_events` and
  `track_parents`, all already in Godot's frame and in seconds ("Chroma and Heck data"); entries
  Chroma would reject never reach it. It builds in a few milliseconds.
- `game/heck/tracks.gd` is Heck's tracks over `maps/points.gd` and `maps/easing.gd`: AnimateTrack
  with repeat, easing and null, stopping where a frame's eased time first reaches the curve's last
  point as Heck does (an easing that turns back, such as easeOutElastic, then holds the end; a curve
  fed by a base, and AnimateComponent, run on), AssignPathAnimation for colour paths (a path that
  changes or blends in changes its track), AnimateComponent and v2 fog floats, and
  TransformController's rule for an object on several tracks (positions add, scales and rotations
  multiply, local values win). The stage gives it the transform and fog events of tracks that hold
  something of the environment and the colour events of tracks that hold materials; tracks of map
  objects alone are Noodle Extensions'. Every value is a pure function of song time held in packed
  arrays, so seeking replays and advancing allocates nothing.
- Geometry (`geometry.gd`) is Unity's primitives at their real sizes and facing; a material
  (`materials.gd`) maps each Chroma shader onto one of Kenbu's: `geo_lit` (Standard, BTSPillar,
  InterscopeConcrete, InterscopeCar, the waters), `geo_glow` (Glowing, and Standard or BTSPillar with
  an empty keyword list), `geo_light` (OpaqueLight) and `geo_light_add` (TransparentLight,
  BillieWater). Static geometry of one shape and material is one MultiMesh; geometry on a track, a
  light, or with `collision` (a StaticBody3D with the primitive's collider) is its own node. A
  material on a track takes the track's colour. AssignTrackParent (when the map requires Noodle
  Extensions) hangs the children tracks' objects under a node that follows the parent track.
- Worlds built this way are drawn where the map puts them, however far: the geo shaders
  (`far.gdshaderinc`) keep every vertex in the clip volume and write each fragment's depth
  themselves, the engine's up to four fifths of the far plane and falling off as 1/distance beyond,
  so a wall 900 m away is neither clipped nor mis-sorted. Nothing whose nearest part may lie past
  5000 m is drawn (maps park what they hide there; a wall ten kilometres wide centred five away
  still ends beside the player, as 38591's shutters do). A flat axis (scale 0) is drawn paper-thin; on a light it keeps a visible
  width, as a light with no size still glows in the game.
- Lights the map creates (`light_rig.gd`): geometry with a light material and an `ILightWithId` type,
  copies of light objects, and re-laid light objects take Chroma light IDs by `RegisterIndex` against
  the environment's table (`game/env/light_ids.gd`). The rig only keeps who has which key; what each
  shows comes from the song's lighting through `stage.light_source`, scaled by the light's
  `TubeBloomPrePassLight` multipliers (a bloom multiplier of 0 holds a light at 1, without glow).
  Without a light source the map's lights stay dark. A light geometry made inactive never
  registers, as in the game.
- Commands aimed at Beat Saber's own objects are never matched against an object list: `enhance.gd`
  reads the last object name in the pattern and says which part of Kenbu's world plays that role
  through `world.part` (an environment preset's holder when one stands)
  (sky, moon, floor, platform, music reaction, motes, distant shapes, a light rig by event type, or
  everything), with the `(k)` and `[k]` ordinals. Removing or flattening hides the part, and it stays
  hidden when the world lays its light parts (halo, strips) out again; the moon goes
  where a map puts it; the floor keeps its height and width; a `BloomFogEnvironment` attenuation of
  0.001 or less turns Kenbu's fog off. An object a map places or copies gets a Kenbu-made stand-in
  (`proxies.gd`): a beam for a laser, a bar for a neon tube, a square of four bars for a track ring, a
  spire for scenery, a ragged sheet for a mountain range (a line of hills standing out from its pivot
  for BackMountains, which maps stand up as a horizon), an arch for a railing. Their sizes at scale
  1 are Kenbu's (the game's models are not copied); scenery stand-ins whose turned box overlaps the
  play space (a separating axis test) are not drawn. When a map removes the sky, the platform and the floor (or most light rigs),
  the stage is cleared: all of Kenbu's scenery goes but the floor and a moon the map itself places
  or animates, the background is black as the game's cleared camera is, and the map's world stands
  alone. A placed moon is drawn however far, sorted with the map's geometry (`moon.gdshader` `far`;
  38591 raises one 400 m across at 890 m behind its skyline). With the floor gone the sky's ground
  glow fades below the horizon as above it (`sky.gdshader` `open_below`).
- On a cleared stage a "Mirror" or "TrackMirror" lookup is the game's planar mirror, not Kenbu's floor
  (`game/env/mirror.gd`): a surface black but for the world drawn again from the eye mirrored below
  it, into a 1024-texel picture 120 degrees wide from the middle of the head that both eyes read
  through its projection, only while it shows; it follows the floor's tracks (visibility and
  position). Godot has no oblique near plane, so the clip at the plane is a near plane at the closest
  the surface comes in view and, while it shows, the world's surfaces lying wholly under 0.15 m above
  it move to `Layers.ON_MIRROR`, which its camera leaves out (Lifelike's water lies 0.1 m above its
  mirror and is not in the reflection). Kenbu's score plates and panels are not reflected.
  An environment's mirror gives back a share of the light (`REFLECTANCES`): Billie's a tenth, as
  Lifelike's footage shows its water.
- Not reproduced: the game's models (stand-in shapes, sizes and beam axes are Kenbu's); scale-only
  or track-only commands on a light rig; moves of spectrograms; fog other than on or off; geometry
  more than `GROUND_DROP` (10 m) below the player's feet, which the ground hides, or inside the stand;
  stand-in lasers and rings that turn; parts hidden one by one (a command on one numbered object of
  a rig hides the whole part or nothing).
- `tools/chroma_shot.gd` renders a map's environment at chosen song times;
  `tests/chroma_env_test.gd` checks the above against the research's vectors and the library.

## Heck tracks (`game/heck/`)

Heck's tracks for one song, read by the Chroma stage, by object colours and by Noodle Extensions'
objects and moving frames, as Heck at github.com/Aeroluna/Heck `3bbcaf67` (MIT) has them; the files
cite the classes they follow. Values are Godot space and metres, as `maps/points.gd` compiles them, and
pure functions of song time, so seeking and restarting need no history. Each reader builds its own
instance with the events it reads.
- `tracks.gd`: named tracks with AnimateTrack values and AssignPathAnimation paths. Properties are
  numbered as `Beatmap.Property`: Heck's five transform properties, Chroma's colour, the fog and
  tube-light floats, and Noodle's object properties (offsetPosition, offsetWorldRotation, dissolve,
  dissolveArrow, interactable, time, definitePosition). Paths of every kind (`path_color`,
  `path_vector`, `path_rotation`, `path_float`, `has_path`): a new assignment blends from the previous
  path over its duration with its easing (lerp unclamped, rotations the short-way slerp), and nothing
  blends to or from a null (PointDefinitionInterpolation.cs).
- `animation.gd`: an object's Noodle animation. `setup(beatmap)` builds the tracks objects read (object
  properties and paths on tracks that hold map objects, fakes included). `object_offsets(own,
  own_first, points, tracks, first, count, u)` combines an object's own `animation` (`Noodle.paths`)
  with its tracks at its path time `u` as AnimationHelper.GetObjectOffset and
  GetDefinitePositionOffset do: track values sum (offsetPosition) or multiply in track order
  (rotations, scale per axis, the dissolves, interactable); the tracks' paths combine the same way; an
  own path replaces the tracks' paths of that property only; value, then path. It returns which values
  exist: `position` (offsetPosition), `world_rotation` (offsetWorldRotation), `local_rotation`, `scale`,
  `dissolve`, `dissolve_arrow`, `interactable`, and `definite`, the definite position's path alone (the
  object then sits at its grid place plus `definite` plus `position`). `time_of` is the first of the
  object's tracks with a `time` (GetTimeProperty). With one track Noodle loses the track's interactable
  path to a v2 alias lookup; Kenbu reads it as with several, as heckdocs documents. Its preload must not
  be named `Animation`, a native class.
- `frames.gd`: the player's Root on a track (AssignPlayerToTrack; the Head and hand targets are not
  played) and the parents map objects hang under (AssignTrackParent). v2 follows PlayerTrack.Update and
  ParentObject.Update (offsetPosition in lanes, turned by offsetWorldRotation, then localRotation; a
  parent's own `_rotation` turns its orientation twice, as Noodle's does); v3 follows TransformData.Apply
  and TransformController (each of position, rotation and scale from the track when it sets one, the
  local value before the world one, else the event's). A parent hangs under its own track's parent, up
  to 8 deep. A parenting whose children include its own parent track does nothing (ParentObject.Init
  throws). An object takes its track's parent from the parenting's time, in flight too; a new one
  takes each of its tracks' parents in turn, so the last track with one wins, and a later parenting
  moves it. Objects are drawn at `object_frame(...) * pose`; `hangs(...)` says which objects need it.
  Kenbu's comfort setting "Ride with the map" (`Ride.FULL`, `WITHOUT_TURNS`: the player's place without
  its turns, `OFF`) filters the player: `player()` is the map's transform, `ridden()` the filtered one,
  and a parent following the player's track takes `correction() = ridden · player⁻¹`, so what rides
  with the player stays with them in every mode. In a v2 file an object on the player's own track rides
  too and takes the correction: PlayerTrack.Update and the object's offsets read the same `_position`
  and `_rotation` (Lagtrain's PPP notes turn with its spin, so they still come from ahead when the
  player does not turn).
- Not reproduced: a property set to null after a TransformController applied it leaves the transform
  where it was in Heck (Kenbu returns that part to the event's value or the start); likewise a v3 player
  moved to another track keeps in Heck what the new track never sets (Kenbu returns it to the start); a
  player track that is itself a parenting's child (Heck hangs the player under that parent); a v3
  parenting's own world position or rotation under a parent that moves (Unity makes it local once, so
  the parent then carries it; Kenbu keeps it in the world); `worldPositionStays`; the player's scale;
  nested parents past 8. None is in the library.
- `tests/noodle_heck_test.gd` checks them against the research's vectors (`vectors/notes.json`,
  `walls.json`, `parent_player.json`), cases worked by hand and the library.

## Vivify (`maps/vivify.gd`, `game/vivify/`)

Vivify (github.com/Aeroluna/Vivify, MIT) lets a map ship its own Unity asset bundle
(`bundleWindows2019.vivify` and siblings beside the info file) and place its prefabs, drive its
materials and replace the game's objects with them on Heck's custom events. Kenbu reads the bundle
with its own model tools and plays what the library's two Vivify maps use, as the mod's classes
do; the decision is [Vivify plays from the map's own bundle](../.sloppy/notes/01M863554X92FN22N8HNM10881.md).
The bundle is the map's own content, shipped with it; Kenbu converts it in the user's data folder and
redistributes nothing.

- The gate: "Vivify" among a difficulty's requirements (`Difficulty.vivify`), in a v3 file. It switches
  Heck's tracks on (`Difficulty.heck()`), and `unsupported_requirements()` no longer lists it.
- Data (`maps/vivify.gd`, on the loader's worker, from `customEvents` after Chroma's reader): events in
  time order (InstantiatePrefab with its id, tracks and TransformData in Godot space; DestroyObject;
  SetMaterialProperty and SetGlobalProperty with each property a constant or a point definition over
  the event's duration), the AssignObjectPrefab entries for notes, and the info's `_assetBundle`
  checksums (`Song.asset_bundles`). Asset paths are lower case, as the bundle's container keys them.
  What is not played is counted in `skipped` and lands in the beatmap's warnings ("Vivify: Blit not
  played (1)").
- The bundle (`game/vivify/bundle.gd`, on the same worker, from `main.gd` `_load_level`): the first of
  `bundleWindows2019.vivify`, `bundleWindows2021.vivify` that exists goes through
  `content/loader.gd` `install` (kenbu-import, then kenbu-shader for the Direct3D 11 programs) into
  `user://content/unknown/<md5>/`, once. kenbu-import's sidecar gives `source.crc` (CRC-32 of the
  unpacked data, the checksum `AssetBundle.LoadFromFile` checks and the info lists) and `by_path`
  (each container path to a prefab's glTF node or a material's sidecar index, materials no renderer
  uses converted too). A checksum that differs from the info's refuses the bundle, as the mod does.
  The model is read off the GPU there and kept for a retry of the same map; `main.gd` frees it at quit.
  Android bundles carry GLSL ES programs only and are not tried; Turret Orchestra's Windows 2021
  bundle does not convert yet (its serialized file names a common string the type-tree table lacks).
- The scene (`game/vivify/scene.gd`), built by `game.gd` before the music (a step of its own in
  `start_over_frames`), under the world beside the Chroma stage (the player's ride carries the player
  past it): `main.gd` `_finish_vivify` has made the model's textures and materials over frames while
  the play waited (content/loader.gd `finish_over_frames`; `start` alone finishes it there), and every
  InstantiatePrefab becomes a pivot holding a copy of its prefab, turned
  by `content/space.gd` TURN, all made then and shown from the event's time until a DestroyObject of
  its id. A prefab on tracks follows them each frame as TransformController does (Heck's tracks from
  `game/heck/tracks.gd`, fed the transform events of tracks with `TRACK_VIVIFY`). Material and global
  properties are channels per material and name: the latest event at the song time sets the value,
  a curve eased over its duration; before the first event the bundle's own value, which `finish` puts
  back. A global reaches every translated pass that declares the uniform. Everything is a function of
  song time; seeking back replays.
- Object, saber and trail prefabs: AssignObjectPrefab for colorNotes (arrows, and dots by
  `anyDirectionAsset`), burstSliders, burstSliderElements, bombNotes, their debris assets and each hand's
  saber and trail, one prefab set per track, Single or Additive, null keeping the game's own look
  (`Vivify.look_for`, `hand_timeline`). Each look and colour has a pool made while the scene loads;
  objects in flight take their look again when an assignment changes, dots break into the colour
  notes' pieces, and `_Cutout`/`_ArrowCutout`/`_CutPlane` follow the dissolve and the cut.
  `game/blade.gd` `show_vivify_saber` and `show_vivify_trails` mount the map's saber and trails; a
  trail samples `trailSamplingFrequency` times a second (50 unless set) over `trailGranularity`
  sections (60), FollowedSaberTrail's defaults, not the custom-saber mod's 120 and 45.
- Animators (`game/vivify/animator.gd`, from the AnimationClips and AnimatorControllers kenbu-import
  writes into the sidecar): states, transitions, Any State, cross-fades, 1D blend trees and layers,
  played on song time from when the prefab was placed, with SetAnimatorProperty; seeking back resets
  them.
- Post-processing and cameras (`maps/vivify_post.gd` reads them; `game/vivify/post.gd` plays them on
  the main thread, `game/vivify/post_effect.gd` draws on the render thread): a Compositor on the world's
  WorldEnvironment carries one CompositorEffect after the transparent pass, so both eyes and the desktop
  view draw it; it is off while no blit runs. Per eye it copies the image into a half-float texture
  read as Unity reads render textures (bottom row first, true linear: the Mobile renderer keeps a unorm
  image halved), runs PostProcessingController.RenderImage over it (orders in Unity's sequence, highest
  priority first, ties in the order applied; `_Main`, screen textures and second cameras as sources and
  destinations; pass -1 for all passes; a zero-duration blit for the frame it fires) and copies it back.
  A blit's material is its translated passes rewritten as GLSL for RenderingDevice
  (`game/vivify/blit_shader.gd`): Unity's blit quad, identity model and view and an orthographic
  projection through the translator's own vertex code, `_MainTex` the source, its `_TexelSize` set,
  other uniforms in one std140 block filled from the ShaderMaterial each frame (so SetMaterialProperty
  and a Blit's own properties animate it), the pass's blend and colour mask. The Mobile renderer gives
  an effect no earlier point that survives MSAA, so every order runs there, before Kenbu's glow.
  CreateScreenTexture (and DestroyTexture) makes per-eye textures at the image's size over the ratios;
  CreateCamera a SubViewport per eye following the player's eyes, whose own effect keeps its picture
  and depth. Screen textures and cameras' pictures reach spatial shaders that declare them as globals,
  each eye its own: kenbu-shader gives every 2D global texture but Unity's own (`unity_*`, the lights'
  falloff, the shadow mask) a right-eye twin `<name>_kenbu_eye1`, read where VIEW_INDEX is 1
  (emit.rs `per_eye`), and post.gd sets both (`_eye_texture`; the desktop's one picture serves both).
  In a blit program the twin is fed as its global (`program_for`): the blit binds each view's own.
  SetCameraProperty: depthTextureMode asks Godot for its depth copy (an invisible triangle whose
  material reads it), clearFlags/backgroundColor set the world's
  background, culling puts the tracks' prefab instances on a spare layer (16-18) the culling camera
  leaves out or alone draws, bloomPrePass/mainEffect switch Kenbu's glow. While a Vivify scene plays,
  the world's cameras see to 5000 m (Beat Saber's skies stand 1000 m out). SetRenderingSettings'
  ambient colours and intensity become the Unity globals the translated shaders read (unity_Ambient*,
  the flat probe unity_SHA*, glstate_lightmodel_ambient); its other keys are counted as not played.
- Lights (`scene.gd` `_mark_lights`, `_make_light_slots`, `_play_lamps`): the brightest directional
  Light is the main light (`_WorldSpaceLightPos0`, `_LightColor0`, Unity's linear colour times
  intensity). Point and spot Lights each get a Godot light that only carries their values (cull mask
  0), so Animators that drive a light's intensity, range, angle, colour or enabled flag show. They
  are drawn as Unity's forward renderer draws them, chosen each frame by how much they light the
  player's eye (Unity picks per renderer). Per pixel go the Important lights and, of the Auto ones,
  as many as QualitySettings.pixelLightCount allows: Beat Saber's is 0 (Turret Orchestra's footage
  shows it: its light strips' ForwardAdd pass adds their texture once per pixel light, and they show
  the texture alone), SetRenderingSettings may raise it. kenbu-shader translates a shader's ForwardAdd
  pass once for POINT and once for SPOT, and when the map can have pixel lights each built material
  gains that many copies per type (at most 8) chained after its passes, additive, lit through
  `unity_WorldToLight`, Unity's falloff texture and a soft disc for a spot's cookie. The four point
  lights left are the base pass's vertex lights: kenbu-shader picks a ForwardBase pass's
  VERTEXLIGHT_ON variant, and the scene fills `unity_4LightPos*`, `unity_4LightAtten0` (25 / range^2)
  and `unity_LightColor`. Spot lights not drawn per pixel go to Unity's light probes, which Kenbu does
  not light. Real cookies are not drawn. A translated pass reads VFACE as `FRONT_FACING`
  undone for a mirrored instance (negative determinant): Godot shows such an instance by culling the
  other side, Unity by flipping the winding, so only Unity keeps VFACE true on the faces it shows.
- Shadows (`game/vivify/shadow.gd`, `shadow_depth.gd`): when SetRenderingSettings' qualitySettings
  turn shadows on (Beat Saber's are off) and the main light's m_Shadows type is not None, the main
  light shadows what lies within shadowDistance of the player's eyes, hard (shadows 1 or a hard light)
  or soft, at m_Shadows' strength, fading over the last fifth of the distance (StableFit by distance
  from the eyes, CloseFit by depth). An orthographic light camera (one picture, 1024 or 2048 texels
  by shadowResolution, kept to whole texels as the eyes move; shadowCascades is not played) draws the
  world layer, and a compositor effect copies its depth into an R32 float texture. kenbu-shader picks a
  ForwardBase pass's SHADOWS_SCREEN variant and stands its `_ShadowMapTexture` sample (Unity's
  screen-space mask) in with `kenbu_screen_shadow`, worked out at the pixel from project.godot's shader
  globals (`kenbu_shadow_*`): a normal offset, a slope-scaled depth bias and a 2 x 2 (hard) or 4 x 4
  tent (soft) filter, lerp(_LightShadowData.x, 1, lit) as Unity collects it. The mask is not faded:
  the compiled pass fades it out over the last fifth of shadowDistance itself
  (UnityComputeForwardShadows, from `_LightShadowData` and `unity_ShadowFadeCenterAndType`), and the
  mask skips its taps past shadowDistance, where that fade is whole. Only passes of opaque queues receive (`kenbu_shadow_receiver`), as
  Unity's screen-space shadows reach no transparent
  queue. Casters are what writes depth in the light's view, with the passes' own vertex programs and
  discards (not their ShadowCaster passes); a transparent material's depth prepass, which Kenbu
  otherwise folds into Godot's alpha prepass, is kept as a pass only an orthographic camera draws
  (`Translated.caster_header`): Turret Orchestra's wheat cards streak its ground with their shadows
  as in its footage. Casters reach twice the shadow distance towards the light.
- Text (`game/vivify/text.gd`): a TextMeshPro gets glyph quads laid out from its font asset (face
  metrics, glyph and character tables, SDF atlas, which kenbu-import exports) in its RectTransform less
  the margins, wrapped and aligned, drawn with the component's own material (TextMeshPro/Distance Field
  translated). The text's copy of that material takes the component's faceColor (`m_faceColor`) as
  `_FaceColor`, as TMP_Text.faceColor does on an instance: Lifelike's atlas material keeps a near-black
  face that Beat Saber shows white. Rich text tags, fallback fonts and UI text are not shown.
- Grass (`game/vivify/grass.gd`): a renderer whose material is Bytesized/Grass (Roystan's tessellated
  geometry-shader grass) grows its blades while the scene loads (stage GRASS, a time slice at a time):
  the base triangles cut the Direct3D way into rings by the hull's factor, one blade per triangle at
  its first corner with the geometry stage's random place, turn, bend, size and lean, drawn as one
  MultiMesh whose vertex stage grows blades with distance as the geometry stage does. The wind is
  left out.
- A prefab placed on tracks keeps its own transform until one of its tracks is animated at or after its
  placement, as Heck's TransformController applies values only on a frame a track updated.
- Not played, and listed in the warnings: texture and keyword properties, InstantiatePrefab's
  `parentTrack`; video players, UI text, LineRenderer, TrailRenderer and audio inside prefabs; a
  material property on
  a material Kenbu builds from a hand port or an SDK family (Unity's Standard): those take Kenbu's own
  uniform names, so only translated shaders hear the map; SetRenderingSettings' fog, skybox, sun,
  reflections and quality settings.
- The library: Turret Orchestra (4a2b3) plays its whole Vivify world: test chambers, turrets, the
  elevator riding up with the player, the turret choir, the exit door and the outdoor ending, with
  companion-cube notes. Lifelike (43a25): its BeatSaver zip has no bundle; without one it plays its
  Chroma and Noodle parts and its Vivify badge reads "Required · bundle missing, its scene is not
  shown" in the warning colour (`Vivify.has_bundle`), and what is left is mostly dark (the map's
  Chroma environment builds a black room for the bundle's scene). With the bundle beside it, its
  world plays, its camera asks for the depth texture and its camerawarm blit warms the image for the
  first 160 beats.
- Tools: `tools/noodle_shot.gd` renders a Vivify map like any other (it plays through `main.gd`).

## Menu music, credits and settings (`ui/`)

- `ui/music.gd`: plays `assets/music/` (see its `CREDITS.md`) in the menus as a crossfaded
  rotation, levelled per track (measured loudness offsets in dB: observing_the_star 0,
  synthwave_4k -5, exploration_theme +2, drifting_nebula -8, chillwave_nightdrive -10; only
  exploration_theme loops seamlessly), fades under a song preview and stops during play. It plays
  on the `Music` bus (see Environment).
- `ui/credits.gd`: a credits screen. The two CC BY 3.0 tracks must be credited with their licence
  links exactly as `assets/music/CREDITS.md` says; the icon library's licence is credited too, and
  a "Game sounds" card says the judgement sounds are Kenbu's own, synthesised in the game.
- Settings add `reduce_flashing` (default false) and `music_volume` (0..1, default 0.6);
  `settings.game_options(xr)` passes `reduce_flashing` to the game.
- `avatar_heights` (`[avatar_height]`, avatar MD5 or `own` -> 0.9..1.1, only those off 1 written;
  `avatar_height(md5)`, `set_avatar_height(md5, share)` step and clamp it): how tall each avatar
  stands against the headset player (see Avatar, sizing). A hand-edited value that is no number
  reads as Automatic, one out of range is clamped, a key that is no MD5 is dropped.

## Map videos (`maps/cinema.gd`, `maps/video_fetch.gd`, `game/cinema/`, `ui/video_card.gd`)

A map can come with a music video for the Cinema mod (github.com/Kevga/BeatSaberCinema, GPL-3.0;
read for its format and behaviour, no code taken): a `cinema-video.json` beside the info file names
the video (a YouTube id or another site's address) and how it plays. Kenbu downloads it on request
and plays it on a big screen in its own world, in time with the song. Cinema is a supported
capability (`Difficulty.unsupported_requirements()`); 4 maps in the library carry a config, all of it
as a suggestion.
- `maps/cinema.gd` reads the config when the song loads (`Song.cinema`, null without one), as
  VideoConfig.cs, Placement.cs and CurvedSurface.cs read it, already in Godot's frame: positions
  `(x, y, -z)`, rotations by `Points.unity_euler`, the offset in seconds. Played: `videoID` /
  `videoUrl`, `title`, `author`, `videoFile`, `duration` (shown), `offset`, `playbackSpeed`, `loop`,
  `endVideoAt`, `screenPosition` (default 0, 12.4, 67.8), `screenRotation` (default -7, 0, 0; the
  README says -8, the code -7), `screenHeight` (25; the width follows the video), `screenCurvature`
  (automatic: an arc centred on the player, as the mod's curved-screen default), `curveYAxis`,
  `screenSubsurfaces` (32, 1 to 512), `transparency`, `colorBlending`, `bloom`, `colorCorrection`
  (brightness, contrast, saturation, hue, exposure, gamma, clamped to the README's ranges),
  `vignette` (rectangular or elliptical, radius, softness) and `additionalScreens`. Not played, and
  listed in `Cinema.warnings`: `environment` (changes to the game's own objects; Kenbu's world is its
  own), `environmentName`, `allowCustomPlatform`, `mergePropGroups`,
  `forceEnvironmentModifications`. `disableDefaultModifications` keeps what the world otherwise
  clears for the screen (`World.SCREEN_HIDES`: the moon and its halo, see the screen below). `configByMapper`, `bundledConfig`, `formatVersion` and
  `userSettings` do not change playback.
- Time: video time = song time × `playbackSpeed` + `offset` (PlaybackController.cs
  GetReferenceTime). `frame_time(t, length)` is negative while nothing shows: before the song, before
  the video's own start (a negative offset delays it), after its end or `endVideoAt`; a loop wraps.
  `level(t, length)` fades in over 0.4 s as the video starts and out over its last second. The screen
  follows the song clock (`game/clock.gd`) every frame, so pauses, seeks, a practice start and any
  song speed carry over with no sync of their own; the mod's fixed 0.0667 s lead is Unity's player
  lag and has no counterpart here.
- Where the video is: the mod's own download beside the map (`videoFile`) first, else Kenbu's in
  `Cinema.cache_dir` (`user://cinema/<videoID>.<ext>`, or `url-<hash>` for an address). Kenbu never
  writes into a songs folder; Remove deletes only its own copy.
- `maps/video_fetch.gd` (Node, owned by the menu): `fetch(cinema)`, `cancel(cinema)`,
  `remove(cinema)`, `status(cinema)` (`state` IDLE / FETCHING / FAILED, `progress` 0..1 or -1,
  `received` and `total` bytes, `message`), `signal changed(key)`. It runs yt-dlp (found on PATH or in
  the usual Homebrew and local folders, since an app started from the Finder has only the system's
  PATH) with `--ignore-config` and a progress template it parses, one thread per download polling
  the process (it never blocks the main thread or waits on a full pipe). The format is H.264 up to
  1080 lines, video only (`FORMAT`): the song plays its own audio, H.264 decodes in hardware on every
  Mac and in software elsewhere, and a single stream needs no ffmpeg merge. A cancel kills the
  process and removes the partial file; a failure keeps yt-dlp's last `ERROR:` line, without its
  prefix, as the message. A missing yt-dlp is reported before anything starts.
- `game/cinema/decoder.gd`: Godot 4.7 plays only Ogg Theora, decoding it on the main thread and
  seeking it slowly, and a transcode would cost a second copy of every video on disk. Instead an
  ffmpeg process (`-hwaccel videotoolbox` on macOS) seeks to the frame (`-ss` before `-i`) and writes
  constant-rate planar YUV 4:2:0, at most 1080 lines and 60 frames a second, into a pipe; a thread
  reads up to 6 frames ahead into R8 images, mipmapped there, each with the video time it shows.
  The screen asks for as many lines as it spans degrees of view times 24 (`Screen.lines_for`, from
  the eyes over the stand, the tallest-looking copy deciding; 360 to 1080), a little over the ~20
  pixels per degree a Quest 3 eye shows: the default screen, 25 m tall 68 m away, spans 21 degrees
  and decodes 496 lines. A 1080-line frame drawn there was shrunk 2.4 times with no mipmap, which
  shimmered and crawled as the head moved, and that noise is what the headset's video stream
  encodes worst; the shader samples with trilinear filtering. `take(t)` on the main thread hands over the newest frame due by `t` (from half a frame before it); a time behind what is
  held (more than 0.25 s), or beyond what is decoded (more than 1.5 s, plus how far the song ran on
  before the last start's first frame came, up to 5 s), restarts ffmpeg there, and a restart's
  frames carry its generation so none of an older one shows. A generation is never restarted forward
  before its first frame: an ffmpeg slower than 1.5 s to start (a cold hardware decoder, a software
  fallback format) was restarted over and over and never showed a frame. ffmpeg's stderr is dropped
  unread, which closes it; ffmpeg ignores SIGPIPE, so a damaged file's log lines fail to write
  rather than fill the pipe (157 KB of decode errors, every frame still delivered). Measured on
  this Mac (M3 Max): 1080p H.264 decodes at about 300 frames a second after a start of about 0.25 s; the
  main thread spends about 0.25 ms uploading a 1920 x 812 frame, once per video frame. `probe` reads
  the size, rate and length with ffprobe on the load worker (`video_option`, which `main.gd` calls
  beside the beatmap and audio; {} when the video or ffmpeg is missing, or the file holds no video).
- `game/cinema/screen.gd` and `screen.gdshader`: the world builds the screen on its first frame
  after `begin_song` when the game's options carry `video` (the setting `map_videos`, on by default,
  and a downloaded video), and the screen makes its three plane textures one a frame before it
  shows. Built with the song, the screen took 13 to 25 ms of the main thread (about 18 ms of it the
  textures; the rest came while its decoder started ffmpeg, though the screen's own work is under
  1 ms), which beside the Chroma stage's setup made a frame long enough to freeze the headset
  (Scene flow, step 2; `tools/hitch_probe.gd`). `world.end_song` stops it. The mesh bends through the arc in `subsurfaces` strips about the
  player's side, as CurvedSurface.cs does; extra screens share the mesh and material. The shader turns
  BT.709 limited-range YUV into colour, applies the colour correction in display space and the
  exposure in linear, and the vignette and fade. The mod's soft additive blending (on unless
  `colorBlending` is false) is drawn with premultiplied alpha, alpha taken from the brightest channel:
  dark parts of the video let the world through, as the mod's screen does. `transparency: false` puts
  a black body behind the screen, fading with it, so nothing shines through. `bloom` lifts bright
  pixels above 1 (by 0.35 at bloom 1) for the world's glow, whose threshold is 1. The screen is
  unshaded, without fog, and drawn after the world's transparent parts. While it stands the world
  hides its moon and halo (`World.SCREEN_HIDES`, through the platforms' part hiding; a preset its
  Portal and Halo, `sidecar.gd` `SCREEN_HIDES`, unless its sidecar names its own), unless the
  config sets `disableDefaultModifications`: they stand behind the default screen and are HDR
  bright, so the soft blend let the eclipse, its rings and its flare through even bright parts of
  the picture, as the mod's own default changes clear the game's objects behind its screen.
- `ui/video_card.gd`, on the song page under the mod badges for a map with a video: its title and
  uploader, and Download (with progress and Cancel) or Remove; what to install when yt-dlp or ffmpeg
  is missing, and the download's error.
- Tools: `tools/cinema_shot.gd` renders the world with a map's video at chosen song times (downloading
  it first when needed) and prints the frame time due against the one shown.
- Not done: the mod's environment changes beyond the default clearing (Kenbu's world is its own)
  and its per-environment screen placements (Kenbu has one world, so the solo default stands), the
  in-game offset editor and video search, playlists' `customData.cinema`, a video in the menu's song
  preview, and a screen that dims and slows with a failed song (Kenbu ends the play instead).

## BeatSaver browser (`maps/beatsaver.gd`, `ui/`)

Look up and download community maps from inside Kenbu through BeatSaver's public API
(https://api.beatsaver.com/docs; read it before changing the client). No login is needed.
- `maps/beatsaver.gd` (Node): `func search(query: String, sort: String, filters: Dictionary, page: int) -> void`
  → `signal results(page: int, maps: Array, total: int)`; `func download(map: Dictionary) -> void`
  → `signal download_progress(id: String, fraction: float)`, `signal download_finished(id: String, folder: String)`,
  `signal download_failed(id: String, message: String)`; `func fetch_image(url: String) -> void`
  → `signal image_ready(url: String, image: Image)`; `func is_installed(id: String) -> bool`.
  Also `search_failed(page, message)`; `lookup(id)` → `map_found(map)` / `lookup_failed(id, message)`;
  `fetch_audio(url)` → `audio_ready(url, stream)` / `audio_failed(url, message)`;
  `set_songs_dir(dir)`, `refresh_installed()`, `is_downloading(id)`; `temp_dir` (`user://beatsaver`).
  Sorts: latest, relevance, rating, curated. Filters: chroma, noodle, cinema, vivify, curated,
  verified, ranked, NPS, BPM, rating and duration ranges. Endpoints: `/search/text/{page}`,
  `/maps/id/{id}` and the CDN URLs in their answers.
  Each map is a Dictionary normalised from the API's map detail (id, name, song and author names,
  mapper, BPM, duration, cover, preview and download URLs, hash, rating, ranked flags, tags, mod
  flags, and per difficulty the characteristic, name, NPS, NJS, counts, stars and mod flags).
- Downloads unzip into `songs_dir` as `<id> (<song name> - <mapper>)`, the naming the user's
  library already uses; the new song joins the library without a restart. Zip entries that would
  leave the folder (`..`, absolute paths) are refused, and a download without an info file is
  removed and reported as failed. The install writes `metadata.json` with `addedDate` (local time),
  as the library's download tool does, so "date added" sorting places new maps. A song without
  `metadata.json` (copied in by hand, or downloaded before installs wrote it) takes its info file's
  modification time as its date added (`maps/loader.gd`), so every song has one.
- Requests are throttled (at most 2 at once, at least 250 ms apart; BeatSaver documents no rate
  limit) and send a generic `User-Agent: Kenbu/0.1`. Maps are never redistributed (BeatSaver's
  terms).
- `ui/beatsaver_tab.gd`: `setup(client, songs_dir)`, `signal song_installed(folder)`,
  `preview_started` / `preview_stopped` (the menu music ducks), `set_xr(xr)`. Search, sort,
  filters, results with covers, audio previews, download with progress, an installed badge; more
  results load on scroll. On the desktop a pause in typing searches; in VR the search field opens
  `ui/keyboard.gd`, an on-panel keyboard (there is no system keyboard in the headset), and typing
  there searches on its Search key or when it closes.

## Custom content, spectator and avatar

Models come from BeatMods (beatmods.com, which
absorbed ModelSaber): `.saber`, `.whacker`, `.bloq`, `.pixie`, `.plat`, `.avatar`, all Unity
AssetBundles (UnityFS, LZMA/LZ4, type trees present, D3D11-only shaders). Kenbu reads them itself
and rebuilds what each Beat Saber mod does with them; it never redistributes them. Built: the
importer and the loader, which import and draw any of them (`tools/content_shot.gd`), and their
use in play and in the menus: sabers, note sets, walls, avatars and platforms, each in its section
below.

### Content (`tools/kenbu-import/`, `content/`)
- `tools/kenbu-import/`: a Rust command-line importer (its own UnityFS reader, a vendored and
  hardened `rabex` for type trees), built by `scripts/build-tools.sh` into
  `tools/bin/kenbu-import` (the build runs its unit tests, clippy and rustfmt; `scripts/test.sh`
  does not build it). `kenbu-import <bundle> <out_dir>` writes `model.gltf` (+ `.bin`; hierarchy,
  meshes, skins, morph targets; no images or materials), `textures/` (DDS with the stored BC
  blocks and mips, PNG only for uncompressed/decoded formats) and `sidecar.json` (format 1: the
  descriptor, every component with references resolved to glTF node / material / texture
  indices, every material's shader name, declared properties and saved values, renderer and
  GameObject activity, the humanoid map, `by_path`: each container path to a prefab's node or a
  material's index, and `source.crc`: Unity's bundle checksum). Exit codes: 0 ok, 1 error, 2 usage,
  3 timeout.
  What it guarantees in the glTF: Unity's left-handed space mirrored once; skin influences merged
  per joint with unused slots zero; a mesh with only a second UV set gets a zero first set; morph
  targets are each channel's last frame, written as sparse accessors (dense when smaller) on
  whole-range accessors shared by the mesh's draws, each target's indices in a view of their own
  (Godot 4.7 rejects sparse indices that do not end their view, gltf_accessor.cpp L589), with
  node weights weight / last frame weight; hierarchies deeper than 1,000 levels are refused
  (Godot's loader overflows its worker's stack near 4,500).
  Unity's Cloth has no solver in Kenbu, so the importer carries a Cloth on a skinned mesh over as
  Dynamic Bone (`src/cloth.rs`): its m_Coefficients are per position-welded vertex, and the bones
  that mostly carry free vertices (maxDistance > 0) become DynamicBone chains from the pinned bone
  above them, appended to the components with `"from"`: the Cloth's index. Gravity and external
  acceleration become m_Force, Cloth's damping and m_WorldVelocityScale the damping and inertia,
  its Capsule and Sphere colliders DynamicBoneColliders (each once per model and once per chain;
  a sphere pair on one node whose centres part along one of its axes one capsule between them
  with the larger radius, as Unity sweeps a pair into a tapered capsule; other pairs stay two
  spheres), and elasticity 0.2 with stiffness 0.6 keep
  each segment within about 47 degrees of its rest shape (a sleeve's drapes are never thrown over
  the head). Humanoid bones, the bones above them and bones another drawn skinned mesh uses stay
  with the body, so a cape or coat skinned to the spine keeps its skinning (listed in `warnings`).
  An unbranched chain's bones that point more than 30 degrees up are turned to hang in the rest
  pose. YoRHa No.2 Type A and Type B's sword tassels stood 0.4 m up from the pommel without it;
  23 of the 463 mirrored avatars have a Cloth, 13 become chains.
- Development-time oracles, never shipped: `tools/kenbu-import/compare.py` (UnityPy, element by
  element) and `gltf_rules.py` (glTF 2.0 rules with spec sections).
- Installed content lives in `user://content/<type>/<md5>/`, keyed by the file's MD5 and stamped
  with the importer's version (`Loader.install`; a folder made by another version is converted
  again; installs run one at a time).
- `content/loader.gd`: loads an imported model on a worker thread (`load_async`; GLTFDocument
  with flag 64, DDS via `Image.load_dds_from_buffer`, textures created on the main thread a few
  milliseconds a frame, `finish_some`; `load_async` can run a `prepare` on the worker too, with
  the glTF's own mesh arrays at hand),
  builds Kenbu materials from the sidecar (`content/materials.gd`, shader families in
  `content/shaders.gd`; a ColorMask 0 pass never draws; community shaders without source are
  approximated from their properties and marked so) and applies the node weights GLTFDocument
  ignores. A 2D texture that ships with one mip level, at least 64 texels a side and not
  point-filtered gets a full chain on the worker (`content/mips.gd`): the first level keeps the
  bundle's bytes, the others are made from it (a cut-out alpha scaled per level to keep the share
  of texels passing 0.5) and compressed in the source's DXT format, and the sidecar entry's `mips`
  is raised so that its samplers filter between levels; single-mip alpha-cut hair broke into specks
  at a distance. The alpha histograms read at most about 65,536 texels a level (a 4096-texel
  cut-out took about a second in GDScript, now about 50 ms) and only the levels below the first
  are compressed again. A DXT texture that cannot be given levels (no S3TC compressor in the
  build, a DXT1 one with cut-out alpha, whose levels come back DXT5) keeps its one level, logged
  once a run; `tests/content_test.gd` checks a cut-out RGBA8, a cut-out DXT5, an opaque DXT1 and
  a cut-out DXT1 texture. `content/space.gd` turns a model into Kenbu's space. `content/dynamic_bone.gd` is
  Dynamic Bone's maths, shared by sabers and avatars.
- `content/model.gd` (the result): `root`, `extra_roots` (prefabs components reference, kept
  hidden under `prefabs`), lookups by glTF node index and Unity id, `component(i)`,
  `components_named(suffix)`, `humanoid_bones()` / `humanoid_skeleton()` /
  `humanoid_bone_names()`, `apply_layers(base)` (Unity layers 3 and 6 become third-person-only
  and first-person-only). A renderer draws exactly when Unity draws it: `set_active(i, bool)` is
  GameObject.SetActive, `set_renderer_enabled`, `active_in_hierarchy(i)`, `draws(i)`;
  `set_behaviour_enabled(i, bool)` / `behaviour_enabled(i)` keep a Dynamic Bone's or collider's
  Behaviour.enabled as the events set it. A renderer
  that does not draw has its mesh taken off and no Node3D is hidden, because Godot hangs a
  Skeleton3D (with other GameObjects' skinned meshes) under its root bone's parent. Code that
  toggles content uses these, never `Node3D.visible`.
- `tests/content_test.gd` converts and loads the samples and checks them against oracle files in
  `~/.cache/kenbu/content-oracle` when present (`CONTENT_RANDOM=all` for the whole local mirror,
  `CONTENT_WORK` for its scratch folder; one model at a time, deleted before the next).
  `tools/content_shot.gd` renders a model beside its BeatMods preview.

- Materials (`content/materials.gd` `build`), in this order: a hand port registered by shader name
  (`ports`), one of the SDK families in `content/shaders.gd`, the translation of the shader's own
  compiled program, and last a guess from its declared properties, marked approximate. A blended
  material keeps Unity's queue order through `Materials.order` (`Translated.priority`: queue -
  3000, the lowest below 2501). `Loader.finish_some` registers the hand ports before it builds a
  model's materials, so a material is built alike whatever was read first and whoever loads it.
  An opaque pass's shader never writes `ALPHA`, not even under a condition that is never true:
  Godot draws any shader that writes it in its transparent pass, sorted by object and writing no
  depth, and an avatar's hair behind its face was drawn over the face.
  A texture Unity wraps is read clamped where the material reads it at the mesh's coordinates (the
  SDK families, Standard, the Uber and BeatSaber/Standard ports: `Props.on_mesh`) and every mesh
  surface drawn with the material keeps them inside it under the slot's scale and offset: the loader
  records each material's lowest and highest UV (the first set, the one those slots read) from the
  glTF's arrays on the worker, each glTF mesh once (`Loader._measure_uvs`, `Materials.MESH_UV`; none
  for a material a particle system, trail, text, a renderer without a mesh or an event also uses,
  nor for a wall's, which may be drawn on the core cube). Wrapping then changes only what the filter
  takes from the far edge, which a UV island lying on the edge bleeds into at the small mip levels:
  Vanilla's and Chocola's faces, mirrored about the texture's edge, had a dark seam down the middle
  from 4 m away. Uber's maps read past `_PARALLAXMAP`'s shift keep Unity's wrap, as do translated
  shaders and the trail and note ports: their coordinates are computed, and a translated program's
  sampling coordinates are not traced back to the mesh's, so an avatar drawn by a translated shader
  (Poiyomi, lilToon) can still show the seam.

### Translated shaders (`tools/kenbu-shader/`, `content/translated/`)
- `tools/kenbu-shader/` (Rust, uses `kenbu-import` as a library) reads every Shader object in a
  bundle, picks the subshader, passes and the variant each material's keywords select, decodes the
  Direct3D 11 bytecode (DXBC, SM4/5), infers types over the structured control flow and writes one
  `.gdshader` per pass: constant-buffer lanes become Unity's properties and built-ins computed from
  Godot's matrices in Unity's world (Kenbu's with Z negated, the importer's X mirror undone),
  GrabPass becomes the screen texture, `_CameraDepthTexture` the depth texture. `--batch`,
  `--dump` (a listing) and `--gles-pairs` (Unity's own GLSL ES programs, for cross-checks) are
  development aids.
- `content/loader.gd` `install` runs it after the importer; the model folder gains `shaders.json`
  and `shaders/`. `Translated.is_current(dir)` compares the translator's version, so a change to
  its output must bump `tools/kenbu-shader/Cargo.toml`; `install` and the BeatMods client's
  start-up check then translate again.
- `content/translated/translated.gd` completes each pass per material: blend, cull, depth and
  stencil from the resolved render state, glow from the alpha the pass leaves in the target (Beat
  Saber's bloom reads it): for BeatMods models Kenbu's own glow (content/shaders.gd `GLOW_ENERGY`,
  whitened towards the colour's peak), for a Vivify bundle, a whole scene, what Beat Saber's bloom
  adds to a large surface (`SCENE_GLOW_ENERGY`, 0.25 of the colour per unit of alpha, hue kept, so a
  sky whose alpha is its luminance is not washed out), textures with their own sampling, one ShaderMaterial per Unity pass
  chained by `next_pass`, and a model's blended materials in queue order. `set_parameter` sets a
  property on every pass.
- Not expressible in Godot and marked approximate: geometry stages (dropped), tessellation (run
  per vertex), structured buffers, blend pairs outside mix/add/premultiplied/multiply, stencil
  masks. Unity's lights, probes and fog are fixed values. The ambient (unity_SHA*, unity_Ambient*,
  unity_IndirectSpecColor) starts black on every translated material, as in Beat Saber's scene
  (`translated.gd` `AMBIENT`), not at Unity's editor sky the translation declares; only a Vivify
  map raises it.

### Sabers (`content/sabers/`)
A `.saber` or `.whacker` drawn the way CustomSabersLite 1.0.3 shows it; `saber_model` is empty
unless one is picked, and Kenbu's blades stay the default.
- `library.gd`: the installed sabers by MD5; loads one and keeps it while it is the choice.
- `asset.gd`: what the mod reads from the prefab: the descriptor, LeftSaber and RightSaber, each
  CustomTrail (ends measured on the prefab, length, colour type and colours; a whacker's from its
  JSON), each EventManager with its combo and accuracy filters, the colourable material slots
  (`_CustomColors`, else `_Glow` or `_Bloom`) and the DynamicBone components.
- `instance.gd`: one play's copy. `attach` puts a part on its blade at the rod's base on the
  BLADES layer; colours, SetActive and Renderer.enabled follow Unity's rules; events run through
  `unity_events.gd` (persistent calls compiled once). A trail whose material is only guessed
  draws as Kenbu's trail in the trail's colour. Trails are made when a blade takes its part and
  take the play's colours then, whenever `set_colors` ran.
- `trail.gd`: the mod's trail: 120 Hz samples, 45 cross-sections on a Catmull-Rom curve, one mesh
  updated in place.
- `feed.gd`: the events of a play (level start and end, slices per saber, combo and multiplier,
  accuracy, combo breaks, wall contact, fail, the legacy light events) from `game.gd`'s `judged`
  signal, `score()` and `beatmap()`: each judgement in its order, its slice on the blade that cut.
- `dynamic_bone.gd`: a DynamicBone component on a converted model's nodes and Skeleton3D bones as
  Godot keeps them; the maths is `content/dynamic_bone.gd`, Dynamic Bone 1.3 as the mod's embedded
  DLL computes it (shared with avatars). Stepped on the song clock for parts on a blade.
- `shader_ports.gd`: hand ports of the trail shaders, BeatSaber/Uber and BeatSaber/Standard, each
  taking only the shader version it was written from (`VERSIONS`, by declared properties); any
  other version is translated. `register()` is the one list of every hand port, the note and wall
  ports included, so a material is built the same whichever model was opened first.
- `game/blade.gd` hides the rod and its ribbon while a custom saber is attached; cutting is still
  judged from the rod's base and tip.
- Not yet: Animator clips, ParticleSystems and AudioSources (their event calls are logged hooks).

### Notes and walls (`content/notes/`, `content/walls/`)
- `notes/note_set.gd`: a `.bloq` as CustomNotes 2.6.9 shows it: the descriptor's flags, one prefab
  child per variant (arrow, dot, chain head, link, bomb) with the mod's fallbacks, each at its
  world pose in the prefab at 0.4 x the note size, `<game material>_replace` swapped for Kenbu's
  note body, mark and bomb shell, and `_Color` = note colour x strength where the mod colours.
- `walls/wall_set.gd`: a `.pixie` as CustomWalls 1.6.4 uses it: the `pixie` renderer's material on
  the wall's core with `_Color` = the wall colour, inside Kenbu's frame (`wall_frame`) or as an
  overlay, on the wall's own mesh when ReplaceMesh is set.
- `notes/shader_ports.gd`: hand ports for the P/Complete family (the `_Cube`/`_SpecAmount` build),
  the CustomWalls shaders and the wireframe geometry shader (as a barycentric mesh copy).
- `game/looks.gd` builds a play's prototypes and one pool per variant; `game/spawner.gd` sizes the
  pools to the map's peak in flight, so a play allocates nothing; `game/object_view.gd` carries one
  instance per note and gives it back on release or at the miss mark; `game/wall_view.gd` draws the
  core or overlay. Headset-only notes go on HEADSET_ONLY with Kenbu's on SPECTATOR_ONLY. Hit
  volumes, timing and scoring read none of this.
- Debris stays Kenbu's: CustomNotes has no debris of its own (a `.bloq` holds none and the mod
  only removes its note on a cut), so a cut custom note leaves the game's halves in the note
  colour, and a bomb the game's burst.
- A wall's material is mapped by the core's own UVs, each face showing the texture once: the mod
  changes no UVs, so a material that does not tile by the object's scale (the mod's
  `BeatSaber/Tiling` shaders do) stretches with a long wall, as MysticalSnowWalls' noise does.
- One note set and one wall stay loaded for retries and are released when another is opened or
  at quit; nothing static keeps a GPU resource past the RenderingServer. `main.gd` reads the
  chosen ones before a play is built (`cache_async`), so the build finds them kept.

### BeatMods browser (`content/beatmods.gd`, `ui/models_*.gd`)
- The client asks only `GET /api/v3/assets?type=&page=&limit=100` and the file URLs in its
  answers, on beatmods.com only, one request at a time with pauses, as `Kenbu/0.1`. The API has
  no search or sort, so a kind's whole listing is kept for a day in `user://beatmods/` and
  searched, sorted and filtered locally (sorted by a key made once per model, `_sort_key`: a
  comparison per pair took 50 ms on 2,000 sabers). The tools' versions, which decide what is
  converted again, are asked on a worker: each asks starts the tool. Kinds: saber (`.saber` and unpaired `.whacker`), note,
  wall (BeatMods lists none), avatar, platform.
- A type is read page after page until the pages hold the answer's `total`; in an answer without
  one, while pages come full. A page with no id not seen before (a server ignoring `page`) and 80
  pages end it. The whole catalogue is 34 requests (sabers 22 + 1, notes 2, walls 1, avatars 5,
  platforms 3).
- Counts: a `.whacker` whose `altFormat` link is a listed `.saber` is that saber's card (10 of the
  12); NSFW models are hidden by default, and the count beside the sorts leaves them out with a
  note under it ("2,178 sabers", "8 NSFW hidden": BeatMods' 2,184 `.saber` and 12 `.whacker`, less
  10 twins and 8 NSFW).
- Dates: the details show when a model was first published. A model moved from ModelSaber has its
  old id, which is its upload time to the second; its `createdAt` (and the v2 API's `date`) is that
  time read with a 12-hour clock, up to 12 hours off. Others have `createdAt`. Only a placeholder
  old date (three avatars, 2001) falls back to the move ("On BeatMods since 24 Oct 2026"); having no
  known upload, those sort last under Newest.
- Conversions run the importer and translator as child processes that `Loader.stop_conversions()`
  kills; the client calls it when it leaves the tree, again and again until each of its tasks has
  ended (the pool runs only a few low-priority tasks at once, and a conversion it starts after the
  stop would run whole), so a quit mid-conversion ends at once. Each
  conversion, and each new translation of an installed model, stages in its own hidden
  `.incoming-<md5>` folder and moves in only when whole; `remove_tree` takes hidden entries, and
  the client removes staging folders an hour old when it starts.
- Previews: stills whole (up to 32 MB), GIFs by their first 6 MB (`ui/models_gif.gd` decodes them;
  a frame the range cut is left out), cached as WebP. Downloads are checked against the
  listing's MD5, kept in `user://beatmods/files/` and converted by `Loader.install`.
- `ui/models_tab.gd` (the menu's Models page): a tab per kind, Installed, search, tag filters,
  sorts, a grid of cards and a details panel with Get, Use, Stop using and Delete (a labelled
  button of its own row, which asks before it deletes). On the Avatars tab in the headset the
  panel also offers Standing or Mirror for the avatar shown beside the menu (see Avatar). Kenbu's
  own model is the first card on every view (Installed and BeatMods' listing alike), so going back
  to it is one press away, as is Kenbu's own on the settings page's model rows; a model the player
  gets goes into use as soon as it is installed. Using a model
  writes `saber_model`, `note_model` or `wall_model` in `ui/settings.gd` (section `[models]`,
  with `note_size`, `notes_headset_only` and `wall_frame`); `Settings.game_options` hands the
  play `saber_dir`, `note_dir` and `wall_dir`. Using an avatar writes `avatar_model` and using a
  platform writes `platform_model`; `main.gd` follows both between songs (`use_avatar`,
  `_follow_avatar_choice`; see Avatar and Platforms).
- `tools/models_play.gd` runs the whole path against beatmods.com and then an autoplay with the
  models; `tools/models_shot.gd`, `sabers_shot.gd`, `notes_shot.gd` and `shader_shot.gd` render
  the page and models beside their BeatMods previews. Their output shows third-party work and
  stays outside the repository.

### Spectator (`spectator/`, `game/layers.gd`)
- With a headset, XR renders in a SubViewport the rig owns (`use_xr`; see XR) and the Mac window
  never draws the headset's view: the root viewport has `disable_3d` and no listener, and shows
  `spectator/spectator.gd`'s one camera (a SubViewport sized to the window's pixels times the
  render scale, on CanvasLayer -1; process priority 100, running while paused).
- `game/layers.gd` names every visual layer, one bit each: world, notes, walls, wall frames (an
  outline-only child of each wall, for See-through), debris, cut effects, blades, HUD, menus,
  platform, avatar, third-person-only, first-person-only, headset-only, spectator-only, preview
  (the avatar beside the menu, drawn by every camera).
  `spectator_mask(first_person, avatar, blades, hud, walls)`, `from_unity(layer, base)`,
  `apply(node, layer)`. The headset's camera (`HEADSET_MASK`) never draws the player's avatar; the
  spectator's first-person view draws the body but not its head (third-person-only).
- Views: smoothed first person, Over the shoulder (eye (1.35, 1.9, 2.0) looking at
  (-0.2, 1.2, -3)), Behind (eye (0, 2.6, 2.4) looking at (0, 0.9, -6)), Side, Follow (head
  position and yaw). Automatic: Over the shoulder while playing, first person in VR menus,
  Behind in desktop menus. Keys 1-5 pick a view and 0 automatic (not while a VR panel's text
  field has focus); the choice is saved.
  The fixed views are posed in `spectator.stage`, which `main.gd` sets every frame to the play
  space (in a song the game's lane frame): they ride with a carried player and swing round with
  turned lanes. First person and Follow smooth inside the play space and so ride already. A fixed
  view whose line from the player's head to the camera meets a Vivify scene's placed prefab is
  pulled in to 0.25 m short of it (`spectator/scenery.gd`; the meshes' triangles, made one mesh a
  frame as the line first crosses their bounds, since they have no collision): Turret Orchestra
  carries the player up a shaft whose wall held Behind's camera, which showed only that wall.
- Smoothing (`spectator/spring.gd`): a critically damped spring (ω = 2k) solved exactly for a
  target that moved linearly during the frame, so it does not depend on the frame rate; rotation
  on the rotation vector. Off / Light (16, 8) / Medium (10, 4) / Heavy (6, 2) for position and
  rotation; done in play space; in XR the frame time is rounded to whole display periods. The
  camera snaps on a view change, a menu/song change, `rig.recentered`, a jump over 1 m or 90
  degrees, and the first frame. Keep level removes roll. The blades and the avatar are never
  smoothed.
- In XR the window is redrawn every n-th frame, n the smallest that keeps the screen 1.25 times
  faster than the redraws (90 Hz on a 60 Hz screen: 2), so the window's vsync never holds the
  headset back; the XR viewport renders every frame.
- Settings (`[spectator]` in `ui/settings.gd`: view, fov, smoothing, keep_level, avatar, blades,
  hud, walls, scale, msaa, frame_rate) apply live through `Settings.saved`; the settings page's
  "Desktop view" section edits them.
- `tools/spectator_shot.gd` captures every view; `tools/spectator_movie.gd` writes a movie of a
  passage of a song with Godot's movie writer, autoplayed or played by a recorded player whose
  head and controllers stand in for a headset's (the game cuts with their blades and `main.gd`
  drives the avatar exactly as with a headset), and prints how far the hands were from the
  blades' grips and how much the limb bones changed length.
- Known issues: Over the shoulder hides about half of the left HUD plate behind the body, and
  objects despawn at z = 2, the camera's own plane, so missed notes and right-lane walls pass
  close to it. With the avatar off, first person still draws first-person-only (Camera2 hides that
  layer with the avatar; nothing uses it yet). The view keys are the number row's keycodes (not
  the keypad, nor AZERTY's unshifted row). OpenLoop's pose extrapolation overshoot shows in the
  window as in the headset, since the blades are never smoothed.

### Avatar (`avatar/`)

The rules below are what the code does about the avatar's requirements, and `tests/avatar_test.gd` holds the measured limits.

- `avatar/avatar.gd` (Node3D): a humanoid (Kenbu's default CC0 body in `assets/avatar/`, read
  with GLTFDocument at run time; `set_model(scene, bone_map, settings)` takes any other) with its
  body on the avatar layer and its head on third-person-only. API:
  `calibrate(eye_height, arm_span)`, `drive(head, left_grip, right_grip, delta)`, `reset()`,
  `hold_grips(left, right)` (where the player's hand sits in the grip pose: one fixed
  hand-in-controller offset per hand, identity for the model's own hold), `held_grip(side)`.
  The node itself is the avatar's floor: `main.gd` puts it on the rig's play space every frame, so
  the feet stay planted while a map carries the player, and the check that starts the body afresh
  when the head jumps compares heads in that space (a ride is no jump; a recentre is).
- The avatar beside the menu (`avatar/showroom.gd`, headset only; `KENBU_SHOWROOM=1` shows it
  without one): the player never sees their own body, so while the menu shows the Avatars tab or
  the settings page a second `avatar.gd` stands on a disc to the right of the menu panel
  (`place_beside`), wearing the avatar that page picks (`menu.gd` `previewed_avatar`: the details
  panel's installed avatar or Kenbu's own, or the settings' choice; choosing to wear it is still
  Use or the settings' picker). Its parts go on `Layers.PREVIEW`, which every camera draws, less
  what Unity kept for the wearer's own eyes. Standing (`ui/settings.gd` `avatar_preview`): it
  faces the player, hands at rest, turning once in 24 s. Mirror: it is driven by the player's head
  and grips reflected in the plane halfway between where the player stood when the panels were
  placed and its spot (`reflect_in`: the axes reflected, then left and right swapped so frames
  stay right-handed), the left grip driving its right hand. It is sized as the player wears it
  (their eye height times that avatar's height setting, at once when it changes), hidden
  (and not processed) on every other page, screen and state, and kept loaded to show again at once.
  `tools/showroom_shot.gd` pictures both ways; `tools/preview_shot.gd` pictures it as the headset
  draws it (multiview, the project's MSAA) at given distances, from the front, side and back.
  It is drawn only once driven (`drive` shows it), so an avatar put on or shown after the frame's
  drive is never drawn at rest or in the pose it was hidden in.
- Taking a model off (`avatar.gd` `_take_off`, when another is put on) frees it at once, not at the
  frame's end: a skeleton taken out of the tree still runs its pending update, and with it the old
  Dynamic Bones on a model already released (whose node list they share), which logged out-of-bounds
  errors on every switch. The Dynamic Bones are stopped first (`worn.gd` `take_off`,
  `dynamic_bones.gd` `release`). A model put on after the frame's drive starts from the last drive's
  head and grips (`_target_as_driven`), so it is never drawn in its rest pose.
  `tests/avatars_test.gd` `_check_switching` switches the worn and the shown avatar 16 times (hidden
  while loading, asked again before the last arrived) and checks no error, no stale skeleton update,
  no unposed frame drawn, the modifiers on the worn skeleton and nothing left behind.
- An imported avatar's Dynamic Bones (`content/avatars/dynamic_bones.gd`, a SkeletonModifier3D
  after the solver's) run as Dynamic Bone computes them (`content/dynamic_bone.gd`, the maths the
  sabers use), one per DynamicBone component, run while it is enabled and active, with every
  setting the author gave: Normal
  mode at 60 Hz steps on some of Kenbu's 90 Hz frames and carries the particles along on the
  others, Inert, the Stiffness cap, end particles, exclusions, the freeze axis and the curves along
  each tree; no m_Root moves nothing. Each tree is the model's Unity hierarchy with the glTF's own
  node scales and local transforms (model.gltf), so an armature imported at 100x keeps its colliders
  and forces at the author's size. The bones the solver poses are its own: a tree is cut above them
  and its root, when it is one, is never turned. The colliders are shared and prepared once a frame;
  a node scaled evenly takes Unity's rotation and lossyScale straight off its world basis. For the
  1.5 ms budget (solver and Dynamic Bones): a component whose transforms are all scaled evenly turns
  them with quaternions and writes bone rotations and positions straight to the skeleton
  (`_apply_fast`); only the roots are reset before a step, as the skeleton puts its bones back after
  every update; a particle tries a collider only when it reaches into the collider's bounding
  sphere; and a component's activity is asked again only after a SetActive or set_enabled. The
  particles are the same as the plain path's within 1e-5 m. A component follows its own enabled
  and its GameObject's activity (the EventManager's set_enabled and SetActive,
  `content/avatars/events.gd`), and a collider its enabled: turned on, a component's particles
  start on its transforms (OnEnable); turned off, its bones go back to rest (OnDisable). They start
  so on the first frame the solver poses the body too, where a skirt whose rest shape its leg
  colliders overlap is pushed out and springs back to its flare within about a quarter second, as
  in Unity; when the body is reset (a recentre, a teleport, a new size) each tree's particles are
  carried with its root instead, so they do not pop out again. Nothing keeps joints out of
  colliders after the step: a skirt's top flares where its author's rest shape overlaps the hips.
  On top of Dynamic Bone, the body is kept out of the chains' segments (`content/avatars/body_shape.gd`,
  `content/dynamic_bone.gd` `guard`): Dynamic Bone collides only each particle's point with its
  author's colliders, so the bone between two particles, and the mesh around it, cut through a leg;
  and authors size particles far thinner than their strands. Chocola's colliders convert correctly
  (her leg capsules lie along her thighs and shins within 6 degrees and 2 cm, the thighs' 8.8 cm
  radius against the mesh's 8.9 at the 90th percentile; the Bow's null m_Root and two null collider
  references are null in the bundle itself), and her twintail particles (4.6 cm) touched those
  colliders by at most 0.5 cm, but her twintails' mesh reaches 10 to 13 cm from their bones, and
  skinned it sank up to 5.6 cm into her thighs' median skin. From the skinned meshes, once when
  worn: a capsule for each thigh and shin (its axis moved onto the middle of the vertices the bone
  carries, its radius 0.9 of their median distance, inside the skin), one between the hip joints with
  the thighs' radius (the hips' own vertices take in a skirt's top), and each bone's mesh reach (the
  90th percentile of its vertices' distances from it). It is measured on the worker that reads the
  avatar (`content/avatars/wear.gd` `prepare`, after the rigid rest), from the glTF's own mesh
  arrays with the weights as the built mesh keeps them (16-bit, truncated: `body_shape.gd`
  `stored_weight`) and without the renderers under inactive objects, which finishing empties: the
  same shapes as reading the built meshes back (`avatars_test`, Chocola and Miku V3); on the main thread that read and the vertex walk took 40 to 70 ms. A component is kept out of each capsule its
  rest shape, each segment as wide as its bones' mesh (never thinner than its particles), is clear
  of: a necktie lying on the hips or breasts in the chest are left to their author's colliders, and
  so is every chain that hangs from the pelvis and whose author already keeps it off the hips or
  legs (skirts, kimono panels, tails so made: their panels are wide sheets a segment as wide as its
  mesh would stand off the legs, and testing their many chains every step cost Miku v4 0.6 ms). On
  the last step of a frame that steps, a segment that cuts into such a capsule is turned about its
  parent until it clears (its far end too, where it is the wider), its length kept and the particle
  kept out of its author's colliders again; a segment whose root is itself in the capsule (a sleeve
  on a forearm against the hip) is left. Frames that only carry the particles (SkipUpdateParticles)
  are guarded too: carried with a fast turn, Miku V3's twintails, hanging free behind her, sank 2
  cm into her hips between steps. Where nothing cuts in, the particles are Dynamic Bone's to the bit, and sabers
  have no guards. The guards cost at most about 0.15 ms a frame (Miku v4). On Chocola through the cuts, turns and ducks the
  skinned twintails now sink at most 0.7 cm into her thighs' median skin (3.6 cm on a few frames of
  a fast turn), against 4.1 to 5.2 cm without.
  A collider sits where the prefab puts it, root offset and all (CustomAvatars instantiates the
  prefab with its root's local position kept, AvatarSpawner.cs, and measures the eyes globally for
  such roots, AvatarPrefab.cs `GetEyeHeight`). An author's collider that holds a component's rest
  shape deeper than a segment (some particle further inside it than its segment to its parent is
  long, `content/dynamic_bone.gd` `swallowing_colliders`) is left out for that component when it is
  worn (`dynamic_bones.gd` `_leave_out_swallowing`): Dynamic Bone would throw the chain out of it
  on the first step, wherever its surface leaves room. Miku V3's 'hair sphere cap' is a capsule of
  1 m radius under a root raised 1.17 m; its axis lies across her shins and its top at her
  shoulders, and her twintails rest up to 0.9 m inside it. Kept, it threw them up over her
  shoulders on the first frames (tips 2.6 m high), and they settled lying on its top, over her
  shoulders and in front of her face; left out, they hang behind her, kept off her legs and hips by
  her other colliders and the body guards.
  An avatar's components also run bounded (`content/dynamic_bone.gd` `bounded`), as a player's
  arms sweep through hair far faster than an author's test pose: Miku V3's twintails have no
  stiffness and no elasticity past their second particle, and Dynamic Bone's Verlet step turned
  each push of her own arm, elbow and hand colliders into speed, so arms swung up from behind her
  flung them a metre over her head (tips 1.07 m above their roots, 25 m/s, alike at 72, 90 and 120
  Hz). Bounded, a push out of a collider or a guard moves a particle without giving it speed; no
  particle moves more than 4 m/s beyond the way from staying put to going rigidly with its rest
  shape (lagging is free); every segment stays within about 89 degrees of its rest direction
  (Dynamic Bone's stiffness limit at 0.3, applied last, over the colliders: given the last word, a
  collider swept fast through a chain carries it at the sweep's speed); where a bound pulls a
  particle back, only what the step still moves along a collider's or guard's push is kept out
  of its speed, so the next step does not head back into it; elasticity never overshoots on a long
  frame; and a tree with a particle that is not a number starts again on its rest shape. Through
  the same sweep the twintails' tips now stay 0.2 to 0.7 m below their roots; through autoplay,
  cuts, turns, spins, hitches and one-frame body or wrist jumps the chains' worst departure from
  rest moves by at most 0.08 of their length. Under the sweep Gothic Miku's twintails, flown out
  over her head unbounded, hang down, and Chocola's two side skirt chains, swung up to their roots'
  height, stay 0.12 m below. Sabers run
  unbounded. `tests/avatars_test.gd` sweeps a capsule through a stiffness-free rope at 72, 90 and
  120 Hz with hitches, a teleport and a frame that is not a number, and swings Miku V3's arms
  through her twintails on real frames. `tests/avatars_test.gd`
  drives Miku V3 and Chocola on real frames, stepping the skeleton 1/90 s a frame: the tie within
  2 cm of its rest gap to the chest on 95% of frames, the skirt never flipped, both swinging in the
  cuts and starting without a whip, nothing past 30 degrees after a reset in place, recentred or
  teleported, no Dynamic Bone segment (as wide as its mesh) more than 1.5 cm into the legs' or hips'
  skin standing, cutting, turning or ducking (Chocola's twintails went 5 to 8.5 cm in without), the solver's bones untouched, a component turned off by an event or an inactive
  object at rest, and every collider its authored size in metres against model.gltf's own scales.
- Who drives it (`main.gd`, process priority 50: after the game at 0 has placed the blades,
  before the spectator at 100): every frame, with poses that are never smoothed. In the headset
  the head is the headset and the grips are the controllers' grip poses, the same the blades are
  drawn from (a paused song's blades hold still; the hands go on with the controllers). In the
  desktop preview the grips are the ones autoplay's blades imply and the head is a stand-in
  (`Autoplay.stand_in_head`: eyes at the set height over the middle, looking a little down,
  swaying 2.5 cm to a side over 8 s on its own clock, down the runway wherever the lanes and the
  ride have taken it, and where HUMAN's passes are turned (Noodle targets from the side) turned
  with the body it plans for, `Autoplay.body_yaw` and `game.gd` `stand_in_frame`), which `main.gd`
  gives the desktop rig's head, so the first-person and
  Follow views, the listener and the avatar share it. Nothing about that head depends on the
  notes, and autoplay plans its blades for a body standing under it: its wrists stay within the
  arm's reach of that body's shoulders even in a swing's wind-up and follow-through
  (`REACH_EASE`), so the avatar holds them without leaning or stepping after a cut. A chain's
  links are cut from where the last one left the hand. The fist's roll about its blade
  (`hold_frame` with `TWIST_EASY`) is continuous, never half over between two frames, and rolls
  at most 900 degrees/s (`Autoplay._roll_on`) where the arm turns faster than that, from one
  shown frame to the next (`sample`'s `shown`; the cutter's own samples keep nothing). A hand
  without a controller or blade rests in front of the body, and eases between resting and its
  blade over 0.2 s as a song starts and ends. The avatar is hidden until the headset is tracked.
- Bones are rigid. `avatar/solver.gd` (two SkeletonModifier3D nodes, BODY then LIMBS, with a
  LimitAngularVelocityModifier3D torso guard between them; the guard is reset when the body takes its first targets, since until then the
  skeleton updates in its rest pose, which would be the pose the guard turns the body from) never changes a bone's length, and each hand holds its grip of the same frame
  exactly: the hand takes the grip's full rotation through the fixed hand-in-controller offset,
  so the blade's angle to the forearm is the wrist's (flexion, deviation) and the forearm's
  twist. The forearm bone rolls with half that twist, fading to none at half a turn (where the
  twist wraps to the other side) and where the hand's reference lies along the forearm, and never
  faster than 450 degrees/s, so it never turns half over in a frame (a twist disperser that
  wrapped at half a turn flipped the forearm and wrist some 90 times an arm in a 4-minute
  replay; `metrics.gd` `forearm_flips`, gated at none). The elbow is placed to suit the hand, by costs (wrist and twist strain that level
  off, an elbow that hangs instead of climbing to spare the wrist, a speed limit that follows the
  hand's own speed, never past 1,200 degrees a second about the arm's line), and the elbow travels
  from its shoulder at most three quarters of what the wrist does from it plus 1.2 m/s, the
  nearest elbow the arm allows where even that is further (`ELBOW_WRIST_SHARE`).
- A grip beyond the arm's reach moves the body as a person's moves, in order: the clavicle
  swings forward and up inside anatomical limits (the shoulder joints are carried about under
  the ears, measured from the rig, not at the T-pose's place behind the head); the chest turns
  and bends sideways under a still head; the upper body leans after the hand (at most 0.8 m/s,
  released over 1 s), carrying the hips but never the feet, which step only once the headset
  itself takes the weight off them (the trunk as the headset places it, without the lean after
  the hands: a swing or a reach for a note never steps the feet). A step is a squared
  sine lift, landing where the weight will be, alternating, a held stance after stepping out,
  never sliding once planted. What reach is still missing in a frame is made up at once by
  bending from the waist (at most 25 degrees, which the next frame's lean takes over, stopping its
  easing; under half a millimetre, as for a hand held at the edge of its reach, it does not) and, past
  that, by moving the whole body (at most 0.25 m): the hands stay on the blades, and the head
  leaves the headset only by the lean, the bend and that shift. A grip further off than all of
  them (lost tracking, a controller put down) is reached for less the further it is, and not at
  all 0.25 m beyond (`_given_up`), the arm pointing at it; nor is a hand the glitch guard is
  easing back to its grip, whose body holds what it asked before (`glitch`). A body of
  its player's size seldom needs any of this. A hand hanging still out of reach under its
  shoulder is the arm's alone (`solver.gd` `_hung`): held under 0.3 m/s it eases in over 0.5 s
  (the speed is how far the wrist leads its own place eased over 50 ms, so a still controller's
  few millimetres of frame-to-frame jitter never reads as motion, and a still hand's reach is not
  looked ahead along its jitter), and while it is no further ahead of or behind the joint than
  0.3 of the arm's reach the body's reach takes the wrist as raised straight up into it (easing off to none at 0.5, so a low reach
  in front is followed as before); nothing lowers a standing body for it, and its hand is left as
  far short of its grip as the arm is. The moment the hand moves faster it is the body's to reach
  after again, so a swing is held exactly (Goku's arms are too short for the grid's low cuts
  across his body, which the body still dips for). An avatar whose shoulders
  sit higher under its eyes than its player's cannot hang its hands as low as they do: Miku V3's
  shoulder joints are 16 cm under her eyes at a person's 1.64 m eye height, a person's 24, so a
  player standing upright with the controllers at their sides saw her squat in the mirror, her
  knees bent 30 to 50 degrees and her head 8 to 12 cm under theirs; she now stands straight with
  her hands some 6 cm above the grips (a straight arm's reach, 0.8 of the eye height under the
  eyes).
- Glitches are not followed: the body goes after guarded copies of the head (4 m/s) and of each
  hand (30 m/s; the copy leaves a grip's jump out and goes on moving as the grip does; one that
  stays away for 0.15 s is caught up with, eased over about 0.12 s, so the hand never snaps).
- Ducks: the hips descend with the head, a planted ankle bends at most 38 degrees (deeper
  squats move the hips back and the trunk forward), knees never point inward of the hip-ankle
  line, the pelvis keeps its own turn when the chest bends.
- Sizing, at set moments only (tracking start, song start, between songs on a recenter or a
  changed height, calibration or avatar height; never during a song): the whole model is scaled so
  its standing eye height is the player's, then the upper arms and forearms (their rest offsets)
  are set to the player's arm span. The standing eye height is the eyes' height in the rest pose
  raised by what the solver's stance changes (`avatar.gd` `stance_rise`, kept as
  `humanoid.gd` `stance_rise`): the feet stand `foot_distance` apart, each leg keeps its rest
  length and bend, and the leg with the least room sets the hips' height; under 2 mm (of the model
  at a person's size) it is left out (Kenbu's own body: 0.7 mm). Master Chief's ankles are
  modelled 45 cm apart and stood 25 cm apart: sized by his rest eyes he stood 9 mm low with his
  knees bent 20 degrees (11 now). The eyes are the
  avatar's "Head" object, else its eye bones (`content/avatars/wear.gd` `eyes_of`), but neither
  when it lies within a twentieth of the hips-to-head height of the head bone: that is the joint
  the head nods about, not the eyes (Darth Vader's "Head"; taken for the eyes it sized him with
  his head joint at the player's eyes, about 10 cm too tall), and the eyes are then guessed.
- The head bone under the headset (`solver.gd` `head_for`, which `avatar.gd` `head_wanted` and
  the metrics' head error use too): turned as the headset is, and carried by the joint the
  player's head nods about (`game/autoplay.gd` NOD_JOINT, of the avatar's standing eye height),
  its rest offset from that joint turned with the face's heading only. At a level gaze that is the
  rigid eyes-to-head offset; looking down, an avatar whose head bone is not where a person's nod
  joint is no longer drops its head and ducks under it: FB4's head bone is 6 cm ahead of that
  joint, and carried rigidly from the eyes his knees bent 26 degrees at a 20 degree look down (7
  now), Darth Vader's 18 at the idle's 5 degrees. A head bone within 0.006 of the eye height (1 cm)
  of that joint is carried rigidly, which keeps the eyes exactly on the headset; Kenbu's own is
  0.4 mm from it. `playback.gd` finds a take's standing height by the same carriage.
- What a crouch at rest is: with the eyes estimated right (Chocola and Miku V3: the "Head" object
  and the eye bones agree within 2 mm, the soles within 5 mm of the floor, the head joint within
  3 mm of its rest height under the headset), a body stands with its knees about 8 degrees from
  straight at the eye height it is sized for, and a straight leg is so near its length that every
  centimetre the headset sits under that height bends the knees a lot: 1 cm 16, 2 cm 24, 3 cm 30,
  5 cm 38 degrees (both avatars, at the player's calibrated 1.664 m). A player who stands a little
  lower than they calibrated (a T-pose is taken standing tall) sees their avatar crouch. The
  avatar height setting is the way to match it (`ui/settings.gd` `avatar_height`, per avatar
  by its MD5, `own` for Kenbu's own): the share of the player's eye height the avatar's standing
  eyes are sized to, 90% to 110% in steps of 0.5% (about 8 mm), 100% Automatic. `main.gd` sizes
  the worn avatar for the player's eye height times it, in the headset only (the desktop
  preview's head is that of autoplay's body, planned at the set height), and resizes between songs
  when it changes; the note grid keeps the player's height. The settings page's Avatar height row
  (headset only, under Avatar model) sets it for the avatar chosen there, and the avatar beside
  the menu (`showroom.gd` `size_for`) takes it at once: standing, it stands at its new height;
  as a mirror, the player sees the crouch go as they step it down. `tests/avatars_test.gd`
  holds every avatar it wears, and Kenbu's own, to knees within 12 degrees standing (or 5 past
  its own rest bend), shows the setting standing Chocola and Miku V3 straight for a head 3 cm
  low, and shows Miku V3 in the mirror (`showroom.gd`, as main.gd drives it) for a player standing
  upright with the controllers hanging at their sides: knees within 12 degrees, again within 12
  every frame from 3 s after they lower their arms from pointing at the menu, and both twintail
  tips behind and under her head bone on every frame. A span is fingertip to fingertip: the grips apart plus, per
  hand, 0.068 of standing height (`xr/stature.gd` `GRIP_TO_FINGERTIP_PER_HEIGHT`, used by the
  guided measure, the passive estimate and the avatar alike, so the palms land on the grips).
  The arm fit is bounded by a person's proportions: from a tenth under the shorter of the
  model's own arm and the human mean for its height (0.348 of eye height, ANSUR II) to a tenth
  over the longer; for the default model that is 0.90 to 1.151 of its own arm. The avatar is
  never made taller than its player to reach. The fit plans every reach, but an arm is drawn at
  most 1.15 of the model's own (`avatar.gd` ARM_STRETCH_MAX, the skin, gloves and bands between
  the joints stretch with it) until its wrist is 0.9 of the way to that arm's end; from there it
  grows smoothly to the fitted length, which only a straight arm reaches (`solver.gd`
  `_arm_share`, the bones a rig puts between the joints moving with it). YoRHa No.2 Type A (arms
  0.449 m against a person's 0.558, fitted 1.37) is drawn at 1.15 on half the frames of every
  synthetic take and at most 1.31; the body moves as before and the hands stay on the grips.
  `avatar/metrics.gd` holds those arm bones to the length drawn. The note grid uses the same eye height.
- Where the size comes from: the desktop preview uses the height setting and the human span. In
  the headset with "auto" height, the saved body calibration, else `xr/stature.gd`'s passive
  estimates (a high percentile of level, tracked head heights over a long window; the widest
  grip distance held for 0.2 s, never under the height nor over 1.08 of it).
- Body calibration: `xr/tpose.gd` (RefCounted) checks each tracked frame against a T (headset and
  both controllers tracked, head level, grips at shoulder height, straight out to the sides and
  equally far from the head, the span 0.85 to 1.15 of standing height, everything still), names
  the first thing wrong (controllers in the wrong hands before any arm is called left or right),
  and once the pose has been held 0.5 s counts down 2.4 s and takes the medians of one second:
  the eye height from the headset, the arm span from the grips. `ui/calibration.gd` is its
  screen (the pose with the player's hands drawn against it, four checks, the result in metres
  and in feet and inches with Use, Try again and Skip), on its own panel. Its ways out (Skip for
  now or Cancel, and the offer's Don't ask again) act only after the trigger has been held on
  them for 0.8 s while they fill, because a T can rest a laser on them. `main.gd` feeds it while
  it is shown, offers it once a launch when a headset is used with the avatar on show, until the
  player calibrates or holds Don't ask again (`body_offer_closed`), opens it from the settings
  page's Player height card (`calibration_requested`; headset only), and saves `body_eye_height`
  and `body_arm_span`. A manual height keeps the calibrated span.
- Desktop autoplay (`game/autoplay.gd`) has two styles. EXACT (headless, the gameplay tests):
  straight passes at a fixed tilt on the hit plane. HUMAN (in a window, the preview; `AUTO`
  picks by that, `KENBU_AUTOPLAY=exact|human` overrides): a body plays. Every swing stays in a
  plane that holds the note's flight axis, so cuts stay centred, but the plane may turn up to 45
  degrees towards the hand's shoulder; the forearm swings about the elbow with a later wrist
  flick; cuts land up to 30 ms early or late and so at varied depths and places along the blade;
  the body stands still under the desktop's stand-in head (`sample_head`, `stand_in_head`). A
  pass the arm does not reach in its plane is planned again with the plane turned up to 54
  degrees, and one it still does not reach is made from where the arm ends, near the centre, and
  counted in `unreached_passes`. Where a map turns or moves its objects, both styles plan each pass in its
  target's frame (`game/autoplay_frames.gd`), and the body turns to face both hands' passes.
- Recorded motion: `avatar/take.gd` (head and grips per frame, with eye height, arm span and
  blade angle), `avatar/recorder.gd` (`KENBU_RECORD_MOTION=1`: `main.gd` adds it and calls
  `record(head, left, right, delta)` with the poses it drives the avatar with, and gives it the
  player's eye height and arm span the avatar was last sized from; written to `user://motion/`),
  `avatar/bsor.gd` (BeatLeader replays; third-party data, local only, never committed),
  `avatar/synthetic.gd` (Kenbu's own takes, the HUMAN autoplay over all 12 grid places among
  them).
- `avatar/playback.gd` plays a take through the avatar headlessly and sizes it once: the
  standing eye height from the head joint's height (a player looking down at the notes has eyes
  centimetres lower), the arms from the take's span or else from what its reach shows. A replay
  does not say how its player's hands held the sabers, so one constant hold is estimated from
  the whole take: both hands the same, mirrored, the saber's roll about its own line free (a
  saber looks the same rolled), the turn with the least wrist and twist strain, and the hand up
  to 20 cm down the handle from where the saber turns in fast swings. Wrists are judged on
  every take.
- `avatar/metrics.gd` measures every frame inside the skeleton's update; `tests/avatar_test.gd`
  holds the limits, set from anatomy and motion before tuning (its header lists each with its
  source): `GATE` fails the run (bone length within 0.1 mm, hands within 0.5 mm of the grips,
  foot slide, knee, elbow and forearm flips, knee speed, head within 6 cm at p99, lurches, standing knees and heels,
  hiked and akimbo elbows, and more); `OPEN` limits (wrist range, forearm twist, and with them
  crouch wrists and elbow jitter) are measured at their anatomical values and printed as `GAP`
  lines without failing the run, because Kenbu's own takes do not all meet them yet.
  `MOTION_DIR=<folder of .bsor/.json>` adds real takes to the same gates. `tools/motion_eval.gd`
  prints the metrics of takes, `tools/motion_render.gd` renders one from two steady cameras,
  `tools/motion_autoplay.gd` turns an autoplayed passage into a take.
- Measured: on Kenbu's own takes every hard gate holds, and in the integrated game
  (`tools/spectator_movie.gd`: an autoplayed passage, a replay's duck) the hands stay on the
  blades' grips (under 0.01 mm) and no limb bone changes length.
- Ducking reference: public replays of two Jingo Jungle maps, whose crouch walls make players
  squat 0.2-0.83 m (kept locally, not in the repository).

#### Known issues (deferred)

Found by the last review, on 24 public replays (12 of the Jingo Jungle maps, 12 others) and
Kenbu's own takes, and left for later:
- Real play misses hard gates: `tests/avatar_test.gd` with `MOTION_DIR` exits 1 (Jingo Jungle
  replays: 873 checks, 23 failures; the others: 838 checks, 2 failures). `scripts/test.sh` passes
  because it runs Kenbu's own takes only, and the `OPEN` limits only print, so in effect the gates
  are loosened until Kenbu's own takes meet them.
- Two replays lurch (`96fc_Expert_15998436`, `77e9_ExpertPlus_26206137`, whose sabers sit further
  from the headset than the sized body reaches): the trunk drops into a sideways half squat within
  three frames, 46 to 49 times a minute, and the head is 21 to 22 cm off the headset at p99.
- Wrists past their range: over 5% of frames on 19 of the 24 replays (worst 28.5%) and in nearly
  every crouch (worst 48.6%), seen as a blade hanging from a hand at chest height with the wrist
  bent about 90 degrees. It is the price of keeping the elbows down: with the hand rigid on the
  handle these blade angles leave only a lifted elbow or a bent wrist, where a real fist lets the
  handle pivot, which one fixed hand-in-controller hold cannot show.
- An idle arm tucked or wrenched behind the back (21% of arm frames on one replay, over 2% on
  seven; no metric gates it).
- A forearm held across the face under a raised hand: the elbow stays low and central in front of
  the chest, where a person carries it out to the side (its placement, not a collision).
- Hiked elbows are rarer but not gone: four replays miss the 0.5% gate (worst 4.5%).
- Heels: some ducks squat in a staggered stance with the rear heel up, or on the balls of both
  feet; `crouch_heel_up_pct` reads 0 and does not catch it.
- Replay sizing: `avatar/playback.gd` sizes the arms to the single farthest reach
  (`REACH_QUANTILE` 1.0), so they sit at the 1.151 upper limit on 10 of the 24 replays. That limit
  (a tenth over the human mean arm, wider than a tenth over the model's own) waits on the
  player's decision, and `replay_1675673` is sized taller than its player.
- HUMAN autoplay is calm but slower than a player (hand speed p50 0.7 to 1.15 m/s against 1.7 to
  4.7 in the replays; the hands stay near the waist), not centred on every pass of dense maps (540
  passes of Jingo Jungle ExpertPlus are beyond the planned body's reach), and `tests/game_test.gd`
  run with `KENBU_AUTOPLAY=human` fails.
- At a replay's end-of-take tracking glitch (`96fc_ExpertPlus_13096315`, its last 0.1 s) the hands
  leave the blades.
- The avatar has not been seen on a real player in the headset: every XR check so far used
  OpenLoop's fake headset, whose controllers stand still.
- With "Show avatar" off, a first-person desktop view still draws the parts of a BeatMods avatar
  made for first person only (Unity's first-person layer, `Layers.FIRST_PERSON_ONLY`, which
  imported sabers share); third-person views hide the whole avatar.

### Platforms (`content/platforms/`)

A `.plat` is shown as CustomPlatforms shows it (affederaffe/CustomPlatforms, read for behaviour
only; GPL-3.0, no code copied), in the menus and in play, in place of Kenbu's stand.
- Choice: the Models page's Platforms tab and the settings page's Platform row write
  `platform_model` (`ui/settings.gd`, `[models]`; "" is Kenbu's stand). `main.gd`
  `_follow_platform_choice` loads it on a worker (`Loader.load_async`) between songs only, builds it
  (`content/platforms/platform.gd` `build`) and hands it to `World.set_platform`; a song keeps the
  platform it started with, and one that cannot be read leaves Kenbu's stand with a warning.
- Placement: the prefab at Kenbu's origin, turned by `content/space.gd` TURN to face the way the
  player faces; its y = 0 is the player's feet on the stand (the mod spawns the prefab at its own
  pose under the game's player, so a platform's floor height is the author's). Everything is drawn on
  the platform layer, but renderers a `CameraVisibility` puts on the headset-only or
  third-person-only layer.
- Hide flags (`World.PLATFORM_HIDES`): `hideDefaultPlatform` the stand, `hideHighway` the runway
  (the track's `kenbu_platform` nodes), `hideTowers` and `hideBackColumns` the shards,
  `hideBackLasers`, `hideDoubleColorLasers` and `hideDoubleLasers` the fans, `hideRotatingLasers`
  the standing blades, `hideTrackLights` the ground strips, `hideBigRings` the halo and the moon's
  arcs, `hideEQVisualizer` the music reaction and a preset's Spectrum, `hideSmallRings` a preset's
  SmallRings (Eclipse has none). Under a preset the flags hide its holders of the same roles; its
  Portal (the disc and its lip's lights) stays under `hideBigRings`, so the lanes never end in the
  dark. The flags hold
  over a Chroma map's stage (re-applied after it lays and restores its parts); the platform itself
  stays shown with Chroma maps, as the mod has no Chroma rule.
- Materials: `_dark_replace` is Kenbu's dark surface, `_glow_replace` and
  `_transparent_glow_replace` its opaque and additive light shaders (`game/chroma/geo_light*`) in
  the material's saved colour; other materials go through the content loader and translated shaders
  as for any model.
- TubeLight: with a mesh, the mesh in an opaque light material at 1.25 x the colour; without one, a
  glowing bar `width` across and `length` long, `center` of the way up. `lightsID` 0 shows its own
  colour; ID n follows event type n - 1 through the colour the world shows for that type's light
  group (`Lights.GROUP_OF_TYPE`), so the menus' idle look and a song's lights, Chroma colours and
  auto show alike, drive it; types with no Kenbu group keep their own colour. Lights inside ring
  and spectrogram prefabs are lit in every copy.
- TrackRings: `ringCount` copies of the prefab, turned (event 8: plus or minus 90 degrees and a
  random step, travelling one ring a 0.02 s tick) and spread (event 9: min and max step in turn), as
  the game's ring effects. Spectrogram: 64 columns each way along `separator`, as tall as
  `game/env/spectrum.gd`'s 64 log-spaced bands (30 Hz to 12 kHz), the mod's fallback wave while
  nothing plays. RotationEventEffect: value x 20 degrees a second about `rotationVector` from a random
  start; 0 back to rest. Random draws are a hash of the event's place, so a song looks the same each
  time.
- Events: SongEventHandler (type and value, or `anyValue`; boosts by on or off) and EventManager
  (light on in blue or red, slices, combo, multiplier, level start, finish and fail) run their
  persistent calls through `content/avatars/events.gd` (SetActive, Renderer.enabled,
  Renderer.material; others are logged once). ColorMaterial takes the play's note colours (saber
  colours too, Kenbu's blades being the notes' colours) or the wall colour. The end of a song puts
  back every GameObject, renderer, rotation and ring as the platform holds them.
- Not shown: Animator and animation clips, particle systems, Unity lights, cameras and audio,
  TrackMirror's reflections, PairRotationEventEffect, text and terrain; their renderers draw as
  they stand (`unsupported` counts them). Map-requested platforms (SongCore), Chroma light IDs on a
  platform's lights and Cinema's request for the default platform are not followed.
- `tools/platforms_shot.gd` renders a platform (or Kenbu's stand) in the idle look and at song
  times; `tests/platforms_test.gd` checks the above.
