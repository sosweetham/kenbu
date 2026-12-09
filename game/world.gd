## Kenbu's world: a night of still dark ground under an eclipsed moon, looked down on from a stand
## raised above it (a play's runway deck runs out from the stand: game/track.gd). Around the runway
## stand its light groups (game/env/lights.gd): two fans of light behind the moon, the halo arcs
## around it, blades of light standing left and right, the glow of the ground and the horizon,
## floating shards and the aurora. Idle, they breathe slowly in Kenbu's palette; during a song they
## play the map's light events (or Kenbu's own show when the map has none), pulse on the beat and
## move with the music's spectrum. A BeatMods platform may stand in it (`set_platform`).
## docs/ARCHITECTURE.md, "Environment" and "Platforms".
extends Node3D

const Beatmap = preload("res://maps/beatmap.gd")
const Layers = preload("res://game/layers.gd")
const Difficulty = preload("res://maps/difficulty.gd")
const Tempo = preload("res://maps/tempo.gd")
const Space = preload("res://game/space.gd")
const Palette = preload("res://game/palette.gd")
const Lights = preload("res://game/env/lights.gd")
const AutoShow = preload("res://game/env/auto_show.gd")
const Spectrum = preload("res://game/env/spectrum.gd")
const Shapes = preload("res://game/env/shapes.gd")
const ChromaStage = preload("res://game/chroma/stage.gd")

const SKY_SHADER: Shader = preload("res://game/env/sky.gdshader")
const SKY_LANE_SHADER: Shader = preload("res://game/env/sky_lane.gdshader")
const FLOOR_SHADER: Shader = preload("res://game/env/floor.gdshader")
const MOON_SHADER: Shader = preload("res://game/env/moon.gdshader")
const BEAM_SHADER: Shader = preload("res://game/env/beam.gdshader")
const SHARD_SHADER: Shader = preload("res://game/env/shard.gdshader")
const MOTES_SHADER: Shader = preload("res://game/env/motes.gdshader")
const HALO_SHADER: Shader = preload("res://game/env/halo.gdshader")
const STRIP_SHADER: Shader = preload("res://game/env/strip.gdshader")
const STAND_SHADER: Shader = preload("res://game/env/stand.gdshader")
const LightIds = preload("res://game/env/light_ids.gd")
const ChromaLights = preload("res://game/env/chroma_lights.gd")
const CinemaScreen = preload("res://game/cinema/screen.gd")
const LightBoxes = preload("res://game/env/light_boxes.gd")
const ChromaMotion = preload("res://game/env/chroma_motion.gd")
const Signals = preload("res://game/env/signals.gd")

const GROUP: StringName = &"kenbu_world"
## The player's place: the stand, the runway deck and game/track.gd's rails, which a Chroma map
## (game/chroma/stage.gd) or a custom platform may hide.
const PLATFORM_GROUP: StringName = &"kenbu_platform"
## The parts of this world a custom platform's hide flags hide (content/platforms/platform.gd
## HIDE_FLAGS), each standing in for the game's parts of the same role (CustomPlatforms'
## EnvironmentHider): the stand for the player's place, the shards for its towers and back columns,
## the fans for its back and double lasers, the standing blades for its rotating lasers, the ground
## strips for its track lights, the halo for its big rings, an environment preset's small rings and
## spectrum for its small rings and spectrograms. An environment preset's portal and its lip's lights
## (its Portal part) stay, so the lanes never end in the dark. `hideHighway` hides the play's runway
## (PLATFORM_GROUP but the stand) and `hideEQVisualizer` stills the music reaction too.
const PLATFORM_HIDES: Dictionary = {
	"hideDefaultPlatform": [&"Stand"],
	"hideTowers": [&"ShardsLeft", &"ShardsRight"],
	"hideBackColumns": [&"ShardsLeft", &"ShardsRight"],
	"hideBackLasers": [&"Fans"],
	"hideDoubleColorLasers": [&"Fans"],
	"hideDoubleLasers": [&"Fans"],
	"hideRotatingLasers": [&"BladesLeft", &"BladesRight"],
	"hideTrackLights": [&"Strips"],
	"hideBigRings": [&"Halo"],
	"hideSmallRings": [&"SmallRings"],
	"hideEQVisualizer": [&"Spectrum"],
}

## What a video screen hides while it stands (unless its config's `disableDefaultModifications`):
## the moon, its halo and their flare stand far behind the default screen and are HDR bright, so the
## screen's soft additive blend lets them through even where the picture is bright. An environment
## preset names its own (game/env/presets/sidecar.gd `screen_hides`, its portal by default).
const SCREEN_HIDES: Array[StringName] = [&"Moon", &"Halo"]
## Eclipse's parts an environment preset stands in for, hidden while it stands unless it keeps them.
const ECLIPSE_SCENERY: Array[StringName] = [
	&"Moon", &"Fans", &"Halo", &"BladesLeft", &"BladesRight", &"Strips", &"ShardsLeft", &"ShardsRight", &"Motes",
]
const MOTION_TYPES: PackedInt32Array = [
	Lights.TYPE_SPIN, Lights.TYPE_ZOOM, Lights.TYPE_SPEED_LEFT, Lights.TYPE_SPEED_RIGHT,
]
## Lasers a side an environment preset's motion keeps start angles for (ChromaMotion.MOST_LASERS).
const PRESET_LASERS: PackedInt32Array = [ChromaMotion.MOST_LASERS, ChromaMotion.MOST_LASERS]
## Parts only an environment preset has (`part`).
const PRESET_ONLY_PARTS: Array[StringName] = [&"Aurora", &"Spectrum", &"SmallRings", &"Decor", &"Shell", &"Portal"]
## A video screen standing this many metres short of a preset hall's far wall, or past it, takes
## the wall away so the screen is not behind it (game/env/presets/gltf_preset.gd `hide_far_wall`).
const FAR_WALL_GAP: float = 2.0

const BACKGROUND := Color("#0b0e1a")
const ZENITH := Color("#05060f")
const HAZE := Color("#151a38")
const FOG_BEGIN: float = 30.0
const FOG_END: float = 230.0
const AMBIENT := Color("#4a4f8a")
const AMBIENT_ENERGY: float = 0.7
const KEY_LIGHT := Color("#dcd6ff")
const KEY_ENERGY: float = 0.8

## Inside xr/rig.gd's far plane (600 m).
const DOME_RADIUS: float = 460.0
const FLOOR_SIZE: float = 1000.0
## The player stands on a raised stand with the ground this far below its top (y = 0, the player's
## feet), so the world reads as played from a tower over open ground rather than standing on it; at
## 3 m it read as a mat on the floor. A custom platform (content/platforms/) is laid with its y = 0
## on the stand's top, as it was authored.
const GROUND_DROP: float = 10.0
## The stand: a block STAND_SIZE across around the player, reaching down to the ground, wide and deep
## enough for the avatar shown beside the menu (avatar/showroom.gd) to stand on it too; its middle is
## STAND_AT_Z, a little ahead of the player, towards the menu.
const STAND_SIZE := Vector3(4.4, GROUND_DROP, 3.2)
const STAND_AT_Z: float = -0.6
const FLOOR_BASE := Color("#06070f")
const FLOOR_LINE := Color("#1c2450")
const FLOOR_GRID: float = 0.65
## One grid cell in metres: two lanes wide and twice as long, so lines run under game/track.gd's
## middle divider and outer rails.
const CELL := Vector2(2.0 * Space.LANE, 4.0 * Space.LANE)

const MOON_AT := Vector3(0.0, 52.0, -300.0)
const MOON_QUAD: float = 190.0
const MOON_DISC := Color("#03040a")
const MOON_REST: float = 0.1
## Radians per second each halo arc turns at rest; a spin trigger adds SPIN_KICK, which dies away.
const ARC_DRIFT := Vector3(0.05, -0.08, 0.12)
const SPIN_KICK: float = 3.2
const SPIN_DECAY: float = 2.2
const ZOOM_WIDE: float = 1.3
const ZOOM_RATE: float = 4.0

## Behind the moon, which hides the ribs crossing it; their tips stay inside the dome.
const FAN_PIVOT := Vector3(105.0, -6.0, -345.0)
const FAN_RIBS: int = 9
const FAN_LENGTH: float = 200.0
const FAN_LEAN: float = 0.3
const FAN_SPREAD: float = 0.075

const BLADES_PER_SIDE: int = 8
const BLADES_X: float = 11.0
const BLADES_FIRST_Z: float = -18.0
const BLADES_STEP: float = 17.0
const BLADE_HEIGHT: float = 30.0
const BLADE_LEAN: float = 0.16
const BLADE_SWAY: float = 0.2
## Radians of sway per second for a map's beam speed of 1.
const SWAY_RATE: float = 0.9

const SHARDS_PER_SIDE: int = 7
const SHARD_REGION := AABB(Vector3(60.0, 22.0, -340.0), Vector3(150.0, 75.0, 190.0))
const MOTES: int = 220

## A Chroma map's lights, drawn one by one where it addresses them by ID (game/env/light_ids.gd):
## the halo shows the environment's rings down their tunnel, ring i at depth z (Chroma's ring zoom)
## HALO_FRONT * HALO_DEPTH / (HALO_DEPTH + z) metres from the moon's centre, the nearest the
## largest, none past HALO_EDGE; four quarter arcs a ring, clockwise from the top (IDs 4k-3 .. 4k).
const HALO_FRONT: float = 87.0
const HALO_DEPTH: float = 13.6
const HALO_EDGE: float = 92.0
const HALO_GAP: float = 0.22
const HALO_SEGMENTS: int = 24
const HALO_LEAST_RINGS: int = 3
## The ground lights (type 4) as low bars of light across the ground either side of the runway,
## from STRIP_INNER out, rows from the player out over STRIP_RUN metres. They stand facing the
## player: lying flat, a strip 50 m out would foreshorten to less than a pixel.
const STRIP_INNER: float = 2.4
const STRIP_LENGTH: float = 5.0
const STRIP_HEIGHT: float = 0.3
const STRIP_RISE: float = 0.25
const STRIP_FIRST_Z: float = -5.0
const STRIP_RUN: float = 60.0
## Sizes of the shaders' light tables (shard.gdshader `crystals`, sky.gdshader `panels`).
const MOST_CRYSTALS: int = 48
const MOST_PANELS: int = 32
## A laser's turn as the blades' sway: degrees of turn to radians of sway, so a map's laser speed
## sways the blades as fast as the same plain beam speed does (the game's lasers turn 20 degrees a
## second per unit of speed).
const SWAY_PER_DEGREE: float = SWAY_RATE / 20.0
## The beam shader's sway wave along a row of blades (beam.gdshader `wave`), which a Chroma map's
## lasers replace with each blade's own start.
const BLADE_WAVE: float = 0.7
## Floor strips Kenbu gives the ground when a map addresses its lights one by one.
const GROUND_STRIPS: int = 8
## An instance colour that leaves a light as its group's tint.
const WHOLE := Color(1.0, 1.0, 1.0, 1.0)
const DARK := Color(0.0, 0.0, 0.0, 0.0)

## A pulse decays by e every 1/PULSE_DECAY seconds; its ripple runs out over the floor.
const PULSE_DECAY: float = 6.0
const RIPPLE_SPEED: float = 55.0
const RIPPLE_SECONDS: float = 1.6
const BEATS_PER_BAR: int = 4
const BAR_PULSE: float = 1.0
const BEAT_PULSE: float = 0.6
## What reduce_flashing leaves of a pulse, and of the music's levels.
const SOFT_PULSE: float = 0.35
## Seconds to cross between the idle look and a song's.
const CROSS_SECONDS: float = 0.9
## Groups a map never lights follow another group at this share of its brightness.
const FOLLOW_SHARE: float = 0.6
const FOLLOWS: Dictionary = {
	Lights.Group.SHARDS_LEFT: Lights.Group.BLADES_LEFT,
	Lights.Group.SHARDS_RIGHT: Lights.Group.BLADES_RIGHT,
	Lights.Group.SKY: Lights.Group.FANS,
	Lights.Group.HALO: Lights.Group.FANS,
	Lights.Group.GROUND: Lights.Group.HALO,
}

## The colours on show per light group (rgb hue, a brightness), read by tests and by anything that
## wants to follow the lights.
var shown: PackedColorArray = PackedColorArray()
var spectrum: Spectrum = Spectrum.new()
## How much of the music the scenery moves with, 0..1. A Chroma map that removes the game's
## spectrograms stills it for the song (game/chroma/stage.gd).
var music_reaction: float = 1.0
## The custom platform standing in the world (content/platforms/platform.gd), null for none.
var platform: Node3D = null
## The environment preset standing in place of Eclipse's scenery (game/env/presets/gltf_preset.gd),
## null for Eclipse, Kenbu's own world.
var preset: Node3D = null
## World parts the platform hides, by name.
var _platform_hidden: Dictionary = {}
## The play's runway parts the platform's hideHighway hid.
var _highway_hidden: Array[Node3D] = []

var _lights: Lights = null
## The song's Chroma environment, when its map asks for one.
var _stage: ChromaStage = null
## The map's video on its screen, while a song with one plays (`begin_song` option `video`).
var _screen: CinemaScreen = null
## The `video` option of the song begun, until its screen is built on the next frame: building it
## stalled the main thread over 10 ms while its decoder started ffmpeg, which on the frame the Chroma
## stage is built added up to a frame long enough to freeze the headset.
var _screen_video: Dictionary = {}
var _song_time: Callable = Callable()
## The lanes' turn in radians as the song plays (begin_song option `lane_yaw`), or none.
var _lane_yaw: Callable = Callable()
var _tempo: Tempo = null
var _reduce_flashing: bool = false
var _follow: PackedInt32Array = PackedInt32Array()

## The player's reduce_flashing setting, which the menus' look follows; a song's options carry it too.
var reduce_flashing: bool = false:
	set(value):
		reduce_flashing = value
		if _lights == null:
			_reduce_flashing = value
var _last_song_time: float = -INF
var _last_beat: int = -1
var _cross: float = 0.0
var _clock: float = 0.0
var _pulse: float = 0.0
var _ripple_age: float = RIPPLE_SECONDS
var _ripple_strength: float = 0.0
var _turn: Vector3 = Vector3.ZERO
var _spin: float = 0.0
var _spins_seen: int = 0
var _zoom: float = 1.0
var _sway_left: float = 0.0
var _sway_right: float = 0.0
var _phase_left: float = 0.0
var _phase_right: float = 1.7
var _idle: PackedColorArray = PackedColorArray()
## The song's colours as last shown, which the idle look takes over from when the song ends.
var _parting: PackedColorArray = PackedColorArray()

var _sky: ShaderMaterial
var _floor: ShaderMaterial
var _moon: ShaderMaterial
var _fans: ShaderMaterial
var _blades_left: ShaderMaterial
var _blades_right: ShaderMaterial
var _shards_left: ShaderMaterial
var _shards_right: ShaderMaterial
var _motes: ShaderMaterial
var _stand: ShaderMaterial
var _floor_part: MeshInstance3D
var _halo: MultiMeshInstance3D
var _strips: MultiMeshInstance3D
## The fans' and each side's blades' instances (left, right).
var _fan_mesh: MultiMesh
var _blade_meshes: Array[MultiMesh] = [null, null]

## A Chroma map's lights drawn one by one: the Lights.slot_colors index each instance shows (-1
## none), for the fans' ribs, each side's blades, the halo's arcs and the floor's strips; empty while
## the group is drawn whole.
var _fan_slots: PackedInt32Array = PackedInt32Array()
var _blade_slots: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _arc_slots: PackedInt32Array = PackedInt32Array()
var _strip_slots: PackedInt32Array = PackedInt32Array()
var _crystal_slots: Array[PackedInt32Array] = [PackedInt32Array(), PackedInt32Array()]
var _crystal_colors: Array[PackedColorArray] = [PackedColorArray(), PackedColorArray()]
## The aurora's panels: the left half's first.
var _panel_slots: PackedInt32Array = PackedInt32Array()
var _panel_colors: PackedColorArray = PackedColorArray()
var _panels_left: int = 0
var _laser_restarts: PackedInt32Array = PackedInt32Array([-1, -1])
## What an environment preset follows each frame, and the ring and laser motion it plays on a map
## that Chroma does not light (its own or Kenbu's auto show's types 8, 9, 12 and 13).
var _signals: Signals = Signals.new()
var _preset_motion: ChromaMotion = null
## The share of the music the scenery follows this frame (`_apply`).
var _react: float = 1.0
var _beatmap: Beatmap = null
var _difficulty: Difficulty = null
## Setting the map's event boxes up off the main thread (reading them first for a map loaded without
## them): [Beatmap.EventBoxes, LightBoxes] once done.
var _box_task: int = -1
var _box_result: Array = []
## Kenbu's own show stands in for the map's lighting.
var _auto_show: bool = false


func _init() -> void:
	name = "World"
	add_to_group(GROUP)
	shown.resize(Lights.Group.COUNT)
	_idle.resize(Lights.Group.COUNT)
	_parting.resize(Lights.Group.COUNT)
	_follow.resize(Lights.Group.COUNT)
	_follow.fill(-1)
	_build_environment()
	_build_light()
	_build_sky()
	_build_floor()
	_build_stand()
	_build_moon()
	_build_fans()
	_blades_left = _build_blades(-1.0)
	_blades_right = _build_blades(1.0)
	_shards_left = _build_shards(-1.0)
	_shards_right = _build_shards(1.0)
	_build_motes()
	_build_halo()
	_build_strips()


func _notification(what: int) -> void:
	# A worker setting this world's lights up writes into it: it finishes before the world is freed
	# (quitting mid-song frees the world without end_song).
	if what == NOTIFICATION_PREDELETE:
		_drop_tasks()


func _ready() -> void:
	# The scene tree may be paused under a song; the idle look and the pause screen's backdrop keep
	# moving, and a paused song holds its lights still through its own clock.
	process_mode = Node.PROCESS_MODE_ALWAYS
	spectrum.attach()
	_apply()


## Starts `beatmap`'s light show. `song_time` returns the song time in seconds; `options` are the
## game's (`reduce_flashing`), with `song_length` in seconds (0 when unknown), `lane_yaw` (a Callable
## giving the lanes' turn in radians, which turns the view an environment preset keeps clear) and,
## for a map whose video is downloaded, `video`: {"cinema": maps/cinema.gd, "path": the file, "info":
## game/cinema/decoder.gd probe(), "ffmpeg": its path}, which puts the video on a screen.
func begin_song(beatmap: Beatmap, difficulty: Difficulty, song_time: Callable, options: Dictionary) -> void:
	_drop_tasks()
	_reduce_flashing = bool(options.get("reduce_flashing", reduce_flashing))
	_song_time = song_time
	_lane_yaw = options.get("lane_yaw", Callable())
	_tempo = beatmap.tempo if beatmap != null else null
	_lights = Lights.new()
	var events: Array = beatmap.lights if beatmap != null else []
	var boosts: Array = beatmap.boosts if beatmap != null else []
	_lights.setup(events, boosts, Palette.lights(difficulty), _reduce_flashing)
	# A map that builds or re-lays its world plays the lights it wrote, however few.
	_auto_show = not _lights.has_lights() and not (ChromaStage.wanted(beatmap) and not events.is_empty())
	var played: Array = events
	if _auto_show:
		_lights = Lights.new()
		var length := float(options.get("song_length", 0.0))
		played = AutoShow.events(beatmap, length)
		_lights.setup(played, boosts, Palette.lights(difficulty), _reduce_flashing)
	_preset_motion = null
	for g in Lights.Group.COUNT:
		_follow[g] = -1
		var other: int = FOLLOWS.get(g, -1)
		if other >= 0 and not _lights.group_used(g) and _lights.group_used(other):
			_follow[g] = other
	_last_song_time = -INF
	_last_beat = -1
	_spins_seen = 0
	spectrum.attach()
	_beatmap = beatmap
	_difficulty = difficulty
	_end_stage()
	_stage = ChromaStage.start(self, beatmap, difficulty) as ChromaStage
	if beatmap != null and beatmap.chroma and not _auto_show:
		_play_chroma(_stage.lights_wanted() if _stage != null else [])
	if _stage != null:
		_stage.light_source = _lights.slot_color
	if preset != null:
		_start_preset(played, beatmap, float(options.get("song_length", 0.0)))
		preset.call(&"set_note_luminance", _note_luminance(difficulty))
		preset.call(&"set_note_colours", PackedColorArray([Palette.blade(difficulty, 0), Palette.blade(difficulty, 1)]))
	if beatmap != null and difficulty != null and LightBoxes.GROUPS.has(difficulty.environment):
		_prepare_boxes(beatmap, difficulty)
	_end_screen()
	_screen_video = options.get("video", {})
	_apply_platform_hides()
	if platform != null:
		var wall := Palette.wall(difficulty) if difficulty != null else Palette.VEIL
		var typed_boosts: Array[Vector2] = []
		typed_boosts.assign(boosts)
		platform.call(&"begin_song", played, typed_boosts,
			PackedColorArray([Palette.blade(difficulty, 0), Palette.blade(difficulty, 1), wall]))


## Back to the idle look.
func end_song() -> void:
	_end_stage()
	_end_screen()
	_drop_tasks()
	if _lights != null and _lights.plays_lights():
		_lay_lights(null)
	if platform != null:
		platform.call(&"end_song")
	_apply_platform_hides()
	_beatmap = null
	_difficulty = null
	_lights = null
	_preset_motion = null
	_song_time = Callable()
	_tempo = null
	_reduce_flashing = reduce_flashing
	if preset != null:
		preset.call(&"set_note_luminance", _note_luminance(null))
		preset.call(&"set_note_colours", PackedColorArray([Palette.blade(null, 0), Palette.blade(null, 1)]))


func is_song_playing() -> bool:
	return _lights != null


## Waits out the worker setting a song's event boxes up and drops what it made: it belongs to the
## song that started it.
func _drop_tasks() -> void:
	if _box_task >= 0:
		WorkerThreadPool.wait_for_task_completion(_box_task)
		_box_task = -1
	_box_result.clear()


## A part of the scenery by its node name: Sky, Floor, Moon, Fans, Halo, BladesLeft, BladesRight,
## Strips, ShardsLeft, ShardsRight, Motes; Aurora, Spectrum, SmallRings and Decor while an
## environment preset stands (`set_preset`), whose holder of a part stands in for Eclipse's; or
## Environment, the WorldEnvironment. Everything that hides or moves scenery by its role (a Chroma
## stage, a platform's hide flags, a video screen) goes through here.
func part(part_name: StringName) -> Node:
	if preset != null:
		var held := preset.call(&"holder", part_name) as Node
		if held != null:
			return held
	return get_node_or_null(NodePath(part_name))


## The scenery parts by name (`part`), those a Chroma stage may hide.
func scenery_parts() -> Array[StringName]:
	var parts: Array[StringName] = ChromaStage.ALL_PARTS.duplicate()
	if preset != null:
		parts.append_array(PRESET_ONLY_PARTS)
	return parts


## Metres across of the scenery's centrepiece (the moon's disc, or a preset's focal part), which a
## Chroma map's moon scale is measured against.
func focal_size() -> float:
	if preset != null and preset.call(&"holder", &"Moon") != null:
		return float(preset.call(&"focal_size"))
	return ChromaStage.MOON_DISC


## Stands `next` (content/platforms/platform.gd, built from a loaded model) in the world in place of
## the platform there, or none for Kenbu's own stand alone; the parts its hide flags name are hidden
## until another takes its place. Between songs only: a song keeps the platform it started with.
func set_platform(next: Node3D) -> void:
	if platform == next:
		return
	if platform != null:
		remove_child(platform)
		platform.queue_free()
	platform = next
	if platform != null:
		add_child(platform)
	spectrum.with_bands = _wants_bands()
	_apply_platform_hides()


## Stands environment preset `next` (game/env/presets/gltf_preset.gd, built by
## game/env/presets/catalog.gd) in place of Eclipse's scenery, or none for Eclipse; Eclipse's parts
## it does not keep are hidden while it stands, and its holders take their roles (`part`). Between
## songs only: a song keeps the environment it started with.
func set_preset(next: Node3D) -> void:
	if preset == next:
		return
	if preset != null:
		remove_child(preset)
		preset.queue_free()
	preset = next
	if preset != null:
		add_child(preset)
		preset.call(&"set_note_luminance", _note_luminance(_difficulty))
		preset.call(&"set_note_colours", PackedColorArray([Palette.blade(_difficulty, 0), Palette.blade(_difficulty, 1)]))
	for part_name in ECLIPSE_SCENERY:
		(get_node(NodePath(part_name)) as Node3D).visible = _eclipse_shows(part_name) \
			and _eclipse_shown_alone(part_name)
	_apply_atmosphere()
	spectrum.with_bands = _wants_bands()
	_apply_platform_hides()


## The linear luminance of the darker of `difficulty`'s two note colours (Kenbu's for null), which
## dims an environment preset's portal where the notes appear (game/env/presets/sight_line.gd).
static func _note_luminance(difficulty: Difficulty) -> float:
	var darkest := INF
	for hand in 2:
		var linear := Palette.blade(difficulty, hand).srgb_to_linear()
		darkest = minf(darkest, 0.2126 * linear.r + 0.7152 * linear.g + 0.0722 * linear.b)
	return darkest


## The id of the environment standing (game/env/presets/catalog.gd).
func preset_id() -> String:
	return String(preset.get(&"id")) if preset != null else "kenbu/eclipse"


func _wants_bands() -> bool:
	return (platform != null and bool(platform.call(&"wants_bands"))) \
		or (preset != null and bool(preset.call(&"wants_bands")))


## Whether Eclipse's part `part_name` shows: always without a preset, else only one it keeps.
func _eclipse_shows(part_name: StringName) -> bool:
	return preset == null or bool(preset.call(&"keeps", part_name))


## The air of the environment standing: its sky, fog, background and ground lines; Eclipse's own
## where a preset leaves them out.
func _apply_atmosphere() -> void:
	var air: Dictionary = preset.get(&"atmosphere") if preset != null else {}
	var env := (get_node(^"Environment") as WorldEnvironment).environment
	var haze: Color = air.get("haze", HAZE)
	var fog: Vector2 = air.get("fog", Vector2(FOG_BEGIN, FOG_END))
	env.background_color = air.get("background", BACKGROUND)
	env.fog_light_color = haze
	env.fog_depth_begin = fog.x
	env.fog_depth_end = fog.y
	_sky.set_shader_parameter(&"zenith", air.get("zenith", ZENITH))
	_sky.set_shader_parameter(&"haze", haze)
	_sky.set_shader_parameter(&"lane_glow", Vector3.ZERO)
	if preset != null:
		preset.call(&"set_air", fog, haze, air.get("zenith", ZENITH))
		_sky.set_shader_parameter(&"lane_glow", preset.call(&"lane_glow"))
	_floor.set_shader_parameter(&"haze", haze)
	_floor.set_shader_parameter(&"base", air.get("floor_base", FLOOR_BASE))
	_floor.set_shader_parameter(&"line", air.get("floor_line", FLOOR_LINE))
	if not _eclipse_shows(&"Aurora"):
		_sky.set_shader_parameter(&"panels_left", 0)
		_sky.set_shader_parameter(&"panels_right", 0)
	# Eclipse's own floor follows the music and its sky's veils cross the whole sky; a preset keeps
	# the view down the lanes still unless its sidecar says otherwise.
	var clear := preset != null and bool(air.get("clear_cone", true))
	_floor.set_shader_parameter(&"react", float(air.get("floor_react", 0.0)) if preset != null else 1.0)
	_sky.shader = SKY_LANE_SHADER if preset != null else SKY_SHADER
	_sky.set_shader_parameter(&"clear_cone", 1.0 if clear else 0.0)
	_motes.set_shader_parameter(&"clear_cone", 1.0 if clear else 0.0)
	_floor_part.visible = preset == null or bool(air.get("floor", true))


## The song's ring and laser motion for the environment preset, unless Chroma's lighting brings its
## own: the map's types 8, 9, 12 and 13, or Kenbu's auto show's when it has none. It feeds only the
## preset, so the song's lights, Eclipse and a platform see the song as they would without it.
func _start_preset(played: Array, beatmap: Beatmap, length: float) -> void:
	preset.call(&"rewind")
	if _lights.chroma != null:
		return
	var feed: Array = []
	for item: Variant in played:
		var event := item as Beatmap.LightEvent
		if event != null and event.type in MOTION_TYPES:
			feed.append(event)
	if feed.is_empty() and beatmap != null:
		feed = AutoShow.motion_events(beatmap, length)
	_preset_motion = ChromaMotion.new()
	_preset_motion.ring_speed_scale = Lights.SOFT_RINGS if _reduce_flashing else 1.0
	_preset_motion.setup(feed, maxi(int(preset.call(&"rings")), 1), PRESET_LASERS)


## Fills the preset's signals for this frame and moves it.
func _advance_preset(t: float, step: float) -> void:
	var s := _signals
	var playing := _lights != null
	s.clock = _clock
	s.song_time = t if playing else 0.0
	s.cross = _cross
	s.has_tempo = playing and _tempo != null
	s.beats = _tempo.beats(t) if s.has_tempo else 0.0
	s.pulse = _pulse
	s.react = _react
	s.soft = _reduce_flashing
	var turn := float(_lane_yaw.call()) if playing and _lane_yaw.is_valid() else 0.0
	if not is_equal_approx(turn, s.lane_turn):
		_sky.set_shader_parameter(&"lane_turn", turn)
		_sky.set_shader_parameter(&"lane_glow", preset.call(&"lane_glow"))
		_motes.set_shader_parameter(&"lane_turn", turn)
	s.lane_turn = turn
	s.bass = spectrum.bass * _react
	s.mids = spectrum.mids * _react
	s.treble = spectrum.treble * _react
	var bands := spectrum.bands
	for k in s.bands.size():
		s.bands[k] = bands[k] * _react if k < bands.size() else 0.0
	if _preset_motion != null:
		_preset_motion.advance(t)
	s.motion = null
	if playing:
		s.motion = _lights.motion if _lights.chroma != null else _preset_motion
	var plain := not playing or _lights.motion == null
	s.kick = _spin if plain else 0.0
	s.zoom_state = clampf((_zoom - 1.0) / (ZOOM_WIDE - 1.0), 0.0, 1.0) if plain else 0.0
	s.speed_left = _lights.speed_left if playing else 1.0
	s.speed_right = _lights.speed_right if playing else 1.0
	for g in Lights.Group.COUNT:
		s.colors[g] = shown[g]
		s.idle[g] = _idle[g]
	s.lights = _lights if playing and _lights.plays_lights() else null
	preset.call(&"advance", s, step)


## The play's score (game/score.gd) for the platform's EventManager, null when the play ends.
func watch_score(score: RefCounted) -> void:
	if platform != null:
		(platform.get(&"events") as RefCounted).call(&"watch", score)


## Raises one of the platform's EventManager events (OnLevelFinish, OnLevelFail, ...).
func raise_platform_event(event: String) -> void:
	if platform != null:
		(platform.get(&"events") as RefCounted).call(&"raise", event)


## Hides what the platform's flags name, and what a video screen standing clears, and shows again
## what neither does any longer; the moon's halo arcs are the big rings too.
func _apply_platform_hides() -> void:
	var hides: PackedStringArray = platform.get(&"hides") if platform != null else PackedStringArray()
	var hidden: Dictionary = {}
	for flag in hides:
		for part_name: StringName in PLATFORM_HIDES.get(flag, []):
			hidden[part_name] = true
	if _screen != null and _screen.cinema.default_modifications:
		if preset != null:
			for part_name in preset.get(&"screen_hides") as PackedStringArray:
				hidden[StringName(part_name)] = true
		else:
			for part_name in SCREEN_HIDES:
				hidden[part_name] = true
	for part_name: StringName in _platform_hidden:
		if not hidden.has(part_name):
			var node := part(part_name) as Node3D
			if node != null:
				node.visible = _shown_alone(part_name)
	for part_name: StringName in hidden:
		var node := part(part_name) as Node3D
		if node != null:
			node.visible = false
	_platform_hidden = hidden
	if preset != null and float(preset.get(&"far_wall")) > 0.0:
		var past := _screen != null and -_screen.cinema.position.z >= float(preset.get(&"far_wall")) - FAR_WALL_GAP
		preset.call(&"hide_far_wall", past)
	var chroma := _lights != null and _lights.plays_lights()
	_moon.set_shader_parameter(&"arcs", 0.0 if chroma or hidden.has(&"Halo") else 1.0)
	for node in _highway_hidden:
		if is_instance_valid(node):
			node.visible = true
	_highway_hidden.clear()
	if hides.has("hideHighway") and is_inside_tree():
		for node: Node in get_tree().get_nodes_in_group(PLATFORM_GROUP):
			if node is Node3D and node.name != &"Stand" and (node as Node3D).visible:
				(node as Node3D).visible = false
				_highway_hidden.append(node)


## Whether a part a platform hid shows once it no longer does: an environment preset's holders, and
## of Eclipse's only those standing (`_eclipse_shown_alone`).
func _shown_alone(part_name: StringName) -> bool:
	if preset != null and preset.call(&"holder", part_name) != null:
		return true
	return _eclipse_shows(part_name) and _eclipse_shown_alone(part_name)


## Eclipse's halo and strips show only while a Chroma map lays them out.
func _eclipse_shown_alone(part_name: StringName) -> bool:
	match part_name:
		&"Halo":
			return _halo.multimesh.instance_count > 0
		&"Strips":
			return _strips.multimesh.instance_count > 0
	return true


## The map's video screen, or null; it is built on the first frame after `begin_song`.
func screen() -> CinemaScreen:
	return _screen


func _begin_screen(t: float) -> void:
	var video := _screen_video
	_screen_video = {}
	_screen = CinemaScreen.new()
	_screen.setup(video["cinema"], video["path"], video["info"], video["ffmpeg"], t)
	add_child(_screen)
	_apply_platform_hides()


func _end_screen() -> void:
	_screen_video = {}
	if _screen != null and is_instance_valid(_screen):
		_screen.finish()
	var had_screen := _screen != null
	_screen = null
	if had_screen:
		_apply_platform_hides()


func _end_stage() -> void:
	if _stage != null and is_instance_valid(_stage):
		_stage.finish()
	_stage = null


## A beat: brightens the horizon and sends a ripple out over the floor. `strength` 0..1.
func pulse(strength: float) -> void:
	var s := clampf(strength, 0.0, 1.0)
	if _reduce_flashing:
		s *= SOFT_PULSE
	_pulse = maxf(_pulse, s)
	_ripple_age = 0.0
	_ripple_strength = s


func _process(delta: float) -> void:
	_clock += delta
	spectrum.update(delta)
	var step := delta
	var t := 0.0
	if _lights != null and _song_time.is_valid():
		t = float(_song_time.call())
		step = clampf(t - _last_song_time, 0.0, Lights.LONGEST_STEP) if _last_song_time > -INF else 0.0
		_last_song_time = t
		if _box_task >= 0 and WorkerThreadPool.is_task_completed(_box_task):
			_take_boxes()
		_lights.advance(t)
		if _stage != null:
			_stage.advance(t)
		if not _screen_video.is_empty():
			_begin_screen(t)
		elif _screen != null:
			_screen.advance(t)
		_follow_beat(t)
		_follow_triggers()
	_cross = move_toward(_cross, 1.0 if _lights != null else 0.0, delta / CROSS_SECONDS)
	_pulse *= exp(-PULSE_DECAY * delta)
	_ripple_age = minf(_ripple_age + delta, RIPPLE_SECONDS)
	_move(step)
	_mix_colors()
	_apply()
	if preset != null:
		_advance_preset(t, step)
	if platform != null:
		platform.call(&"advance", t, shown, spectrum.bands)


func _follow_beat(t: float) -> void:
	if _tempo == null or t < 0.0:
		return
	var beat := floori(_tempo.beats(t))
	if beat > _last_beat and _last_beat >= 0:
		pulse(BAR_PULSE if beat % BEATS_PER_BAR == 0 else BEAT_PULSE)
	_last_beat = beat


func _follow_triggers() -> void:
	if _lights.spins < _spins_seen:
		_spins_seen = _lights.spins
	while _spins_seen < _lights.spins:
		_spins_seen += 1
		var kick := SPIN_KICK if _spins_seen % 2 == 1 else -SPIN_KICK
		_spin = kick * (SOFT_PULSE if _reduce_flashing else 1.0)


func _move(step: float) -> void:
	if _lights != null and _lights.motion != null:
		_follow_lasers()
		return
	_spin *= exp(-SPIN_DECAY * step)
	_turn += (ARC_DRIFT + Vector3(_spin, -_spin * 0.7, _spin * 0.45)) * step
	var wide := _lights != null and _lights.zooms % 2 == 1
	_zoom = lerpf(_zoom, ZOOM_WIDE if wide else 1.0, 1.0 - exp(-ZOOM_RATE * step))
	var speed_left := _lights.speed_left if _lights != null else 1.0
	var speed_right := _lights.speed_right if _lights != null else 1.0
	_phase_left += speed_left * SWAY_RATE * step
	_phase_right += speed_right * SWAY_RATE * step
	# A beam speed of 0 stands the blades still.
	_sway_left = move_toward(_sway_left, BLADE_SWAY if speed_left > 0.0 else 0.0, step)
	_sway_right = move_toward(_sway_right, BLADE_SWAY if speed_right > 0.0 else 0.0, step)


func _mix_colors() -> void:
	_idle_colors()
	for g in Lights.Group.COUNT:
		var song := _parting[g]
		if _lights != null:
			song = _lights.colors[g]
			if _follow[g] >= 0:
				song = _lights.colors[_follow[g]]
				song.a *= FOLLOW_SHARE
			_parting[g] = song
		var idle := _idle[g]
		var level := lerpf(idle.a, song.a, _cross)
		if level <= 0.0001:
			shown[g] = Color(song.r, song.g, song.b, 0.0)
			continue
		var from := idle.a * (1.0 - _cross) / level
		var to := song.a * _cross / level
		shown[g] = Color(idle.r * from + song.r * to, idle.g * from + song.g * to,
			idle.b * from + song.b * to, level)


## The menu look: every group breathing slowly in Kenbu's palette.
func _idle_colors() -> void:
	var slow := 0.5 + 0.5 * sin(_clock * 0.35)
	var slower := 0.5 + 0.5 * sin(_clock * 0.17 + 1.0)
	_idle[Lights.Group.FANS] = Color(Palette.VEIL, 0.22 + 0.12 * slow)
	_idle[Lights.Group.HALO] = Color(Palette.TEXT, 0.6 + 0.15 * slower)
	_idle[Lights.Group.BLADES_LEFT] = Color(Palette.EMBER, 0.1 + 0.16 * slow)
	_idle[Lights.Group.BLADES_RIGHT] = Color(Palette.TIDE, 0.1 + 0.16 * (1.0 - slow))
	_idle[Lights.Group.GROUND] = Color(Palette.DUSK, 0.4 + 0.1 * slower)
	_idle[Lights.Group.SHARDS_LEFT] = Color(Palette.VEIL, 0.12 + 0.1 * slower)
	_idle[Lights.Group.SHARDS_RIGHT] = Color(Palette.VEIL, 0.12 + 0.1 * (1.0 - slower))
	_idle[Lights.Group.SKY] = Color(Palette.TIDE.lerp(Palette.VEIL, slower), 0.35 + 0.15 * slow)


func _apply() -> void:
	var ground := shown[Lights.Group.GROUND]
	var halo := shown[Lights.Group.HALO]
	if halo.a < MOON_REST:
		# The moon keeps a faint rim when its lights are out.
		halo = Color(Palette.TEXT.lerp(halo, halo.a / MOON_REST), MOON_REST)
	var left := shown[Lights.Group.BLADES_LEFT]
	var right := shown[Lights.Group.BLADES_RIGHT]
	# Light that beats with the music flashes like any other.
	var stilled := platform != null and (platform.get(&"hides") as PackedStringArray).has("hideEQVisualizer")
	var react := (SOFT_PULSE if _reduce_flashing else 1.0) * music_reaction * (0.0 if stilled else 1.0)
	_react = react
	var bass := spectrum.bass * react
	var mids := spectrum.mids * react
	var treble := spectrum.treble * react
	_sky.set_shader_parameter(&"ground", ground)
	_sky.set_shader_parameter(&"aurora", shown[Lights.Group.SKY] if _eclipse_shows(&"Aurora") else DARK)
	_sky.set_shader_parameter(&"pulse", _pulse)
	_sky.set_shader_parameter(&"treble", treble)
	_sky.set_shader_parameter(&"open_below", 0.0 if _floor_part.visible else 1.0)
	_floor.set_shader_parameter(&"ground", ground)
	_stand.set_shader_parameter(&"ground", ground)
	_floor.set_shader_parameter(&"left", left)
	_floor.set_shader_parameter(&"right", right)
	_floor.set_shader_parameter(&"moon", halo if _eclipse_shows(&"Moon") else DARK)
	_floor.set_shader_parameter(&"pulse", _pulse)
	_floor.set_shader_parameter(&"bass", bass)
	_floor.set_shader_parameter(&"ripple_radius", _ripple_age * RIPPLE_SPEED)
	_floor.set_shader_parameter(&"ripple", _ripple_strength * (1.0 - _ripple_age / RIPPLE_SECONDS) * 0.16)
	_moon.set_shader_parameter(&"halo", halo)
	_moon.set_shader_parameter(&"turn", _turn)
	_moon.set_shader_parameter(&"zoom", _zoom + 0.02 * _pulse)
	_moon.set_shader_parameter(&"bass", bass)
	_moon.set_shader_parameter(&"pulse", _pulse)
	_fans.set_shader_parameter(&"tint", WHOLE if not _fan_slots.is_empty() else shown[Lights.Group.FANS])
	_fans.set_shader_parameter(&"spread", FAN_SPREAD * (1.0 + 0.7 * mids + 0.15 * _pulse))
	_fans.set_shader_parameter(&"lean", FAN_LEAN + 0.05 * sin(_clock * 0.21))
	_blades_left.set_shader_parameter(&"tint", WHOLE if not _blade_slots[0].is_empty() else left)
	_blades_left.set_shader_parameter(&"phase", _phase_left)
	_blades_left.set_shader_parameter(&"sway", _sway_left)
	_blades_right.set_shader_parameter(&"tint", WHOLE if not _blade_slots[1].is_empty() else right)
	_blades_right.set_shader_parameter(&"phase", _phase_right)
	_blades_right.set_shader_parameter(&"sway", _sway_right)
	_shards_left.set_shader_parameter(&"tint", shown[Lights.Group.SHARDS_LEFT])
	_shards_left.set_shader_parameter(&"mids", mids)
	_shards_right.set_shader_parameter(&"tint", shown[Lights.Group.SHARDS_RIGHT])
	_shards_right.set_shader_parameter(&"mids", mids)
	_motes.set_shader_parameter(&"first", Color(left, 0.35 + left.a * 0.5))
	_motes.set_shader_parameter(&"second", Color(right, 0.35 + right.a * 0.5))
	_motes.set_shader_parameter(&"treble", treble)
	if _lights != null and _lights.plays_lights():
		_apply_lights()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = BACKGROUND
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = AMBIENT
	env.ambient_light_energy = AMBIENT_ENERGY
	# Linear tonemapping leaves the menu panels' colours exactly as designed.
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_light_color = HAZE
	env.fog_density = 1.0
	env.fog_depth_begin = FOG_BEGIN
	env.fog_depth_end = FOG_END
	env.glow_enabled = true
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.glow_hdr_threshold = 1.0
	# The Mobile renderer's narrower range needs a stronger glow (Environment docs, glow_intensity).
	env.glow_intensity = 0.8
	env.glow_strength = 1.1
	var holder := WorldEnvironment.new()
	holder.name = "Environment"
	holder.environment = env
	add_child(holder)


func _build_light() -> void:
	var light := DirectionalLight3D.new()
	light.name = "KeyLight"
	light.light_color = KEY_LIGHT
	light.light_energy = KEY_ENERGY
	light.shadow_enabled = false
	light.rotation_degrees = Vector3(-55.0, 25.0, 0.0)
	add_child(light)


func _build_sky() -> void:
	var mesh := SphereMesh.new()
	mesh.radius = DOME_RADIUS
	mesh.height = DOME_RADIUS * 2.0
	mesh.radial_segments = 32
	mesh.rings = 16
	_sky = _material(SKY_SHADER)
	_sky.set_shader_parameter(&"zenith", ZENITH)
	_sky.set_shader_parameter(&"haze", HAZE)
	_add("Sky", mesh, _sky, Vector3.ZERO)


func _build_floor() -> void:
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(FLOOR_SIZE, FLOOR_SIZE)
	_floor = _material(FLOOR_SHADER)
	_floor.set_shader_parameter(&"base", FLOOR_BASE)
	_floor.set_shader_parameter(&"line", FLOOR_LINE)
	_floor.set_shader_parameter(&"haze", HAZE)
	_floor.set_shader_parameter(&"cell", CELL)
	_floor.set_shader_parameter(&"grid", FLOOR_GRID)
	_floor.set_shader_parameter(&"blades_x", BLADES_X)
	_floor_part = _add("Floor", mesh, _floor, Vector3(0.0, -GROUND_DROP, 0.0))


## The player's stand (stand.gdshader), on the PLATFORM layer and in PLATFORM_GROUP.
func _build_stand() -> void:
	_stand = slab_material(STAND_SIZE, Vector2(1.0, 1.0))
	var mesh := BoxMesh.new()
	mesh.size = STAND_SIZE
	var node := _add("Stand", mesh, _stand, Vector3(0.0, -STAND_SIZE.y * 0.5, STAND_AT_Z))
	node.layers = Layers.PLATFORM
	node.add_to_group(PLATFORM_GROUP)


## A stand.gdshader material for a box `size` across with rims on the edges `rims` names.
static func slab_material(size: Vector3, rims: Vector2) -> ShaderMaterial:
	var material := _material(STAND_SHADER)
	material.set_shader_parameter(&"size", size)
	material.set_shader_parameter(&"base", FLOOR_BASE)
	material.set_shader_parameter(&"line", FLOOR_LINE)
	material.set_shader_parameter(&"rims", rims)
	return material


func _build_moon() -> void:
	var mesh := QuadMesh.new()
	mesh.size = Vector2(MOON_QUAD, MOON_QUAD)
	_moon = _material(MOON_SHADER)
	_moon.set_shader_parameter(&"disc", MOON_DISC)
	_add("Moon", mesh, _moon, MOON_AT)


func _build_fans() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = Shapes.shaft(FAN_LENGTH, 2.0, 8.0, false)
	_fans = _material(BEAM_SHADER)
	_add_multimesh("Fans", multimesh, _fans)
	_fan_mesh = multimesh
	_lay_fans(1)


## Lays the fans out for `lights` lights of their own: light s on side s % 2, its row s / 2 from the
## innermost rib out, each with the same share of ribs. Kenbu's own fans are one light, FAN_RIBS ribs
## a side.
func _lay_fans(lights: int) -> void:
	var multimesh := _fan_mesh
	var per := _share(lights, FAN_RIBS * 2)
	var ribs := FAN_RIBS if lights <= 1 else (lights + 1) / 2 * per
	multimesh.instance_count = ribs * 2
	_fan_slots.resize(ribs * 2 if lights > 1 else 0)
	for side in 2:
		var mirror := -1.0 if side == 0 else 1.0
		for rib in ribs:
			var index := side * ribs + rib
			# Ribs keep the fan's width however many there are.
			var place := (float(rib) - float(ribs - 1) * 0.5) * float(FAN_RIBS - 1) / float(maxi(ribs - 1, 1))
			multimesh.set_instance_transform(index,
				Transform3D(Basis.IDENTITY, Vector3(FAN_PIVOT.x * mirror, FAN_PIVOT.y, FAN_PIVOT.z)))
			# A positive lean turns a shaft towards -X: outwards on the left, so mirrored on the right.
			multimesh.set_instance_custom_data(index, Color(place, -mirror, place, 0.0))
			multimesh.set_instance_color(index, WHOLE)
			if lights > 1:
				var light := (rib / per) * 2 + side
				_fan_slots[index] = light if light < lights else -1


## The blades of light standing along one side of the runway (`side` -1 left, 1 right).
func _build_blades(side: float) -> ShaderMaterial:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = Shapes.shaft(BLADE_HEIGHT, 1.1, 0.04, true)
	var material := _material(BEAM_SHADER)
	material.set_shader_parameter(&"lean", BLADE_LEAN)
	material.set_shader_parameter(&"core", 1.2)
	material.set_shader_parameter(&"taper", 0.5)
	_add_multimesh("BladesLeft" if side < 0.0 else "BladesRight", multimesh, material)
	_blade_meshes[0 if side < 0.0 else 1] = multimesh
	_lay_blades(side, 1)
	return material


## Lays one side's blades out for `lights` lights of their own, light s from the nearest blade to
## the farthest, each with the same share of blades over the same stretch of runway; Kenbu's own
## blades are one light of BLADES_PER_SIDE.
func _lay_blades(side: float, lights: int) -> void:
	var multimesh := _blade_meshes[0 if side < 0.0 else 1]
	var per := _share(lights, BLADES_PER_SIDE)
	var count := BLADES_PER_SIDE if lights <= 1 else lights * per
	var spacing := BLADES_STEP * float(BLADES_PER_SIDE - 1) / float(maxi(count - 1, 1))
	multimesh.instance_count = count
	var slots := _blade_slots[0 if side < 0.0 else 1]
	slots.resize(count if lights > 1 else 0)
	for i in count:
		multimesh.set_instance_transform(i, Transform3D(Basis.IDENTITY,
			Vector3(BLADES_X * side, -GROUND_DROP, BLADES_FIRST_Z - spacing * float(i))))
		multimesh.set_instance_custom_data(i, Color(0.0, -side, float(i), 0.0))
		multimesh.set_instance_color(i, WHOLE)
		if lights > 1:
			slots[i] = i / per


func _build_shards(side: float) -> ShaderMaterial:
	var material := _material(SHARD_SHADER)
	material.set_shader_parameter(&"haze", HAZE)
	material.set_shader_parameter(&"light_from", Vector3(-side * 0.8, 0.35, 0.5))
	_add("ShardsLeft" if side < 0.0 else "ShardsRight", _shard_mesh(side, SHARDS_PER_SIDE), material,
		Vector3.ZERO)
	return material


## `count` crystals for one side (`side` -1 left, 1 right), always the same ones for a count.
static func _shard_mesh(side: float, count: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7 if side < 0.0 else 11
	var region := SHARD_REGION
	if side < 0.0:
		region.position.x = -region.position.x - region.size.x
	var mesh := Shapes.shards(count, region, rng)
	mesh.set_meta(&"crystals", count)
	return mesh


## The halo's rings for a Chroma map, drawn arc by arc (halo.gdshader) just behind the moon, whose
## disc hides the arcs crossing it; hidden until one plays. A part of its own: a map that hides or
## moves the moon leaves its rings where they are.
func _build_halo() -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = Shapes.arc_strip(HALO_SEGMENTS)
	_add_multimesh("Halo", multimesh, _material(HALO_SHADER))
	_halo = get_node(^"Halo") as MultiMeshInstance3D
	_halo.position = MOON_AT + Vector3(0.0, 0.0, -1.0)
	_halo.visible = false


## The ground's bars of light for a Chroma map's ground lights (strip.gdshader); hidden until one
## plays.
func _build_strips() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = quad
	_add_multimesh("Strips", multimesh, _material(STRIP_SHADER))
	_strips = get_node(^"Strips") as MultiMeshInstance3D
	_strips.visible = false


func _build_motes() -> void:
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = quad
	multimesh.instance_count = MOTES
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	for i in MOTES:
		multimesh.set_instance_transform(i, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_motes = _material(MOTES_SHADER)
	_add_multimesh("Motes", multimesh, _motes)


## How many of a group's `instances` each of `lights` lights gets: all of them for one, else an even
## share, at least one each.
static func _share(lights: int, instances: int) -> int:
	if lights <= 1:
		return instances
	return maxi(1, roundi(float(instances) / float(lights)))


## Plays the song's lights through Chroma's lighting (a map that asks for Chroma), each light a type
## addresses by ID drawn on its own; `wanted` lists the lights the map builds (game/chroma/stage.gd).
func _play_chroma(wanted: Array) -> void:
	var environment := _difficulty.environment if _difficulty != null else ""
	_lights.use_chroma(_beatmap.lights, environment, wanted, _halo_rings(environment))
	_lay_lights(_lights)


## The halo's rings for a Chroma map: one per four of the environment's ring lights.
static func _halo_rings(environment: String) -> int:
	return maxi(HALO_LEAST_RINGS, ceili(float(LightIds.table(environment, 1).size()) / 4.0))


## The map's event boxes, set up as `played` (game/env/light_boxes.gd), light Kenbu's own lights.
func _play_boxes(played: LightBoxes) -> bool:
	var halo_lights := played.counts[ChromaLights.group_of(1)]
	return _lights.use_boxes(_beatmap.boxes, _beatmap.tempo, _difficulty.environment,
		maxi(HALO_LEAST_RINGS, ceili(float(halo_lights) / 4.0)), played)


## Sets the map's event boxes up on a worker thread, reading them first when the loader did not:
## a dense map's take most of a second (Collider's 0.6 s), which no frame may wait for. Kenbu's own
## show, or the map's basic events, stand in until `_take_boxes`.
func _prepare_boxes(beatmap: Beatmap, difficulty: Difficulty) -> void:
	var decoded := beatmap.boxes if beatmap.boxes != null and beatmap.boxes.group_count() > 0 else null
	var tempo := beatmap.tempo
	var palette := Palette.lights(difficulty)
	var boosts: Array = beatmap.boosts
	_box_task = WorkerThreadPool.add_task(func() -> void:
		var boxes := decoded if decoded != null else LightBoxes.read(difficulty, tempo)
		var played := LightBoxes.new()
		if boxes.group_count() > 0 and played.setup(boxes, tempo, difficulty.environment, palette, boosts):
			_box_result.append([boxes, played]))


## The map's event boxes are set up: they light Kenbu's lights from now on, taking over from Kenbu's
## own show if that stood in.
func _take_boxes() -> void:
	WorkerThreadPool.wait_for_task_completion(_box_task)
	_box_task = -1
	if _box_result.is_empty() or _lights == null:
		return
	var prepared: Array = _box_result.pop_back()
	_beatmap.boxes = prepared[0]
	if _auto_show:
		var own := Lights.new()
		own.setup(_beatmap.lights, _beatmap.boosts, Palette.lights(_difficulty), _reduce_flashing)
		var auto := _lights
		_lights = own
		if not _play_boxes(prepared[1]):
			_lights = auto
			return
		_auto_show = false
		_follow.fill(-1)
	elif not _play_boxes(prepared[1]):
		return
	_lay_lights(_lights)


## Lays Kenbu's lights out for `lights`' Chroma lighting, or back to Kenbu's own when it has none.
func _lay_lights(lights: Lights) -> void:
	var chroma := lights != null and lights.plays_lights()
	_lay_fans(lights.builtin_lights(0) if chroma else 1)
	_lay_blades(-1.0, lights.builtin_lights(2) if chroma else 1)
	_lay_blades(1.0, lights.builtin_lights(3) if chroma else 1)
	_lay_halo(lights.motion.ring_count() if chroma else 0, lights.builtin_lights(1) if chroma else 1)
	_lay_strips(lights.builtin_lights(4) if chroma else 1)
	_lay_shards(-1.0, lights.builtin_lights(6) if chroma else 1)
	_lay_shards(1.0, lights.builtin_lights(7) if chroma else 1)
	_lay_panels(lights if chroma else null)
	for material: ShaderMaterial in [_blades_left, _blades_right]:
		material.set_shader_parameter(&"wave", 1.0 if chroma else BLADE_WAVE)
	_laser_restarts.fill(-1)
	_apply_platform_hides()


## The halo's rings, `rings` of four quarter arcs (arc a is ring a / 4, quarter a % 4), for `lights`
## ring lights. A halo with a ring for every four lights gives light k arc k, so IDs 4k-3 .. 4k stay
## one ring however many the environment has (Dragons' 62 leave two arcs dark); fewer lights than
## the least rings take an equal run of arcs each.
func _lay_halo(rings: int, lights: int) -> void:
	var multimesh := _halo.multimesh
	var arcs := rings * 4
	var by_ring := lights > 4 * (rings - 1)
	multimesh.instance_count = arcs
	_arc_slots.resize(arcs)
	for a in arcs:
		multimesh.set_instance_transform(a, Transform3D.IDENTITY)
		multimesh.set_instance_custom_data(a, Color(0.0, 0.0, 0.0, 0.0))
		multimesh.set_instance_color(a, Color(0.0, 0.0, 0.0, 0.0))
		if lights <= 1:
			_arc_slots[a] = 0
		elif by_ring:
			_arc_slots[a] = a if a < lights else -1
		else:
			_arc_slots[a] = a * lights / arcs
	_halo.visible = arcs > 0 and not _platform_hidden.has(&"Halo") and _eclipse_shows(&"Halo")


## The ground lights as bars beside the runway: light s on side s % 2, its row s / 2 from the player
## out. None while the ground is lit whole.
func _lay_strips(lights: int) -> void:
	var multimesh := _strips.multimesh
	var per := _share(lights, GROUND_STRIPS)
	var rows := (lights + 1) / 2 * per if lights > 1 else 0
	multimesh.instance_count = rows * 2
	_strip_slots.resize(rows * 2)
	var pitch := STRIP_RUN / float(maxi(rows, 1))
	for side in 2:
		for row in rows:
			var index := side * rows + row
			var at := Vector3((STRIP_INNER + STRIP_LENGTH * 0.5) * (-1.0 if side == 0 else 1.0),
				STRIP_RISE - GROUND_DROP,
				STRIP_FIRST_Z - float(row) * pitch)
			multimesh.set_instance_transform(index,
				Transform3D(Basis.from_scale(Vector3(STRIP_LENGTH, STRIP_HEIGHT, 1.0)), at))
			multimesh.set_instance_color(index, Color(0.0, 0.0, 0.0, 0.0))
			var light := (row / per) * 2 + side
			_strip_slots[index] = light if light < lights else -1
	_strips.visible = rows > 0 and _eclipse_shows(&"Strips")


## One side's shards as `lights` lights of their own, crystal by crystal from the nearest out, or
## Kenbu's own crystals lit whole.
func _lay_shards(side: float, lights: int) -> void:
	var s := 0 if side < 0.0 else 1
	var node := get_node(NodePath("ShardsLeft" if side < 0.0 else "ShardsRight")) as MeshInstance3D
	var per := _share(lights, SHARDS_PER_SIDE)
	var count := SHARDS_PER_SIDE if lights <= 1 else mini(lights * per, MOST_CRYSTALS)
	if node.mesh == null or node.mesh.get_meta(&"crystals", 0) != count:
		node.mesh = _shard_mesh(side, count)
	var slots := _crystal_slots[s]
	slots.resize(count if lights > 1 else 0)
	for c in slots.size():
		slots[c] = c / per
	_crystal_colors[s].resize(MOST_CRYSTALS)
	_crystal_colors[s].fill(Color(0.0, 0.0, 0.0, 0.0))
	(_shards_left if side < 0.0 else _shards_right).set_shader_parameter(&"per_crystal", lights > 1)


## The aurora's panels when a map addresses type 10 or 11 by ID: type 10 lights the left half and 11
## the right, panel s from straight ahead out; a type the map never lights leaves its half to the
## other. Off (the aurora lit whole) otherwise.
func _lay_panels(lights: Lights) -> void:
	_panel_slots.resize(0)
	_panels_left = 0
	var right := 0
	if lights != null and (lights.builtin_lights(10) > 1 or lights.builtin_lights(11) > 1):
		var left_type := 10 if lights.type_used(10) else 11
		var right_type := 11 if lights.type_used(11) else 10
		_panels_left = _add_panels(lights, left_type)
		right = _add_panels(lights, right_type)
	_panel_colors.resize(MOST_PANELS)
	_panel_colors.fill(Color(0.0, 0.0, 0.0, 0.0))
	_sky.set_shader_parameter(&"panels_left", _panels_left if _eclipse_shows(&"Aurora") else 0)
	_sky.set_shader_parameter(&"panels_right", right if _eclipse_shows(&"Aurora") else 0)


func _add_panels(lights: Lights, type: int) -> int:
	var count := mini(lights.builtin_lights(type), MOST_PANELS / 2)
	for k in count:
		_panel_slots.append(lights.first_light(type) + k)
	return count


## A Chroma map's lasers sway the standing blades: each side's shared turn, and each blade's own
## start angle from the side's last restart.
func _follow_lasers() -> void:
	var motion := _lights.motion
	_phase_left = motion.laser_angle[0] * SWAY_PER_DEGREE
	_phase_right = motion.laser_angle[1] * SWAY_PER_DEGREE
	_sway_left = BLADE_SWAY
	_sway_right = BLADE_SWAY
	for side in 2:
		if motion.laser_restarts[side] == _laser_restarts[side]:
			continue
		_laser_restarts[side] = motion.laser_restarts[side]
		var multimesh := _blade_meshes[side]
		var offsets := motion.laser_offsets[side]
		var mirror := 1.0 if side == 0 else -1.0
		for i in multimesh.instance_count:
			multimesh.set_instance_custom_data(i,
				Color(0.0, mirror, offsets[i % offsets.size()] * SWAY_PER_DEGREE, 0.0))


## Each light a Chroma map addresses on its own, crossed with the idle look as the groups are; the
## halo's rings where Chroma's ring motion has them.
func _apply_lights() -> void:
	if not _fan_slots.is_empty():
		_color_instances(_fan_mesh, _fan_slots,
			_lights.first_light(0), Lights.Group.FANS)
	for side in 2:
		if not _blade_slots[side].is_empty():
			_color_instances(_blade_meshes[side], _blade_slots[side], _lights.first_light(2 + side),
				Lights.Group.BLADES_LEFT + side)
	if not _strip_slots.is_empty():
		_color_instances(_strips.multimesh, _strip_slots, _lights.first_light(4), Lights.Group.GROUND)
	for side in 2:
		var slots := _crystal_slots[side]
		if slots.is_empty():
			continue
		var group := Lights.Group.SHARDS_LEFT + side
		var base := _lights.first_light(6 + side)
		var colors := _crystal_colors[side]
		for c in slots.size():
			colors[c] = _light_at(base + slots[c], group)
		(_shards_left if side == 0 else _shards_right).set_shader_parameter(&"crystals", colors)
	if not _panel_slots.is_empty():
		for k in _panel_slots.size():
			_panel_colors[k] = _light_at(_panel_slots[k], Lights.Group.SKY)
		_sky.set_shader_parameter(&"panels", _panel_colors)
	_apply_halo()


## The halo's arcs: each ring at its depth down the tunnel and its turn, each arc its light.
func _apply_halo() -> void:
	var motion := _lights.motion
	var multimesh := _halo.multimesh
	var base := _lights.first_light(1)
	for a in _arc_slots.size():
		var ring := a / 4
		var depth := HALO_DEPTH + motion.ring_positions[ring]
		var radius := HALO_FRONT * HALO_DEPTH / depth if depth > 0.01 else INF
		var light := _light_at(base + _arc_slots[a], Lights.Group.HALO) if _arc_slots[a] >= 0 \
			else Color(0.0, 0.0, 0.0, 0.0)
		if radius > HALO_EDGE:
			light.a = 0.0
		# Quarter q runs clockwise from the top as the player sees it; a ring's turn is counter-clockwise.
		var start := PI * 0.5 - float(a % 4 + 1) * PI * 0.5 + HALO_GAP * 0.5 \
			+ deg_to_rad(motion.ring_angles[ring])
		multimesh.set_instance_custom_data(a, Color(minf(radius, HALO_EDGE), start, PI * 0.5 - HALO_GAP, 0.0))
		multimesh.set_instance_color(a, light)


func _color_instances(multimesh: MultiMesh, slots: PackedInt32Array, base: int, group: int) -> void:
	for i in slots.size():
		multimesh.set_instance_color(i, _light_at(base + slots[i], group) if slots[i] >= 0 \
			else Color(0.0, 0.0, 0.0, 0.0))


## Chroma light `slot` as shown: crossed with its group's idle look, dark while a stand-in shows it.
func _light_at(slot: int, group: int) -> Color:
	if _lights.slot_hidden[slot] == 1:
		return Color(0.0, 0.0, 0.0, 0.0)
	var song := _lights.slot_colors[slot]
	var idle := _idle[group]
	var level := lerpf(idle.a, song.a, _cross)
	if level <= 0.0001:
		return Color(song.r, song.g, song.b, 0.0)
	var from := idle.a * (1.0 - _cross) / level
	var to := song.a * _cross / level
	return Color(idle.r * from + song.r * to, idle.g * from + song.g * to, idle.b * from + song.b * to, level)


static func _material(shader: Shader) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = shader
	return material


func _add(node_name: String, mesh: Mesh, material: Material, at: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.position = at
	node.layers = Layers.WORLD
	add_child(node)
	return node


## The shaders move these instances, so their bounds are not the meshes': never cull them.
func _add_multimesh(node_name: String, multimesh: MultiMesh, material: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.name = node_name
	node.multimesh = multimesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = AABB(Vector3(-600.0, -50.0, -600.0), Vector3(1200.0, 700.0, 1200.0))
	node.layers = Layers.WORLD
	add_child(node)
