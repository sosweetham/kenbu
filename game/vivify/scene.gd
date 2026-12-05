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
const Lighting = preload("res://game/vivify/lighting.gd")
const Materials = preload("res://content/materials.gd")

const TRANSFORMS: PackedInt32Array = [Beatmap.Property.POSITION, Beatmap.Property.LOCAL_POSITION,
	Beatmap.Property.ROTATION, Beatmap.Property.LOCAL_ROTATION, Beatmap.Property.SCALE]
## The stages of the build (`build_some`), in order.
enum Stage { PREPARE, INSTANCES, CHANNELS, NOTES, DONE }

## Note prefabs made ahead per kind and colour; more are made only if more fly at once.
const NOTES_AHEAD: int = 12
## Every scene playing is in it (spectator/scenery.gd keeps the desktop camera out of its walls).
const GROUP: StringName = &"kenbu_vivify_scene"
## The note colour property Vivify sets on a note prefab's materials (NoteColorizer, heckdocs
## "AssignObjectPrefab").
const NOTE_COLOR: StringName = &"_Color"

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
var _rests: Array[Transform3D] = []
var _tracked: PackedInt32Array = PackedInt32Array()
## Property channels: one per (target, property name), each with its events in time order.
var _channels: Array[Channel] = []
## Every material pass the bundle made, with its uniforms and those of them that are its material's
## properties: [ShaderMaterial, {name: Variant.Type}, {name: true}].
var _passes: Array = []
## Note prefabs: key -> prototype and pool (`_note_key`).
var _note_prototypes: Dictionary = {}
var _note_pools: Dictionary = {}
var _colors: PackedColorArray = PackedColorArray([Color.RED, Color.BLUE])
## Where `build_some` is: its stage, the next event or note prefab entry in it, and the beatmap
## (for the tracks) until the build is done.
var _stage: int = Stage.DONE
var _build_at: int = 0
var _build_map: Beatmap = null
## InstantiatePrefab id -> the instances it made, while the instances are made.
var _by_id: Dictionary = {}
var _lighting: Lighting = null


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
					_lighting = Lighting.new()
					_lighting.prepare(model, vivify)
					for w in _lighting.warnings:
						_warn(w)
					_list_passes()
					_tracks = _tracks_of(_build_map)
					_next_stage()
			Stage.INSTANCES:
				if _build_at < vivify.events.size():
					_make_instance(vivify.events[_build_at])
					_build_at += 1
				else:
					_by_id.clear()
					_lighting.collect(_pivots)
					_next_stage()
			Stage.CHANNELS:
				_make_channels()
				_next_stage()
			Stage.NOTES:
				# Per entry: left and right, each an arrow and a dot.
				if _build_at < vivify.object_prefabs.size() * 4:
					_make_note_prototype(_build_at / 4, (_build_at / 2) % 2, _build_at % 2 == 1)
					_build_at += 1
				else:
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
	if _lighting != null:
		_lighting.advance(t)


## Puts every material back as the bundle had it and frees the instances: the model is kept for a
## retry (game/vivify/bundle.gd).
func finish() -> void:
	for channel in _channels:
		for k in channel.targets.size():
			var target: Array = channel.targets[k]
			(target[0] as ShaderMaterial).set_shader_parameter(target[2], channel.originals[k])
	_channels.clear()
	if get_parent() != null:
		get_parent().remove_child(self)
	queue_free()


func instance_count() -> int:
	return _pivots.size()


## The pivot of instance `index`, in creation order.
func instance(index: int) -> Node3D:
	return _pivots[index]


func channel_count() -> int:
	return _channels.size()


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
	copy.visible = true
	copy.transform = Transform3D(Space.TURN, Vector3.ZERO)
	_on_layer(copy, Layers.WORLD | Layers.VIVIFY_LIT)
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
			var turn := turned.basis.get_rotation_quaternion()
			var size := turned.basis.get_scale()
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
			_rests.append(pivot.transform)
			_instance_tracks.append(event.tracks)
			_starts.append(event.time)
			_ends.append(INF)
			_shown.append(0)
			if not event.tracks.is_empty():
				_tracked.append(index)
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
	var rest := _rests[index]
	var place := rest.origin
	var turn := rest.basis.get_rotation_quaternion()
	var size := rest.basis.get_scale()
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
		var owned: Dictionary = {}
		for unity: Variant in (built.get("uniforms", {}) as Dictionary):
			owned[built.uniforms[unity]] = true
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				_passes.append([m, _uniforms(m as ShaderMaterial), owned])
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
		var shaped: Variant = _shaped(value, int(target[1]))
		if not String(target[3]).is_empty():
			shaped = Materials.family_value(_shaped(value, TYPE_VECTOR4), String(target[3]))
		(target[0] as ShaderMaterial).set_shader_parameter(target[2], shaped)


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


# --- Note prefabs ---------------------------------------------------------------------------------

## The key of a note prefab: AssignObjectPrefab entry, colour, dot or arrow.
static func _note_key(prefab: int, color: int, any_direction: bool) -> int:
	return prefab * 4 + color * 2 + (1 if any_direction else 0)


## The prototype and pool of entry `p`'s note prefab in `color`, a dot or an arrow (`_note_key`).
func _make_note_prototype(p: int, color: int, dot: bool) -> void:
	var entry := vivify.object_prefabs[p]
	var asset := entry.any_direction_asset if dot and not entry.any_direction_asset.is_empty() else entry.asset
	var copy := _copy(asset)
	if copy == null:
		if not asset.is_empty():
			_warn("Vivify: note prefab not in the bundle, Kenbu's note shown: " + asset)
		return
	_on_layer(copy, Layers.NOTES)
	_colour_note(copy, _colors[color])
	var key := _note_key(p, color, dot)
	_note_prototypes[key] = copy
	var pool: Array[Node3D] = []
	for i in NOTES_AHEAD:
		pool.append(copy.duplicate() as Node3D)
	_note_pools[key] = pool


## Each material of the copy made its own, with the note colour where its shader reads one.
static func _colour_note(node: Node, color: Color) -> void:
	var mesh := node as MeshInstance3D
	if mesh != null and mesh.mesh != null:
		for s in mesh.mesh.get_surface_count():
			var m := mesh.get_surface_override_material(s)
			if m == null:
				continue
			var own := m.duplicate(true) as Material
			Translated.set_parameter(own, NOTE_COLOR, color)
			mesh.set_surface_override_material(s, own)
	for child in node.get_children():
		_colour_note(child, color)


## Whether AssignObjectPrefab entry `prefab` has a look for this note (game/spawner.gd asks before
## `take_note`).
func has_note(prefab: int, color: int, any_direction: bool) -> bool:
	return _note_prototypes.has(_note_key(prefab, color, any_direction))


## A note prefab for an object in flight; give it back with `give_note`.
func take_note(prefab: int, color: int, any_direction: bool) -> Node3D:
	var key := _note_key(prefab, color, any_direction)
	var pool: Array[Node3D] = _note_pools.get(key, [] as Array[Node3D])
	if not pool.is_empty():
		return pool.pop_back()
	var prototype: Node3D = _note_prototypes.get(key)
	return prototype.duplicate() as Node3D if prototype != null else null


func give_note(prefab: int, color: int, any_direction: bool, node: Node3D) -> void:
	var key := _note_key(prefab, color, any_direction)
	if _note_pools.has(key):
		(_note_pools[key] as Array[Node3D]).append(node)
	else:
		node.queue_free()


func _exit_tree() -> void:
	for key: int in _note_pools:
		for node: Node3D in _note_pools[key]:
			if node.get_parent() == null:
				node.queue_free()
	_note_pools.clear()
	for key: int in _note_prototypes:
		(_note_prototypes[key] as Node3D).queue_free()
	_note_prototypes.clear()


func _warn(text: String) -> void:
	if not warnings.has(text):
		warnings.append(text)
