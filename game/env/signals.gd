## One frame of what an environment preset's machinery follows (game/env/presets/drives.gd): the
## clock and the song's beat, the music's levels, the lights as the world shows them, and the map's
## ring and laser motion with its triggers. game/world.gd fills it every frame before the preset
## advances; it is made once and nothing in it is made again.
extends RefCounted

const Lights = preload("res://game/env/lights.gd")
const ChromaMotion = preload("res://game/env/chroma_motion.gd")
const Spectrum = preload("res://game/env/spectrum.gd")

## Seconds since the world was made, for idle motion.
var clock: float = 0.0
## The song's time in seconds, 0 between songs.
var song_time: float = 0.0
## 0 in the menus, 1 in a song, between while the looks cross.
var cross: float = 0.0
## The song's beat count at `song_time` (fractional), and whether the song has a tempo.
var beats: float = 0.0
var has_tempo: bool = false
## The world's beat pulse, 0..1, decaying (game/world.gd `pulse`).
var pulse: float = 0.0
## The music's levels already scaled by how much the scenery may follow them (`react`), 0..1.
var bass: float = 0.0
var mids: float = 0.0
var treble: float = 0.0
var bands: PackedFloat32Array = PackedFloat32Array()
## How much music-driven light and motion is shown: reduce_flashing's share, times a Chroma map's or
## a platform's stilling of the music reaction.
var react: float = 1.0
## The lanes' turn about the player in radians while a map turns them (positive to the left, seen
## from above; game/play_frame.gd `lane_yaw`), 0 otherwise.
var lane_turn: float = 0.0
## The player's reduce_flashing setting as this song plays.
var soft: bool = false
## The map's ring and laser motion, null between songs.
var motion: ChromaMotion = null
## A signed impulse on every ring spin trigger (type 8), dying away, as Eclipse's halo arcs take it.
var kick: float = 0.0
## 0 with the rings close, 1 when a zoom trigger (type 9) has spread them.
var zoom_state: float = 0.0
## Plain laser speed triggers (types 12 and 13), 1 between songs.
var speed_left: float = 1.0
var speed_right: float = 1.0
## The world's colour per light group (game/world.gd `shown`), and its menu look per group.
var colors: PackedColorArray = PackedColorArray()
var idle: PackedColorArray = PackedColorArray()
## The song's lights when the map lights them one by one (Chroma, event boxes), else null.
var lights: Lights = null

var _dark := Color(0.0, 0.0, 0.0, 0.0)


func _init() -> void:
	colors.resize(Lights.Group.COUNT)
	idle.resize(Lights.Group.COUNT)
	bands.resize(Spectrum.BAND_COUNT)


## The light element `k` of `n` bound to light event `type` shows (rgb the hue, a the brightness):
## when the map addresses the type's lights by ID, the light the element's share falls on, crossed
## with the menu look as game/world.gd `_light_at`; else the type's group. `n` 0 takes the group.
func light(type: int, k: int, n: int) -> Color:
	if type < 0 or type >= Lights.GROUP_OF_TYPE.size():
		return _dark
	var group := Lights.GROUP_OF_TYPE[type]
	if group < 0:
		return _dark
	if lights != null and n > 0 and lights.plays_lights():
		var count := lights.builtin_lights(type)
		if count > 1:
			var slot := k if count >= n else k * count / n
			return _crossed(lights.first_light(type) + slot, group) if slot < count else _dark
	return colors[group]


## The phase through the current beat, 0..1 (0 on the beat), `lag` beats behind.
func beat_phase(lag: float) -> float:
	return fposmod(beats - lag, 1.0)


func _crossed(slot: int, group: int) -> Color:
	if lights.slot_hidden[slot] == 1:
		return _dark
	var song := lights.slot_colors[slot]
	var rest := idle[group]
	var level := lerpf(rest.a, song.a, cross)
	if level <= 0.0001:
		return Color(song.r, song.g, song.b, 0.0)
	var from := rest.a * (1.0 - cross) / level
	var to := song.a * cross / level
	return Color(rest.r * from + song.r * to, rest.g * from + song.g * to, rest.b * from + song.b * to, level)
