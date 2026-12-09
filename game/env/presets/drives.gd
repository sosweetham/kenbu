## An environment preset's drives, compiled once from its sidecar (game/env/presets/sidecar.gd) into
## packed rows: each drive moves, turns, scales or lights the elements of one part row from one
## source (game/env/signals.gd), shaped, eased and capped. game/env/presets/gltf_preset.gd asks for
## each element's value of each of its drives every frame (`value`); nothing is made per frame.
##
## A value is the source, times `gain` plus `offset`, through `shape`, clamped to 0..1 with `clamp`,
## mapped onto `range`, scaled by `flash` (the music reaction reduce_flashing lowers), `ratio`
## (`alternate` turns every other element the other way, `index` scales by the element's place from 1,
## `centered` by its place from the row's middle) and
## `mirror` (x: elements left of the runway the other way), integrated over time with `integrate`,
## eased with `spring` seconds, and moved no faster than `max_rate` per second. Its `idle` drive (the
## same shape) gives the menus' value; the looks cross as the world's lights do.
extends RefCounted

const Signals = preload("res://game/env/signals.gd")
const ChromaMotion = preload("res://game/env/chroma_motion.gd")
const Spectrum = preload("res://game/env/spectrum.gd")

enum Channel { ROTATE, TRANSLATE, SCALE, LIGHT, VISIBLE }
enum Source {
	CONST, CLOCK, SONG, PULSE, BEAT_PHASE, BAR_PHASE, BEAT_SLAM, BASS, MIDS, TREBLE, BAND, BAND_SPREAD,
	LIGHT, RING_SPIN, RING_ZOOM, LASER, LASER_RATE, KICK, ZOOM_STATE, SPEED,
}
enum Shape { NONE, SIN, TRI, ABS }

const CHANNELS: Dictionary = {
	"rotate": Channel.ROTATE, "translate": Channel.TRANSLATE, "scale": Channel.SCALE,
	"light": Channel.LIGHT, "visible": Channel.VISIBLE,
}
## Source names; those taking an argument after a colon are marked by ARGUMENTS.
const SOURCES: Dictionary = {
	"const": Source.CONST, "clock": Source.CLOCK, "song": Source.SONG, "pulse": Source.PULSE,
	"beat_phase": Source.BEAT_PHASE, "bar_phase": Source.BAR_PHASE, "beat_slam": Source.BEAT_SLAM,
	"bass": Source.BASS, "mids": Source.MIDS, "treble": Source.TREBLE, "band": Source.BAND,
	"light": Source.LIGHT, "ring:spin": Source.RING_SPIN, "ring:zoom": Source.RING_ZOOM,
	"laser": Source.LASER, "laser_rate": Source.LASER_RATE, "kick": Source.KICK,
	"zoom_state": Source.ZOOM_STATE, "speed": Source.SPEED,
}
const SHAPES: Dictionary = {"none": Shape.NONE, "sin": Shape.SIN, "tri": Shape.TRI, "abs": Shape.ABS}
## Sides a laser or speed source reads: the element's own by where it stands, or one named.
const SIDE_OWN: int = 2
const SIDES: Dictionary = {"left": 0, "right": 1, "side": SIDE_OWN}

const ALTERNATE: int = 1
const MIRROR: int = 2
const FLASH: int = 4
const INTEGRATE: int = 8
const CLAMP: int = 16
const INDEX: int = 32
const CENTERED: int = 64

## Degrees per second a turning drive may move at most, and with reduce_flashing: large machinery
## turning faster than this about the view reads as the world moving.
const MAX_TURN: float = 90.0
const SOFT_TURN: float = 30.0
## A press's beat: after landing it bounces back this share for this share of the beat, then rises
## over the beat's middle to wait at the top for the next.
const SLAM_BOUNCE: float = 0.08
const SLAM_SETTLE: float = 0.12
const SLAM_TOP: float = 0.8
## Laser degrees per second per unit of speed (ChromaMotion.LASER_DEGREES).
const LASER_DEGREES: float = 20.0

var channel: PackedInt32Array = PackedInt32Array()
var source: PackedInt32Array = PackedInt32Array()
## The band of `band:<k>`, the light type of `light:<type>` (-1 the element's own light), the side
## of `laser`, `laser_rate` and `speed`.
var argument: PackedInt32Array = PackedInt32Array()
var axis: PackedVector3Array = PackedVector3Array()
var gain: PackedFloat32Array = PackedFloat32Array()
var offset: PackedFloat32Array = PackedFloat32Array()
var range_from: PackedFloat32Array = PackedFloat32Array()
var range_to: PackedFloat32Array = PackedFloat32Array()
var has_range: PackedByteArray = PackedByteArray()
var shape: PackedInt32Array = PackedInt32Array()
var spring: PackedFloat32Array = PackedFloat32Array()
var spread: PackedFloat32Array = PackedFloat32Array()
var ratio: PackedFloat32Array = PackedFloat32Array()
var accent: PackedFloat32Array = PackedFloat32Array()
var max_rate: PackedFloat32Array = PackedFloat32Array()
var flags: PackedInt32Array = PackedInt32Array()
## The drive giving the menus' value, -1 for none (rest: 0, or 1 for scale, light and visible).
var idle_of: PackedInt32Array = PackedInt32Array()
## Per drive, where its elements' state starts in `_shown` and `_integral`.
var state_first: PackedInt32Array = PackedInt32Array()

var _shown: PackedFloat32Array = PackedFloat32Array()
var _integral: PackedFloat32Array = PackedFloat32Array()
var _primed: PackedByteArray = PackedByteArray()
## Tools only (`force`): -1, or where in its range every drive is held.
var _forced: float = -1.0


func count() -> int:
	return channel.size()


## Compiles `spec` (a drive from a sidecar, already checked: sidecar.gd `check_drive`) for a row of
## `elements` elements; its `idle` drive too. Returns the drive's index.
func add(spec: Dictionary, elements: int, idle_channel: int = -1) -> int:
	var d := channel.size()
	var kind: int = idle_channel if idle_channel >= 0 else int(CHANNELS.get(String(spec.get("channel", "rotate")), 0))
	channel.append(kind)
	var parsed := parse_source(String(spec.get("source", "const")))
	source.append(parsed[0])
	argument.append(parsed[1])
	var raw_axis: Variant = spec.get("axis", null)
	var along := Vector3.ZERO if kind == Channel.SCALE else Vector3.UP
	if raw_axis is Array and (raw_axis as Array).size() == 3:
		along = Vector3(float(raw_axis[0]), float(raw_axis[1]), float(raw_axis[2]))
		if kind == Channel.ROTATE:
			along = along.normalized() if along.length() > 0.0001 else Vector3.UP
	axis.append(along)
	gain.append(float(spec.get("gain", 1.0)))
	offset.append(float(spec.get("offset", 0.0)))
	var span: Variant = spec.get("range", null)
	var ranged := span is Array and (span as Array).size() == 2
	has_range.append(1 if ranged else 0)
	range_from.append(float(span[0]) if ranged else 0.0)
	range_to.append(float(span[1]) if ranged else 1.0)
	shape.append(int(SHAPES.get(String(spec.get("shape", "none")), Shape.NONE)))
	spring.append(maxf(float(spec.get("spring", 0.0)), 0.0))
	spread.append(float(spec.get("spread", 0.0)))
	var mode := 0
	var turn: Variant = spec.get("ratio", 1.0)
	if turn is String and turn == "alternate":
		mode |= ALTERNATE
	elif turn is String and turn == "index":
		mode |= INDEX
	elif turn is String and turn == "centered":
		mode |= CENTERED
	ratio.append(float(turn) if turn is float or turn is int else 1.0)
	if String(spec.get("mirror", "")) == "x":
		mode |= MIRROR
	if bool(spec.get("flash", false)):
		mode |= FLASH
	if bool(spec.get("integrate", false)):
		mode |= INTEGRATE
	if bool(spec.get("clamp", false)):
		mode |= CLAMP
	flags.append(mode)
	accent.append(float(spec.get("bar_accent", 1.0)))
	var cap := float(spec.get("max_rate", MAX_TURN if kind == Channel.ROTATE else 0.0))
	max_rate.append(maxf(cap, 0.0))
	state_first.append(_shown.size())
	_shown.resize(_shown.size() + elements)
	_integral.resize(_integral.size() + elements)
	_primed.resize(_primed.size() + elements)
	idle_of.append(-1)
	var idle: Variant = spec.get("idle", null)
	if idle is Dictionary:
		idle_of[d] = add(idle, elements, kind)
	return d


## [Source, argument] of a source name, or [-1, 0] for one Kenbu does not know.
static func parse_source(text: String) -> PackedInt32Array:
	if SOURCES.has(text):
		var plain: int = SOURCES[text]
		var own := -1 if plain == Source.LIGHT else (SIDE_OWN if plain in [Source.LASER, Source.LASER_RATE, Source.SPEED] else 0)
		return PackedInt32Array([plain, own])
	var colon := text.find(":")
	if colon < 0:
		return PackedInt32Array([-1, 0])
	var head := text.left(colon)
	var tail := text.substr(colon + 1)
	match head:
		"band":
			if tail == "spread":
				return PackedInt32Array([Source.BAND_SPREAD, 0])
			if tail.is_valid_int() and int(tail) >= 0 and int(tail) < Spectrum.BAND_COUNT:
				return PackedInt32Array([Source.BAND, int(tail)])
		"light":
			if tail.is_valid_int() and int(tail) >= 0 and int(tail) <= 11:
				return PackedInt32Array([Source.LIGHT, int(tail)])
		"laser", "laser_rate", "speed":
			if SIDES.has(tail):
				return PackedInt32Array([SOURCES[head], SIDES[tail]])
	return PackedInt32Array([-1, 0])


## Starts every drive over from rest, as at a song's start.
func rewind() -> void:
	_primed.fill(0)
	_integral.fill(0.0)


## Drive `d`'s value for element `i` of the row's `n` (`side` -1 left of the runway, else 1; `level`
## its light's brightness; `ring` its ring), `step` seconds after the last.
func value(d: int, i: int, n: int, side: float, level: float, ring: int, signals: Signals, step: float) -> float:
	if _forced >= 0.0:
		var span := extent(d, i, n, side)
		return _forced * 360.0 if span.z > 0.0 else lerpf(span.x, span.y, _forced)
	var idle := idle_of[d]
	var cross := signals.cross
	var rest := 1.0 if channel[d] >= Channel.SCALE else 0.0
	var at_idle := rest
	if idle >= 0 and cross < 1.0:
		at_idle = _shaped(idle, i, n, side, level, ring, signals, step)
	if cross <= 0.0:
		return at_idle
	var in_song := _shaped(d, i, n, side, level, ring, signals, step)
	return at_idle + (in_song - at_idle) * cross


func _shaped(d: int, i: int, n: int, side: float, level: float, ring: int, signals: Signals, step: float) -> float:
	var v := _source(d, i, n, side, level, ring, signals) * gain[d] + offset[d]
	match shape[d]:
		Shape.SIN:
			v = 0.5 + 0.5 * sin(TAU * v)
		Shape.TRI:
			v = 1.0 - absf(fposmod(v, 1.0) * 2.0 - 1.0)
		Shape.ABS:
			v = absf(v)
	var mode := flags[d]
	if mode & CLAMP:
		v = clampf(v, 0.0, 1.0)
	if has_range[d] == 1:
		v = lerpf(range_from[d], range_to[d], v)
	if mode & FLASH:
		var rest := 1.0 if channel[d] >= Channel.SCALE else 0.0
		v = rest + (v - rest) * signals.react
	v *= ratio[d]
	if mode & ALTERNATE and i % 2 == 1:
		v = -v
	if mode & INDEX:
		v *= float(i + 1)
	if mode & CENTERED:
		v *= float(i) - float(n - 1) * 0.5
	if mode & MIRROR and side < 0.0:
		v = -v
	var s := state_first[d] + i
	if mode & INTEGRATE:
		_integral[s] += v * step
		v = _integral[s]
	var cap := max_rate[d]
	if channel[d] == Channel.ROTATE and signals.soft:
		cap = minf(cap, SOFT_TURN) if cap > 0.0 else SOFT_TURN
	if spring[d] <= 0.0 and cap <= 0.0:
		return v
	if _primed[s] == 0:
		_primed[s] = 1
		_shown[s] = v
		return v
	var target := v
	if spring[d] > 0.0:
		target = _shown[s] + (v - _shown[s]) * (1.0 - exp(-step / spring[d]))
	if cap > 0.0:
		target = move_toward(_shown[s], target, cap * step)
	_shown[s] = target
	return target


func _source(d: int, i: int, n: int, side: float, level: float, ring: int, signals: Signals) -> float:
	var lag := spread[d] * float(i)
	match source[d]:
		Source.CONST:
			return 1.0
		Source.CLOCK:
			return signals.clock + lag
		Source.SONG:
			return signals.song_time
		Source.PULSE:
			return signals.pulse
		Source.BEAT_PHASE:
			return _phase(signals, lag)
		Source.BAR_PHASE:
			return fposmod((signals.beats if signals.has_tempo else signals.clock * 2.0) / 4.0 - lag, 1.0)
		Source.BEAT_SLAM:
			return _slam(d, signals, lag)
		Source.BASS:
			return signals.bass
		Source.MIDS:
			return signals.mids
		Source.TREBLE:
			return signals.treble
		Source.BAND:
			return signals.bands[argument[d]]
		Source.BAND_SPREAD:
			return signals.bands[mini(i * Spectrum.BAND_COUNT / maxi(n, 1), Spectrum.BAND_COUNT - 1)]
		Source.LIGHT:
			return level if argument[d] < 0 else signals.light(argument[d], 0, 0).a
		Source.RING_SPIN:
			var motion := signals.motion
			if motion == null or motion.ring_count() == 0:
				return 0.0
			return motion.ring_angles[ring % motion.ring_count()]
		Source.RING_ZOOM:
			return _spacing(signals.motion)
		Source.LASER:
			var motion := signals.motion
			if motion == null:
				return lag
			var s := _side(d, side)
			var offsets := motion.laser_offsets[s]
			return motion.laser_angle[s] + (offsets[i % offsets.size()] if not offsets.is_empty() else 0.0) + lag
		Source.LASER_RATE:
			var motion := signals.motion
			if motion == null:
				return 0.0
			return absf(motion.laser_rate(_side(d, side))) / LASER_DEGREES
		Source.KICK:
			return signals.kick
		Source.ZOOM_STATE:
			return signals.zoom_state
		Source.SPEED:
			return signals.speed_left if _side(d, side) == 0 else signals.speed_right
	return 0.0


func _side(d: int, side: float) -> int:
	var s := argument[d]
	if s == SIDE_OWN:
		return 0 if side < 0.0 else 1
	return s


## The phase through the beat (0 on it), `lag` beats behind; between songs, a 120 BPM clock.
static func _phase(signals: Signals, lag: float) -> float:
	if signals.has_tempo:
		return signals.beat_phase(lag)
	return fposmod(signals.clock * 2.0 - lag, 1.0)


## 1 waiting at the top just before the beat, 0 landing on it, so a press slams down on the beat
## with no look ahead; a beat that starts a bar lands from `bar_accent` as high. With reduce_flashing
## a smooth glide instead.
func _slam(d: int, signals: Signals, lag: float) -> float:
	var phase := _phase(signals, lag)
	var height := 1.0
	if signals.has_tempo and accent[d] != 1.0 and (floori(signals.beats - lag) + 1) % 4 == 0:
		height = accent[d]
	if signals.soft:
		return (0.5 - 0.5 * cos(TAU * phase)) * height
	if phase < SLAM_SETTLE:
		return -SLAM_BOUNCE * sin(phase / SLAM_SETTLE * PI)
	return smoothstep(SLAM_SETTLE, SLAM_TOP, phase) * height


## How far the rings stand apart against their rest: 0 at rest, about 0.5 spread wide and -0.5 drawn
## close (ChromaMotion's zoom steps against REST_STEP).
static func _spacing(motion: ChromaMotion) -> float:
	if motion == null or motion.ring_count() < 2:
		return 0.0
	var last := motion.ring_count() - 1
	return motion.ring_positions[last] / (float(last) * ChromaMotion.REST_STEP) - 1.0


## Holds every drive at `t` of its range (0 its least value, 1 its most; an endless turn at `t` of a
## full turn), or lets them follow their sources again for -1: tools/env_shot.gd shows a preset's
## machinery at both ends of its travel with it.
func force(t: float) -> void:
	_forced = t


## The values drive `d` can give element `i` of `n` (`side` as `value`): Vector3(least, most, 1 when
## it has no bound, else 0), over its song and its idle drive and every look between, worked out
## from its spec as `_shaped` works out a value. Springs ease towards a value without overshooting
## it, so they add nothing. game/env/presets/sight_line.gd samples a part's motion over it.
func extent(d: int, i: int, n: int, side: float) -> Vector3:
	var own := _extent_of(d, i, n, side)
	var idle := idle_of[d]
	var rest := 1.0 if channel[d] >= Channel.SCALE else 0.0
	var other := _extent_of(idle, i, n, side) if idle >= 0 else Vector3(rest, rest, 0.0)
	return Vector3(minf(own.x, other.x), maxf(own.y, other.y), maxf(own.z, other.z))


func _extent_of(d: int, i: int, n: int, side: float) -> Vector3:
	var span := _source_extent(d)
	var lo := span.x
	var hi := span.y
	var endless := span.z > 0.0
	var g := gain[d]
	if g == 0.0:
		lo = 0.0
		hi = 0.0
		endless = false
	lo = lo * g + offset[d]
	hi = hi * g + offset[d]
	if lo > hi:
		var swap := lo
		lo = hi
		hi = swap
	match shape[d]:
		Shape.SIN, Shape.TRI:
			lo = 0.0
			hi = 1.0
			endless = false
		Shape.ABS:
			if not endless:
				var a := absf(lo)
				var b := absf(hi)
				lo = 0.0 if lo < 0.0 and hi > 0.0 else minf(a, b)
				hi = maxf(a, b)
	var mode := flags[d]
	if mode & CLAMP:
		lo = clampf(lo, 0.0, 1.0) if not endless else 0.0
		hi = clampf(hi, 0.0, 1.0) if not endless else 1.0
		endless = false
	if endless:
		return Vector3(-INF, INF, 1.0)
	if has_range[d] == 1:
		var a := lerpf(range_from[d], range_to[d], lo)
		var b := lerpf(range_from[d], range_to[d], hi)
		lo = minf(a, b)
		hi = maxf(a, b)
	if mode & FLASH:
		var rest := 1.0 if channel[d] >= Channel.SCALE else 0.0
		lo = minf(lo, rest)
		hi = maxf(hi, rest)
	var k := ratio[d]
	if mode & ALTERNATE and i % 2 == 1:
		k = -k
	if mode & INDEX:
		k *= float(i + 1)
	if mode & CENTERED:
		k *= float(i) - float(n - 1) * 0.5
	if mode & MIRROR and side < 0.0:
		k = -k
	lo *= k
	hi *= k
	if lo > hi:
		var swap := lo
		lo = hi
		hi = swap
	if mode & INTEGRATE and (lo < 0.0 or hi > 0.0):
		return Vector3(-INF, INF, 1.0)
	return Vector3(lo, hi, 0.0)


## The values source `d` gives before it is shaped: Vector3(least, most, 1 when it has no bound).
## Laser rates and ring spacing have a practical top in the plain format (speed 8, Kenbu's zoom
## steps) that Chroma's precise values pass, so they count as endless unless the drive clamps them.
func _source_extent(d: int) -> Vector3:
	match source[d]:
		Source.CONST:
			return Vector3(1.0, 1.0, 0.0)
		Source.BEAT_SLAM:
			return Vector3(-SLAM_BOUNCE, maxf(1.0, accent[d]), 0.0)
		Source.KICK:
			return Vector3(-4.0, 4.0, 0.0)
		Source.LIGHT:
			return Vector3(0.0, 2.0, 0.0)
		Source.PULSE, Source.BASS, Source.MIDS, Source.TREBLE, Source.BAND, Source.BAND_SPREAD, \
				Source.ZOOM_STATE, Source.BEAT_PHASE, Source.BAR_PHASE:
			return Vector3(0.0, 1.0, 0.0)
	return Vector3(-INF, INF, 1.0)
