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

const CAPABILITY: String = "Vivify"
## Bundle files by the key the info's `_assetBundle` checksum uses, in the order Kenbu tries them:
## the Windows builds carry Direct3D 11 programs, which tools/kenbu-shader translates (Vivify
## AssetBundleManager.cs names the files).
const BUNDLE_KEYS: PackedStringArray = ["windows2019", "windows2021"]
const BUNDLE_FILES: PackedStringArray = ["bundleWindows2019.vivify", "bundleWindows2021.vivify"]

enum Kind { INSTANTIATE, DESTROY, MATERIAL, GLOBAL, RENDERING }
## Vivify's property types (MaterialProperty.cs MaterialPropertyType).
enum Type { FLOAT, COLOR, VECTOR, TEXTURE, KEYWORD }
const TYPES: Dictionary = {
	"Float": Type.FLOAT, "Color": Type.COLOR, "Vector": Type.VECTOR, "Texture": Type.TEXTURE,
	"Keyword": Type.KEYWORD,
}
## AssignObjectPrefab's object kinds (AssignObjectPrefab.cs): notes, chain heads and links, bombs and
## sabers. Kenbu plays the notes'.
enum Target { COLOR_NOTES, CHAIN_HEADS, CHAIN_LINKS, BOMBS, SABERS }
const TARGETS: Dictionary = {
	"colorNotes": Target.COLOR_NOTES, "burstSliders": Target.CHAIN_HEADS,
	"burstSliderElements": Target.CHAIN_LINKS, "bombNotes": Target.BOMBS, "saber": Target.SABERS,
}
## The RenderSettings keys of SetRenderingSettings Kenbu plays (game/vivify/lighting.gd): Unity's
## ambient light, which translated shaders read. Fog, skybox, sun, reflections and the quality and XR
## settings are counted as not played.
const RENDER_SETTINGS: PackedStringArray = ["ambientMode", "ambientIntensity", "ambientLight", "ambientSkyColor",
	"ambientEquatorColor", "ambientGroundColor"]
## Events Vivify has that Kenbu does not play.
const UNPLAYED: PackedStringArray = ["Blit", "CreateCamera", "CreateScreenTexture", "SetCameraProperty",
	"SetAnimatorProperty", "DeclareCullingTexture", "DeclareRenderTexture", "DestroyTexture"]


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


## One AssignObjectPrefab entry: from `time` on, objects of `target` on `tracks` show `asset`
## (`any_direction_asset` for a dot note) instead of, or with (`additive`), the game's look.
class ObjectPrefab:
	extends RefCounted
	var time: float = 0.0
	var target: int = Target.COLOR_NOTES
	var tracks: PackedInt32Array = PackedInt32Array()
	var asset: String = ""
	var any_direction_asset: String = ""
	var debris_asset: String = ""
	var additive: bool = false


## Info `_assetBundle` checksums by key ("windows2019" -> CRC-32), or empty when the info has none.
var checksums: Dictionary = {}
## The song folder, where the bundles are.
var folder: String = ""
## Events in time order (stable), AssignObjectPrefab entries apart.
var events: Array[Event] = []
var object_prefabs: Array[ObjectPrefab] = []
## What is not played: "Blit" -> 1, "AssignObjectPrefab saber" -> 2, ...
var skipped: Dictionary = {}
## Set by game/vivify/bundle.gd once the bundle is read: the content/model.gd, or null with `problem`.
var model: RefCounted = null
var problem: String = ""

var _tempo: Tempo = null
var _points: Callable = Callable()
var _track_index: Dictionary = {}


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
	if raw_events is Array:
		for item: Variant in raw_events:
			if item is Dictionary:
				vivify._read_event(item)
	vivify.events.sort_custom(func(a: Event, b: Event) -> bool: return a.time < b.time)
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


## The AssignObjectPrefab entry a note on `tracks` that appears at `time` shows, or -1: the latest
## assignment before it on one of its tracks (AssignObjectPrefab.cs keeps one per track). Latest
## by time, then by place in the file: Heck does not ask for customEvents in time order.
func prefab_for(tracks: PackedInt32Array, time: float) -> int:
	var found := -1
	if tracks.is_empty():
		return found
	for p in object_prefabs.size():
		var entry := object_prefabs[p]
		if entry.time > time or (found >= 0 and entry.time < object_prefabs[found].time):
			continue
		for track in tracks:
			if entry.tracks.has(track):
				found = p
				break
	return found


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
			_rendering(data, beat)
		_:
			if UNPLAYED.has(type):
				_skip(type)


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


## SetRenderingSettings (SetRenderingSettings.cs): each `renderSettings` key Kenbu plays as a property
## named for it, a constant or a curve over the duration, as SetMaterialProperty's are.
func _rendering(data: Dictionary, beat: float) -> void:
	var event := _event(Kind.RENDERING, beat)
	var duration: Variant = data.get("duration")
	if duration is float and _tempo != null:
		event.duration = 60.0 * float(duration) / _tempo.bpm_at(beat)
	var easing: Variant = data.get("easing")
	if easing is String:
		event.easing = maxi(Easing.parse(easing), 0)
	for group: String in data:
		if group in ["duration", "easing"]:
			continue
		if group != "renderSettings" or not data[group] is Dictionary:
			_skip("SetRenderingSettings " + group)
			continue
		var settings: Dictionary = data[group]
		for key: String in settings:
			if not RENDER_SETTINGS.has(key):
				_skip("SetRenderingSettings " + key)
				continue
			var raw: Variant = settings[key]
			var color := key.ends_with("Color") or key == "ambientLight"
			var property := _property({"id": key, "type": "Color" if color else "Float", "value": raw}, event.duration > 0.0)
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
	for key: String in data:
		if key == "loadMode":
			continue
		if not TARGETS.has(key) or not data[key] is Dictionary:
			_skip("AssignObjectPrefab " + key)
			continue
		var target: int = TARGETS[key]
		var entry: Dictionary = data[key]
		if target != Target.COLOR_NOTES:
			_skip("AssignObjectPrefab " + key)
			continue
		var prefab := ObjectPrefab.new()
		prefab.time = _tempo.seconds(beat) if _tempo != null else beat
		prefab.target = target
		prefab.tracks = _tracks(entry.get("track"))
		prefab.asset = _asset(entry.get("asset"))
		prefab.any_direction_asset = _asset(entry.get("anyDirectionAsset"))
		prefab.debris_asset = _asset(entry.get("debrisAsset"))
		prefab.additive = additive
		if not prefab.debris_asset.is_empty():
			_skip("AssignObjectPrefab debrisAsset")
		if prefab.tracks.is_empty():
			_skip("AssignObjectPrefab without a known track")
			continue
		object_prefabs.append(prefab)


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
