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

const TRANSFORMS: PackedInt32Array = [Beatmap.Property.POSITION, Beatmap.Property.LOCAL_POSITION,
	Beatmap.Property.ROTATION, Beatmap.Property.LOCAL_ROTATION, Beatmap.Property.SCALE]
## The stages of the build (`build_some`), in order.
enum Stage { PREPARE, INSTANCES, CHANNELS, NOTES, DONE }

## Copies of each look made ahead per colour; more are made only if more fly at once.
const NOTES_AHEAD: int = 12
## Every scene playing is in it (spectator/scenery.gd keeps the desktop camera out of its walls).
const GROUP: StringName = &"kenbu_vivify_scene"
## The note colour property Vivify sets on a note prefab's materials (NoteColorizer, heckdocs
## "AssignObjectPrefab").
const NOTE_COLOR: StringName = &"_Color"
## A look's copy keeps its own material passes under this meta (`set_look_cutout`).
const PASSES: StringName = &"kenbu_vivify_passes"
## The asset a copy was made from.
const ASSET: StringName = &"kenbu_vivify_asset"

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
## Every material pass the bundle made, with its uniforms: [ShaderMaterial, {name: Variant.Type}].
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


## One property on a set of materials, as SetMaterialProperty and SetGlobalProperty events leave it.
class Channel:
	extends RefCounted
	var name: StringName = &""
	var type: int = Vivify.Type.FLOAT
	## [ShaderMaterial pass, Variant.Type of its uniform].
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
					_list_passes()
					_tracks = _tracks_of(_build_map)
					_animation = Animator.Library.new(model)
					for hand in 2:
						_saber_timelines[hand] = vivify.hand_timeline(Vivify.Target.LEFT_SABER + hand)
						_trail_timelines[hand] = vivify.hand_timeline(Vivify.Target.LEFT_TRAIL + hand)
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
	for i in _pivots.size():
		var shows := 1 if t >= _starts[i] and t < _ends[i] else 0
		if shows != _shown[i]:
			_shown[i] = shows
			_pivots[i].visible = shows == 1
	_tracks.advance(t)
	for i in _tracked:
		if _tracks.any_changed(_instance_tracks[i]):
			_follow(i)
	for channel in _channels:
		_play(channel, t)
	_animate(t)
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
			(target[0] as ShaderMaterial).set_shader_parameter(channel.name, channel.originals[k])
	_channels.clear()
	if post != null:
		post.finish()
	_players.clear()
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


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


# --- Material and global properties ---------------------------------------------------------------

func _list_passes() -> void:
	for built: Dictionary in model.materials:
		var m: Material = built.get("material")
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				_passes.append([m, _uniforms(m as ShaderMaterial)])
			m = m.next_pass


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
			var key := "%s|%s" % [event.asset if material != null else "*", property.name]
			var channel: Channel = by_key.get(key)
			if channel == null:
				channel = _channel(property, material)
				by_key[key] = channel
				if channel.targets.is_empty():
					_warn("Vivify: no shader in the bundle reads %s" % property.name)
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
	for pass_entry: Array in _passes:
		var uniforms: Dictionary = pass_entry[1]
		if not uniforms.has(property.name):
			continue
		if material != null and not _in_chain(material, pass_entry[0]):
			continue
		var pass_material: ShaderMaterial = pass_entry[0]
		channel.targets.append([pass_material, uniforms[property.name]])
		channel.originals.append(pass_material.get_shader_parameter(property.name))
		for copy: ShaderMaterial in _copies.get(pass_material, []):
			channel.targets.append([copy, uniforms[property.name]])
			channel.originals.append(pass_material.get_shader_parameter(property.name))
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
			(channel.targets[i][0] as ShaderMaterial).set_shader_parameter(channel.name, channel.originals[i])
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
		(target[0] as ShaderMaterial).set_shader_parameter(channel.name, _shaped(value, int(target[1])))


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
	for note in map.notes + map.fake_notes:
		var target := Vivify.Target.CHAIN_HEADS if note.chain_head else (
			Vivify.Target.ANY_DIRECTION if note.cut == Beatmap.Cut.ANY else Vivify.Target.COLOR_NOTES)
		_want(wanted, vivify.look_for(target, note.tracks, note.time), note.color)
		_want(wanted, vivify.look_for(Vivify.DEBRIS_OF[target], note.tracks, note.time), note.color)
	for link in map.chain_links + map.fake_chain_links:
		_want(wanted, vivify.look_for(Vivify.Target.CHAIN_LINKS, link.tracks, link.time), link.color)
		_want(wanted, vivify.look_for(Vivify.Target.CHAIN_LINK_DEBRIS, link.tracks, link.time), link.color)
	for bomb in map.bombs + map.fake_bombs:
		_want(wanted, vivify.look_for(Vivify.Target.BOMBS, bomb.tracks, bomb.time), 0)
	_look_queue = wanted.keys()


func _want(wanted: Dictionary, look: int, color: int) -> void:
	if look >= 0:
		wanted[_look_key(look, color)] = true


## A look's copy in `color`: each of its prefabs, every material its own with the colour where its
## shader reads one (MaterialPropertyBlock _Color, NoteColorizer), and reached by the material events
## as the shared bundle material would be. Null when none of its prefabs is in the bundle.
func _make_look(look: int, color: Color, layer: int) -> Node3D:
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
	for channel in _channels:
		for k in channel.targets.size():
			if channel.targets[k][0] == source:
				channel.targets.append([copy, channel.targets[k][1]])
				channel.originals.append(channel.originals[k])
				if channel.shown != null:
					copy.set_shader_parameter(channel.name, _shaped(channel.shown, int(channel.targets[k][1])))
				break


func _make_look_pool(key: int) -> void:
	var look := key / 2
	var layer := Layers.DEBRIS if _is_debris(look) else Layers.NOTES
	var prototype := _make_look(look, _colors[key % 2], layer)
	_look_prototypes[key] = prototype
	var pool: Array[Node3D] = []
	if prototype != null:
		for i in NOTES_AHEAD:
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
	return copy


## Whether `look` shows anything: some prefab of it is in the bundle.
func has_look(look: int, color: int) -> bool:
	var key := _look_key(look, color)
	if not _look_prototypes.has(key):
		_make_look_pool(key)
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
	if not pool.is_empty():
		return pool.pop_back()
	return _clone(_look_prototypes[key], _colors[clampi(color, 0, 1)])


func give_look(look: int, color: int, node: Node3D) -> void:
	var key := _look_key(look, color)
	if _look_pools.has(key):
		(_look_pools[key] as Array[Node3D]).append(node)
	else:
		node.queue_free()


## The game's per-object values on a copy's materials, as Beat Saber's MaterialPropertyBlock gives
## the note's renderers to the prefab (MpbControllerHijacker, NoteMaterialProperties): the dissolve
## as _Cutout, the arrow's as _ArrowCutout (0 whole, 1 gone).
static func set_look_cutout(node: Node3D, cutout: float, arrow_cutout: float) -> void:
	for m: ShaderMaterial in node.get_meta(PASSES, [] as Array[ShaderMaterial]):
		m.set_shader_parameter(&"_Cutout", cutout)
		m.set_shader_parameter(&"_ArrowCutout", arrow_cutout)


## A cut piece's plane (NoteDebris.Init: the cut in the piece's local frame, kept where
## dot(p, n) + w >= 0) and how far it has faded (_Cutout, 0 to 1 over its life).
static func set_look_cut(node: Node3D, plane: Vector4, cutout: float) -> void:
	for m: ShaderMaterial in node.get_meta(PASSES, [] as Array[ShaderMaterial]):
		m.set_shader_parameter(&"_CutPlane", plane)
		m.set_shader_parameter(&"_Cutout", cutout)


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
	var node: Node3D = null
	var hide := false
	if look >= 0:
		node = _make_look(look, _colors[hand], Layers.BLADES)
		hide = node != null and vivify.look(look).hide_original
		if node != null:
			_start_animators(node, vivify.look(look).assets, _now())
	blade.call(&"show_vivify_saber", node, hide)


## FollowedSaberTrail: a trail of the bundle's material from the blade's base along
## trailBottomPos..trailTopPos (Unity's saber frame), `trailDuration` long, _Color the saber's.
func _show_trails(blade: Node, hand: int, look: int) -> void:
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
			trail.setup(entry.seconds, own)
			trail.color = _colors[hand]
			trail.layers = Layers.BLADES
			# Unity's saber frame (+Z along the blade) in Kenbu's (-Z along it).
			trails.append([trail, Vector3(entry.top.x, entry.top.y, -entry.top.z),
				Vector3(entry.bottom.x, entry.bottom.y, -entry.bottom.z)])
	blade.call(&"show_vivify_trails", trails, hide)


# --- Animators -----------------------------------------------------------------------------------

## The Animators of `asset`'s copy start at `start` (InstantiatePrefab's time, or the saber's), owned by
## instance `owner` (-1: always shown).
func _start_animators_of(copy: Node3D, asset: String, start: float, owner: int) -> void:
	var entry: Variant = (model.sidecar.get("by_path", {}) as Dictionary).get(asset)
	if not entry is Dictionary or not (entry as Dictionary).has("prefab"):
		return
	var prefab := int(entry["prefab"])
	for template: Animator.Template in Animator.templates_for(_animation, prefab, _prefab(asset)):
		_players.append([Animator.play(template, copy), start, owner, [], 0])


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
## speed to the song's pace); seeking back replays it from its start.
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
		var events: Array = entry[3]
		var next := int(entry[4])
		while next < events.size() and (events[next] as Vivify.Event).time <= t:
			var event: Vivify.Event = events[next]
			player.advance(event.time - start - player.time())
			_set_animator(player, event, event.time)
			next += 1
		entry[4] = next
		for k in next:
			var running: Vivify.Event = events[k]
			if running.duration > 0.0 and t < running.time + running.duration:
				_set_animator(player, running, t)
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
