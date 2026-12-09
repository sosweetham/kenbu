## Vivify's custom events in a v3 difficulty (github.com/Aeroluna/Vivify, MIT; heckdocs "Vivify"),
## read on the loader's worker into what game/vivify/ plays: the map's own Unity asset bundle
## (`bundle*.vivify` beside the info file) gives prefabs and materials by asset path, and the events
## place prefabs, drive their materials and replace the game's notes with prefabs. Times are seconds,
## positions Godot space (z negated), rotations through Points.unity_euler, as maps/chroma.gd reads
## Heck's. Material values stay as Unity uploads them: translated shaders compute in Unity's world.
##
## What Kenbu does not play is counted in `skipped` (event or key -> count) and named in the beatmap's
## warnings; the rest of the map plays.
extends RefCounted

const Beatmap = preload("res://maps/beatmap.gd")
const Points = preload("res://maps/points.gd")
const Easing = preload("res://maps/easing.gd")
const Tempo = preload("res://maps/tempo.gd")
const VivifyPost = preload("res://maps/vivify_post.gd")

const CAPABILITY: String = "Vivify"
## Bundle files by the key the info's `_assetBundle` checksum uses, in the order Kenbu tries them:
## the Windows builds carry Direct3D 11 programs, which tools/kenbu-shader translates (Vivify
## AssetBundleManager.cs names the files).
const BUNDLE_KEYS: PackedStringArray = ["windows2019", "windows2021"]
const BUNDLE_FILES: PackedStringArray = ["bundleWindows2019.vivify", "bundleWindows2021.vivify"]

enum Kind { INSTANTIATE, DESTROY, MATERIAL, GLOBAL, ANIMATOR }
## Vivify's property types (MaterialProperty.cs MaterialPropertyType).
enum Type { FLOAT, COLOR, VECTOR, TEXTURE, KEYWORD }
const TYPES: Dictionary = {
	"Float": Type.FLOAT, "Color": Type.COLOR, "Vector": Type.VECTOR, "Texture": Type.TEXTURE,
	"Keyword": Type.KEYWORD,
}
## What AssignObjectPrefab gives a prefab to (AssignObjectPrefab.cs, NotePrefabManager.cs,
## DebrisPrefabManager.cs, SaberPrefabManager.cs): notes (dots apart), chain heads and links, bombs,
## the cut pieces of notes, chain heads and links, and each hand's saber and trail.
enum Target { COLOR_NOTES, ANY_DIRECTION, CHAIN_HEADS, CHAIN_LINKS, BOMBS, NOTE_DEBRIS, CHAIN_HEAD_DEBRIS,
	CHAIN_LINK_DEBRIS, LEFT_SABER, RIGHT_SABER, LEFT_TRAIL, RIGHT_TRAIL }
## The object keys of AssignObjectPrefab, and the debris target of each (-1: none).
const TARGETS: Dictionary = {
	"colorNotes": Target.COLOR_NOTES, "burstSliders": Target.CHAIN_HEADS,
	"burstSliderElements": Target.CHAIN_LINKS, "bombNotes": Target.BOMBS,
}
## Dots break into the colour notes' pieces (DebrisPrefabManager: by gameplay type, Normal for both).
const DEBRIS_OF: Dictionary = {
	Target.COLOR_NOTES: Target.NOTE_DEBRIS, Target.ANY_DIRECTION: Target.NOTE_DEBRIS, Target.CHAIN_HEADS: Target.CHAIN_HEAD_DEBRIS,
	Target.CHAIN_LINKS: Target.CHAIN_LINK_DEBRIS,
}
## A saber's `type` (SaberPrefabInfo.SaberType flags).
const SABER_TYPES: Dictionary = {"Left": 1, "Right": 2, "Both": 3}
## Vivify's animator property types (AnimatorProperty.cs AnimatorPropertyType).
enum AnimatorType { BOOL, FLOAT, INTEGER, TRIGGER }
const ANIMATOR_TYPES: Dictionary = {
	"Bool": AnimatorType.BOOL, "Float": AnimatorType.FLOAT, "Integer": AnimatorType.INTEGER,
	"Trigger": AnimatorType.TRIGGER,
}
## FollowedSaberTrail.InitProperties' defaults: the trail runs from the blade's base 1 m along it,
## 0.4 s long.
const TRAIL_TOP: Vector3 = Vector3(0.0, 0.0, 1.0)
const TRAIL_SECONDS: float = 0.4
## FollowedSaberTrail.InitProperties: a trail's samples a second and cross-sections unless the map
## sets trailSamplingFrequency and trailGranularity.
const TRAIL_SAMPLES: int = 50
const TRAIL_GRANULARITY: int = 60
## Events Vivify has that Kenbu does not play: none, now that post-processing (maps/vivify_post.gd)
## and Animators (game/vivify/animator.gd) are played.
const UNPLAYED: PackedStringArray = []


## A material or global property an event sets: a constant (`value`) or, with a duration, a curve
## (`points`).
class Property:
	extends RefCounted
	var name: StringName = &""
	var type: int = Type.FLOAT
	## float, Color, Vector4, String (a texture's name) or bool (a keyword), when constant.
	var value: Variant = null
	## Points.Kind.FLOAT or COLOR (a vector is four numbers too), or null.
	var points: RefCounted = null


class Event:
	extends RefCounted
	var kind: int = Kind.INSTANTIATE
	var beat: float = 0.0
	var time: float = 0.0
	var duration: float = 0.0
	var easing: int = 0
	## The asset path, lower case as the bundle's container lists it.
	var asset: String = ""
	## InstantiatePrefab's id, DestroyObject's ids.
	var ids: PackedStringArray = PackedStringArray()
	var tracks: PackedInt32Array = PackedInt32Array()
	var position: Vector3 = Vector3.ZERO
	var local_position: Vector3 = Vector3.ZERO
	var rotation: Quaternion = Quaternion.IDENTITY
	var local_rotation: Quaternion = Quaternion.IDENTITY
	var scale: Vector3 = Vector3.ONE
	var has_position: bool = false
	var has_local_position: bool = false
	var has_rotation: bool = false
	var has_local_rotation: bool = false
	var has_scale: bool = false
	var properties: Array[Property] = []
	## SetAnimatorProperty's.
	var animator_properties: Array[AnimatorProperty] = []


## A SetAnimatorProperty parameter: a constant (`value`: bool or float) or, with a duration, a curve.
class AnimatorProperty:
	extends RefCounted
	var name: StringName = &""
	var type: int = AnimatorType.FLOAT
	var value: Variant = null
	## Points.Kind.FLOAT, or null.
	var points: RefCounted = null


## One AssignObjectPrefab assignment to one target: from `time` on, `asset` (empty for null, the
## game's own look) joins the prefabs of `target` on `tracks` (none for a saber or trail), or
## replaces them unless `additive` (loadMode). Trails carry their placement.
class ObjectPrefab:
	extends RefCounted
	var time: float = 0.0
	## Place in the file, which orders assignments at the same time.
	var order: int = 0
	var target: int = Target.COLOR_NOTES
	var tracks: PackedInt32Array = PackedInt32Array()
	var asset: String = ""
	var additive: bool = false
	var top: Vector3 = TRAIL_TOP
	var bottom: Vector3 = Vector3.ZERO
	var seconds: float = TRAIL_SECONDS
	var samples: int = TRAIL_SAMPLES
	var granularity: int = TRAIL_GRANULARITY


## What an object shows: the prefabs (asset paths, sorted; for a trail, indices of the ObjectPrefab
## entries that carry them) and whether the game's own look is hidden, which it is when one of the
## object's tracks holds no null (BeatmapObjectPrefabManager.Spawn).
class Look:
	extends RefCounted
	var assets: PackedStringArray = PackedStringArray()
	var entries: PackedInt32Array = PackedInt32Array()
	var hide_original: bool = false


## Info `_assetBundle` checksums by key ("windows2019" -> CRC-32), or empty when the info has none.
var checksums: Dictionary = {}
## The song folder, where the bundles are.
var folder: String = ""
## Events in time order (stable), AssignObjectPrefab entries apart.
var events: Array[Event] = []
var object_prefabs: Array[ObjectPrefab] = []
## Blits, screen textures, cameras and camera properties (maps/vivify_post.gd).
var post: VivifyPost = null
## Every distinct look objects take (`look_for`), shared by index.
var looks: Array[Look] = []
## The times of AssignObjectPrefab events for notes, bombs and chains, sorted: objects in flight
## then take their look again (NotePrefabManager.RefreshObjects).
var assign_times: PackedFloat64Array = PackedFloat64Array()
## What is not played: "Blit" -> 1, "AssignObjectPrefab saber" -> 2, ...
var skipped: Dictionary = {}
## Set by game/vivify/bundle.gd once the bundle is read: the content/model.gd, or null with `problem`.
var model: RefCounted = null
var problem: String = ""

var _tempo: Tempo = null
var _points: Callable = Callable()
var _track_index: Dictionary = {}
var _look_index: Dictionary = {}
## `looks` grows from the spawner's plan on a worker and from the scene on the main thread.
var _look_lock: Mutex = Mutex.new()


## Reads `events` (the v3 `customEvents` list) for `beatmap`. `points` is maps/chroma.gd's
## `points(raw, kind, unit, position)`, which knows the file's named point definitions.
static func read(raw_events: Variant, beatmap: Beatmap, folder_: String, checksums_: Dictionary,
		points: Callable) -> RefCounted:
	var vivify := new()
	vivify.folder = folder_
	vivify.checksums = checksums_
	vivify._tempo = beatmap.tempo
	vivify._points = points
	for i in beatmap.track_names.size():
		vivify._track_index[beatmap.track_names[i]] = i
	vivify.post = VivifyPost.new(vivify._seconds, vivify._beat_seconds, vivify._tracks, vivify._skip)
	if raw_events is Array:
		for item: Variant in raw_events:
			if item is Dictionary:
				vivify._read_event(item)
	vivify.post.seal()
	vivify.events.sort_custom(func(a: Event, b: Event) -> bool: return a.time < b.time)
	vivify.object_prefabs.sort_custom(func(a: ObjectPrefab, b: ObjectPrefab) -> bool:
		return a.time < b.time or (a.time == b.time and a.order < b.order))
	for entry in vivify.object_prefabs:
		if entry.target < Target.LEFT_SABER and not vivify.assign_times.has(entry.time):
			vivify.assign_times.append(entry.time)
	return vivify


## Whether the song folder `in_folder` holds a bundle Kenbu reads. A Vivify map without one shows
## none of its scene, only the Chroma room it builds for it, often black: the download lost it.
static func has_bundle(in_folder: String) -> bool:
	for file in BUNDLE_FILES:
		if FileAccess.file_exists(in_folder.path_join(file)):
			return true
	return false


## The bundle file to read and the checksum the info gives it (-1 for none), or ["", -1] when the
## folder holds none Kenbu can read.
func bundle_file() -> Array:
	for i in BUNDLE_FILES.size():
		var path := folder.path_join(BUNDLE_FILES[i])
		if FileAccess.file_exists(path):
			return [path, int(checksums.get(BUNDLE_KEYS[i], -1))]
	return ["", -1]


## The look (index into `looks`) an object of `target` on `tracks` takes when it spawns at `time`,
## or -1 when it keeps the game's own look only. Per track the prefab set starts as {null}; a Single
## assignment empties it first, then the asset (or null) joins it (PrefabDictionary.AddPrefabPool).
## The object shows every prefab of every one of its tracks' sets.
func look_for(target: int, tracks: PackedInt32Array, time: float) -> int:
	if tracks.is_empty():
		return -1
	var assets := PackedStringArray()
	var hide := false
	for track in tracks:
		var set := PackedStringArray()
		var has_null := true
		var touched := false
		for entry in object_prefabs:
			if entry.time > time:
				break
			if entry.target != target or not entry.tracks.has(track):
				continue
			touched = true
			if not entry.additive:
				set.clear()
				has_null = false
			if entry.asset.is_empty():
				has_null = true
			elif not set.has(entry.asset):
				set.append(entry.asset)
		if not touched:
			continue
		hide = hide or not has_null
		for a in set:
			if not assets.has(a):
				assets.append(a)
	return _look(assets, PackedInt32Array(), hide)


## A saber's or trail's looks over the song (`hand` 0 left, 1 right): [time, look] in time order, the
## first from 0 (-1: the game's own). PrefabList keeps one set for the hand, starting as {null}.
func hand_timeline(target: int) -> Array:
	var out: Array = [[0.0, -1]]
	var assets := PackedStringArray()
	var entries := PackedInt32Array()
	var has_null := true
	for i in object_prefabs.size():
		var entry := object_prefabs[i]
		if entry.target != target:
			continue
		if not entry.additive:
			assets.clear()
			entries.clear()
			has_null = false
		if entry.asset.is_empty():
			has_null = true
		elif target == Target.LEFT_TRAIL or target == Target.RIGHT_TRAIL:
			entries.append(i)
		elif not assets.has(entry.asset):
			assets.append(entry.asset)
		var look := _look(assets, entries, not has_null)
		if (out.back() as Array)[0] == entry.time:
			out.back()[1] = look
		else:
			out.append([entry.time, look])
	return out


## Look `index`, safe beside a worker adding looks.
func look(index: int) -> Look:
	_look_lock.lock()
	var found := looks[index]
	_look_lock.unlock()
	return found


func _look(assets: PackedStringArray, entries: PackedInt32Array, hide: bool) -> int:
	if assets.is_empty() and entries.is_empty() and not hide:
		return -1
	var sorted := assets.duplicate()
	sorted.sort()
	var key := "%s|%s|%s" % [hide, ",".join(sorted), entries]
	_look_lock.lock()
	var index: int = _look_index.get(key, -1)
	if index < 0:
		var look := Look.new()
		look.assets = sorted
		look.entries = entries
		look.hide_original = hide
		looks.append(look)
		index = looks.size() - 1
		_look_index[key] = index
	_look_lock.unlock()
	return index


## Lines for the beatmap's warnings: what is skipped, with counts.
func skipped_lines() -> PackedStringArray:
	var out := PackedStringArray()
	var keys: Array = skipped.keys()
	keys.sort()
	for key: String in keys:
		out.append("Vivify: %s not played (%d)" % [key, skipped[key]])
	return out


func _skip(what: String) -> void:
	skipped[what] = int(skipped.get(what, 0)) + 1


func _read_event(raw: Dictionary) -> void:
	var type: Variant = raw.get("t")
	var data: Variant = raw.get("d")
	var beat: Variant = raw.get("b", 0.0)
	if not (type is String and data is Dictionary and beat is float):
		return
	match type:
		"InstantiatePrefab":
			_instantiate(data, beat)
		"DestroyObject":
			var event := _event(Kind.DESTROY, beat)
			event.ids = _names(data.get("id"))
			if not event.ids.is_empty():
				events.append(event)
		"SetMaterialProperty":
			_set_properties(Kind.MATERIAL, data, beat)
		"SetGlobalProperty":
			_set_properties(Kind.GLOBAL, data, beat)
		"AssignObjectPrefab":
			_assign_prefab(data, beat)
		"SetRenderingSettings":
			var settings := VivifyPost.rendering_settings(data, _skip)
			if not settings.is_empty():
				var global: Dictionary = data.duplicate()
				global["properties"] = settings
				_set_properties(Kind.GLOBAL, global, beat)
		"SetAnimatorProperty":
			_set_animator(data, beat)
		_:
			if post.read(type, data, beat):
				# A Blit's properties are set on its material over its duration (ApplyPostProcessing.cs).
				if type == "Blit" and data.get("asset") is String and data.get("properties") is Array:
					_set_properties(Kind.MATERIAL, data, beat)
			elif UNPLAYED.has(type):
				_skip(type)


func _seconds(beat: float) -> float:
	return _tempo.seconds(beat) if _tempo != null else beat


## A length in beats at `beat` as seconds: Vivify divides by the BPM where the event fires.
func _beat_seconds(beat: float, beats: float) -> float:
	return 60.0 * beats / _tempo.bpm_at(beat) if _tempo != null else beats


func _event(kind: int, beat: float) -> Event:
	var event := Event.new()
	event.kind = kind
	event.beat = beat
	event.time = _tempo.seconds(beat) if _tempo != null else beat
	return event


func _instantiate(data: Dictionary, beat: float) -> void:
	var event := _event(Kind.INSTANTIATE, beat)
	event.asset = _asset(data.get("asset"))
	if event.asset.is_empty():
		return
	if data.get("id") is String:
		event.ids = PackedStringArray([data["id"]])
	event.tracks = _tracks(data.get("track"))
	var value: Variant = _vector3(data.get("position"))
	if value != null:
		event.position = Vector3(value.x, value.y, -value.z)
		event.has_position = true
	value = _vector3(data.get("localPosition"))
	if value != null:
		event.local_position = Vector3(value.x, value.y, -value.z)
		event.has_local_position = true
	value = _vector3(data.get("rotation"))
	if value != null:
		event.rotation = Points.unity_euler(value)
		event.has_rotation = true
	value = _vector3(data.get("localRotation"))
	if value != null:
		event.local_rotation = Points.unity_euler(value)
		event.has_local_rotation = true
	value = _vector3(data.get("scale"))
	if value != null:
		event.scale = value
		event.has_scale = true
	if data.has("parentTrack"):
		_skip("InstantiatePrefab parentTrack")
	events.append(event)


func _set_properties(kind: int, data: Dictionary, beat: float) -> void:
	var event := _event(kind, beat)
	if kind == Kind.MATERIAL:
		event.asset = _asset(data.get("asset"))
		if event.asset.is_empty():
			return
	var duration: Variant = data.get("duration")
	if duration is float and _tempo != null:
		event.duration = 60.0 * float(duration) / _tempo.bpm_at(beat)
	var easing: Variant = data.get("easing")
	if easing is String:
		event.easing = maxi(Easing.parse(easing), 0)
	var list: Variant = data.get("properties")
	if not list is Array:
		return
	for item: Variant in list:
		if not item is Dictionary:
			continue
		var property := _property(item, event.duration > 0.0)
		if property != null:
			event.properties.append(property)
	if not event.properties.is_empty():
		events.append(event)


## A property entry, or null when Vivify could not set it or Kenbu does not: a texture (render
## textures are not made) or a keyword (a translated shader is one compiled variant).
func _property(item: Dictionary, animated: bool) -> Property:
	var id: Variant = item.get("id")
	var type: Variant = TYPES.get(item.get("type"), -1)
	if not id is String or type < 0:
		return null
	var property := Property.new()
	property.name = StringName(id)
	property.type = type
	var raw: Variant = item.get("value")
	match property.type:
		Type.TEXTURE:
			_skip("texture properties")
			return null
		Type.KEYWORD:
			_skip("keyword properties")
			return null
		Type.FLOAT:
			if raw is float:
				property.value = raw
				return property
		_:
			if raw is Array and (raw as Array).size() >= 3 and (raw as Array).all(func(x: Variant) -> bool: return x is float):
				var a: Array = raw
				var w: float = a[3] if a.size() >= 4 else (1.0 if property.type == Type.COLOR else 0.0)
				property.value = Color(a[0], a[1], a[2], w) if property.type == Type.COLOR else Vector4(a[0], a[1], a[2], w)
				return property
	# A point definition: its name or a list of points, sampled over the event's duration (Vivify
	# reads one even without a duration and then takes its end).
	var kind := Points.Kind.FLOAT if property.type == Type.FLOAT else Points.Kind.COLOR
	var points: Variant = _points.call(raw, kind, 1.0, false) if _points.is_valid() else null
	if not points is RefCounted:
		return null
	property.points = points
	if not animated:
		property.value = _end_of(points, property.type)
		property.points = null
	return property


static func _end_of(points: Points, type: int) -> Variant:
	if type == Type.FLOAT:
		return points.sample_float(1.0)
	var c := points.sample_color(1.0)
	return c if type == Type.COLOR else Vector4(c.r, c.g, c.b, c.a)


func _assign_prefab(data: Dictionary, beat: float) -> void:
	var additive: bool = data.get("loadMode") == "Additive"
	var time := _tempo.seconds(beat) if _tempo != null else beat
	for key: String in data:
		if key == "loadMode":
			continue
		if not data[key] is Dictionary:
			_skip("AssignObjectPrefab " + key)
			continue
		var entry: Dictionary = data[key]
		if key == "saber":
			_assign_saber(entry, time, additive)
			continue
		if not TARGETS.has(key):
			_skip("AssignObjectPrefab " + key)
			continue
		var target: int = TARGETS[key]
		var tracks := _tracks(entry.get("track"))
		if tracks.is_empty():
			_skip("AssignObjectPrefab without a known track")
			continue
		# An absent key assigns nothing; null assigns the game's own look (AssignObjectPrefabData).
		if entry.has("asset"):
			_add_prefab(target, tracks, entry["asset"], additive, time)
		if entry.has("debrisAsset"):
			if DEBRIS_OF.has(target):
				_add_prefab(DEBRIS_OF[target], tracks, entry["debrisAsset"], additive, time)
			else:
				_skip("AssignObjectPrefab %s debrisAsset" % key)
		if entry.has("anyDirectionAsset") and target == Target.COLOR_NOTES:
			_add_prefab(Target.ANY_DIRECTION, tracks, entry["anyDirectionAsset"], additive, time)


func _assign_saber(entry: Dictionary, time: float, additive: bool) -> void:
	var hands: int = SABER_TYPES.get(entry.get("type"), 0)
	if hands == 0:
		_skip("AssignObjectPrefab saber without a type")
		return
	for hand in 2:
		if hands & (1 << hand) == 0:
			continue
		if entry.has("asset"):
			_add_prefab(Target.LEFT_SABER + hand, PackedInt32Array(), entry["asset"], additive, time)
		if entry.has("trailAsset"):
			var trail := _add_prefab(Target.LEFT_TRAIL + hand, PackedInt32Array(), entry["trailAsset"], additive, time)
			if trail == null:
				continue
			var top: Variant = _vector3(entry.get("trailTopPos"))
			var bottom: Variant = _vector3(entry.get("trailBottomPos"))
			if top != null:
				trail.top = top
			if bottom != null:
				trail.bottom = bottom
			if entry.get("trailDuration") is float:
				trail.seconds = entry["trailDuration"]
			if entry.get("trailSamplingFrequency") is float:
				trail.samples = int(entry["trailSamplingFrequency"])
			if entry.get("trailGranularity") is float:
				trail.granularity = int(entry["trailGranularity"])


func _add_prefab(target: int, tracks: PackedInt32Array, asset: Variant, additive: bool, time: float) -> ObjectPrefab:
	if not (asset == null or asset is String):
		return null
	var prefab := ObjectPrefab.new()
	prefab.time = time
	prefab.order = object_prefabs.size()
	prefab.target = target
	prefab.tracks = tracks
	prefab.asset = _asset(asset)
	prefab.additive = additive
	object_prefabs.append(prefab)
	return prefab


## SetAnimatorProperty (SetAnimatorProperty.cs): on the Animators of the prefab placed with `id`.
func _set_animator(data: Dictionary, beat: float) -> void:
	var event := _event(Kind.ANIMATOR, beat)
	if not data.get("id") is String:
		return
	event.ids = PackedStringArray([data["id"]])
	var duration: Variant = data.get("duration")
	if duration is float and _tempo != null:
		event.duration = 60.0 * float(duration) / _tempo.bpm_at(beat)
	var easing: Variant = data.get("easing")
	if easing is String:
		event.easing = maxi(Easing.parse(easing), 0)
	var list: Variant = data.get("properties")
	if not list is Array:
		return
	for item: Variant in list:
		if not item is Dictionary or not (item as Dictionary).get("id") is String:
			continue
		var type: int = ANIMATOR_TYPES.get((item as Dictionary).get("type"), -1)
		if type < 0:
			continue
		var property := AnimatorProperty.new()
		property.name = StringName(String(item["id"]))
		property.type = type
		var raw: Variant = item.get("value")
		if raw is bool or raw is float:
			property.value = raw
		elif type != AnimatorType.TRIGGER:
			var points: Variant = _points.call(raw, Points.Kind.FLOAT, 1.0, false) if _points.is_valid() else null
			if not points is RefCounted:
				continue
			if event.duration > 0.0:
				property.points = points
			else:
				property.value = (points as Points).sample_float(1.0)
		else:
			continue
		event.animator_properties.append(property)
	if not event.animator_properties.is_empty():
		events.append(event)


## Unity's container keys are lower case (AssetBundle.LoadAsset matches without case).
static func _asset(value: Variant) -> String:
	return String(value).to_lower() if value is String else ""


static func _names(value: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if value is String:
		out.append(value)
	elif value is Array:
		for item: Variant in value:
			if item is String:
				out.append(item)
	return out


func _tracks(value: Variant) -> PackedInt32Array:
	var out := PackedInt32Array()
	for name in _names(value):
		var index: int = _track_index.get(name, -1)
		if index >= 0 and not out.has(index):
			out.append(index)
	return out


static func _vector3(value: Variant) -> Variant:
	if value is Array and (value as Array).size() >= 3:
		var a: Array = value
		if a[0] is float and a[1] is float and a[2] is float:
			return Vector3(a[0], a[1], a[2])
	return null
