## The lighting a Vivify map's translated shaders read, as Unity's built-in forward renderer gives it
## in Beat Saber (github.com/Aeroluna/Vivify, MIT): tools/kenbu-shader keeps Unity's light inputs as
## uniforms (builtins.rs `global_default`, the editor's default scene a BeatMods model was made in);
## for a Vivify scene game/vivify/scene.gd has them set here instead.
##
## - Main light (_WorldSpaceLightPos0, _LightColor0): the brightest active directional Light in the
##   prefabs shown, as Unity picks it; none (zero) otherwise. Beat Saber's own scene has no Unity
##   light: its environment lights are its own shaders.
## - Ambient (unity_SH*, unity_Ambient*, glstate_lightmodel_ambient, unity_IndirectSpecColor):
##   RenderSettings as SetRenderingSettings leaves them (SetRenderingSettings.cs, which calls
##   DynamicGI.UpdateEnvironment). Beat Saber starts with a Skybox ambient at intensity 0 (black):
##   maps raise ambientIntensity to light their bundle (Turret Orchestra sets 1 at its start), which
##   brings in the sky of Unity's default scene, the ambient kenbu-shader's defaults hold.
## - Point lights: each active point Light of the bundle is an OmniLight3D on the same node, which
##   lights only Vivify's objects (Layers.VIVIFY_LIT), and each translated material with a ForwardAdd
##   pass draws it (content/translated `add_pass`, run per light in Godot's light()). Godot culls
##   them per object as Unity does, up to its own per-object limit. Spot lights are left out.
##
## Everything is a function of song time (`advance`), and a uniform is set only when it changes.
extends RefCounted

const Vivify = preload("res://maps/vivify.gd")
const Points = preload("res://maps/points.gd")
const Easing = preload("res://maps/easing.gd")
const Layers = preload("res://game/layers.gd")
const Model = preload("res://content/model.gd")
const Space = preload("res://content/space.gd")
const Translated = preload("res://content/translated/translated.gd")

## Unity's LightType.
const DIRECTIONAL: int = 1
const POINT: int = 2
## The ambient of Unity's default sky, linear (tools/kenbu-shader builtins.rs `global_default`).
const DEFAULT_SKY: Color = Color(0.2122, 0.2270, 0.2587)
## Unity's AmbientMode: Skybox, Trilight, Flat (3), Custom.
const AMBIENT_SKYBOX: int = 0
const AMBIENT_TRILIGHT: int = 1
const AMBIENT_FLAT: int = 3
## The node a point light becomes, and the mark a directional light leaves, under the light's node.
const POINT_NAME: String = "KenbuPointLight"
const SUN_NAME: String = "KenbuSun"
const SUN_COLOR: StringName = &"kenbu_sun_color"

## The RenderSettings Kenbu plays and where Beat Saber starts them.
const SETTINGS: Dictionary = {
	&"ambientMode": AMBIENT_SKYBOX,
	&"ambientIntensity": 0.0,
	&"ambientLight": Color(0.0, 0.0, 0.0, 1.0),
	&"ambientSkyColor": Color(0.0, 0.0, 0.0, 1.0),
	&"ambientEquatorColor": Color(0.0, 0.0, 0.0, 1.0),
	&"ambientGroundColor": Color(0.0, 0.0, 0.0, 1.0),
}
## The uniforms set here, with what each reads.
const LIGHT_UNIFORMS: Array[StringName] = [&"_WorldSpaceLightPos0", &"_LightColor0"]
const AMBIENT_UNIFORMS: Array[StringName] = [&"unity_SHAr", &"unity_SHAg", &"unity_SHAb", &"unity_SHBr",
	&"unity_SHBg", &"unity_SHBb", &"unity_SHC", &"unity_AmbientSky", &"unity_AmbientEquator",
	&"unity_AmbientGround", &"glstate_lightmodel_ambient", &"unity_IndirectSpecColor"]

var warnings: PackedStringArray = PackedStringArray()
var point_lights: int = 0

## Every pass that reads one of the uniforms: [ShaderMaterial, {name: Variant.Type}].
var _passes: Array = []
## Shown sun marks.
var _suns: Array[Node3D] = []
## RenderSettings channels: key -> Setting.
var _settings: Dictionary = {}
var _values: Dictionary = {}
var _light_direction: Vector4 = Vector4.ZERO
var _light_color: Vector4 = Vector4.ZERO
var _light_set: bool = false
var _shown_ambient: Dictionary = {}


## The events that set one RenderSettings key, in time order.
class Setting:
	extends RefCounted
	var times: PackedFloat64Array = PackedFloat64Array()
	var durations: PackedFloat64Array = PackedFloat64Array()
	var easings: PackedInt32Array = PackedInt32Array()
	var properties: Array[Vivify.Property] = []


## Gives the model's lights their Godot form and each material its point light pass, and starts the
## uniforms at Beat Saber's. The model is kept for a retry of the map (game/vivify/bundle.gd), so this
## adds nothing twice.
func prepare(model: Model, vivify: Vivify) -> void:
	var components: Array = model.sidecar.get("components", [])
	for c: Variant in components:
		if not c is Dictionary or String(c.get("class", "")) != "Light":
			continue
		var node_index := int(c.get("node", -1))
		var node := model.node(node_index)
		var fields: Dictionary = c.get("fields", {}) if c.get("fields") is Dictionary else {}
		if node == null or not bool(c.get("enabled", true)) or not model.active_in_hierarchy(node_index):
			continue
		var color := _color(fields.get("m_Color"))
		var intensity := Space.number(fields.get("m_Intensity"), 1.0)
		match int(Space.number(fields.get("m_Type"), POINT)):
			POINT:
				point_lights += 1
				if node.get_node_or_null(POINT_NAME) == null:
					node.add_child(_point_light(color, intensity, Space.number(fields.get("m_Range"), 10.0)))
			DIRECTIONAL:
				if node.get_node_or_null(SUN_NAME) == null:
					var mark := Node3D.new()
					mark.name = SUN_NAME
					mark.set_meta(SUN_COLOR, color.srgb_to_linear() * intensity)
					node.add_child(mark)
			_:
				_warn("Vivify: a spot or area light is not shown (%s)" % String(model.node_info(node_index).get("name", "")))
	for built: Dictionary in model.materials:
		var add: Material = built.get("add_pass")
		var first: Material = built.get("material")
		if add == null or first == null:
			continue
		var last := first
		while last.next_pass != null and last.next_pass != add:
			last = last.next_pass
		last.next_pass = add if point_lights > 0 else null
	for built: Dictionary in model.materials:
		var m: Material = built.get("material")
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				var found := _uniforms(m as ShaderMaterial)
				if not found.is_empty():
					_passes.append([m, found])
			m = m.next_pass
	_read_settings(vivify)
	_light_set = false
	_shown_ambient = {}
	_push_light(Vector4.ZERO, Vector4.ZERO)
	_push_ambient(_ambient(SETTINGS))


## Finds the sun marks in the scene's instances (after they are made).
func collect(pivots: Array[Node3D]) -> void:
	_suns.clear()
	for pivot in pivots:
		for mark in pivot.find_children(SUN_NAME, "Node3D", true, false):
			_suns.append(mark as Node3D)


func advance(t: float) -> void:
	_advance_light()
	_advance_settings(t)


# --- Lights ---------------------------------------------------------------------------------------

## An OmniLight3D standing for a Unity point light. Its attenuation has no decay, which the
## translated ForwardAdd pass reads back as the distance in ranges (kenbu-shader builtins.rs
## `light_computed`); it lights Vivify's objects only, with no shadow (Beat Saber's lights cast none
## on bundle objects without a shadow pass Kenbu draws), and no Godot specular.
static func _point_light(color: Color, intensity: float, light_range: float) -> OmniLight3D:
	var light := OmniLight3D.new()
	light.name = POINT_NAME
	light.light_color = Color(color.r, color.g, color.b)
	light.light_energy = intensity
	light.omni_range = maxf(light_range, 0.001)
	light.omni_attenuation = 0.0
	light.light_specular = 0.0
	light.shadow_enabled = false
	light.light_bake_mode = Light3D.BAKE_DISABLED
	light.light_cull_mask = Layers.VIVIFY_LIT
	return light


## Unity's main light: the brightest directional light shown (Light.intensity x colour luminance).
func _advance_light() -> void:
	var best: Node3D = null
	var best_energy := 0.0
	for mark in _suns:
		if not mark.is_visible_in_tree():
			continue
		var c: Color = mark.get_meta(SUN_COLOR, Color.BLACK)
		var energy := c.get_luminance()
		if best == null or energy > best_energy:
			best = mark
			best_energy = energy
	if best == null:
		_push_light(Vector4.ZERO, Vector4.ZERO)
		return
	# A Unity light shines along its +Z, which kenbu-import's mirror of X keeps; Kenbu's world is
	# Unity's with Z mirrored (content/space.gd).
	var forward := best.global_basis.z.normalized()
	var to_light := Vector3(-forward.x, -forward.y, forward.z)
	var c: Color = best.get_meta(SUN_COLOR, Color.BLACK)
	_push_light(Vector4(to_light.x, to_light.y, to_light.z, 0.0), Vector4(c.r, c.g, c.b, 1.0))


func _push_light(direction: Vector4, color: Vector4) -> void:
	if _light_set and direction == _light_direction and color == _light_color:
		return
	_light_set = true
	_light_direction = direction
	_light_color = color
	_set_uniform(&"_WorldSpaceLightPos0", direction)
	_set_uniform(&"_LightColor0", color)


# --- RenderSettings -------------------------------------------------------------------------------

func _read_settings(vivify: Vivify) -> void:
	_settings.clear()
	_values = SETTINGS.duplicate()
	for event in vivify.events:
		if event.kind != Vivify.Kind.RENDERING:
			continue
		for property in event.properties:
			if not SETTINGS.has(property.name):
				continue
			if not _settings.has(property.name):
				_settings[property.name] = Setting.new()
			var setting: Setting = _settings[property.name]
			setting.times.append(event.time)
			setting.durations.append(event.duration)
			setting.easings.append(event.easing)
			setting.properties.append(property)


## Each setting the latest event at `t` leaves it, a curve over its duration with its easing
## (SetRenderingSettings.cs runs an animated value as the material events do).
func _advance_settings(t: float) -> void:
	if _settings.is_empty():
		return
	var changed := false
	for key: StringName in _settings:
		var setting: Setting = _settings[key]
		var k := setting.times.bsearch(t, false) - 1
		if k < 0:
			changed = changed or _values[key] != SETTINGS[key]
			_values[key] = SETTINGS[key]
			continue
		var property := setting.properties[k]
		var value: Variant = property.value
		if property.points != null:
			var duration := setting.durations[k]
			var u := clampf((t - setting.times[k]) / duration, 0.0, 1.0) if duration > 0.0 else 1.0
			u = Easing.apply(setting.easings[k], u)
			var points := property.points as Points
			value = points.sample_float(u) if property.type == Vivify.Type.FLOAT else points.sample_color(u)
		if SETTINGS[key] is Color and value is Vector4:
			var v: Vector4 = value
			value = Color(v.x, v.y, v.z, v.w)
		if (typeof(value) == typeof(SETTINGS[key]) or (SETTINGS[key] is int and value is float)) and value != _values[key]:
			_values[key] = value
			changed = true
	if changed:
		_push_ambient(_ambient(_values))


## Unity's ambient as its shaders read it, from RenderSettings: spherical harmonics (ShadeSH9 sums
## SHA . (n, 1), SHB . (xy, yz, zz, zx) and SHC (x^2 - y^2)), and the three ambient colours, linear.
## Flat is one colour; Trilight is sky above, equator at the horizon and ground below, here the
## quadratic in y through the three (exact at up, down and level). A Skybox ambient is Unity's
## default sky x ambientIntensity: Kenbu draws no skybox of the map's to integrate.
static func _ambient(settings: Dictionary) -> Dictionary:
	var mode := int(settings.get(&"ambientMode", AMBIENT_SKYBOX))
	var sky := Color.BLACK
	var equator := Color.BLACK
	var ground := Color.BLACK
	match mode:
		AMBIENT_SKYBOX:
			var intensity := maxf(float(settings.get(&"ambientIntensity", 0.0)), 0.0)
			sky = Color(DEFAULT_SKY.r * intensity, DEFAULT_SKY.g * intensity, DEFAULT_SKY.b * intensity)
			equator = sky
			ground = sky
		AMBIENT_FLAT:
			sky = (settings.get(&"ambientLight", Color.BLACK) as Color).srgb_to_linear()
			equator = sky
			ground = sky
		AMBIENT_TRILIGHT:
			sky = (settings.get(&"ambientSkyColor", Color.BLACK) as Color).srgb_to_linear()
			equator = (settings.get(&"ambientEquatorColor", Color.BLACK) as Color).srgb_to_linear()
			ground = (settings.get(&"ambientGroundColor", Color.BLACK) as Color).srgb_to_linear()
	var out: Dictionary = {}
	var b := [(sky.r - ground.r) * 0.5, (sky.g - ground.g) * 0.5, (sky.b - ground.b) * 0.5]
	var c := [(sky.r + ground.r) * 0.5 - equator.r, (sky.g + ground.g) * 0.5 - equator.g, (sky.b + ground.b) * 0.5 - equator.b]
	var a := [equator.r, equator.g, equator.b]
	var names: Array[StringName] = [&"unity_SHAr", &"unity_SHAg", &"unity_SHAb"]
	var b_names: Array[StringName] = [&"unity_SHBr", &"unity_SHBg", &"unity_SHBb"]
	for i in 3:
		out[names[i]] = Vector4(0.0, b[i], 0.0, a[i] + c[i] * 0.5)
		out[b_names[i]] = Vector4(0.0, 0.0, -c[i] * 0.5, 0.0)
	out[&"unity_SHC"] = Vector4(-c[0] * 0.5, -c[1] * 0.5, -c[2] * 0.5, 0.0)
	out[&"unity_AmbientSky"] = Vector4(sky.r, sky.g, sky.b, 1.0)
	out[&"unity_AmbientEquator"] = Vector4(equator.r, equator.g, equator.b, 1.0)
	out[&"unity_AmbientGround"] = Vector4(ground.r, ground.g, ground.b, 1.0)
	# UnityCG.cginc's UNITY_LIGHTMODEL_AMBIENT is glstate_lightmodel_ambient x 2.
	out[&"glstate_lightmodel_ambient"] = Vector4(equator.r * 0.5, equator.g * 0.5, equator.b * 0.5, 1.0)
	out[&"unity_IndirectSpecColor"] = Vector4(equator.r, equator.g, equator.b, 1.0)
	return out


func _push_ambient(values: Dictionary) -> void:
	if values == _shown_ambient:
		return
	_shown_ambient = values
	for key: StringName in values:
		_set_uniform(key, values[key])


# --- Uniforms -------------------------------------------------------------------------------------

static func _uniforms(material: ShaderMaterial) -> Dictionary:
	var out: Dictionary = {}
	for u: Dictionary in material.shader.get_shader_uniform_list():
		var uname := StringName(String(u.get("name", "")))
		if LIGHT_UNIFORMS.has(uname) or AMBIENT_UNIFORMS.has(uname):
			out[uname] = int(u.get("type", TYPE_NIL))
	return out


func _set_uniform(uname: StringName, value: Vector4) -> void:
	for entry: Array in _passes:
		var types: Dictionary = entry[1]
		if not types.has(uname):
			continue
		var v: Variant = value
		match int(types[uname]):
			TYPE_VECTOR3:
				v = Vector3(value.x, value.y, value.z)
			TYPE_COLOR:
				v = Color(value.x, value.y, value.z, value.w)
			TYPE_FLOAT:
				v = value.x
		(entry[0] as ShaderMaterial).set_shader_parameter(uname, v)


static func _color(v: Variant) -> Color:
	if v is Dictionary:
		var d: Dictionary = v
		return Color(Space.number(d.get("r"), 1.0), Space.number(d.get("g"), 1.0), Space.number(d.get("b"), 1.0),
			Space.number(d.get("a"), 1.0))
	return Color.WHITE


func _warn(text: String) -> void:
	if not warnings.has(text):
		warnings.append(text)
