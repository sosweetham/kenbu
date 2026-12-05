## A BeatMods platform (CustomPlatforms' .plat) standing in Kenbu's world, built and run the way
## CustomPlatforms shows it (affederaffe/CustomPlatforms @ cd253638, GPL-3.0: behaviour read, no
## code copied; the classes are named where each part follows one). docs/ARCHITECTURE.md,
## "Platforms".
##
## The prefab stands at Kenbu's origin, its y = 0 the player's feet on the stand's top, turned to face
## the way Kenbu's player does (content/space.gd TURN). What it holds:
## - The descriptor (CustomPlatform): name, author and the hide flags (`hides`), which game/world.gd
##   turns into the parts of Kenbu's world it hides (EnvironmentHider.HideObjectsForPlatform).
## - Materials named `_dark_replace`, `_glow_replace` and `_transparent_glow_replace`, which the mod
##   swaps for the game's dark surface and its opaque and additive light materials
##   (MaterialSwapper): Kenbu's own dark surface and its light shaders (game/chroma/geo_light*).
## - TubeLight: a light with an ID. With a mesh, the mesh is drawn as an opaque light in the light's
##   colour; without one, a glowing bar `width` across and `length` long along its Y axis, `center`
##   of the way up from its foot. ID 0 shows its own `color` always; ID n is event type n - 1, shown
##   in the colour game/world.gd shows for that type's light group (its idle look in the menus, the
##   song's lights in play); IDs no Kenbu group plays keep their own `color`.
## - TrackRings: `ringCount` copies of the ring prefab down the holder's Z axis, turned by the ring
##   rotation event (8) and spread by the ring zoom event (9) as the game's TrackLaneRings effects do.
## - Spectrogram: 64 columns of the column prefab each way along `separator`, each as tall as its band
##   of the music (game/env/spectrum.gd `bands`) between `minHeight` and `maxHeight`.
## - RotationEventEffect: the object turns about `rotationVector` at the speed of its event type
##   (LightRotationEventEffect: value x 20 degrees a second, from a random start, 0 back to rest).
## - SongEventHandler and EventManager: persistent UnityEvent calls run through
##   content/avatars/events.gd (SetActive, Renderer.enabled, Renderer.material), on the song's light
##   and boost events and the play's cuts, combo and level events.
## - CameraVisibility (headset or third person only) and ColorMaterial (`_Color` in a note or wall
##   colour).
## Everything else (Animator, ParticleSystem, Light, Camera, AudioSource, TrackMirror's reflection,
## PairRotationEventEffect, text, terrain) is counted in `unsupported` and drawn as its renderers
## stand, or not at all.
extends Node3D

const Model = preload("res://content/model.gd")
const Events = preload("res://content/avatars/events.gd")
const Space = preload("res://content/space.gd")
const NoteSet = preload("res://content/notes/note_set.gd")
const Layers = preload("res://game/layers.gd")
const Lights = preload("res://game/env/lights.gd")
const Beatmap = preload("res://maps/beatmap.gd")
const LIGHT_SHADER: Shader = preload("res://game/chroma/geo_light.gdshader")
const GLOW_SHADER: Shader = preload("res://game/chroma/geo_light_add.gdshader")

## The descriptor's class, with and without the namespace (early platforms carry none).
const DESCRIPTOR: String = "CustomPlatform"
const HIDE_FLAGS: PackedStringArray = [
	"hideDefaultPlatform", "hideHighway", "hideEQVisualizer", "hideSmallRings", "hideBigRings",
	"hideTowers", "hideBackColumns", "hideBackLasers", "hideDoubleColorLasers", "hideDoubleLasers",
	"hideRotatingLasers", "hideTrackLights",
]
## Component classes Kenbu leaves out, as the sidecar names them.
const LEFT_OUT: PackedStringArray = [
	"Animator", "Animation", "ParticleSystem", "Light", "Camera", "AudioSource", "TrailRenderer",
	"LineRenderer", "Terrain", "TMPro.TextMeshPro", "TextMesh", "ReflectionProbe",
	"CustomFloorPlugin.TrackMirror", "CustomFloorPlugin.PairRotationEventEffect",
	"CustomFloorPlugin.SpectrogramMaterial", "CustomFloorPlugin.SpectrogramAnimationState",
	"CustomFloorPlugin.TextEventFilter", "CustomFloorPlugin.PrefabLightmapData",
]
## A mesh TubeLight's InstancedMaterialLightWithId intensity (TubeLight.PlatformEnabled).
const MESH_LIGHT_GAIN: float = 1.25
## LightRotationEventEffect: degrees a second per unit of an event's value.
const ROTATION_DEGREES: float = 20.0
## The game's rings move in fixed ticks (Unity's default fixed timestep), a rotation event turning
## the first ring RING_TURN degrees either way and reaching one ring further each tick (CustomPlatforms
## computes the spread from `rotationPropagationSpeed / ringCount` in whole numbers, which comes to
## one ring a tick for any platform).
const TICK: float = 0.02
const RING_TURN: float = 90.0
const RINGS_PER_TICK: int = 1
const TYPE_BOOST: int = 5
const COLUMNS: int = 64
const DARK := Color(0.02, 0.022, 0.03)

## How a TubeLight is drawn: its own mesh as an opaque light, or a glowing bar Kenbu makes.
enum LightKind { MESH, BAR }

var model: Model = null
var title: String = ""
var author: String = ""
## The CustomPlatform hide flags that are set, by field name (HIDE_FLAGS).
var hides: PackedStringArray = PackedStringArray()
## Left-out component class -> how many the platform holds.
var unsupported: Dictionary = {}
var events: Events = Events.new()

## Per light: what draws it, its event type (-1 its own colour always), its own colour and gain.
var light_nodes: Array[GeometryInstance3D] = []
var light_types: PackedInt32Array = PackedInt32Array()
var light_kinds: PackedInt32Array = PackedInt32Array()
var _light_colors: PackedColorArray = PackedColorArray()
var _light_gains: PackedFloat32Array = PackedFloat32Array()
var _light_shown: PackedColorArray = PackedColorArray()

var _light_material: ShaderMaterial = null
var _glow_material: ShaderMaterial = null
var _dark_material: StandardMaterial3D = null

## SongEventHandlers: [event type, value, any value, calls].
var _handlers: Array = []
## RotationEventEffects: one Rotator each.
var _rotators: Array[Rotator] = []
var _rings: Array[Rings] = []
## Spectrograms: [columns (Array[Node3D]), width, depth, min height, max height].
var _spectrograms: Array = []
## ColorMaterial: [renderer instance, surface, material, uniform, colour type].
var _colored: Array = []

## The song's basic events and boosts, played by `advance`.
var _events: Array = []
var _boosts: Array[Vector2] = []
var _cursor: int = 0
var _boost_cursor: int = 0
var _last_time: float = -INF
var _playing: bool = false
## The sidecar's GameObject and Renderer flags, which a song's events change and `begin_song` and
## `end_song` put back.
var _start_active: PackedByteArray = PackedByteArray()
var _fallback_bands: PackedFloat32Array = PackedFloat32Array()


## One RotationEventEffect.
class Rotator:
	extends RefCounted
	var node: Node3D
	var rest: Basis
	var axis: Vector3
	var type: int
	var from_angle: float = 0.0
	var rate: float = 0.0
	var since: float = 0.0

	func pose(t: float) -> void:
		var angle := from_angle + rate * (t - since)
		node.basis = rest * Basis(axis, deg_to_rad(angle)) if angle != 0.0 else rest


## One TrackRings: its copies of the ring prefab and their motion in fixed ticks (the game's
## TrackLaneRingsRotationEffect and TrackLaneRingsPositionStepEffectSpawner, each ring a
## TrackLaneRing).
class Rings:
	extends RefCounted
	var rings: Array[Node3D] = []
	var bases: Array[Basis] = []
	var rotation_type: int = 8
	var step_type: int = 9
	var use_rotation: bool = false
	var use_step: bool = false
	var rotation_step: float = 5.0
	var flexy: float = 1.0
	var min_step: float = 1.0
	var max_step: float = 2.0
	var move_speed: float = 1.0
	var rest_step: float = 2.0
	var startup_angle: float = 0.0
	var startup_step: float = 10.0
	var rot := PackedFloat32Array()
	var rot_prev := PackedFloat32Array()
	var rot_dest := PackedFloat32Array()
	var rot_speed := PackedFloat32Array()
	var pos := PackedFloat32Array()
	var pos_prev := PackedFloat32Array()
	var pos_dest := PackedFloat32Array()
	var prev_was_min: bool = false
	var ticks: int = 0
	## Rotation effects travelling down the rings: progress, angle, step, speed per effect.
	var fx: Array[PackedFloat32Array] = []

	func rest() -> void:
		var n := rings.size()
		for a: PackedFloat32Array in [rot, rot_prev, rot_dest, rot_speed, pos, pos_prev, pos_dest]:
			a.resize(n)
		for i in n:
			rot[i] = startup_angle + float(i) * startup_step
			rot_prev[i] = rot[i]
			rot_dest[i] = rot[i]
			rot_speed[i] = flexy
			pos[i] = float(i) * rest_step
			pos_prev[i] = pos[i]
			pos_dest[i] = pos[i]
		prev_was_min = false
		ticks = 0
		fx.clear()
		pose(1.0)

	func rotate(random_turn: float, random_step: float) -> void:
		if rot_dest.is_empty():
			return
		var turn := RING_TURN if random_turn < 0.5 else -RING_TURN
		fx.append(PackedFloat32Array([0.0, rot_dest[0] + turn, random_step * rotation_step, flexy]))

	func step() -> void:
		var spread := max_step if prev_was_min else min_step
		prev_was_min = not prev_was_min
		for i in pos_dest.size():
			pos_dest[i] = float(i) * spread

	func tick() -> void:
		var n := rings.size()
		var k := fx.size() - 1
		while k >= 0:
			var effect := fx[k]
			var ring := int(effect[0])
			effect[0] += float(RINGS_PER_TICK)
			while float(ring) < effect[0] and ring < n:
				rot_dest[ring] = effect[1] + float(ring) * effect[2]
				rot_speed[ring] = effect[3]
				ring += 1
			fx[k] = effect
			if effect[0] >= float(n):
				fx.remove_at(k)
			k -= 1
		for i in n:
			rot_prev[i] = rot[i]
			rot[i] = lerpf(rot[i], rot_dest[i], clampf(TICK * rot_speed[i], 0.0, 1.0))
			pos_prev[i] = pos[i]
			pos[i] = lerpf(pos[i], pos_dest[i], clampf(TICK * move_speed, 0.0, 1.0))

	## TrackLaneRing.LateUpdateRing: Z position and Z rotation between the last two ticks; a ring's
	## own rotation is replaced.
	func pose(blend: float) -> void:
		for i in rings.size():
			var angle := lerpf(rot_prev[i], rot[i], blend)
			var z := lerpf(pos_prev[i], pos[i], blend)
			rings[i].transform = Transform3D(
				Basis(Vector3.BACK, deg_to_rad(Space.local_angle(Vector3.AXIS_Z, angle))) * bases[i],
				Vector3(0.0, 0.0, z))


## Builds the platform of a loaded and finished model (content/loader.gd), or null when it holds no
## CustomPlatform descriptor.
static func build(model_: Model) -> Node3D:
	var descriptor := -1
	for i in model_.sidecar.get("components", []).size():
		var cls := String(model_.component(i).get("class", ""))
		if cls == DESCRIPTOR or cls.ends_with("." + DESCRIPTOR):
			descriptor = i
			break
	if descriptor < 0 or model_.root == null:
		return null
	var platform: Node3D = (load("res://content/platforms/platform.gd") as GDScript).new()
	platform.call(&"_setup", model_, descriptor)
	return platform


func _setup(model_: Model, descriptor: int) -> void:
	model = model_
	name = "Platform"
	var fields: Dictionary = _fields(descriptor)
	title = _text(fields.get("platName"), _text(model.sidecar.get("descriptor", {}).get("name"), "Platform"))
	author = _text(fields.get("platAuthor"), "")
	for flag in HIDE_FLAGS:
		if int(fields.get(flag, 0)) != 0:
			hides.append(flag)
	_light_material = ShaderMaterial.new()
	_light_material.shader = LIGHT_SHADER
	_glow_material = ShaderMaterial.new()
	_glow_material.shader = GLOW_SHADER
	_dark_material = StandardMaterial3D.new()
	_dark_material.albedo_color = DARK
	_dark_material.roughness = 0.9
	var holder := Node3D.new()
	holder.name = "Turned"
	holder.basis = Space.TURN
	add_child(holder)
	if model.scene.get_parent() != null:
		model.scene.get_parent().remove_child(model.scene)
	holder.add_child(model.scene)
	Layers.apply(model.scene, Layers.PLATFORM)
	model.apply_layers(Layers.PLATFORM)
	_swap_materials()
	_camera_visibility()
	_count_left_out()
	events.label = "Platform"
	events.setup(model)
	# Copies of prefabs carry the lights inside them, so the lights are found after the copies are
	# made, by each light's place under its prefab.
	var copies: Array = _build_rings() + _build_spectrograms()
	_build_lights(copies)
	_build_handlers()
	_build_rotators()
	_build_colored()
	_start_active.resize(model.node_count())
	for i in model.node_count():
		_start_active[i] = 1 if bool(model.node_info(i).get("active", true)) else 0
	_fallback_bands.resize(COLUMNS)
	for i in COLUMNS:
		# Spectrogram.cs's FallbackSamples, shown while no music plays.
		_fallback_bands[i] = (sin(0.4 * float(i) - 0.5 * PI) + 1.0) * 0.5
	for r in _rings:
		r.rest()


## Starts a song: `events` its basic light events in time order (Beatmap.LightEvent; Kenbu's own show
## for a map without), `boosts` as Beatmap.boosts, `colors` the play's [left, right, wall] colours.
func begin_song(song_events: Array, boosts: Array[Vector2], colors: PackedColorArray) -> void:
	_restore()
	_events = song_events
	_boosts = boosts
	_cursor = 0
	_boost_cursor = 0
	_last_time = -INF
	_playing = true
	set_colors(colors)
	events.raise("OnLevelStart")


## Back to the menus: every effect at rest, every GameObject as the platform holds it.
func end_song() -> void:
	_playing = false
	_events = []
	_boosts = []
	_restore()
	events.watch(null)


## The play's [left, right, wall] colours on every ColorMaterial.
func set_colors(colors: PackedColorArray) -> void:
	if colors.size() < 3:
		return
	for entry: Array in _colored:
		# MaterialColorType: SaberColorA, SaberColorB, ColorTypeA, ColorTypeB, ObstacleColor. Kenbu's
		# blades take the notes' colours.
		var type: int = entry[4]
		var color := colors[2]
		if type == 0 or type == 2:
			color = colors[0]
		elif type == 1 or type == 3:
			color = colors[1]
		(entry[2] as ShaderMaterial).set_shader_parameter(entry[3], color)


## A frame. `t` is the song time (ignored outside a song); `shown` game/world.gd's colour per light
## group; `bands` the music's narrow bands (game/env/spectrum.gd), empty for none.
func advance(t: float, shown: PackedColorArray, bands: PackedFloat32Array) -> void:
	if _playing:
		_play_events(t)
		for rotator in _rotators:
			rotator.pose(t)
		_move_rings(t)
		events.update()
	_color_lights(shown)
	_size_columns(bands if bands.size() >= COLUMNS else _fallback_bands)


## Whether it has spectrograms, which draw the music's narrow bands.
func wants_bands() -> bool:
	return not _spectrograms.is_empty()


func _restore() -> void:
	for i in _start_active.size():
		model.set_active(i, _start_active[i] == 1)
	model.set_active(int(model.sidecar.get("root", 0)), true)
	var records: Array = model.sidecar.get("renderers", [])
	for r in mini(records.size(), model.renderers.size()):
		model.set_renderer_enabled(r, bool((records[r] as Dictionary).get("enabled", true)))
	for rotator in _rotators:
		rotator.from_angle = 0.0
		rotator.rate = 0.0
		rotator.node.basis = rotator.rest
	for r in _rings:
		r.rest()


# --- Song events -----------------------------------------------------------------------------------

## Runs everything the song's events did since the last frame, in time order: the handlers, the
## EventManager's light events, the rotations and the rings.
func _play_events(t: float) -> void:
	if t < _last_time:
		_restore()
		_cursor = 0
		_boost_cursor = 0
	_last_time = t
	while true:
		var light_time: float = (_events[_cursor] as Beatmap.LightEvent).time if _cursor < _events.size() else INF
		var boost_time := _boosts[_boost_cursor].x if _boost_cursor < _boosts.size() else INF
		if minf(light_time, boost_time) > t:
			break
		if boost_time < light_time:
			_boost(_boosts[_boost_cursor].y > 0.5)
			_boost_cursor += 1
		else:
			_event(_events[_cursor] as Beatmap.LightEvent, _cursor)
			_cursor += 1


func _event(event: Beatmap.LightEvent, index: int) -> void:
	for handler: Array in _handlers:
		# SongEventHandler.OnSongEvent: `anyValue` passes every basic event, whatever its type.
		if bool(handler[2]) or (int(handler[0]) == event.type and int(handler[1]) == event.value):
			events.run(handler[3])
	if event.type < TYPE_BOOST:
		if event.value > 0 and event.value < 4:
			events.raise("OnBlueLightOn")
		elif event.value > 4 and event.value < 8:
			events.raise("OnRedLightOn")
	for rotator in _rotators:
		if rotator.type == event.type and event.value >= 0:
			_turn(rotator, event, index)
	for r in _rings:
		if r.use_rotation and event.type == r.rotation_type:
			r.rotate(_random(index, 0), _random(index, 1))
		if r.use_step and event.type == r.step_type:
			r.step()


func _boost(on: bool) -> void:
	for handler: Array in _handlers:
		if int(handler[0]) == TYPE_BOOST and (bool(handler[2]) or on == (int(handler[1]) > 0)):
			events.run(handler[3])


## LightRotationEventEffect: 0 stops the object at rest; a speed restarts it from a random turn of up
## to 180 degrees, either way round.
func _turn(rotator: Rotator, event: Beatmap.LightEvent, index: int) -> void:
	rotator.since = event.time
	if event.value == 0:
		rotator.from_angle = 0.0
		rotator.rate = 0.0
		return
	rotator.from_angle = _random(index, 2) * 180.0
	rotator.rate = float(event.value) * ROTATION_DEGREES * (1.0 if _random(index, 3) > 0.5 else -1.0)


func _move_rings(t: float) -> void:
	for r in _rings:
		while float(r.ticks + 1) * TICK <= t:
			r.tick()
			r.ticks += 1
		r.pose(clampf((t - float(r.ticks) * TICK) / TICK, 0.0, 1.0))


## A number in [0, 1) fixed by an event's place in the song and what it is drawn for, so a song looks
## the same every time it plays (the game draws Random.value).
static func _random(index: int, draw: int) -> float:
	var x := (index * 73856093) ^ (draw * 19349663) ^ 0x5bd1e995
	x = (x ^ (x >> 15)) * 0x2c1b3c6d
	x = (x ^ (x >> 12)) * 0x297a2d39
	x = x ^ (x >> 15)
	return float(x & 0xFFFFFF) / float(0x1000000)


# --- Lights ----------------------------------------------------------------------------------------

func _color_lights(shown: PackedColorArray) -> void:
	for i in light_nodes.size():
		var own := _light_colors[i]
		var type := light_types[i]
		var group := Lights.GROUP_OF_TYPE[type] if type >= 0 and type < Lights.GROUP_OF_TYPE.size() else -1
		var color := shown[group] if group >= 0 and group < shown.size() else own
		color.a *= _light_gains[i]
		if color != _light_shown[i]:
			_light_shown[i] = color
			light_nodes[i].set_instance_shader_parameter(&"light", color)


## Every enabled TubeLight on the platform itself, then those inside each copy of a prefab
## (`copies`: [prefab glTF node, the copy's Node3D]).
func _build_lights(copies: Array) -> void:
	var extra: PackedInt32Array = PackedInt32Array()
	for r: Variant in model.sidecar.get("extra_roots", []):
		extra.append(int(r))
	for c in model.components_named("TubeLight"):
		var component := model.component(c)
		if not bool(component.get("enabled", true)):
			continue
		var node := int(component.get("node", -1))
		var fields := _fields(c)
		var drawn := _mesh_instance(node)
		var own := model.node(node)
		if own == null:
			continue
		if _prefab_of(node, extra) < 0:
			_add_light(own, drawn, fields)
		for copy: Array in copies:
			var prefab := model.node(int(copy[0]))
			if prefab == null or not _under(node, int(copy[0])):
				continue
			var twin := (copy[1] as Node3D).get_node_or_null(prefab.get_path_to(own)) as Node3D
			var twin_drawn: MeshInstance3D = null
			if drawn != null:
				twin_drawn = (copy[1] as Node3D).get_node_or_null(prefab.get_path_to(drawn)) as MeshInstance3D
			if twin != null:
				_add_light(twin, twin_drawn, fields)


func _add_light(node: Node3D, drawn: MeshInstance3D, fields: Dictionary) -> void:
	var id := int(fields.get("lightsID", 0))
	var color := Space.color(fields.get("color"))
	var target: GeometryInstance3D = null
	if drawn != null and drawn.mesh != null:
		for k in drawn.mesh.get_surface_count():
			drawn.set_surface_override_material(k, _light_material)
		target = drawn
		light_kinds.append(LightKind.MESH)
		_light_gains.append(MESH_LIGHT_GAIN)
	else:
		var width := Space.number(fields.get("width"), 0.5)
		var length := Space.number(fields.get("length"), 1.0)
		var center := Space.number(fields.get("center"), 0.5)
		var box := BoxMesh.new()
		box.size = Vector3(width, length, width)
		var bar := MeshInstance3D.new()
		bar.name = "TubeLight"
		bar.mesh = box
		bar.material_override = _glow_material
		bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bar.layers = Layers.PLATFORM
		bar.position = Vector3(0.0, (0.5 - center) * length, 0.0)
		node.add_child(bar)
		target = bar
		light_kinds.append(LightKind.BAR)
		_light_gains.append(Space.number(fields.get("colorAlphaMultiplier"), 1.0))
	light_nodes.append(target)
	light_types.append(id - 1 if id > 0 else -1)
	_light_colors.append(color)
	_light_shown.append(Color(-1.0, -1.0, -1.0, -1.0))


# --- Rings and spectrograms ------------------------------------------------------------------------

## Each TrackRings' ring copies, as [prefab node, copy] pairs for the lights inside them.
func _build_rings() -> Array:
	var copies: Array = []
	for c in model.components_named("TrackRings"):
		var fields := _fields(c)
		var holder := model.node(int(model.component(c).get("node", -1)))
		var prefab_index := _ref_node(fields.get("trackLaneRingPrefab"))
		var prefab := model.node(prefab_index)
		if holder == null or prefab == null or not bool(model.component(c).get("enabled", true)):
			continue
		var rings := Rings.new()
		rings.use_rotation = int(fields.get("useRotationEffect", 0)) != 0
		rings.use_step = int(fields.get("useStepEffect", 0)) != 0
		rings.rotation_type = int(fields.get("rotationSongEventType", 8))
		rings.step_type = int(fields.get("stepSongEventType", 9))
		rings.rotation_step = Space.number(fields.get("rotationStep"), 5.0)
		rings.flexy = Space.number(fields.get("rotationFlexySpeed"), 1.0)
		rings.min_step = Space.number(fields.get("minPositionStep"), 1.0)
		rings.max_step = Space.number(fields.get("maxPositionStep"), 2.0)
		rings.move_speed = Space.number(fields.get("moveSpeed"), 1.0)
		rings.rest_step = Space.number(fields.get("ringPositionStep"), 2.0)
		rings.startup_angle = Space.number(fields.get("startupRotationAngle"), 0.0)
		rings.startup_step = Space.number(fields.get("startupRotationStep"), 10.0)
		for i in maxi(int(fields.get("ringCount", 10)), 0):
			var copy := _copy(prefab, holder, "Ring%d" % i)
			rings.rings.append(copy)
			rings.bases.append(copy.basis)
			copies.append([prefab_index, copy])
		_rings.append(rings)
	return copies


## Each Spectrogram's 128 column copies (Spectrogram.CreateColumns: column i at `separator` x i and
## its twin at -`separator` x (i + 1)), as [prefab node, copy] pairs.
func _build_spectrograms() -> Array:
	var copies: Array = []
	for c in model.components_named("Spectrogram"):
		var fields := _fields(c)
		var holder := model.node(int(model.component(c).get("node", -1)))
		var prefab_index := _ref_node(fields.get("columnPrefab"))
		var prefab := model.node(prefab_index)
		if holder == null or prefab == null or not bool(model.component(c).get("enabled", true)):
			continue
		var separator := Space.local_point(fields.get("separator"))
		var columns: Array[Node3D] = []
		columns.resize(COLUMNS * 2)
		for i in COLUMNS:
			for side in 2:
				var copy := _copy(prefab, holder, "Column%d%s" % [i, "b" if side == 1 else ""])
				copy.position = separator * float(i) if side == 0 else -separator * float(i + 1)
				columns[i + side * COLUMNS] = copy
				copies.append([prefab_index, copy])
		_spectrograms.append([columns, Space.number(fields.get("columnWidth"), 1.0),
			Space.number(fields.get("columnDepth"), 1.0), Space.number(fields.get("minHeight"), 1.0),
			Space.number(fields.get("maxHeight"), 10.0)])
	return copies


func _size_columns(bands: PackedFloat32Array) -> void:
	for s: Array in _spectrograms:
		var columns: Array[Node3D] = s[0]
		for i in COLUMNS:
			var scale_ := Vector3(s[1], lerpf(s[3], s[4], clampf(bands[i], 0.0, 1.0)), s[2])
			columns[i].scale = scale_
			columns[i + COLUMNS].scale = scale_


## A shown copy of a prefab hung under `holder`, as Object.Instantiate(prefab, holder) makes it.
func _copy(prefab: Node3D, holder: Node3D, copy_name: String) -> Node3D:
	var copy := prefab.duplicate() as Node3D
	copy.name = copy_name
	copy.visible = true
	holder.add_child(copy)
	return copy


# --- Behaviours ------------------------------------------------------------------------------------

func _build_handlers() -> void:
	for c in model.components_named("SongEventHandler"):
		var component := model.component(c)
		if not bool(component.get("enabled", true)):
			continue
		var fields := _fields(c)
		var calls := events.compile(fields.get("OnTrigger"), "SongEventHandler.OnTrigger")
		if not calls.is_empty():
			_handlers.append([int(fields.get("eventType", 0)), int(fields.get("value", 0)),
				int(fields.get("anyValue", 0)) != 0, calls])


func _build_rotators() -> void:
	for c in model.components_named("RotationEventEffect"):
		var component := model.component(c)
		var node := model.node(int(component.get("node", -1)))
		var axis := Space.local_axis(_fields(c).get("rotationVector"))
		if node == null or axis.length_squared() < 0.000001 or not bool(component.get("enabled", true)):
			continue
		var rotator := Rotator.new()
		rotator.node = node
		rotator.rest = node.basis
		rotator.axis = axis.normalized()
		rotator.type = int(_fields(c).get("eventType", 12))
		_rotators.append(rotator)


## ColorMaterial: its renderer's first material, made the platform's own, takes a play colour in its
## `_Color` (the property platforms name; any other is left as it is).
func _build_colored() -> void:
	var records: Array = model.sidecar.get("renderers", [])
	var entries: Array = model.sidecar.get("materials", [])
	for c in model.components_named("ColorMaterial"):
		var fields := _fields(c)
		if _text(fields.get("propertyName"), "_Color") != "_Color":
			continue
		var node := int(model.component(c).get("node", -1))
		for r in records.size():
			var record: Dictionary = records[r]
			var slots: Array = record.get("materials", [])
			var instance: MeshInstance3D = model.renderers[r].instance if r < model.renderers.size() else null
			if int(record.get("node", -1)) != node or instance == null or slots.is_empty() or slots[0] == null:
				continue
			var index := int(slots[0])
			var built: Dictionary = model.materials[index]
			var uniform := NoteSet.color_uniform(entries[index], built)
			if uniform.is_empty() or not built.get("material") is ShaderMaterial:
				continue
			var own := (built.get("material") as ShaderMaterial).duplicate() as ShaderMaterial
			instance.set_surface_override_material(0, own)
			_colored.append([instance, 0, own, uniform, int(fields.get("materialColorType", 0))])


## CameraVisibility: headset only (1) or third person only (2), on the object or all under it.
func _camera_visibility() -> void:
	var records: Array = model.sidecar.get("renderers", [])
	for c in model.components_named("CameraVisibility"):
		var fields := _fields(c)
		var mode := int(fields.get("visibilityMode", 0))
		if mode == 0:
			continue
		var layer := Layers.HEADSET_ONLY if mode == 1 else Layers.THIRD_PERSON_ONLY
		var node := int(model.component(c).get("node", -1))
		var below := int(fields.get("affectChildren", 0)) != 0
		for r in mini(records.size(), model.renderers.size()):
			var instance: MeshInstance3D = model.renderers[r].instance
			var owner_node := int((records[r] as Dictionary).get("node", -1))
			if instance != null and (owner_node == node or (below and _under(owner_node, node))):
				instance.layers = layer


## MaterialSwapper.ReplaceForRenderer, with Kenbu's materials for the game's.
func _swap_materials() -> void:
	var records: Array = model.sidecar.get("renderers", [])
	var entries: Array = model.sidecar.get("materials", [])
	for r in mini(records.size(), model.renderers.size()):
		var instance: MeshInstance3D = model.renderers[r].instance
		if instance == null:
			continue
		var slots: Array = (records[r] as Dictionary).get("materials", [])
		for k in slots.size():
			if slots[k] == null or k >= instance.get_surface_override_material_count():
				continue
			var entry: Dictionary = entries[int(slots[k])]
			match String(entry.get("name", "")).to_lower():
				"_dark_replace":
					instance.set_surface_override_material(k, _dark_material)
				"_glow_replace":
					instance.set_surface_override_material(k, _light_material)
					instance.set_instance_shader_parameter(&"light", _saved_color(entry))
				"_transparent_glow_replace":
					instance.set_surface_override_material(k, _glow_material)
					instance.set_instance_shader_parameter(&"light", _saved_color(entry))


func _count_left_out() -> void:
	for c in model.sidecar.get("components", []).size():
		var cls := String(model.component(c).get("class", ""))
		if LEFT_OUT.has(cls):
			unsupported[cls] = int(unsupported.get(cls, 0)) + 1


# --- Sidecar helpers -------------------------------------------------------------------------------

func _fields(component: int) -> Dictionary:
	var fields: Variant = model.component(component).get("fields")
	return fields if fields is Dictionary else {}


## The MeshInstance3D drawing the renderer on glTF node `node`, or null (no renderer, or an empty mesh).
func _mesh_instance(node: int) -> MeshInstance3D:
	var records: Array = model.sidecar.get("renderers", [])
	for r in mini(records.size(), model.renderers.size()):
		if int((records[r] as Dictionary).get("node", -1)) == node:
			var instance: MeshInstance3D = model.renderers[r].instance
			if instance != null and model.renderers[r].mesh != null:
				return instance
	return null


## Whether glTF node `node` is `ancestor` or lies under it.
func _under(node: int, ancestor: int) -> bool:
	var walk := node
	while walk >= 0:
		if walk == ancestor:
			return true
		var parent: Variant = model.node_info(walk).get("parent")
		walk = int(parent) if parent != null else -1
	return false


## The extra root (a prefab kept as an asset) `node` lies under, or -1.
func _prefab_of(node: int, extra: PackedInt32Array) -> int:
	for root in extra:
		if _under(node, root):
			return root
	return -1


static func _ref_node(ref: Variant) -> int:
	return int((ref as Dictionary).get("node", -1)) if ref is Dictionary and (ref as Dictionary).get("node") != null else -1


static func _saved_color(entry: Dictionary) -> Color:
	var colors: Dictionary = entry.get("colors", {}) if entry.get("colors") is Dictionary else {}
	return Space.color(colors["_Color"]) if colors.has("_Color") else Color.WHITE


static func _text(value: Variant, fallback: String) -> String:
	return String(value).strip_edges() if value is String and not String(value).strip_edges().is_empty() else fallback
