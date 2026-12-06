## Vivify's camera and post-processing events in a v3 difficulty (github.com/Aeroluna/Vivify, MIT;
## the files named are its classes), read for game/vivify/post.gd: Blit (ApplyPostProcessing.cs,
## ApplyPostProcessingData), CreateScreenTexture (DeclareRenderTexture.cs, CreateScreenTextureData)
## and DestroyTexture, CreateCamera (DeclareCullingTexture.cs, CreateCameraData) and
## SetCameraProperty (SetCameraProperty.cs, CameraProperty). SetRenderingSettings becomes global
## properties in maps/vivify.gd (`rendering_settings` here). Times are seconds.
extends RefCounted

## PostProcessingOrder, in the order a frame meets them.
enum Order { BEFORE_SKYBOX, AFTER_SKYBOX, BEFORE_OPAQUE, AFTER_OPAQUE, BEFORE_ALPHA, AFTER_ALPHA,
	BEFORE_MAIN_EFFECT, AFTER_MAIN_EFFECT }
const ORDERS: Dictionary = {
	"BeforeSkybox": Order.BEFORE_SKYBOX, "AfterSkybox": Order.AFTER_SKYBOX,
	"BeforeOpaque": Order.BEFORE_OPAQUE, "AfterOpaque": Order.AFTER_OPAQUE,
	"BeforeAlpha": Order.BEFORE_ALPHA, "AfterAlpha": Order.AFTER_ALPHA,
	"BeforeMainEffect": Order.BEFORE_MAIN_EFFECT, "AfterMainEffect": Order.AFTER_MAIN_EFFECT,
}
## The camera's own image as a blit's source or destination (VivifyController CAMERA_TARGET).
const MAIN: String = "_Main"
## Unity's FilterMode.
enum Filter { POINT, BILINEAR, TRILINEAR }
const FILTERS: Dictionary = {"Point": Filter.POINT, "Bilinear": Filter.BILINEAR, "Trilinear": Filter.TRILINEAR}
## Unity's CameraClearFlags.
enum Clear { SKYBOX = 1, SOLID_COLOR = 2, DEPTH = 3, NOTHING = 4 }
const CLEARS: Dictionary = {"Skybox": Clear.SKYBOX, "SolidColor": Clear.SOLID_COLOR, "Color": Clear.SOLID_COLOR,
	"Depth": Clear.DEPTH, "Nothing": Clear.NOTHING}
## Unity's DepthTextureMode flags.
const DEPTH_MODES: Dictionary = {"None": 0, "Depth": 1, "DepthNormals": 2, "MotionVectors": 4}

## SetRenderingSettings' renderSettings Kenbu plays, as the Unity globals the translated shaders read
## (UnityShaderVariables.cginc), and qualitySettings.pixelLightCount and SHADOW_SETTINGS, as globals
## that game/vivify/scene.gd reads. The rest of renderSettings, qualitySettings and xrSettings have no
## counterpart in Kenbu's renderer and are counted as not played.
const AMBIENT_SKY: Array[StringName] = [&"unity_AmbientSky"]
const AMBIENT_EQUATOR: StringName = &"unity_AmbientEquator"
const AMBIENT_GROUND: StringName = &"unity_AmbientGround"
## The keys SetRenderingSettingsData reads; Vivify ignores any other.
const RENDER_SETTINGS: PackedStringArray = ["ambientIntensity", "ambientMode", "defaultReflectionMode",
	"defaultReflectionResolution", "flareFadeSpeed", "flareStrength", "fog", "fogDensity", "fogEndDistance",
	"fogMode", "fogStartDistance", "haloStrength", "reflectionBounces", "reflectionIntensity",
	"ambientEquatorColor", "ambientGroundColor", "ambientLight", "ambientSkyColor", "fogColor",
	"subtractiveShadowColor", "skybox", "sun"]
const QUALITY: String = "qualitySettings"
const QUALITY_SETTINGS: PackedStringArray = ["anisotropicFiltering", "antiAliasing", "pixelLightCount",
	"realtimeReflectionProbes", "shadowCascades", "shadowDistance", "shadowmaskMode", "shadowNearPlaneOffset",
	"shadowProjection", "shadowResolution", "shadows", "softParticles"]
const PIXEL_LIGHT_COUNT: StringName = &"qualitySettings.pixelLightCount"
## qualitySettings Kenbu plays as the main light's shadow (game/vivify/shadow.gd), each as the global
## "qualitySettings.<key>". shadowCascades is not: one picture stands for the cascades.
const SHADOW_SETTINGS: PackedStringArray = ["shadows", "shadowDistance", "shadowResolution", "shadowProjection"]
const SHADOW_PREFIX: String = "qualitySettings."
const XR: String = "xrSettings"
const XR_SETTINGS: PackedStringArray = ["useOcclusionMesh"]
## What ambientIntensity scales when the map gives no ambient colour: Beat Saber's scene ambient,
## black (game/vivify/scene.gd AMBIENT_START).
const DEFAULT_AMBIENT := Color(0.0, 0.0, 0.0, 1.0)


## A Blit: from `time` for `duration` seconds (0: the one frame it fires on), `asset`'s material
## (empty: a plain copy) draws `source` into each of `destinations`, all passes (`pass_index` -1) or
## one. Effects of an order run highest `priority` first, then in the order they were applied.
class Blit:
	extends RefCounted
	var time: float = 0.0
	var duration: float = 0.0
	var asset: String = ""
	var priority: int = 0
	var pass_index: int = -1
	var source: String = MAIN
	var destinations: PackedStringArray = PackedStringArray([MAIN])
	var order: int = Order.AFTER_MAIN_EFFECT
	## Place in the file, for ties.
	var sequence: int = 0


## A texture the size of the camera's image (divided by the ratios, or fixed), per eye, named for
## blits and for shaders that read it as a global, from `time` until a DestroyTexture.
class ScreenTexture:
	extends RefCounted
	var time: float = 0.0
	var end: float = INF
	var id: String = ""
	var x_ratio: float = 1.0
	var y_ratio: float = 1.0
	var width: int = -1
	var height: int = -1
	## RenderTextureFormat name, or "" for the camera's.
	var format: String = ""
	var filter: int = -1


## What a SetCameraProperty (or a CreateCamera's properties) sets on camera `id`; each `has_` says
## the key was there (a null value resets it to the camera's own).
class CameraProperty:
	extends RefCounted
	var time: float = 0.0
	var id: String = MAIN
	var has_depth_mode: bool = false
	var depth_mode: int = -1
	var has_clear: bool = false
	var clear: int = -1
	var has_background: bool = false
	var background: Variant = null
	var has_culling: bool = false
	## Null, or the culled tracks (track indices) and whether only they are drawn.
	var culling_tracks: Variant = null
	var whitelist: bool = false
	var has_bloom: bool = false
	var bloom: Variant = null
	var has_main_effect: bool = false
	var main_effect: Variant = null


## A second camera that follows the player's and renders into the global textures `texture` and
## `depth_texture`, from `time`.
class Camera:
	extends RefCounted
	var time: float = 0.0
	var id: String = ""
	var texture: String = ""
	var depth_texture: String = ""


var blits: Array[Blit] = []
var textures: Array[ScreenTexture] = []
var cameras: Array[Camera] = []
## In time order (stable).
var camera_properties: Array[CameraProperty] = []

var _seconds: Callable = Callable()
var _beat_seconds: Callable = Callable()
var _tracks: Callable = Callable()
var _skip: Callable = Callable()


## `seconds(beat)` gives a beat's time, `beat_seconds(beat, beats)` a length in beats at a beat as
## seconds (Vivify scales by the BPM at the event), `tracks(raw)` track indices, `skip(what)` counts
## what is not played.
func _init(seconds: Callable, beat_seconds: Callable, tracks: Callable, skip: Callable) -> void:
	_seconds = seconds
	_beat_seconds = beat_seconds
	_tracks = tracks
	_skip = skip


func is_empty() -> bool:
	return blits.is_empty() and textures.is_empty() and cameras.is_empty() and camera_properties.is_empty()


## Reads one event of these kinds; false when `type` is not one.
func read(type: String, data: Dictionary, beat: float) -> bool:
	match type:
		"Blit":
			_blit(data, beat)
		"CreateScreenTexture", "DeclareRenderTexture":
			_screen_texture(data, beat)
		"DestroyTexture":
			var time: float = _seconds.call(beat)
			for id in _names(data.get("id")):
				for texture in textures:
					if texture.id == id and texture.time <= time and texture.end == INF:
						texture.end = time
		"CreateCamera", "DeclareCullingTexture":
			_camera(data, beat)
		"SetCameraProperty":
			var raw: Variant = data.get("properties")
			if raw is Dictionary:
				var id: Variant = data.get("id", MAIN)
				_add_property(_property(raw, String(id) if id is String else MAIN, _seconds.call(beat)))
		_:
			return false
	return true


## Puts the lists in time order, ties in file order.
func seal() -> void:
	camera_properties.sort_custom(func(a: CameraProperty, b: CameraProperty) -> bool: return a.time < b.time)


func _blit(data: Dictionary, beat: float) -> void:
	var blit := Blit.new()
	blit.time = _seconds.call(beat)
	blit.sequence = blits.size()
	if _is_number(data.get("duration")):
		blit.duration = maxf(float(_beat_seconds.call(beat, float(data["duration"]))), 0.0)
	if data.get("asset") is String:
		blit.asset = String(data["asset"]).to_lower()
	if _is_number(data.get("priority")):
		blit.priority = int(data["priority"])
	if _is_number(data.get("pass")):
		blit.pass_index = int(data["pass"])
	if data.get("source") is String:
		blit.source = data["source"]
	var destinations := _names(data.get("destination"))
	if not destinations.is_empty():
		blit.destinations = destinations
	if data.get("order") is String:
		blit.order = ORDERS.get(data["order"], Order.AFTER_MAIN_EFFECT)
	blits.append(blit)


func _screen_texture(data: Dictionary, beat: float) -> void:
	if not data.get("id") is String:
		return
	var texture := ScreenTexture.new()
	texture.time = _seconds.call(beat)
	texture.id = data["id"]
	if _is_number(data.get("xRatio")) and float(data["xRatio"]) > 0.0:
		texture.x_ratio = float(data["xRatio"])
	if _is_number(data.get("yRatio")) and float(data["yRatio"]) > 0.0:
		texture.y_ratio = float(data["yRatio"])
	if _is_number(data.get("width")):
		texture.width = maxi(int(data["width"]), 1)
	if _is_number(data.get("height")):
		texture.height = maxi(int(data["height"]), 1)
	if data.get("colorFormat") is String:
		texture.format = data["colorFormat"]
	if data.get("filterMode") is String:
		texture.filter = FILTERS.get(data["filterMode"], -1)
	textures.append(texture)


func _camera(data: Dictionary, beat: float) -> void:
	if not data.get("id") is String:
		return
	var camera := Camera.new()
	camera.time = _seconds.call(beat)
	camera.id = data["id"]
	if data.get("texture") is String:
		camera.texture = data["texture"]
	if data.get("depthTexture") is String:
		camera.depth_texture = data["depthTexture"]
	cameras.append(camera)
	var raw: Variant = data.get("properties")
	if raw is Dictionary:
		_add_property(_property(raw, camera.id, camera.time))
	# The old DeclareCullingTexture named its tracks beside the id.
	elif data.has("track"):
		var culling := {"track": data["track"], "whitelist": data.get("whitelist", false)}
		_add_property(_property({"culling": culling}, camera.id, camera.time))


func _add_property(property: CameraProperty) -> void:
	camera_properties.append(property)


## CameraProperty.CreateCameraProperty.
func _property(raw: Dictionary, id: String, time: float) -> CameraProperty:
	var p := CameraProperty.new()
	p.time = time
	p.id = id
	if raw.has("depthTextureMode"):
		p.has_depth_mode = true
		var modes: Variant = raw["depthTextureMode"]
		if modes is Array:
			p.depth_mode = 0
			for mode: Variant in modes:
				p.depth_mode |= int(DEPTH_MODES.get(mode, 0))
	if raw.has("clearFlags"):
		p.has_clear = true
		p.clear = int(CLEARS.get(raw["clearFlags"], -1)) if raw["clearFlags"] is String else -1
	if raw.has("backgroundColor"):
		p.has_background = true
		var c: Variant = raw["backgroundColor"]
		if c is Array and (c as Array).size() >= 3:
			var a: Array = c
			p.background = Color(float(a[0]), float(a[1]), float(a[2]), float(a[3]) if a.size() > 3 else 1.0)
	if raw.has("culling"):
		p.has_culling = true
		var culling: Variant = raw["culling"]
		if culling is Dictionary:
			p.culling_tracks = _tracks.call((culling as Dictionary).get("track"))
			p.whitelist = (culling as Dictionary).get("whitelist", false) == true
	if raw.has("bloomPrePass"):
		p.has_bloom = true
		p.bloom = raw["bloomPrePass"] if raw["bloomPrePass"] is bool else null
	if raw.has("mainEffect"):
		p.has_main_effect = true
		p.main_effect = raw["mainEffect"] if raw["mainEffect"] is bool else null
	return p


## SetRenderingSettings as global properties ({"id", "type", "value"} as SetGlobalProperty lists
## them), with what Kenbu does not play passed to `skip`. Unity uploads RenderSettings' colours
## linear, and its sky ambient as the flat ambient probe (SH L0, unity_SHA*.w) and as
## UNITY_LIGHTMODEL_AMBIENT, which is glstate_lightmodel_ambient * 2.
static func rendering_settings(data: Dictionary, skip: Callable) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var render: Variant = data.get("renderSettings")
	if render is Dictionary:
		var r: Dictionary = render
		var sky: Variant = r.get("ambientSkyColor", r.get("ambientLight"))
		var intensity: Variant = r.get("ambientIntensity")
		for key: String in r:
			if RENDER_SETTINGS.has(key) and not key in ["ambientSkyColor", "ambientLight", "ambientIntensity",
					"ambientEquatorColor", "ambientGroundColor"]:
				skip.call("SetRenderingSettings renderSettings." + key)
		var scale: float = float(intensity) if intensity is float else 1.0
		if sky is Array or intensity is float:
			var sky_linear: Variant = _linear_points(sky, 1.0) if sky is Array else null
			var probe: Variant = _linear_points(sky, scale) if sky is Array else _scaled(DEFAULT_AMBIENT, scale)
			if sky is Array and sky_linear == null:
				skip.call("SetRenderingSettings ambient colour")
			else:
				if sky_linear != null:
					out.append({"id": "unity_AmbientSky", "type": "Color", "value": sky_linear})
					out.append({"id": "unity_IndirectSpecColor", "type": "Color", "value": sky_linear})
					out.append({"id": "glstate_lightmodel_ambient", "type": "Color", "value": _times(sky_linear, 0.5)})
				if probe != null:
					for k in 3:
						out.append({"id": ["unity_SHAr", "unity_SHAg", "unity_SHAb"][k], "type": "Vector",
							"value": _lane_in_w(probe, k)})
		for pair: Array in [["ambientEquatorColor", AMBIENT_EQUATOR], ["ambientGroundColor", AMBIENT_GROUND]]:
			if r.get(pair[0]) is Array:
				var linear: Variant = _linear_points(r[pair[0]], 1.0)
				if linear != null:
					out.append({"id": String(pair[1]), "type": "Color", "value": linear})
	for category: String in [QUALITY, XR]:
		if data.get(category) is Dictionary:
			for key: String in data[category]:
				var value: Variant = (data[category] as Dictionary)[key]
				if category == QUALITY and key == "pixelLightCount" and (value is float or value is int):
					out.append({"id": String(PIXEL_LIGHT_COUNT), "type": "Float", "value": float(value)})
				elif category == QUALITY and SHADOW_SETTINGS.has(key) and (value is float or value is int):
					out.append({"id": SHADOW_PREFIX + key, "type": "Float", "value": float(value)})
				elif (QUALITY_SETTINGS if category == QUALITY else XR_SETTINGS).has(key):
					skip.call("SetRenderingSettings %s.%s" % [category, key])
	return out


## A colour given as [r, g, b(, a)] or as a list of points [[r, g, b, a, t, ...], ...], made linear
## and scaled by `scale`; null for a named point definition.
static func _linear_points(raw: Variant, scale: float) -> Variant:
	if not raw is Array or (raw as Array).is_empty():
		return null
	var a: Array = raw
	if a[0] is float:
		return _linear_lanes(a, scale)
	var out: Array = []
	for point: Variant in a:
		if not point is Array:
			return null
		out.append(_linear_lanes(point, scale))
	return out


static func _linear_lanes(a: Array, scale: float) -> Array:
	var out := a.duplicate()
	for k in mini(3, out.size()):
		if out[k] is float:
			out[k] = Color(out[k], 0.0, 0.0).srgb_to_linear().r * scale
	return out


static func _scaled(c: Color, scale: float) -> Array:
	return [c.r * scale, c.g * scale, c.b * scale, c.a]


static func _times(value: Array, k: float) -> Array:
	if value.is_empty() or value[0] is float:
		var out := value.duplicate()
		for i in mini(3, out.size()):
			out[i] = float(out[i]) * k
		return out
	var points: Array = []
	for point: Array in value:
		points.append(_times(point, k))
	return points


## The k-th colour lane as the w of a vector (the flat probe: (0, 0, 0, c)).
static func _lane_in_w(value: Array, k: int) -> Array:
	if value.is_empty() or value[0] is float:
		return [0.0, 0.0, 0.0, float(value[k]) if k < value.size() else 0.0]
	var points: Array = []
	for point: Array in value:
		var p: Array = [0.0, 0.0, 0.0, float(point[k])]
		p.append_array(point.slice(4 if point.size() > 4 else 3))
		points.append(p)
	return points


static func _is_number(value: Variant) -> bool:
	return value is float or value is int


static func _names(value: Variant) -> PackedStringArray:
	var out := PackedStringArray()
	if value is String:
		out.append(value)
	elif value is Array:
		for item: Variant in value:
			if item is String:
				out.append(item)
	return out
