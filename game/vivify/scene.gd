## What a Vivify map builds from its own asset bundle, for one song (github.com/Aeroluna/Vivify, MIT;
## the files named are its classes): the prefabs InstantiatePrefab places and DestroyObject removes,
## each on Heck's tracks as TransformController moves it; the material and global properties
## SetMaterialProperty and SetGlobalProperty set and animate; and the note prefabs AssignObjectPrefab
## puts in place of Kenbu's notes (`take_note`, for game/spawner.gd). The bundle was read on the map
## loader's worker (game/vivify/bundle.gd); here it is finished on the main thread and every prefab
## instance is made before the music starts, hidden until its time, so play makes nothing. `begin`
## and `build_some` make it a few milliseconds a frame (game/game.gd `start_over_frames`), since a
## long frame freezes the headset.
## Everything is a function of song time: seeking back replays from the start.
##
## Space: a prefab's glTF frame turns into Kenbu's by content/space.gd TURN, so an instance is a pivot
## at the map's place (Godot space) holding the prefab turned by TURN.
extends Node3D

const Beatmap = preload("res://maps/beatmap.gd")
const Vivify = preload("res://maps/vivify.gd")
const Points = preload("res://maps/points.gd")
const Easing = preload("res://maps/easing.gd")
const Tracks = preload("res://game/heck/tracks.gd")
const Layers = preload("res://game/layers.gd")
const ContentLoader = preload("res://content/loader.gd")
const Model = preload("res://content/model.gd")
const Space = preload("res://content/space.gd")
const Translated = preload("res://content/translated/translated.gd")
const Post = preload("res://game/vivify/post.gd")
const Animator = preload("res://game/vivify/animator.gd")
const SaberTrail = preload("res://content/sabers/trail.gd")
const Particles = preload("res://game/vivify/particles.gd")
const Text = preload("res://game/vivify/text.gd")
const Grass = preload("res://game/vivify/grass.gd")
const Materials = preload("res://content/materials.gd")
const Shadow = preload("res://game/vivify/shadow.gd")

const TRANSFORMS: PackedInt32Array = [Beatmap.Property.POSITION, Beatmap.Property.LOCAL_POSITION,
	Beatmap.Property.ROTATION, Beatmap.Property.LOCAL_ROTATION, Beatmap.Property.SCALE]
## The stages of the build (`build_some`), in order.
enum Stage { PREPARE, GRASS, INSTANCES, CHANNELS, NOTES, DONE }

## Copies of each look made ahead per colour; more are made only if more fly at once.
const NOTES_AHEAD: int = 12
## Seconds before its time an object may take its look (game/spawner.gd picks it at its spawn, and
## again as prefabs are assigned while it flies): every look assigned this long before is made ahead.
const LOOK_LEAD: float = 12.0
## Every scene playing is in it (spectator/scenery.gd keeps the desktop camera out of its walls).
const GROUP: StringName = &"kenbu_vivify_scene"
## The note colour property Vivify sets on a note prefab's materials (NoteColorizer, heckdocs
## "AssignObjectPrefab").
const NOTE_COLOR: StringName = &"_Color"
## A look's copy keeps its own material passes under this meta (`set_look_cutout`).
const PASSES: StringName = &"kenbu_vivify_passes"
## The asset a copy was made from.
const ASSET: StringName = &"kenbu_vivify_asset"
## A look's copy keeps the players of its prefabs' Animators under this meta.
const LOOK_PLAYERS: StringName = &"kenbu_vivify_players"
## A directional Light of the bundle keeps its _LightColor0 under this meta on its node.
const SUN: StringName = &"kenbu_vivify_sun"
## A directional Light's m_Shadows, Vector2(type, strength), under this meta beside SUN.
const SUN_SHADOWS: StringName = &"kenbu_vivify_sun_shadows"
## The mesh made for a TextMeshPro's text is marked with this meta.
const TEXT: StringName = &"kenbu_vivify_text"
const GRASS: StringName = &"kenbu_vivify_grass"
## A ParticleSystem's node keeps [system component, renderer component] under this meta.
const PARTICLES: StringName = &"kenbu_vivify_particles"
## Components of a bundle Kenbu does not play, by what they show.
const UNDRAWN: Dictionary = {"VideoPlayer": "video (VideoPlayer)", "TMPro.TextMeshProUGUI": "text (TextMeshPro UI)", "TextMesh": "text (TextMesh)", "LineRenderer": "LineRenderer",
	"TrailRenderer": "TrailRenderer"}
## Unity's LightType.
const SPOT: int = 0
const DIRECTIONAL: int = 1
const POINT: int = 2
## Unity's LightRenderMode: Auto lights are drawn per pixel up to the pixel light count, Important
## ones always, ForceVertex ones never.
const IMPORTANT: int = 1
const FORCE_VERTEX: int = 2
## A point or spot Light of the bundle is played as a Godot light under its node that lights nothing
## (light_cull_mask 0), marked with this meta, for the Animators to drive; `_play_lamps` draws it.
const LAMP: StringName = &"kenbu_vivify_lamp"
## A lamp's LightRenderMode, under this meta beside LAMP.
const LAMP_MODE: StringName = &"kenbu_vivify_lamp_mode"
## Beat Saber's QualitySettings.pixelLightCount until SetRenderingSettings changes it: none, so its
## Auto lights are vertex lights. Turret Orchestra's reference footage shows it: the hall's light
## strips, whose ForwardAdd pass adds their texture once per pixel light, show the texture alone
## though four Auto point lights reach them.
const BEAT_SABER_PIXEL_LIGHTS: int = 0
## The most point or spot lights given light passes, however many the map asks for per pixel.
const MOST_PIXEL_LIGHTS: int = 8
## Unity's vertex lights in the forward base pass (UnityShaderVariables.cginc, VERTEXLIGHT_ON): the
## four most important point lights not drawn per pixel. Unity picks them, and the pixel lights, per
## renderer; Kenbu picks them for the whole scene, the brightest at the player first.
const VERTEX_LIGHTS: int = 4
const VERTEX_X: StringName = &"unity_4LightPosX0"
const VERTEX_Y: StringName = &"unity_4LightPosY0"
const VERTEX_Z: StringName = &"unity_4LightPosZ0"
const VERTEX_ATTEN: StringName = &"unity_4LightAtten0"
const VERTEX_COLOR: StringName = &"unity_LightColor"
## Unity's vertex light falloff, 1 / (1 + d^2 x this / range^2) (Shade4PointLights).
const VERTEX_FALLOFF: float = 25.0
## The light passes' falloff and cookie textures (AutoLight.cginc).
const LIGHT_FALLOFF: StringName = &"_LightTexture0"
const SPOT_FALLOFF: StringName = &"_LightTextureB0"
const LIGHT_MATRIX: StringName = &"unity_WorldToLight"
## The ambient light uniforms (UnityShaderVariables.cginc) and where Beat Saber's scene has them:
## a skybox ambient at intensity 0, black, until SetRenderingSettings raises it (maps/vivify_post.gd).
const AMBIENT_START: Dictionary = {
	&"unity_SHAr": Vector4.ZERO, &"unity_SHAg": Vector4.ZERO, &"unity_SHAb": Vector4.ZERO,
	&"unity_AmbientSky": Color(0.0, 0.0, 0.0, 1.0), &"unity_AmbientEquator": Color(0.0, 0.0, 0.0, 1.0),
	&"unity_AmbientGround": Color(0.0, 0.0, 0.0, 1.0), &"glstate_lightmodel_ambient": Color(0.0, 0.0, 0.0, 1.0),
	&"unity_IndirectSpecColor": Color(0.0, 0.0, 0.0, 1.0),
}
## Unity's forward-rendering main light uniforms (UnityShaderVariables.cginc).
const LIGHT_COLOR: StringName = &"_LightColor0"
const LIGHT_PLACE: StringName = &"_WorldSpaceLightPos0"
## QualitySettings (shadows, shadowDistance, shadowResolution, shadowProjection) until
## SetRenderingSettings changes them: Beat Saber draws no realtime shadows; the rest are Unity's
## defaults (150 m, High, StableFit).
const SHADOW_START := Vector4(0.0, 150.0, 2.0, 1.0)
## Set on the translated passes that take the main light's shadow (kenbu-shader builtins.rs
## SHADOW_HELPERS): Unity's screen-space shadows reach no pass of a transparent queue.
const SHADOW_RECEIVER: StringName = &"kenbu_shadow_receiver"
const OPAQUE_QUEUES: int = 2500
## Kenbu's ground plane among the world's parts (game/world.gd `_build_floor`).
const FLOOR_PART: NodePath = ^"Floor"
## The default of a look's PASSES and LOOK_PLAYERS, shared (read-only) so a per-frame read allocates
## nothing.
const NO_PASSES: Array[ShaderMaterial] = []
const NO_PLAYERS: Array = []

var vivify: Vivify = null
var model: Model = null
## What was not played, for the logs and tools: the reader's, then the scene's own.
var warnings: PackedStringArray = PackedStringArray()

var _song_time: Callable = Callable()
var _tracks: Tracks = null
var _last_time: float = -INF
## Per instance: the pivot, its tracks, its start and end time, and whether it shows.
var _pivots: Array[Node3D] = []
var _instance_tracks: Array[PackedInt32Array] = []
var _starts: PackedFloat64Array = PackedFloat64Array()
var _ends: PackedFloat64Array = PackedFloat64Array()
var _shown: PackedByteArray = PackedByteArray()
## Per instance, its pose before tracks move it: place, turn and size apart, as a scale of 0 (a prefab
## hidden until a track grows it) has no turn to take back out of a basis.
var _rest_places: PackedVector3Array = PackedVector3Array()
var _rest_turns: Array[Quaternion] = []
var _rest_sizes: PackedVector3Array = PackedVector3Array()
## Per instance, the InstantiatePrefab ids it answers to (SetAnimatorProperty).
var _instance_ids: Array[PackedStringArray] = []
var _tracked: PackedInt32Array = PackedInt32Array()
## Property channels: one per (target, property name), each with its events in time order.
var _channels: Array[Channel] = []
## Every material pass the bundle made, with its uniforms and those of them that are its material's
## properties: [ShaderMaterial, {name: Variant.Type}, {name: true}].
var _passes: Array = []
## Looks of objects: key -> prototype (null when none of its prefabs is in the bundle) and pool
## (`_look_key`), and the keys still to make while building.
var _look_prototypes: Dictionary = {}
var _look_pools: Dictionary = {}
var _look_queue: Array = []
## Bundle material pass -> the copies made of it for objects and trails, which its channels set too.
var _copies: Dictionary = {}
## Saber and trail looks over the song per hand ([time, look], maps/vivify.gd `hand_timeline`), the
## blades they go on and what each shows.
var _saber_timelines: Array = [[], []]
var _trail_timelines: Array = [[], []]
var _blades: Array = []
var _saber_shown: Array = [-2, -2]
var _trail_shown: Array = [-2, -2]
## What each hand's shown saber and trail made, given up when it changes: [Animator entries of
## `_players`, adopted material copies].
var _saber_parts: Array = [[[], []], [[], []]]
var _trail_parts: Array = [[[], []], [[], []]]
## While a saber or trail is made, the copies `_adopt` takes are listed here too.
var _made: Array = []
var _making: bool = false
## Unity Animators playing: [player (game/vivify/animator.gd), start time, instance or -1, its
## SetAnimatorProperty events, the next of them].
var _players: Array = []
var _animation: Animator.Library = null
var _colors: PackedColorArray = PackedColorArray([Color.RED, Color.BLUE])
## Where `build_some` is: its stage, the next event or note prefab entry in it, and the beatmap
## (for the tracks) until the build is done.
var _stage: int = Stage.DONE
var _build_at: int = 0
var _build_map: Beatmap = null
## InstantiatePrefab id -> the instances it made, while the instances are made.
var _by_id: Dictionary = {}
## Blits, screen textures and cameras (game/vivify/post.gd), or null when the map has none.
var post: Post = null
## The instances' directional lights, and every pass that reads the main light, with what it shows.
var _suns: Array[Node3D] = []
var _lit: Array[ShaderMaterial] = []
var _sun_color: Vector4 = Vector4(-1.0, 0.0, 0.0, 0.0)
var _sun_place: Vector4 = Vector4.ZERO
## The main light this frame (null: none), whose shadow `_play_shadow` draws.
var _main_sun: Node3D = null
## SetRenderingSettings' shadow settings: from each time, SHADOW_START's four values.
var _shadow_times: PackedFloat64Array = PackedFloat64Array()
var _shadow_settings: PackedVector4Array = PackedVector4Array()
var _shadow_receivers: Array[ShaderMaterial] = []
var _shadow: Shadow = null
## [the chain's last pass, its caster pass] per material given one, to unlink them.
var _casters: Array = []
## How many instances show, and Kenbu's own ground (game/world.gd FLOOR_PART) while any does: Beat
## Saber's environments have no such plane under a map's world, and a map cannot name Kenbu's to remove
## it. Its visibility before is put back.
var _instances_shown: int = 0
var _ground: Node3D = null
var _ground_was: bool = true
var _ground_hidden: bool = false
## The instances' point and spot lights, and the light passes drawn for them: per slot, its light
## type, the passes (copies included) and what they were last given ([colour, place, matrix]).
var _lamps: Array[Light3D] = []
var _slot_types: PackedInt32Array = PackedInt32Array()
var _slots: Array = []
var _slot_shown: Array = []
## Light pass -> its slot; and each material chain's last pass before the slots, to unlink them.
var _slot_of: Dictionary = {}
var _slot_tails: Array[Material] = []
## Per frame: the lamp each slot shows (-1: none).
var _slot_lamps: PackedInt32Array = PackedInt32Array()
var _lamp_types: PackedInt32Array = PackedInt32Array()
## Point and spot Lights of the bundle Unity may draw per pixel, by type, and how many of them are
## Important.
var _lamp_counts: Dictionary = {}
var _important_counts: Dictionary = {}
var _lamp_modes: PackedInt32Array = PackedInt32Array()
## SetRenderingSettings' pixelLightCount: from each time, the count (BEAT_SABER_PIXEL_LIGHTS before).
var _pixel_light_times: PackedFloat64Array = PackedFloat64Array()
var _pixel_light_counts: PackedInt32Array = PackedInt32Array()
var _pixel_lights: int = BEAT_SABER_PIXEL_LIGHTS
## The passes that read the vertex lights, and what they were last given.
var _vertex_lit: Array[ShaderMaterial] = []
var _vertex_x: Vector4 = Vector4.ZERO
var _vertex_y: Vector4 = Vector4.ZERO
var _vertex_z: Vector4 = Vector4.ZERO
var _vertex_atten: Vector4 = Vector4.ZERO
var _vertex_colors: PackedVector4Array = PackedVector4Array()
var _vertex_shown: bool = false
## Per frame, reused: whether each lamp is drawn per pixel, and the vertex lights' lamps.
var _lamp_taken: PackedByteArray = PackedByteArray()
var _vertex_lamps: PackedInt32Array = PackedInt32Array()
## The player's eyes (xr/rig.gd `head`), whose lights are drawn first.
var _eye: Node3D = null
var _eye_sought: bool = false
static var _falloff: Texture2D = null
static var _cookie: Texture2D = null
## Particle systems playing: [game/vivify/particles.gd, the instance it is in].
var _particles: Array = []
## [node, game/vivify/grass.gd] for each grass renderer still growing its blades.
var _grass: Array = []
## Looks' copies out for an object or a cut piece whose prefabs have Animators -> when it was taken.
var _animated_looks: Dictionary = {}
## Set by `finish`: a look given back after it is freed, not pooled.
var _finished: bool = false


## One property on a set of materials, as SetMaterialProperty and SetGlobalProperty events leave it.
class Channel:
	extends RefCounted
	var name: StringName = &""
	var type: int = Vivify.Type.FLOAT
	## [ShaderMaterial pass, Variant.Type of its uniform, the uniform's name, the conversion
	## (content/materials.gd `family_value`)].
	var targets: Array = []
	## What the materials held before any event: per target.
	var originals: Array = []
	var times: PackedFloat64Array = PackedFloat64Array()
	var durations: PackedFloat64Array = PackedFloat64Array()
	var easings: PackedInt32Array = PackedInt32Array()
	var properties: Array[Vivify.Property] = []
	var cursor: int = -1
	var shown: Variant = null
	## The event at `cursor` has been played to its end.
	var ended: bool = false


## The scene of `beatmap` under `parent`, or null when the map does not use Vivify. `colors` are the
## play's note colours (left, right) for note prefabs.
static func start(parent: Node3D, beatmap: Beatmap, song_time: Callable, colors: PackedColorArray) -> Node3D:
	if beatmap == null or beatmap.vivify == null:
		return null
	var scene: Node3D = begin(parent, beatmap, song_time, colors)
	while not scene.call(&"build_some", -1):
		pass
	return scene


## `start` without the build: `build_some` makes the scene, and it plays once that returns true.
static func begin(parent: Node3D, beatmap: Beatmap, song_time: Callable, colors: PackedColorArray) -> Node3D:
	if beatmap == null or beatmap.vivify == null:
		return null
	var scene: Node3D = new()
	scene.name = "VivifyScene"
	scene.add_to_group(GROUP)
	parent.add_child(scene)
	scene.call(&"_begin", beatmap, song_time, colors)
	return scene


func build(beatmap: Beatmap, song_time: Callable, colors: PackedColorArray) -> void:
	_begin(beatmap, song_time, colors)
	while not build_some(-1):
		pass


func _begin(beatmap: Beatmap, song_time: Callable, colors: PackedColorArray) -> void:
	vivify = beatmap.vivify as Vivify
	_song_time = song_time
	if colors.size() >= 2:
		_colors = colors
	warnings.append_array(vivify.skipped_lines())
	model = vivify.model as Model
	if model == null:
		warnings.append("Vivify: nothing of the bundle is shown: " + vivify.problem)
		return
	_build_map = beatmap
	_stage = Stage.PREPARE
	_build_at = 0


## Builds a piece at a time until a piece ends past `until_usec` (Time.get_ticks_usec; -1 runs to the
## end): the model finished, an instance, the channels, a note prefab's pool. True once built.
func build_some(until_usec: int) -> bool:
	while _stage != Stage.DONE:
		match _stage:
			Stage.PREPARE:
				if ContentLoader.finish_some(model, until_usec):
					_mark_lights()
					_mark_particles()
					_make_texts()
					_find_grass()
					_gather_shadow_settings()
					_list_passes()
					_tracks = _tracks_of(_build_map)
					_animation = Animator.Library.new(model)
					for hand in 2:
						_saber_timelines[hand] = vivify.hand_timeline(Vivify.Target.LEFT_SABER + hand)
						_trail_timelines[hand] = vivify.hand_timeline(Vivify.Target.LEFT_TRAIL + hand)
					_next_stage()
			Stage.GRASS:
				if _build_at < _grass.size():
					var entry: Array = _grass[_build_at]
					if (entry[1] as Grass).grow_some(until_usec):
						var blades: MultiMeshInstance3D = (entry[1] as Grass).instance()
						blades.set_meta(GRASS, true)
						(entry[0] as Node3D).add_child(blades)
						_build_at += 1
				else:
					_grass.clear()
					_next_stage()
			Stage.INSTANCES:
				if _build_at < vivify.events.size():
					_make_instance(vivify.events[_build_at])
					_build_at += 1
				else:
					_bind_animator_events()
					_by_id.clear()
					_next_stage()
			Stage.CHANNELS:
				_make_channels()
				_start_post()
				_next_stage()
			Stage.NOTES:
				if _build_at == 0:
					_gather_looks()
				if _build_at < _look_queue.size():
					if not _look_prototypes.has(_look_queue[_build_at]):
						_make_look_pool(_look_queue[_build_at])
					_build_at += 1
				else:
					_look_queue.clear()
					_next_stage()
		if _stage == Stage.DONE:
			_build_map = null
			advance(_now())
		elif until_usec >= 0 and Time.get_ticks_usec() >= until_usec:
			break
	return _stage == Stage.DONE


func _next_stage() -> void:
	_stage += 1
	_build_at = 0


func _process(_delta: float) -> void:
	if _song_time.is_valid() and _stage == Stage.DONE:
		advance(_now())


func _now() -> float:
	return float(_song_time.call()) if _song_time.is_valid() else 0.0


func advance(t: float) -> void:
	if model == null:
		return
	if t < _last_time:
		for channel in _channels:
			channel.cursor = -1
	_last_time = t
	_tracks.advance(t)
	for i in _pivots.size():
		var shows := 1 if t >= _starts[i] and t < _ends[i] else 0
		if shows != _shown[i]:
			_shown[i] = shows
			_instances_shown += 1 if shows == 1 else -1
			_pivots[i].visible = shows == 1
			if shows == 1 and not _instance_tracks[i].is_empty():
				_pivots[i].transform = Transform3D(Basis(_rest_turns[i]) * Basis.from_scale(_rest_sizes[i]), _rest_places[i])
				if _tracks.animated_since(_instance_tracks[i], _starts[i]):
					_follow(i)
	# An instance takes its tracks' values only as they update while it is there: values a track was
	# left with before the instance was made do not move it (Heck TransformController.cs).
	for i in _tracked:
		if _shown[i] == 1 and _tracks.any_changed(_instance_tracks[i]) \
				and _tracks.animated_since(_instance_tracks[i], _starts[i]):
			_follow(i)
	_hide_ground(_instances_shown > 0)
	for channel in _channels:
		_play(channel, t)
	_animate(t)
	_animate_looks(t)
	_play_sun()
	_play_shadow(t)
	var at := _pixel_light_times.bsearch(t, false) - 1
	_pixel_lights = _pixel_light_counts[at] if at >= 0 else BEAT_SABER_PIXEL_LIGHTS
	_play_lamps()
	for entry: Array in _particles:
		var owner := int(entry[1])
		if _shown[owner] == 1:
			(entry[0] as Particles).play(t - _starts[owner])
	if not _blades.is_empty():
		_follow_sabers(t)
	if post != null:
		post.advance(t)


## Puts every material back as the bundle had it and frees the instances: the model is kept for a
## retry (game/vivify/bundle.gd).
func finish() -> void:
	for channel in _channels:
		for k in channel.targets.size():
			var target: Array = channel.targets[k]
			(target[0] as ShaderMaterial).set_shader_parameter(target[2], channel.originals[k])
	_channels.clear()
	for m in _lit:
		m.set_shader_parameter(LIGHT_COLOR, null)
		m.set_shader_parameter(LIGHT_PLACE, null)
	_lit.clear()
	_hide_ground(false)
	for entry: Array in _casters:
		if (entry[0] as Material).next_pass == entry[1]:
			(entry[0] as Material).next_pass = null
	_casters.clear()
	for m in _shadow_receivers:
		m.set_shader_parameter(SHADOW_RECEIVER, null)
	_shadow_receivers.clear()
	if _shadow != null:
		_shadow.turn_off()
	for m in _vertex_lit:
		for name: StringName in [VERTEX_X, VERTEX_Y, VERTEX_Z, VERTEX_ATTEN, VERTEX_COLOR]:
			m.set_shader_parameter(name, null)
	_vertex_lit.clear()
	_vertex_shown = false
	for tail in _slot_tails:
		tail.next_pass = null
	_slot_tails.clear()
	for pass_entry: Array in _passes:
		for name: StringName in AMBIENT_START:
			if (pass_entry[1] as Dictionary).has(name):
				(pass_entry[0] as ShaderMaterial).set_shader_parameter(name, null)
	if post != null:
		post.finish()
	_players.clear()
	_animated_looks.clear()
	_free_looks()
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


## Frees the looks' prototypes and the copies in their pools: they are out of the tree. Copies still
## out on an object or a piece are freed by it when given back (`give_look`).
func _free_looks() -> void:
	_finished = true
	for key: int in _look_pools:
		for node: Node3D in _look_pools[key]:
			if is_instance_valid(node) and node.get_parent() == null:
				node.queue_free()
	_look_pools.clear()
	for key: int in _look_prototypes:
		var prototype: Node3D = _look_prototypes[key]
		if prototype != null and is_instance_valid(prototype) and prototype.get_parent() == null:
			prototype.queue_free()
	_look_prototypes.clear()


## The pivots of the instances on any of `tracks` (camera culling, game/vivify/post.gd).
func instances_on(tracks: PackedInt32Array) -> Array[Node3D]:
	var out: Array[Node3D] = []
	for i in _pivots.size():
		for track in _instance_tracks[i]:
			if tracks.has(track):
				out.append(_pivots[i])
				break
	return out


func _start_post() -> void:
	if vivify.post == null or vivify.post.is_empty():
		return
	post = Post.new()
	post.name = "Post"
	post.set_process(false)
	add_child(post)
	post.setup(vivify, model, Callable(), _passes, instances_on)
	post.attach(get_parent())
	for source: Material in _copies:
		for copy: ShaderMaterial in _copies[source]:
			post.adopt_reader(source, copy)
	for warning in post.warnings:
		_warn(warning)


func instance_count() -> int:
	return _pivots.size()


## The pivot of instance `index`, in creation order.
func instance(index: int) -> Node3D:
	return _pivots[index]


func channel_count() -> int:
	return _channels.size()


## How many Unity Animators play.
func animator_count() -> int:
	return _players.size()


func shown_count() -> int:
	var n := 0
	for s in _shown:
		n += s
	return n


# --- Prefabs --------------------------------------------------------------------------------------

func _prefab(asset: String) -> Node3D:
	var entry: Variant = (model.sidecar.get("by_path", {}) as Dictionary).get(asset)
	if not entry is Dictionary or not (entry as Dictionary).has("prefab"):
		return null
	return model.node(int(entry["prefab"]))


## A copy of the prefab at `asset` in Kenbu's frame (TURN about its own root), on the world's layer,
## or null when the bundle has none.
func _copy(asset: String) -> Node3D:
	var source := _prefab(asset)
	if source == null:
		return null
	var copy := source.duplicate() as Node3D
	copy.set_meta(ASSET, asset)
	copy.visible = true
	copy.transform = Transform3D(Space.TURN, Vector3.ZERO)
	_on_layer(copy, Layers.WORLD)
	return copy


static func _on_layer(node: Node, layer: int) -> void:
	if node is VisualInstance3D:
		(node as VisualInstance3D).layers = layer
	for child in node.get_children():
		_on_layer(child, layer)


## InstantiatePrefab.cs: the prefab's own root pose, then TransformData.Apply (world place and turn,
## then the local ones, which win with no parent, then the scale).
func _make_instance(event: Vivify.Event) -> void:
	match event.kind:
		Vivify.Kind.INSTANTIATE:
			var source := _prefab(event.asset)
			var copy := _copy(event.asset)
			if copy == null:
				_warn("Vivify: prefab not in the bundle, not shown: " + event.asset)
				return
			var root := source.transform
			var turned := Transform3D(Space.TURN, Vector3.ZERO) * root * Transform3D(Space.TURN, Vector3.ZERO)
			var place := turned.origin
			var size := turned.basis.get_scale()
			var turn := Quaternion.IDENTITY
			if absf(turned.basis.determinant()) > 1e-12:
				turn = turned.basis.orthonormalized().get_rotation_quaternion()
			if event.has_position:
				place = event.position
			if event.has_rotation:
				turn = event.rotation
			if event.has_local_position:
				place = event.local_position
			if event.has_local_rotation:
				turn = event.local_rotation
			if event.has_scale:
				size = event.scale
			var pivot := Node3D.new()
			pivot.name = "Instance%d" % _pivots.size()
			pivot.transform = Transform3D(Basis(turn) * Basis.from_scale(size), place)
			pivot.visible = false
			pivot.add_child(copy)
			add_child(pivot)
			var index := _pivots.size()
			_pivots.append(pivot)
			_rest_places.append(place)
			_rest_turns.append(turn)
			_rest_sizes.append(size)
			_instance_ids.append(event.ids)
			_instance_tracks.append(event.tracks)
			_starts.append(event.time)
			_ends.append(INF)
			_shown.append(0)
			if not event.tracks.is_empty():
				_tracked.append(index)
			_start_animators_of(copy, event.asset, event.time, index)
			_find_lights(copy)
			_find_particles(copy, index)
			for id in event.ids:
				var list: PackedInt32Array = _by_id.get(id, PackedInt32Array())
				list.append(index)
				_by_id[id] = list
		Vivify.Kind.DESTROY:
			for id in event.ids:
				for index: int in _by_id.get(id, PackedInt32Array()):
					if _starts[index] <= event.time and _ends[index] == INF:
						_ends[index] = event.time


## Heck's tracks with the transform events of tracks a prefab is on.
func _tracks_of(beatmap: Beatmap) -> Tracks:
	var tracks := Tracks.new()
	for track_name in beatmap.track_names:
		tracks.add_track(track_name)
	for event in beatmap.track_events:
		if event.kind != Beatmap.TrackEventKind.ANIMATE_TRACK:
			continue
		for i in event.properties.size():
			if not TRANSFORMS.has(event.properties[i]):
				continue
			for track in event.tracks:
				if beatmap.track_uses[track] & Beatmap.TRACK_VIVIFY != 0:
					tracks.animate(track, event.properties[i], event.time, event.duration, event.easing,
						event.repeat, event.points[i] as Points)
	tracks.seal()
	return tracks


## TransformController.UpdatePos: what a track has set replaces that part of the pose.
func _follow(index: int) -> void:
	var place := _rest_places[index]
	var turn := _rest_turns[index]
	var size := _rest_sizes[index]
	var found := _tracks.combine(_instance_tracks[index])
	if found & Tracks.HAS_SCALE:
		size = _tracks.scale
	if found & Tracks.HAS_LOCAL_ROTATION:
		turn = _tracks.local_rotation
	elif found & Tracks.HAS_ROTATION:
		turn = _tracks.rotation
	if found & Tracks.HAS_LOCAL_POSITION:
		place = _tracks.local_position
	elif found & Tracks.HAS_POSITION:
		place = _tracks.position
	_pivots[index].transform = Transform3D(Basis(turn) * Basis.from_scale(size), place)


# --- Particle systems -----------------------------------------------------------------------------

func _mark_particles() -> void:
	var renderer_of: Dictionary = {}
	var components: Array = model.sidecar.get("components", [])
	for i in components.size():
		var type := String(components[i].get("class", "")) if components[i] is Dictionary else ""
		if type == "ParticleSystemRenderer":
			renderer_of[int(components[i].get("node", -1))] = i
		elif UNDRAWN.has(type):
			_warn("Vivify: the bundle's %s is not shown" % UNDRAWN[type])
	for i in components.size():
		if not components[i] is Dictionary or String(components[i].get("class", "")) != "ParticleSystem":
			continue
		var node_index := int(components[i].get("node", -1))
		var node := model.node(node_index)
		if node != null:
			node.set_meta(PARTICLES, PackedInt32Array([i, int(renderer_of.get(node_index, -1))]))


## Gives each TextMeshPro of the bundle the mesh of its text (game/vivify/text.gd) under its node, drawn
## with its material. The model is kept for a retry; making them again changes nothing.
func _make_texts() -> void:
	var assets: Array = model.sidecar.get("assets", [])
	for c: Variant in model.sidecar.get("components", []):
		if not c is Dictionary or String((c as Dictionary).get("class", "")) != "TMPro.TextMeshPro":
			continue
		var entry: Dictionary = c
		var node := model.node(int(entry.get("node", -1)))
		if node == null or node.get_children().any(func(child: Node) -> bool: return child.has_meta(TEXT)):
			continue
		var fields: Dictionary = entry.get("fields") if entry.get("fields") is Dictionary else {}
		var font_ref: Variant = fields.get("m_fontAsset")
		var font_index := int((font_ref as Dictionary).get("asset", -1)) if font_ref is Dictionary else -1
		var font: Variant = (assets[font_index] as Dictionary).get("font") if font_index >= 0 and font_index < assets.size() else null
		var material_ref: Variant = fields.get("m_sharedMaterial")
		var material_index := int((material_ref as Dictionary).get("material", -1)) if material_ref is Dictionary else -1
		if not font is Dictionary or material_index < 0 or material_index >= model.materials.size():
			_warn("Vivify: a TextMeshPro text has no font the bundle carries, not shown")
			continue
		var rect: Dictionary = {}
		for k: Variant in model.node_info(int(entry.get("node", -1))).get("components", []):
			var other := model.component(int(k))
			if String(other.get("class", "")) == "RectTransform" and other.get("fields") is Dictionary:
				rect = other.fields
		var text_mesh := Text.mesh(fields, font, rect)
		if text_mesh == null:
			continue
		var shown := MeshInstance3D.new()
		shown.name = "KenbuText"
		shown.set_meta(TEXT, true)
		shown.mesh = text_mesh
		shown.set_surface_override_material(0, _text_material(model.materials[material_index].get("material"), fields))
		shown.visible = bool(entry.get("enabled", true))
		node.add_child(shown)


## The material a TextMeshPro draws with: its own copy whose _FaceColor is the component's faceColor
## (`m_faceColor`, a Color32 packed r in the low byte), as TMP_Text.faceColor sets it on an instance
## of the material. Beat Saber shows Lifelike's track text in that colour (white) although the shared
## atlas material's own _FaceColor is near black.
func _text_material(shared: Material, fields: Dictionary) -> Material:
	var packed: Variant = fields.get("m_faceColor")
	if shared == null or not packed is Dictionary or not (packed as Dictionary).has("rgba"):
		return shared
	var rgba := int((packed as Dictionary)["rgba"])
	var face := Color8(rgba & 0xFF, (rgba >> 8) & 0xFF, (rgba >> 16) & 0xFF, (rgba >> 24) & 0xFF)
	var own := shared.duplicate(true) as Material
	var source := shared
	var copied := own
	while copied != null:
		if copied is ShaderMaterial:
			_adopt(source, copied as ShaderMaterial)
		copied = copied.next_pass
		source = source.next_pass if source != null else null
	Translated.set_parameter(own, &"_FaceColor", face)
	return own


## Starts the blades of each renderer whose material is geometry-shader grass (game/vivify/grass.gd):
## Godot draws its own stages of that shader as nothing, so the blades are grown here, under the
## renderer's node, before the instances copy it.
func _find_grass() -> void:
	_grass.clear()
	var materials: Array = model.sidecar.get("materials", [])
	for r: Variant in model.sidecar.get("renderers", []):
		if not r is Dictionary:
			continue
		var node := model.node(int((r as Dictionary).get("node", -1))) as MeshInstance3D
		if node == null or node.get_children().any(func(child: Node) -> bool: return child.has_meta(GRASS)):
			continue
		for k: Variant in (r as Dictionary).get("materials", []):
			var index := int(k) if k is float or k is int else -1
			if index < 0 or index >= materials.size() or not Grass.grows(materials[index]):
				continue
			var grass := Grass.start(node.mesh, materials[index]) as Grass
			if grass != null:
				_grass.append([node, grass])
			break


## Gives each particle system under `node` (in instance `owner`) its player.
func _find_particles(node: Node, owner: int) -> void:
	for child in node.get_children():
		_find_particles(child, owner)
	if not node.has_meta(PARTICLES):
		return
	var pair: PackedInt32Array = node.get_meta(PARTICLES)
	var system := model.component(pair[0])
	var renderer := model.component(pair[1]) if pair[1] >= 0 else {}
	var fields: Dictionary = renderer.get("fields", {}) if renderer.get("fields") is Dictionary else {}
	if renderer.is_empty() or not bool(renderer.get("enabled", true)):
		return
	var player := Particles.new()
	player.name = "Particles"
	var ok := player.setup(system.get("fields", {}) if system.get("fields") is Dictionary else {}, fields,
		_particle_mesh(fields), _particle_material(fields), pair[0])
	for w in player.warnings:
		_warn(w)
	if not ok:
		player.free()
		return
	player.layers = Layers.WORLD
	node.add_child(player)
	_particles.append([player, owner])


func _particle_material(fields: Dictionary) -> Material:
	var list: Array = fields.get("m_Materials", []) if fields.get("m_Materials") is Array else []
	if list.is_empty() or not list[0] is Dictionary:
		return null
	var index := int((list[0] as Dictionary).get("material", -1))
	return model.materials[index].get("material") if index >= 0 and index < model.materials.size() else null


## The renderer's mesh (Mesh mode) as some MeshRenderer of the bundle draws it, or Unity's built-in
## quad (Billboard mode, or a Quad no renderer draws).
func _particle_mesh(fields: Dictionary) -> Mesh:
	var wanted := -1
	if int(Space.number(fields.get("m_RenderMode"), 0.0)) == Particles.MESH and fields.get("m_Mesh") is Dictionary:
		wanted = int(Space.number((fields["m_Mesh"] as Dictionary).get("mesh"), -1.0))
	if wanted >= 0:
		for r: Variant in model.sidecar.get("renderers", []):
			if r is Dictionary and int((r as Dictionary).get("mesh", -2)) == wanted:
				var drawn := model.node(int((r as Dictionary).get("instance", (r as Dictionary).get("node", -1))))
				if drawn is MeshInstance3D and (drawn as MeshInstance3D).mesh != null:
					return (drawn as MeshInstance3D).mesh
		var meshes: Array = model.sidecar.get("meshes", [])
		if wanted >= meshes.size() or String((meshes[wanted] as Dictionary).get("builtin", "")) != "Quad":
			return null
	return _unity_quad()


## Unity's built-in Quad (1 m, facing -Z) in the glTF frame (x mirrored), drawn from both sides.
static func _unity_quad() -> ArrayMesh:
	var corners := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	for c: Vector2 in corners:
		vertices.append(Vector3(-c.x, c.y, 0.0))
		uvs.append(Vector2(c.x + 0.5, 0.5 - c.y))
		normals.append(Vector3(0.0, 0.0, -1.0))
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3, 0, 2, 1, 0, 3, 2])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


# --- The main light -------------------------------------------------------------------------------

## Marks the bundle's enabled directional Lights with their colour, and gives each point and spot
## Light that Unity may draw per pixel a Godot light (`LAMP`). The model is kept for a retry of the
## map (game/vivify/bundle.gd); marking again changes nothing.
func _mark_lights() -> void:
	for c: Variant in model.sidecar.get("components", []):
		if not c is Dictionary or String((c as Dictionary).get("class", "")) != "Light":
			continue
		var entry: Dictionary = c
		var fields: Dictionary = entry.get("fields") if entry.get("fields") is Dictionary else {}
		var node := model.node(int(entry.get("node", -1)))
		if node == null:
			continue
		var type := int(Space.number(fields.get("m_Type"), 0.0))
		var color := Space.color(fields.get("m_Color"))
		var intensity := Space.number(fields.get("m_Intensity"), 1.0)
		if type == DIRECTIONAL:
			if bool(entry.get("enabled", true)):
				node.set_meta(SUN, _light_linear(color, intensity))
				var shadows: Dictionary = fields.get("m_Shadows") if fields.get("m_Shadows") is Dictionary else {}
				node.set_meta(SUN_SHADOWS, Vector2(Space.number(shadows.get("m_Type"), 0.0),
					Space.number(shadows.get("m_Strength"), 1.0)))
			continue
		var mode := int(Space.number(fields.get("m_RenderMode"), 0.0))
		# Vertex lights are point lights only; a spot light Unity never draws per pixel goes to the
		# light probes, which Kenbu does not light.
		if (type != POINT and type != SPOT) or (type == SPOT and mode == FORCE_VERTEX):
			continue
		if mode != FORCE_VERTEX:
			_lamp_counts[type] = int(_lamp_counts.get(type, 0)) + 1
		if mode == IMPORTANT:
			_important_counts[type] = int(_important_counts.get(type, 0)) + 1
		if node.get_children().any(func(child: Node) -> bool: return child.has_meta(LAMP)):
			continue
		var lamp: Light3D = OmniLight3D.new() if type == POINT else SpotLight3D.new()
		lamp.name = "KenbuLamp"
		lamp.set_meta(LAMP, type)
		lamp.set_meta(LAMP_MODE, mode)
		lamp.light_cull_mask = 0
		lamp.shadow_enabled = false
		lamp.light_bake_mode = Light3D.BAKE_DISABLED
		lamp.light_color = color
		lamp.light_energy = intensity
		lamp.visible = bool(entry.get("enabled", true))
		var reach := Space.number(fields.get("m_Range"), 10.0)
		if lamp is OmniLight3D:
			(lamp as OmniLight3D).omni_range = reach
		else:
			(lamp as SpotLight3D).spot_range = reach
			(lamp as SpotLight3D).spot_angle = Space.number(fields.get("m_SpotAngle"), 30.0) * 0.5
		node.add_child(lamp)


## Built-in pipeline in linear colour space with lightsUseLinearIntensity off: a light's gamma colour
## times its intensity, made linear.
static func _light_linear(color: Color, intensity: float) -> Vector4:
	var linear := Color(color.r * intensity, color.g * intensity, color.b * intensity).srgb_to_linear()
	return Vector4(linear.r, linear.g, linear.b, 1.0)


func _find_lights(node: Node) -> void:
	if node.has_meta(SUN) and node is Node3D:
		_suns.append(node as Node3D)
	if node.has_meta(LAMP) and node is Light3D:
		_lamps.append(node as Light3D)
		_lamp_types.append(int(node.get_meta(LAMP)))
		_lamp_modes.append(int(node.get_meta(LAMP_MODE, 0)))
	for child in node.get_children():
		_find_lights(child)


## Unity's main light for the forward base pass: the brightest directional Light active in the scene,
## and none (black) without one, as in Beat Saber, whose own lighting is no Unity Light. Without
## this the translated shaders keep the Unity editor's default sun. _WorldSpaceLightPos0 points towards
## the light, against its forward axis (+Z), in Unity's world (Godot's with z mirrored).
func _play_sun() -> void:
	if _lit.is_empty():
		return
	var color := Vector4.ZERO
	var place := Vector4(0.0, 0.0, 1.0, 0.0)
	var best := -1.0
	_main_sun = null
	for sun in _suns:
		if not sun.is_visible_in_tree():
			continue
		var c: Vector4 = sun.get_meta(SUN)
		var strength := c.x * 0.2126 + c.y * 0.7152 + c.z * 0.0722
		if strength > best:
			best = strength
			color = c
			_main_sun = sun
			var forward := sun.global_basis.z.normalized()
			place = Vector4(-forward.x, -forward.y, forward.z, 0.0)
	if color == _sun_color and place == _sun_place:
		return
	_sun_color = color
	_sun_place = place
	for m in _lit:
		m.set_shader_parameter(LIGHT_COLOR, color)
		m.set_shader_parameter(LIGHT_PLACE, place)


func _hide_ground(hidden: bool) -> void:
	if hidden == _ground_hidden:
		return
	_ground_hidden = hidden
	if hidden:
		_ground = get_parent().get_node_or_null(FLOOR_PART) as Node3D if get_parent() != null else null
		if _ground != null:
			_ground_was = _ground.visible
			_ground.visible = false
	else:
		if is_instance_valid(_ground):
			_ground.visible = _ground_was
		_ground = null


## A transparent material's depth prepass, which Kenbu folds into Godot's alpha prepass, drawn into
## the light's depth after the material's chain (content/translated/translated.gd `caster_header`),
## when the map ever draws shadows.
func _add_caster(built: Dictionary) -> void:
	var first := built.get("material") as Material
	var caster := built.get("caster") as Material
	if caster == null or first == null or not _shadows_drawn():
		return
	var tail := first
	while tail.next_pass != null:
		tail = tail.next_pass
	tail.next_pass = caster
	_casters.append([tail, caster])


## The player's eyes (xr/rig.gd `head`), or the origin before there are any.
func _eye_position() -> Vector3:
	if not _eye_sought and is_inside_tree():
		_eye_sought = true
		for node in get_tree().root.find_children("*", "Node3D", true, false):
			if node.has_method(&"head") and node.has_method(&"pose_head"):
				_eye = node.call(&"head")
				break
	return _eye.global_position if is_instance_valid(_eye) else Vector3.ZERO


static func _is_shadow_setting(name: StringName) -> bool:
	var text := String(name)
	return text.begins_with(Vivify.VivifyPost.SHADOW_PREFIX) \
		and Vivify.VivifyPost.SHADOW_SETTINGS.has(text.substr(Vivify.VivifyPost.SHADOW_PREFIX.length()))


## SetRenderingSettings' shadow settings over the song, each event's keys over the last's.
func _gather_shadow_settings() -> void:
	var now := SHADOW_START
	for event in vivify.events:
		if event.kind != Vivify.Kind.GLOBAL:
			continue
		var changed := false
		for property in event.properties:
			if not _is_shadow_setting(property.name) or not property.value is float:
				continue
			var key := String(property.name).substr(Vivify.VivifyPost.SHADOW_PREFIX.length())
			now[Vivify.VivifyPost.SHADOW_SETTINGS.find(key)] = float(property.value)
			changed = true
		if changed:
			var at := _shadow_times.bsearch(event.time, false)
			_shadow_times.insert(at, event.time)
			_shadow_settings.insert(at, now)


## Whether the map turns shadows on at any time.
func _shadows_drawn() -> bool:
	for settings in _shadow_settings:
		if int(settings.x) != Shadow.Quality.DISABLE and settings.y > 0.0:
			return true
	return int(SHADOW_START.x) != Shadow.Quality.DISABLE


## The main light's shadow, when the settings at `t` draw shadows and the main light casts them.
func _play_shadow(t: float) -> void:
	var at := _shadow_times.bsearch(t, false) - 1
	var settings := _shadow_settings[at] if at >= 0 else SHADOW_START
	var cast := _main_sun.get_meta(SUN_SHADOWS, Vector2.ZERO) as Vector2 if _main_sun != null else Vector2.ZERO
	var kind := int(cast.x)
	if int(settings.x) == Shadow.Quality.DISABLE or kind == Shadow.Kind.NONE or settings.y <= 0.0 \
			or _shadow_receivers.is_empty():
		if _shadow != null:
			_shadow.turn_off()
		return
	if _shadow == null:
		_shadow = Shadow.new()
		add_child(_shadow)
	_shadow.show_shadow(_eye_position(), _main_sun.global_basis.z, settings.y, int(settings.x), kind, cast.y,
		int(settings.z), int(settings.w) == 1)


# --- Point and spot lights ----------------------------------------------------------------------

## Links after each material's passes its light pass once per light that may be drawn per pixel (the
## Important lights and the most the map's pixelLightCount allows, of each type the bundle has), each
## black until `_play_lamps` gives it a light: Unity's forward renderer draws a ForwardAdd pass, added
## over the base, per pixel light reaching the renderer. The base passes that read the vertex lights
## are listed for `_play_lamps` too.
func _make_light_slots() -> void:
	var most_auto := BEAT_SABER_PIXEL_LIGHTS
	for event in vivify.events:
		if event.kind != Vivify.Kind.GLOBAL:
			continue
		for property in event.properties:
			if property.name == Vivify.VivifyPost.PIXEL_LIGHT_COUNT and property.value is float:
				var count := maxi(0, int(property.value))
				var at := _pixel_light_times.bsearch(event.time, false)
				_pixel_light_times.insert(at, event.time)
				_pixel_light_counts.insert(at, count)
				most_auto = maxi(most_auto, count)
	for pass_entry: Array in _passes:
		if (pass_entry[1] as Dictionary).has(VERTEX_X):
			_vertex_lit.append(pass_entry[0] as ShaderMaterial)
	_vertex_colors.resize(8)
	_vertex_lamps.resize(VERTEX_LIGHTS)
	for type: int in [POINT, SPOT]:
		var pixel := int(_important_counts.get(type, 0)) + most_auto
		for k in mini(mini(MOST_PIXEL_LIGHTS, pixel), int(_lamp_counts.get(type, 0))):
			_slot_types.append(type)
			_slots.append([])
			_slot_shown.append([])
	if _slots.is_empty():
		return
	_slot_lamps.resize(_slots.size())
	_slot_lamps.fill(-1)
	for built: Dictionary in model.materials:
		var light_passes: Dictionary = built.get("light_passes", {})
		var tail: Material = built.get("material")
		if light_passes.is_empty() or tail == null:
			continue
		while tail.next_pass != null:
			tail = tail.next_pass
		var last := tail
		for slot in _slots.size():
			var prototype: ShaderMaterial = light_passes.get("POINT" if _slot_types[slot] == POINT else "SPOT")
			if prototype == null:
				continue
			var light_pass := prototype.duplicate() as ShaderMaterial
			_give_light(light_pass, [Vector4.ZERO, Vector4(0.0, 0.0, 0.0, 1.0), Projection.IDENTITY])
			light_pass.set_shader_parameter(LIGHT_FALLOFF, _falloff_texture() if _slot_types[slot] == POINT else _cookie_texture())
			light_pass.set_shader_parameter(SPOT_FALLOFF, _falloff_texture())
			last.next_pass = light_pass
			last = light_pass
			(_slots[slot] as Array).append(light_pass)
			_slot_of[light_pass] = slot
			_passes.append([light_pass, _uniforms(light_pass), _owned(built)])
		if last != tail:
			_slot_tails.append(tail)


## Unity's choice of lights for the forward passes, made for the whole scene with the player's eye as
## the renderer: the Important lights, then the most important Auto lights up to the pixel light
## count, each in a light pass (a slot of its type); then the four most important point lights left as
## the base passes' vertex lights.
func _play_lamps() -> void:
	if _lamps.is_empty():
		return
	var eye := _eye_position()
	_lamp_taken.resize(_lamps.size())
	_lamp_taken.fill(0)
	_slot_lamps.fill(-1)
	var auto_left := _pixel_lights
	var free := _slots.size()
	while free > 0:
		var best := -1
		var best_score := 0.0
		var best_important := false
		for i in _lamps.size():
			var important := _lamp_modes[i] == IMPORTANT
			if _lamp_taken[i] != 0 or _lamp_modes[i] == FORCE_VERTEX or (not important and auto_left <= 0):
				continue
			if not _slot_free(_lamp_types[i]):
				continue
			var score := _lamp_score(_lamps[i], eye)
			if score <= 0.0 or (best_important and not important):
				continue
			if score > best_score or (important and not best_important):
				best = i
				best_score = score
				best_important = important
		if best < 0:
			break
		_lamp_taken[best] = 1
		if not best_important:
			auto_left -= 1
		for slot in _slots.size():
			if _slot_lamps[slot] < 0 and _slot_types[slot] == _lamp_types[best]:
				_slot_lamps[slot] = best
				break
		free -= 1
	for slot in _slots.size():
		_show_lamp(slot, _lamps[_slot_lamps[slot]] if _slot_lamps[slot] >= 0 else null)
	if not _vertex_lit.is_empty():
		_play_vertex_lights(eye)


func _slot_free(type: int) -> bool:
	for slot in _slots.size():
		if _slot_lamps[slot] < 0 and _slot_types[slot] == type:
			return true
	return false


## How much a lamp lights the player's eye (Unity ranks lights for a renderer by this kind of
## importance: brightness over the falloff at its distance); 0 when it is off.
static func _lamp_score(lamp: Light3D, eye: Vector3) -> float:
	if not lamp.is_visible_in_tree() or lamp.light_energy <= 0.0:
		return 0.0
	var reach := maxf(_lamp_range(lamp), 0.001)
	var near := lamp.global_position.distance_squared_to(eye) / (reach * reach)
	return lamp.light_color.get_luminance() * lamp.light_energy / (1.0 + VERTEX_FALLOFF * near)


## The four most important point lights not drawn per pixel, as unity_4LightPos*, unity_4LightAtten0
## and unity_LightColor (UnityShaderVariables.cginc) in Unity's world; black where there are fewer.
func _play_vertex_lights(eye: Vector3) -> void:
	_vertex_lamps.fill(-1)
	for k in VERTEX_LIGHTS:
		var best := -1
		var best_score := 0.0
		for i in _lamps.size():
			if _lamp_taken[i] != 0 or _lamp_types[i] != POINT:
				continue
			var score := _lamp_score(_lamps[i], eye)
			if score > best_score:
				best = i
				best_score = score
		if best < 0:
			break
		_lamp_taken[best] = 1
		_vertex_lamps[k] = best
	var x := Vector4.ZERO
	var y := Vector4.ZERO
	var z := Vector4.ZERO
	var atten := Vector4.ZERO
	var changed := not _vertex_shown
	for k in VERTEX_LIGHTS:
		var color := Vector4.ZERO
		if _vertex_lamps[k] >= 0:
			var lamp := _lamps[_vertex_lamps[k]]
			var at := lamp.global_position
			x[k] = at.x
			y[k] = at.y
			z[k] = -at.z
			var reach := maxf(_lamp_range(lamp), 0.001)
			atten[k] = VERTEX_FALLOFF / (reach * reach)
			color = _light_linear(lamp.light_color, lamp.light_energy)
		if _vertex_colors[k] != color:
			_vertex_colors[k] = color
			changed = true
	if not changed and x == _vertex_x and y == _vertex_y and z == _vertex_z and atten == _vertex_atten:
		return
	_vertex_x = x
	_vertex_y = y
	_vertex_z = z
	_vertex_atten = atten
	_vertex_shown = true
	for m in _vertex_lit:
		_give_vertex_lights(m)


func _give_vertex_lights(m: ShaderMaterial) -> void:
	m.set_shader_parameter(VERTEX_X, _vertex_x)
	m.set_shader_parameter(VERTEX_Y, _vertex_y)
	m.set_shader_parameter(VERTEX_Z, _vertex_z)
	m.set_shader_parameter(VERTEX_ATTEN, _vertex_atten)
	m.set_shader_parameter(VERTEX_COLOR, _vertex_colors)


func _show_lamp(slot: int, lamp: Light3D) -> void:
	var color := Vector4.ZERO
	var place := Vector4(0.0, 0.0, 0.0, 1.0)
	var to_light := Projection.IDENTITY
	if lamp != null:
		color = _light_linear(lamp.light_color, lamp.light_energy)
		var at := lamp.global_position
		place = Vector4(at.x, at.y, -at.z, 1.0)
		to_light = _world_to_light(lamp)
	var shown: Array = _slot_shown[slot]
	if shown.is_empty():
		shown.resize(3)
	elif shown[0] == color and shown[1] == place and shown[2] == to_light:
		return
	shown[0] = color
	shown[1] = place
	shown[2] = to_light
	for m: ShaderMaterial in _slots[slot]:
		_give_light(m, shown)


static func _give_light(m: ShaderMaterial, shown: Array) -> void:
	m.set_shader_parameter(LIGHT_COLOR, shown[0])
	m.set_shader_parameter(LIGHT_PLACE, shown[1])
	m.set_shader_parameter(LIGHT_MATRIX, shown[2])


static func _lamp_range(lamp: Light3D) -> float:
	return (lamp as OmniLight3D).omni_range if lamp is OmniLight3D else (lamp as SpotLight3D).spot_range


## Unity's unity_WorldToLight (AutoLight.cginc): Unity's world into the light's frame, unscaled, over
## its range, so that dot(xyz, xyz) is the squared distance in ranges; a spot light's w also makes
## xy / w its cookie's place, within +-0.5 inside the cone. Unity's world is Kenbu's with z mirrored
## and the light's frame the glTF node's with x mirrored (content/space.gd).
static func _world_to_light(lamp: Light3D) -> Projection:
	var mirror_x := Basis(Vector3(-1.0, 0.0, 0.0), Vector3.UP, Vector3.BACK)
	var mirror_z := Basis(Vector3.RIGHT, Vector3.UP, Vector3(0.0, 0.0, -1.0))
	var at := lamp.global_position
	var frame := (mirror_z * lamp.global_basis.orthonormalized() * mirror_x).transposed()
	var shift := -(frame * Vector3(at.x, at.y, -at.z))
	var inv_reach := 1.0 / maxf(_lamp_range(lamp), 0.001)
	var r0 := Vector4(frame.x[0], frame.y[0], frame.z[0], shift[0]) * inv_reach
	var r1 := Vector4(frame.x[1], frame.y[1], frame.z[1], shift[1]) * inv_reach
	var r2 := Vector4(frame.x[2], frame.y[2], frame.z[2], shift[2]) * inv_reach
	var r3 := Vector4(0.0, 0.0, 0.0, 1.0)
	if lamp is SpotLight3D:
		r3 = r2 * (2.0 * tan(deg_to_rad((lamp as SpotLight3D).spot_angle)))
	return Projection(Vector4(r0.x, r1.x, r2.x, r3.x), Vector4(r0.y, r1.y, r2.y, r3.y),
		Vector4(r0.z, r1.z, r2.z, r3.z), Vector4(r0.w, r1.w, r2.w, r3.w))


## Unity's point light falloff by squared distance in ranges: 1 / (1 + 25 d^2), faded to 0 over the
## last part of the range (from 0.8 of it).
static func _falloff_texture() -> Texture2D:
	if _falloff == null:
		const SIZE: int = 256
		var image := Image.create_empty(SIZE, 1, false, Image.FORMAT_RGBA8)
		for x in SIZE:
			var d2 := (float(x) + 0.5) / SIZE
			var a := 1.0 / (1.0 + 25.0 * d2)
			if d2 > 0.64:
				a *= 1.0 - (d2 - 0.64) / 0.36
			if x == SIZE - 1:
				a = 0.0
			image.set_pixel(x, 0, Color(a, a, a, a))
		_falloff = ImageTexture.create_from_image(image)
	return _falloff


## A spot light's cookie when it has none: a disc, soft at its rim.
static func _cookie_texture() -> Texture2D:
	if _cookie == null:
		const SIZE: int = 64
		var image := Image.create_empty(SIZE, SIZE, false, Image.FORMAT_RGBA8)
		for y in SIZE:
			for x in SIZE:
				var r := Vector2((float(x) + 0.5) / SIZE - 0.5, (float(y) + 0.5) / SIZE - 0.5).length() * 2.0
				var a := clampf((1.0 - r) / 0.2, 0.0, 1.0)
				image.set_pixel(x, y, Color(a, a, a, a))
		_cookie = ImageTexture.create_from_image(image)
	return _cookie


# --- Material and global properties ---------------------------------------------------------------

func _list_passes() -> void:
	for built: Dictionary in model.materials:
		var m: Material = built.get("material")
		var owned := _owned(built)
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				var uniforms := _uniforms(m as ShaderMaterial)
				_passes.append([m, uniforms, owned])
				if uniforms.has(LIGHT_COLOR) or uniforms.has(LIGHT_PLACE):
					_lit.append(m as ShaderMaterial)
				if uniforms.has(SHADOW_RECEIVER) and int(built.get("queue", 2000)) <= OPAQUE_QUEUES:
					(m as ShaderMaterial).set_shader_parameter(SHADOW_RECEIVER, 1.0)
					_shadow_receivers.append(m as ShaderMaterial)
				for name: StringName in AMBIENT_START:
					if uniforms.has(name):
						(m as ShaderMaterial).set_shader_parameter(name, _shaped(AMBIENT_START[name], int(uniforms[name])))
			m = m.next_pass
		_add_caster(built)
	_make_light_slots()


## The uniforms of a built material that stand for its own properties.
static func _owned(built: Dictionary) -> Dictionary:
	var owned: Dictionary = {}
	var uniforms: Dictionary = built.get("uniforms", {})
	for unity: Variant in uniforms:
		owned[uniforms[unity]] = true
	return owned


static func _uniforms(material: ShaderMaterial) -> Dictionary:
	var out: Dictionary = {}
	for u: Dictionary in material.shader.get_shader_uniform_list():
		out[StringName(String(u.get("name", "")))] = int(u.get("type", TYPE_NIL))
	return out


func _make_channels() -> void:
	var by_key: Dictionary = {}
	for event in vivify.events:
		if event.kind != Vivify.Kind.MATERIAL and event.kind != Vivify.Kind.GLOBAL:
			continue
		var material: Material = null
		if event.kind == Vivify.Kind.MATERIAL:
			material = _material(event.asset)
			if material == null:
				_warn("Vivify: material not in the bundle, its properties not set: " + event.asset)
				continue
		for property in event.properties:
			if property.name == Vivify.VivifyPost.PIXEL_LIGHT_COUNT or _is_shadow_setting(property.name):
				continue
			var key := "%s|%s" % [event.asset if material != null else "*", property.name]
			var channel: Channel = by_key.get(key)
			if channel == null:
				channel = _channel(property, material)
				by_key[key] = channel
				if channel.targets.is_empty():
					_warn("Vivify: no shader in the bundle reads %s%s" % [property.name, "" if material != null else " as a global"])
				else:
					_channels.append(channel)
			channel.times.append(event.time)
			channel.durations.append(event.duration)
			channel.easings.append(event.easing)
			channel.properties.append(property)


func _material(asset: String) -> Material:
	var entry: Variant = (model.sidecar.get("by_path", {}) as Dictionary).get(asset)
	if not entry is Dictionary or not (entry as Dictionary).has("material"):
		return null
	var index := int(entry["material"])
	return model.materials[index].get("material") if index >= 0 and index < model.materials.size() else null


## The passes a property reaches: `material`'s that declare it, or for a global every pass that does.
func _channel(property: Vivify.Property, material: Material) -> Channel:
	var channel := Channel.new()
	channel.name = property.name
	channel.type = property.type
	var family: Array = Materials.family_uniform(property.name)
	for pass_entry: Array in _passes:
		var uniforms: Dictionary = pass_entry[1]
		var uname := property.name
		var kind := ""
		if not uniforms.has(uname):
			# A material Kenbu builds from one of its own families names its uniforms its own way.
			if family.is_empty() or not uniforms.has(family[0]):
				continue
			uname = family[0]
			kind = family[1]
		if material != null and not _in_chain(material, pass_entry[0]):
			continue
		# Shader.SetGlobal* reaches only what no material property sets: a property the shader declares
		# always has its material's value.
		if material == null and (pass_entry[2] as Dictionary).has(uname):
			continue
		var pass_material: ShaderMaterial = pass_entry[0]
		channel.targets.append([pass_material, uniforms[uname], uname, kind])
		channel.originals.append(pass_material.get_shader_parameter(uname))
		for copy: ShaderMaterial in _copies.get(pass_material, []):
			channel.targets.append([copy, uniforms[uname], uname, kind])
			channel.originals.append(pass_material.get_shader_parameter(uname))
	return channel


static func _in_chain(first: Material, wanted: Material) -> bool:
	var m := first
	while m != null:
		if m == wanted:
			return true
		m = m.next_pass
	return false


## The latest event at `t` sets the property: a constant at once, a curve over its duration with its
## easing (MaterialPropertyManager / AnimateProperty coroutine). Before the first, the bundle's value.
func _play(channel: Channel, t: float) -> void:
	var k := channel.times.bsearch(t, false) - 1
	var value: Variant = null
	if k < 0:
		if channel.cursor == -1 and channel.shown == null:
			return
		channel.cursor = -1
		channel.shown = null
		channel.ended = false
		for i in channel.targets.size():
			(channel.targets[i][0] as ShaderMaterial).set_shader_parameter(channel.targets[i][2], channel.originals[i])
		return
	var property := channel.properties[k]
	if property.points == null:
		if k == channel.cursor:
			return
		channel.ended = true
		value = property.value
	else:
		var duration := channel.durations[k]
		var u := clampf((t - channel.times[k]) / duration, 0.0, 1.0) if duration > 0.0 else 1.0
		if k == channel.cursor and channel.ended:
			return
		channel.ended = u >= 1.0
		u = Easing.apply(channel.easings[k], u)
		var points := property.points as Points
		if property.type == Vivify.Type.FLOAT:
			value = points.sample_float(u)
		else:
			value = points.sample_color(u)
	channel.cursor = k
	if value == channel.shown:
		return
	channel.shown = value
	for target: Array in channel.targets:
		(target[0] as ShaderMaterial).set_shader_parameter(target[2], _target_value(value, target))


## A channel's value as target [pass, type, uniform, conversion] takes it.
static func _target_value(value: Variant, target: Array) -> Variant:
	if String(target[3]).is_empty():
		return _shaped(value, int(target[1]))
	return Materials.family_value(_shaped(value, TYPE_VECTOR4), String(target[3]))


static func _shaped(value: Variant, type: int) -> Variant:
	var v := Vector4.ZERO
	if value is float:
		v = Vector4(value, 0.0, 0.0, 0.0)
	elif value is Color:
		var c: Color = value
		v = Vector4(c.r, c.g, c.b, c.a)
	elif value is Vector4:
		v = value
	match type:
		TYPE_FLOAT:
			return v.x
		TYPE_INT:
			return int(v.x)
		TYPE_BOOL:
			return v.x != 0.0
		TYPE_VECTOR2:
			return Vector2(v.x, v.y)
		TYPE_VECTOR3:
			return Vector3(v.x, v.y, v.z)
		TYPE_COLOR:
			return Color(v.x, v.y, v.z, v.w)
	return v


# --- Object prefabs: notes, chains, bombs, cut pieces --------------------------------------------

## The key of a look's copies in a colour.
static func _look_key(look: int, color: int) -> int:
	return look * 2 + clampi(color, 0, 1)


## Makes the copies of every look the map's objects take, in both colours, so play makes none.
func _gather_looks() -> void:
	var map := _build_map
	var wanted: Dictionary = {}
	var assigned := PackedFloat64Array()
	for entry in vivify.object_prefabs:
		if assigned.is_empty() or assigned[assigned.size() - 1] != entry.time:
			assigned.append(entry.time)
	for note in map.notes + map.fake_notes:
		var target := Vivify.Target.CHAIN_HEADS if note.chain_head else (
			Vivify.Target.ANY_DIRECTION if note.cut == Beatmap.Cut.ANY else Vivify.Target.COLOR_NOTES)
		_want(wanted, target, note.tracks, note.time, note.color, assigned)
		_want(wanted, Vivify.DEBRIS_OF[target], note.tracks, note.time, note.color, assigned)
	for link in map.chain_links + map.fake_chain_links:
		_want(wanted, Vivify.Target.CHAIN_LINKS, link.tracks, link.time, link.color, assigned)
		_want(wanted, Vivify.Target.CHAIN_LINK_DEBRIS, link.tracks, link.time, link.color, assigned)
	for bomb in map.bombs + map.fake_bombs:
		_want(wanted, Vivify.Target.BOMBS, bomb.tracks, bomb.time, 0, assigned)
	_look_queue = wanted.keys()


## The looks an object of `target` at `time` may take: at its time, and around each assignment in
## the LOOK_LEAD before it (`assigned`, the assignments' times in order).
func _want(wanted: Dictionary, target: int, tracks: PackedInt32Array, time: float, color: int,
		assigned: PackedFloat64Array) -> void:
	if tracks.is_empty():
		return
	_want_look(wanted, vivify.look_for(target, tracks, time), color)
	var k := assigned.bsearch(time - LOOK_LEAD)
	while k < assigned.size() and assigned[k] <= time:
		_want_look(wanted, vivify.look_for(target, tracks, assigned[k]), color)
		_want_look(wanted, vivify.look_for(target, tracks, assigned[k] - 1e-4), color)
		k += 1


func _want_look(wanted: Dictionary, look: int, color: int) -> void:
	if look >= 0:
		wanted[_look_key(look, color)] = true


## A look's copy in `color`: each of its prefabs, every material its own with the colour where its
## shader reads one (MaterialPropertyBlock _Color, NoteColorizer), and reached by the material events
## as the shared bundle material would be. Null when none of its prefabs is in the bundle.
func _make_look(look: int, color: Color, layer: int, of_object: bool = true) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Look%d" % look
	var passes: Array[ShaderMaterial] = []
	for asset in vivify.look(look).assets:
		var copy := _copy(asset)
		if copy == null:
			_warn("Vivify: object prefab not in the bundle, the game's own shown: " + asset)
			continue
		# Instantiated under the object, the prefab keeps its root's local pose (Object.Instantiate
		# with a parent), which the bundle's sabers use to stand their mesh up and size it.
		copy.transform = Transform3D(Space.TURN, Vector3.ZERO) * _prefab(asset).transform
		_on_layer(copy, layer)
		holder.add_child(copy)
	if holder.get_child_count() == 0:
		holder.free()
		return null
	_own_materials(holder, color, passes)
	holder.set_meta(PASSES, passes)
	if of_object:
		_bind_look_animators(holder)
	return holder


## Gives every mesh under `node` its own copy of its materials, `color` as _Color, each pass adopted
## by the property channels of the pass it copies.
func _own_materials(node: Node, color: Color, passes: Array[ShaderMaterial]) -> void:
	var mesh := node as MeshInstance3D
	if mesh != null and mesh.mesh != null:
		for k in mesh.mesh.get_surface_count():
			var m := mesh.get_surface_override_material(k)
			if m == null:
				continue
			var own := m.duplicate(true) as Material
			var source := m
			var copied := own
			while copied != null:
				if copied is ShaderMaterial:
					passes.append(copied as ShaderMaterial)
					_adopt(source, copied as ShaderMaterial)
				copied = copied.next_pass
				source = source.next_pass if source != null else null
			Translated.set_parameter(own, NOTE_COLOR, color)
			mesh.set_surface_override_material(k, own)
	for child in node.get_children():
		_own_materials(child, color, passes)


## `copy` is drawn as `source` is: the channels that set `source` set it too.
func _adopt(source: Material, copy: ShaderMaterial) -> void:
	var list: Array = _copies.get(source, [])
	list.append(copy)
	_copies[source] = list
	if _making:
		_made.append(copy)
	if post != null:
		post.adopt_reader(source, copy)
	if _slot_of.has(source):
		var slot := int(_slot_of[source])
		(_slots[slot] as Array).append(copy)
		var shown: Array = _slot_shown[slot]
		if not shown.is_empty():
			_give_light(copy, shown)
	if source is ShaderMaterial and _vertex_lit.has(source as ShaderMaterial):
		_vertex_lit.append(copy)
		if _vertex_shown:
			_give_vertex_lights(copy)
	if source is ShaderMaterial and _lit.has(source as ShaderMaterial):
		_lit.append(copy)
		if _sun_color.x >= 0.0:
			copy.set_shader_parameter(LIGHT_COLOR, _sun_color)
			copy.set_shader_parameter(LIGHT_PLACE, _sun_place)
	for channel in _channels:
		for k in channel.targets.size():
			var target: Array = channel.targets[k]
			if target[0] == source:
				channel.targets.append([copy, target[1], target[2], target[3]])
				channel.originals.append(channel.originals[k])
				if channel.shown != null:
					copy.set_shader_parameter(target[2], _target_value(channel.shown, target))
				break


func _make_look_pool(key: int, ahead: int = NOTES_AHEAD) -> void:
	var look := key / 2
	var layer := Layers.DEBRIS if _is_debris(look) else Layers.NOTES
	var prototype := _make_look(look, _colors[key % 2], layer)
	_look_prototypes[key] = prototype
	var pool: Array[Node3D] = []
	if prototype != null:
		for i in ahead:
			pool.append(_clone(prototype, _colors[key % 2]))
	_look_pools[key] = pool


func _is_debris(look: int) -> bool:
	for entry in vivify.object_prefabs:
		if entry.target >= Vivify.Target.NOTE_DEBRIS and entry.target <= Vivify.Target.CHAIN_LINK_DEBRIS \
				and vivify.look(look).assets.has(entry.asset):
			return true
	return false


## Another copy of a look's prototype, with materials of its own.
func _clone(prototype: Node3D, color: Color) -> Node3D:
	var copy := prototype.duplicate() as Node3D
	var passes: Array[ShaderMaterial] = []
	_own_materials(copy, color, passes)
	copy.set_meta(PASSES, passes)
	_bind_look_animators(copy)
	return copy


## Whether `look` shows anything: some prefab of it is in the bundle.
func has_look(look: int, color: int) -> bool:
	if _finished:
		return false
	var key := _look_key(look, color)
	if not _look_prototypes.has(key):
		# Not made ahead: made in play, so only as many as fly.
		_make_look_pool(key, 0)
	return _look_prototypes[key] != null


## Whether `look` hides the game's own look: it does unless one of the object's tracks keeps null,
## or none of its prefabs is in the bundle (Vivify assigns a null pool then).
func look_hides(look: int, color: int) -> bool:
	return vivify.look(look).hide_original and has_look(look, color)


## A copy of `look` in `color` for an object in flight or a cut piece; give it back with `give_look`.
func take_look(look: int, color: int) -> Node3D:
	if not has_look(look, color):
		return null
	var key := _look_key(look, color)
	var pool: Array[Node3D] = _look_pools[key]
	var copy: Node3D = pool.pop_back() if not pool.is_empty() else _clone(_look_prototypes[key], _colors[clampi(color, 0, 1)])
	if not (copy.get_meta(LOOK_PLAYERS, NO_PLAYERS) as Array).is_empty():
		for player: Animator in copy.get_meta(LOOK_PLAYERS):
			player.reset()
		_animated_looks[copy] = _now()
	return copy


func give_look(look: int, color: int, node: Node3D) -> void:
	_animated_looks.erase(node)
	var key := _look_key(look, color)
	if not _finished and _look_pools.has(key):
		(_look_pools[key] as Array[Node3D]).append(node)
	else:
		node.queue_free()


## The game's per-object values on a copy's materials, as Beat Saber's MaterialPropertyBlock gives
## the note's renderers to the prefab (MpbControllerHijacker, NoteMaterialProperties): the dissolve
## as _Cutout, the arrow's as _ArrowCutout (0 whole, 1 gone).
static func set_look_cutout(node: Node3D, cutout: float, arrow_cutout: float) -> void:
	for m: ShaderMaterial in node.get_meta(PASSES, NO_PASSES):
		m.set_shader_parameter(&"_Cutout", cutout)
		m.set_shader_parameter(&"_ArrowCutout", arrow_cutout)


## A cut piece's plane (NoteDebris.Init: the cut in the piece's local frame, kept where
## dot(p, n) + w >= 0) and how far it has faded (_Cutout, 0 to 1 over its life).
static func set_look_cut(node: Node3D, plane: Vector4, cutout: float) -> void:
	for m: ShaderMaterial in node.get_meta(PASSES, NO_PASSES):
		m.set_shader_parameter(&"_CutPlane", plane)
		m.set_shader_parameter(&"_Cutout", cutout)


## The Animators of a look's copy, bound to its own materials: a renderer they animate gets copies,
## which take the place of the ones `set_look_cutout` sets.
func _bind_look_animators(holder: Node3D) -> void:
	var passes: Array[ShaderMaterial] = holder.get_meta(PASSES, [] as Array[ShaderMaterial])
	var adopt := func(source: Material, copy: ShaderMaterial) -> void:
		_adopt(source, copy)
		var at := passes.find(source as ShaderMaterial)
		if at >= 0:
			passes[at] = copy
	var players: Array = []
	for child in holder.get_children():
		if not child.has_meta(ASSET):
			continue
		var asset := String(child.get_meta(ASSET))
		var entry: Variant = (model.sidecar.get("by_path", {}) as Dictionary).get(asset)
		if not entry is Dictionary or not (entry as Dictionary).has("prefab"):
			continue
		for template: Animator.Template in Animator.templates_for(_animation, int(entry["prefab"]), _prefab(asset)):
			players.append(Animator.play(template, child as Node3D, adopt))
	holder.set_meta(LOOK_PLAYERS, players)


## PrefabPool.Spawn: an object's prefab Animators start over (Rebind, Update(0.01)) when it takes the
## prefab, then run at the song's pace (AnimatorSyncController).
func _animate_looks(t: float) -> void:
	for copy: Node3D in _animated_looks:
		var local := t - float(_animated_looks[copy]) + 0.01
		for player: Animator in copy.get_meta(LOOK_PLAYERS):
			if local < player.time() - 1e-6:
				player.reset()
			player.advance(local - player.time())
			player.apply()


# --- Sabers and trails ----------------------------------------------------------------------------

## The play's blades (game/blade.gd), whose looks AssignObjectPrefab "saber" changes.
func take_blades(blades: Array) -> void:
	_blades = blades
	_saber_shown = [-2, -2]
	_trail_shown = [-2, -2]
	_follow_sabers(_now())


func _follow_sabers(t: float) -> void:
	for blade: Node in _blades:
		if not is_instance_valid(blade):
			continue
		var hand := clampi(int(blade.get(&"hand")), 0, 1)
		var look := _at(_saber_timelines[hand], t)
		if look != _saber_shown[hand]:
			_saber_shown[hand] = look
			_show_saber(blade, hand, look)
		var trail := _at(_trail_timelines[hand], t)
		if trail != _trail_shown[hand]:
			_trail_shown[hand] = trail
			_show_trails(blade, hand, trail)


static func _at(timeline: Array, t: float) -> int:
	var look := -1
	for step: Array in timeline:
		if float(step[0]) > t:
			break
		look = int(step[1])
	return look


## SaberModelControllerHijacker: the prefabs hang at the saber's root, each renderer's _Color the
## saber's colour (SetSaberManyColor), and the game's saber is hidden unless the set keeps null.
func _show_saber(blade: Node, hand: int, look: int) -> void:
	_release(_saber_parts[hand])
	var node: Node3D = null
	var hide := false
	var players_before := _players.size()
	_begin_making()
	if look >= 0:
		node = _make_look(look, _colors[hand], Layers.BLADES, false)
		hide = node != null and vivify.look(look).hide_original
		if node != null:
			_start_animators(node, vivify.look(look).assets, _now())
	_saber_parts[hand] = [_players.slice(players_before), _end_making()]
	blade.call(&"show_vivify_saber", node, hide)


## FollowedSaberTrail: a trail of the bundle's material from the blade's base along
## trailBottomPos..trailTopPos (Unity's saber frame), `trailDuration` long, _Color the saber's.
func _show_trails(blade: Node, hand: int, look: int) -> void:
	_release(_trail_parts[hand])
	_begin_making()
	var trails: Array = []
	var hide := false
	if look >= 0:
		hide = vivify.look(look).hide_original
		for e in vivify.look(look).entries:
			var entry := vivify.object_prefabs[e]
			var material := _material(entry.asset)
			if material == null:
				_warn("Vivify: trail material not in the bundle, the game's trail shown: " + entry.asset)
				hide = false
				continue
			var own := material.duplicate(true) as Material
			Translated.set_parameter(own, NOTE_COLOR, _colors[hand])
			var copied := own
			var source := material
			while copied != null:
				if copied is ShaderMaterial:
					_adopt(source, copied as ShaderMaterial)
				copied = copied.next_pass
				source = source.next_pass if source != null else null
			var trail := SaberTrail.new()
			trail.setup(entry.seconds, own, float(entry.samples), entry.granularity)
			trail.color = _colors[hand]
			trail.layers = Layers.BLADES
			# Unity's saber frame (+Z along the blade) in Kenbu's (-Z along it).
			trails.append([trail, Vector3(entry.top.x, entry.top.y, -entry.top.z),
				Vector3(entry.bottom.x, entry.bottom.y, -entry.bottom.z)])
	_trail_parts[hand] = [[], _end_making()]
	blade.call(&"show_vivify_trails", trails, hide)


func _begin_making() -> void:
	_made = []
	_making = true


func _end_making() -> Array:
	_making = false
	var made := _made
	_made = []
	return made


## Stops what a saber or trail no longer shown made: its Animators, and its material copies in the
## property channels, the main light and the global textures.
func _release(parts: Array) -> void:
	for entry: Array in parts[0]:
		_players.erase(entry)
	for copy: ShaderMaterial in parts[1]:
		_copies.erase(copy)
		for source: Material in _copies:
			(_copies[source] as Array).erase(copy)
		for channel in _channels:
			for k in range(channel.targets.size() - 1, -1, -1):
				if channel.targets[k][0] == copy:
					channel.targets.remove_at(k)
					channel.originals.remove_at(k)
		_lit.erase(copy)
		_vertex_lit.erase(copy)
		for slot: Array in _slots:
			slot.erase(copy)
		if post != null:
			post.forget_reader(copy)
	parts[0] = []
	parts[1] = []


# --- Animators -----------------------------------------------------------------------------------

## The Animators of `asset`'s copy start at `start` (InstantiatePrefab's time, or the saber's), owned by
## instance `owner` (-1: always shown).
func _start_animators_of(copy: Node3D, asset: String, start: float, owner: int) -> void:
	var entry: Variant = (model.sidecar.get("by_path", {}) as Dictionary).get(asset)
	if not entry is Dictionary or not (entry as Dictionary).has("prefab"):
		return
	var prefab := int(entry["prefab"])
	for template: Animator.Template in Animator.templates_for(_animation, prefab, _prefab(asset)):
		_players.append([Animator.play(template, copy, _adopt), start, owner, [], 0, 0])


func _start_animators(holder: Node3D, _assets: PackedStringArray, start: float) -> void:
	for child in holder.get_children():
		if child.has_meta(ASSET):
			_start_animators_of(child as Node3D, String(child.get_meta(ASSET)), start, -1)


## SetAnimatorProperty events go to the players of the instances placed with their id.
func _bind_animator_events() -> void:
	for event in vivify.events:
		if event.kind != Vivify.Kind.ANIMATOR:
			continue
		var reached := false
		for entry: Array in _players:
			var owner := int(entry[2])
			if owner >= 0 and _instance_ids[owner].has(event.ids[0]) and _starts[owner] <= event.time:
				(entry[3] as Array).append(event)
				reached = true
		if not reached:
			_warn("Vivify: SetAnimatorProperty on %s, which has no animator then" % event.ids[0])


## Animator time is song time since the prefab was placed (AnimatorSyncController sets the Animator's
## speed to the song's pace); seeking back replays it from its start. An event with a duration sets
## its curve through it and its last point once it is over (SetAnimatorProperty.cs: Interpolate(1)
## when startTime + duration < songTime), however the frames fall. Per player: [4] the next event
## to start, [5] the first that may still be running.
func _animate(t: float) -> void:
	for entry: Array in _players:
		var player: Animator = entry[0]
		var owner := int(entry[2])
		if owner >= 0 and _shown[owner] == 0:
			continue
		var start := float(entry[1])
		var local := t - start
		if local < 0.0:
			continue
		if local < player.time() - 1e-6:
			player.reset()
			entry[4] = 0
			entry[5] = 0
		var events: Array = entry[3]
		var next := int(entry[4])
		while next < events.size() and (events[next] as Vivify.Event).time <= t:
			var event: Vivify.Event = events[next]
			player.advance(event.time - start - player.time())
			_set_animator(player, event, minf(t, event.time + event.duration))
			next += 1
		entry[4] = next
		var settled := int(entry[5])
		var running_before := false
		for k in range(settled, next):
			var running: Vivify.Event = events[k]
			var end := running.time + running.duration
			if running.duration > 0.0:
				_set_animator(player, running, minf(t, end))
			if t < end and running.duration > 0.0:
				running_before = true
			elif not running_before:
				settled = k + 1
		entry[5] = settled
		player.advance(local - player.time())
		player.apply()


## SetAnimatorProperty.SetAnimatorProperties at song time `t`: constants at once, curves sampled
## through the event's duration and easing (a bool is on at 1 and above).
func _set_animator(player: Animator, event: Vivify.Event, t: float) -> void:
	for property in event.animator_properties:
		var value: Variant = property.value
		if property.points != null:
			var u := clampf((t - event.time) / event.duration, 0.0, 1.0) if event.duration > 0.0 else 1.0
			value = (property.points as Points).sample_float(Easing.apply(event.easing, u))
		match property.type:
			Vivify.AnimatorType.BOOL:
				value = (float(value) >= 1.0) if not value is bool else value
			Vivify.AnimatorType.INTEGER:
				value = int(value)
			Vivify.AnimatorType.TRIGGER:
				value = bool(value)
			_:
				value = float(value)
		player.set_parameter(property.name, value)


func _warn(text: String) -> void:
	if not warnings.has(text):
		warnings.append(text)
