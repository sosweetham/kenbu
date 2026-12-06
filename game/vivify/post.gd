## The main-thread half of Vivify's cameras and post-processing for one song (game/vivify/scene.gd
## makes it; maps/vivify_post.gd reads the events): which blits run at the song's time
## (ApplyPostProcessing.cs, PostProcessingController.RenderImage), the screen textures they draw
## into (CreateScreenTexture), the second cameras that render into global textures (CreateCamera,
## SecondaryCameraController.cs) and what SetCameraProperty sets on a camera (CameraPropertyController.cs).
## game/vivify/post_effect.gd draws the blits on the render thread, through a Compositor on the
## world's environment, so every camera of the world (both eyes of the headset, the desktop view)
## shows them.
##
## Everything is a function of song time. The effect is switched off while no blit runs, which keeps
## the Mobile renderer's single-pass tonemap for the rest of the song.
extends Node

const Vivify = preload("res://maps/vivify.gd")
const VivifyPost = preload("res://maps/vivify_post.gd")
const PostEffect = preload("res://game/vivify/post_effect.gd")
const BlitShader = preload("res://game/vivify/blit_shader.gd")
const Translated = preload("res://content/translated/translated.gd")
const Model = preload("res://content/model.gd")
const Layers = preload("res://game/layers.gd")
const DepthMsaaGuard = preload("res://xr/depth_msaa_guard.gd")
## kenbu-shader's right-eye twin of a global 2D texture (emit.rs EYE1_SUFFIX).
const EYE1_SUFFIX: String = "_kenbu_eye1"

## Beat Saber's far plane is far past the skies Vivify maps place (a sphere 1000 m out); Kenbu's own
## world fits inside 600 m (xr/rig.gd FAR). Reversed-Z float depth keeps the precision.
const FAR: float = 5000.0
## Render layers Kenbu leaves free (game/layers.gd uses 0-15 and 19), one per culled set of tracks
## (CullingCameraController moves culled objects to Unity layer 22 while a camera renders).
const CULL_LAYERS: PackedInt32Array = [1 << 16, 1 << 17, 1 << 18]
const CULL_ALL: int = (1 << 16) | (1 << 17) | (1 << 18)
const DEPTH_MODE: int = 1

const DEPTH_REQUEST_SHADER: String = """shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, fog_disabled;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest;
void fragment() {
	ALBEDO = vec3(0.0);
	ALPHA = texture(depth_texture, SCREEN_UV).r * 0.0;
}
"""

var warnings: PackedStringArray = PackedStringArray()
## The plan the effect reads (for tools and tests).
var plan: PostEffect.Plan = PostEffect.Plan.new()

var _vivify: Vivify = null
var _post: VivifyPost = null
var _model: Model = null
var _song_time: Callable = Callable()
var _effect: PostEffect = null
var _compositor: Compositor = null
var _environment_holder: WorldEnvironment = null
var _old_compositor: Compositor = null
var _environment: Environment = null
var _saved_environment: Dictionary = {}
## Asset -> Array[PostEffect.Program], one per pass.
var _programs: Dictionary = {}
## Per blit: its programs (empty for a copy), or null when its material is not in the bundle.
var _blit_programs: Array = []
var _active: PackedByteArray = PackedByteArray()
var _last_time: float = -INF
var _cameras: Array[Camera3D] = []
var _saved_far: Dictionary = {}
var _saved_masks: Dictionary = {}
## Spatial passes (ShaderMaterial) that read a global texture by name, and what they read now.
var _readers: Dictionary = {}
## Global texture name -> its right-eye twin's parameter name.
var _twins: Dictionary = {}
var _shown_textures: Dictionary = {}
## Camera properties as of `_last_time`, by camera id: {depth_mode, clear, background, culling, whitelist,
## bloom, main_effect}.
var _properties: Dictionary = {}
var _property_cursor: int = 0
## Culled track sets -> layer, and the instances on them with their own layers.
var _cull_sets: Array[PackedInt32Array] = []
var _culled: Dictionary = {}
var _instances_on: Callable = Callable()
var _depth_request: MeshInstance3D = null
## Second cameras by id: {camera, viewports: Array[SubViewport], cameras: Array[Camera3D], effects}.
var _secondaries: Dictionary = {}


## Prepares the song's post-processing: `passes` are the scene's material passes as
## [ShaderMaterial, {uniform: type}], `instances_on(tracks)` the prefab instances on tracks.
func setup(vivify: Vivify, model: Model, song_time: Callable, passes: Array, instances_on: Callable) -> void:
	_vivify = vivify
	_post = vivify.post
	_model = model
	_song_time = song_time
	_instances_on = instances_on
	_effect = PostEffect.new()
	_effect.plan = plan
	_effect.enabled = false
	var names := _named_textures()
	for blit in _post.blits:
		if blit.asset.is_empty():
			_blit_programs.append([] as Array[PostEffect.Program])
			continue
		if not _programs.has(blit.asset):
			_programs[blit.asset] = _make_programs(blit.asset, names)
		_blit_programs.append(_programs[blit.asset])
	_active.resize(_post.blits.size())
	for asset: String in _programs:
		if _programs[asset] == null:
			_warn("Vivify: blit material not in the bundle, not drawn: " + asset)
		else:
			plan.programs.append_array(_programs[asset])
	if not plan.programs.is_empty():
		var effect := _effect
		var programs := plan.programs
		RenderingServer.call_on_render_thread(func() -> void: effect.compile(programs))
	for name: String in names:
		for pass_entry: Array in passes:
			if (pass_entry[1] as Dictionary).has(StringName(name)):
				var list: Array = _readers.get(name, [])
				list.append(pass_entry[0])
				_readers[name] = list
				_twins[name] = name + EYE1_SUFFIX
	for camera in _post.cameras:
		if not camera.texture.is_empty():
			plan.camera_names[camera.texture] = [camera.id, false]
		if not camera.depth_texture.is_empty():
			plan.camera_names[camera.depth_texture] = [camera.id, true]


## `copy`, a copy of the pass `source` (for an object, a saber, a trail or an Animator), reads the
## global textures `source` reads: Shader.SetGlobalTexture reaches every material.
func adopt_reader(source: Material, copy: ShaderMaterial) -> void:
	for name: String in _readers:
		var list: Array = _readers[name]
		if list.has(source) and not list.has(copy):
			list.append(copy)
			copy.set_shader_parameter(name, _shown_textures.get(name))
			copy.set_shader_parameter(_twins[name], _shown_textures.get(_twins[name]))


func forget_reader(copy: ShaderMaterial) -> void:
	for name: String in _readers:
		(_readers[name] as Array).erase(copy)


## Global texture names the map declares: screen textures and second cameras' pictures.
func _named_textures() -> PackedStringArray:
	var out := PackedStringArray()
	for texture in _post.textures:
		if not out.has(texture.id):
			out.append(texture.id)
	for camera in _post.cameras:
		for name in [camera.texture, camera.depth_texture]:
			if not name.is_empty() and not out.has(name):
				out.append(name)
	return out


## Starts drawing into the world's cameras (`world` holds the WorldEnvironment).
func attach(world: Node) -> void:
	_environment_holder = world.get_node_or_null(^"Environment") as WorldEnvironment if world != null else null
	_compositor = Compositor.new()
	_compositor.compositor_effects = [_effect]
	if _environment_holder != null:
		_old_compositor = _environment_holder.compositor
		_environment_holder.compositor = _compositor
		_environment = _environment_holder.environment
	_find_cameras()
	get_tree().node_added.connect(_on_node_added)


func _process(_delta: float) -> void:
	if _song_time.is_valid():
		advance(float(_song_time.call()))


func advance(t: float) -> void:
	if _post == null:
		return
	var back := t < _last_time
	var previous := _last_time
	_last_time = t
	_play_properties(t, back)
	_play_cameras(t)
	plan.mutex.lock()
	plan.time = t
	_play_textures(t)
	var changed := false
	for i in _post.blits.size():
		var blit := _post.blits[i]
		var on := 0
		if _blit_programs[i] != null:
			if blit.duration > 0.0:
				on = 1 if t >= blit.time and t < blit.time + blit.duration else 0
			else:
				on = 1 if previous < blit.time and blit.time <= t and not back else 0
		if on != _active[i]:
			_active[i] = on
			changed = true
	if changed:
		_plan_steps()
	_refresh_programs()
	plan.mutex.unlock()
	_effect.enabled = not plan.steps.is_empty()
	_show_textures()
	_keep_cameras()


## PostProcessingController.RenderImage in Unity's order of the frame: per order, highest priority
## first, ties in the order they were applied (MaterialData.CompareTo puts a newer one before its
## equals, and RenderImage walks the list from its end): by song time, then place in the file.
func _plan_steps() -> void:
	plan.steps.clear()
	var order_of := func(a: int, b: int) -> bool:
		var x := _post.blits[a]
		var y := _post.blits[b]
		if x.order != y.order:
			return x.order < y.order
		if x.priority != y.priority:
			return x.priority > y.priority
		if x.time != y.time:
			return x.time < y.time
		return x.sequence < y.sequence
	var running: Array[int] = []
	for i in _active.size():
		if _active[i] == 1:
			running.append(i)
	running.sort_custom(order_of)
	for i in running:
		var blit := _post.blits[i]
		var all: Array[PostEffect.Program] = _blit_programs[i]
		var passes: Array[PostEffect.Program] = []
		if blit.pass_index < 0:
			passes = all
		elif blit.pass_index < all.size():
			passes = [all[blit.pass_index]]
		elif not blit.asset.is_empty():
			continue
		for destination in blit.destinations:
			# Vivify skips a material-less blit from the image onto itself.
			if blit.source == VivifyPost.MAIN and destination == VivifyPost.MAIN and blit.asset.is_empty():
				continue
			var step := PostEffect.Step.new()
			step.passes = passes
			step.source = blit.source
			step.destination = destination
			plan.steps.append(step)


## Writes what the materials hold now into the running programs' blocks.
func _refresh_programs() -> void:
	for step in plan.steps:
		for program in step.passes:
			var material: ShaderMaterial = program.get_meta(&"material")
			var defaults: Dictionary = program.get_meta(&"defaults")
			for member in program.block:
				var value: Variant = material.get_shader_parameter(member.name)
				if value == null:
					value = defaults.get(member.name)
				BlitShader.encode(program.bytes, member, value)


func _play_textures(t: float) -> void:
	for texture in _post.textures:
		var live := t >= texture.time and t < texture.end
		if live and not plan.textures.has(texture.id):
			plan.textures[texture.id] = {"x_ratio": texture.x_ratio, "y_ratio": texture.y_ratio,
				"width": texture.width, "height": texture.height, "format": texture.format, "filter": texture.filter}
		elif not live and plan.textures.has(texture.id):
			var other_live := false
			for other in _post.textures:
				if other != texture and other.id == texture.id and t >= other.time and t < other.end:
					other_live = true
			if not other_live:
				plan.textures.erase(texture.id)


## Shows the screen textures and second cameras' pictures to the materials that read them, as
## Shader.SetGlobalTexture does: each eye's texture goes to the global and to its right-eye twin, and
## the desktop's one picture serves both.
func _show_textures() -> void:
	if _readers.is_empty():
		return
	plan.mutex.lock()
	for name: String in _readers:
		_show(name, name, _eye_texture(name, 0))
		_show(_twins[name], name, _eye_texture(name, 1))
	plan.mutex.unlock()


## The texture global `name` names for eye `eye` (0 left, 1 right): a screen texture's or a second
## camera's picture or depth, drawn per eye on the headset; the one picture of the desktop serves both.
## Call with plan.mutex held.
func _eye_texture(name: String, eye: int) -> RID:
	if plan.exposed.has(name):
		var exposed: Array[RID] = plan.exposed[name]
		return exposed[eye]
	if plan.camera_names.has(name):
		var pair: Array = plan.camera_names[name]
		var camera: Variant = plan.cameras.get(pair[0])
		if camera != null:
			var eyes: Array = camera["depth"] if bool(pair[1]) else camera["color"]
			if not eyes.is_empty():
				return eyes[mini(eye, eyes.size() - 1)]
	return RID()


## Shows texture `rid` as parameter `parameter` of `name`'s readers: a material's global texture, or
## its right-eye twin (kenbu-shader's `per_eye`, read where VIEW_INDEX is 1).
func _show(parameter: String, name: String, rid: RID) -> void:
	var shown: Texture2DRD = _shown_textures.get(parameter)
	if not rid.is_valid() and shown != null:
		# Released (DestroyTexture): Unity's readers fall back to the shader's default.
		_shown_textures.erase(parameter)
		for material: ShaderMaterial in _readers[name]:
			material.set_shader_parameter(parameter, null)
		return
	if rid.is_valid() and (shown == null or shown.texture_rd_rid != rid):
		if shown == null:
			shown = Texture2DRD.new()
			_shown_textures[parameter] = shown
			for material: ShaderMaterial in _readers[name]:
				material.set_shader_parameter(parameter, shown)
		shown.texture_rd_rid = rid


# --- Programs -------------------------------------------------------------------------------------

## The blit programs of the material at `asset`, one per pass, or null when the bundle has no such
## material (Vivify then skips the blit).
func _make_programs(asset: String, names: PackedStringArray) -> Variant:
	if _model == null:
		return null
	var entry: Variant = (_model.sidecar.get("by_path", {}) as Dictionary).get(asset)
	if not entry is Dictionary or not (entry as Dictionary).has("material"):
		return null
	var index := int(entry["material"])
	var sidecar_materials: Array = _model.sidecar.get("materials", [])
	if index < 0 or index >= _model.materials.size() or index >= sidecar_materials.size():
		return null
	var material: Material = _model.materials[index].get("material")
	var found := Translated.for_entry(sidecar_materials[index])
	var passes: Array = found.get("translation", {}).get("passes", []) if not found.is_empty() else []
	var states: Array = found.get("states", [])
	var out: Array[PostEffect.Program] = []
	var k := 0
	while material != null:
		if material is ShaderMaterial and (material as ShaderMaterial).shader != null:
			var p: Dictionary = passes[k] if k < passes.size() else {}
			var state: Variant = states[k] if k < states.size() and states[k] is Dictionary else p.get("state", {})
			var program := program_for(material as ShaderMaterial, p.get("uniforms", []), state, names)
			program.label = "%s pass %d" % [asset.get_file(), k]
			if program.failed:
				_warn("Vivify: blit %s cannot be drawn: %s" % [program.label, program.error])
			out.append(program)
		material = material.next_pass
		k += 1
	return out


## A pass as a blit program: its GLSL, block layout, samplers and state. `uniforms` are the
## translation's (name, role, texture), `names` the global textures the map declares.
static func program_for(material: ShaderMaterial, uniforms: Array, state: Variant,
		names: PackedStringArray) -> PostEffect.Program:
	var program := PostEffect.Program.new()
	program.set_meta(&"material", material)
	var converted := BlitShader.convert(material.shader.code)
	if not bool(converted.get("ok", false)):
		program.failed = true
		program.error = String(converted.get("error", ""))
		program.set_meta(&"defaults", {})
		return program
	program.vertex = converted.vertex
	program.fragment = converted.fragment
	program.block.assign(converted.block)
	program.block_size = converted.block_size
	program.bytes.resize(program.block_size)
	program.state = state if state is Dictionary else {}
	var roles: Dictionary = {}
	var texel_of: Dictionary = {}
	for u: Variant in uniforms:
		if u is Dictionary:
			roles[String(u.get("name", ""))] = String(u.get("role", ""))
			if String(u.get("role", "")) == "texel_size":
				texel_of[String(u.get("name", ""))] = String(u.get("texture", ""))
	var defaults: Dictionary = {}
	for member in program.block:
		defaults[member.name] = RenderingServer.shader_get_parameter_default(material.shader.get_rid(), member.name)
		var texture_name: String = texel_of.get(member.name, "")
		if texture_name.is_empty() and String(member.name).ends_with("_TexelSize"):
			texture_name = String(member.name).trim_suffix("_TexelSize")
		if not texture_name.is_empty():
			program.texel_sizes[texture_name] = int(member.offset)
	program.set_meta(&"defaults", defaults)
	for s: Dictionary in converted.samplers:
		var sampler := s.duplicate()
		# A right-eye twin (kenbu-shader's per_eye) is fed as its global: a blit binds each eye's
		# texture itself, and the shader picks the twin where VIEW_INDEX is 1.
		var id := String(s.name).trim_suffix(EYE1_SUFFIX)
		var role: String = roles.get(id, "")
		var hints: String = s.hints
		var feed := PostEffect.Feed.TEXTURE
		if id == "_MainTex" or role == "screen":
			feed = PostEffect.Feed.SOURCE
		elif role == "depth":
			feed = PostEffect.Feed.DEPTH
		elif names.has(id):
			feed = PostEffect.Feed.NAMED
		sampler["feed"] = feed
		sampler["id"] = id
		sampler["filter"] = not hints.contains("filter_nearest")
		sampler["repeat"] = hints.contains("repeat_enable") and feed == PostEffect.Feed.TEXTURE
		sampler["mipmaps"] = hints.contains("mipmap") and feed == PostEffect.Feed.TEXTURE
		var rid := RID()
		var value: Variant = material.get_shader_parameter(s.name)
		if feed == PostEffect.Feed.TEXTURE and value is Texture:
			rid = RenderingServer.texture_get_rd_texture((value as Texture).get_rid(), hints.contains("source_color"))
		sampler["texture"] = rid
		program.samplers.append(sampler)
	return program


# --- Camera properties ----------------------------------------------------------------------------

## SetCameraProperty as of `t`: each id's latest value of each property (a null resets it).
func _play_properties(t: float, back: bool) -> void:
	if back:
		_properties.clear()
		_property_cursor = 0
	var list := _post.camera_properties
	var touched := false
	while _property_cursor < list.size() and list[_property_cursor].time <= t:
		_apply_property(list[_property_cursor])
		_property_cursor += 1
		touched = true
	if touched or back:
		_play_main_camera()


func _apply_property(p: VivifyPost.CameraProperty) -> void:
	var state: Dictionary = _properties.get(p.id, {})
	if p.has_depth_mode:
		state["depth_mode"] = p.depth_mode
	if p.has_clear:
		state["clear"] = p.clear
	if p.has_background:
		state["background"] = p.background
	if p.has_culling:
		state["culling"] = p.culling_tracks
		state["whitelist"] = p.whitelist
	if p.has_bloom:
		state["bloom"] = p.bloom
	if p.has_main_effect:
		state["main_effect"] = p.main_effect
	_properties[p.id] = state


## The player's camera: its background (clearFlags, backgroundColor), its depth texture, Kenbu's glow
## for the game's bloom (bloomPrePass, mainEffect) and the culled tracks.
func _play_main_camera() -> void:
	var state: Dictionary = _properties.get(VivifyPost.MAIN, {})
	if _environment != null:
		var clear: Variant = state.get("clear")
		var background: Variant = state.get("background")
		if clear == VivifyPost.Clear.SOLID_COLOR or (clear == null and background is Color):
			_save_environment()
			_environment.background_mode = Environment.BG_COLOR
			if background is Color:
				_environment.background_color = background
		elif _saved_environment.has("background_mode"):
			_environment.background_mode = _saved_environment["background_mode"]
			_environment.background_color = _saved_environment["background_color"]
		var glow: bool = state.get("bloom") != false and state.get("main_effect") != false
		if not glow or _saved_environment.has("glow_enabled"):
			_save_environment()
			_environment.glow_enabled = glow and bool(_saved_environment["glow_enabled"])
	var depth_mode: Variant = state.get("depth_mode")
	_want_depth(depth_mode is int and int(depth_mode) & DEPTH_MODE != 0)
	_play_culling()


func _save_environment() -> void:
	if _saved_environment.is_empty() and _environment != null:
		_saved_environment = {"background_mode": _environment.background_mode,
			"background_color": _environment.background_color, "glow_enabled": _environment.glow_enabled}


## Godot copies its depth buffer for reading only when a drawn material reads it: one invisible
## triangle that does stands for Unity's camera depthTextureMode.
func _want_depth(wanted: bool) -> void:
	if wanted and _depth_request == null:
		var mesh := ArrayMesh.new()
		var arrays: Array = []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.custom_aabb = AABB(Vector3(-1.0e5, -1.0e5, -1.0e5), Vector3(2.0e5, 2.0e5, 2.0e5))
		var shader := Shader.new()
		shader.code = DEPTH_REQUEST_SHADER
		DepthMsaaGuard.note(shader.code)
		var material := ShaderMaterial.new()
		material.shader = shader
		_depth_request = MeshInstance3D.new()
		_depth_request.name = "DepthTextureMode"
		_depth_request.mesh = mesh
		_depth_request.material_override = material
		_depth_request.layers = Layers.WORLD
		_depth_request.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var holder := get_parent() as Node3D
		if holder != null:
			holder.add_child(_depth_request)
	if _depth_request != null:
		_depth_request.visible = wanted


## CullingCameraController: the culled tracks' objects drawn by no camera that culls them, or by none
## but the whitelisting one. Each culled set of tracks gets a spare layer of its own.
func _play_culling() -> void:
	var wanted: Array[PackedInt32Array] = []
	for id: String in _properties:
		var tracks: Variant = (_properties[id] as Dictionary).get("culling")
		if tracks is PackedInt32Array and not (tracks as PackedInt32Array).is_empty() and not wanted.has(tracks):
			wanted.append(tracks)
	if wanted.size() > CULL_LAYERS.size():
		_warn("Vivify: more culled track sets than Kenbu has layers for; the rest are drawn")
		wanted.resize(CULL_LAYERS.size())
	if wanted == _cull_sets:
		return
	for node: VisualInstance3D in _culled:
		if is_instance_valid(node):
			node.layers = _culled[node]
	_culled.clear()
	_cull_sets = wanted
	for k in _cull_sets.size():
		if not _instances_on.is_valid():
			break
		for pivot: Node3D in _instances_on.call(_cull_sets[k]):
			_cull_node(pivot, CULL_LAYERS[k])
	_keep_cameras()


func _cull_node(node: Node, layer: int) -> void:
	var visual := node as VisualInstance3D
	if visual != null:
		if not _culled.has(visual):
			_culled[visual] = visual.layers
		visual.layers = layer
	for child in node.get_children():
		_cull_node(child, layer)


## The cull mask a camera with `state` draws with, from its own mask.
func _mask_for(own: int, state: Dictionary) -> int:
	var mask := own & ~CULL_ALL
	var tracks: Variant = state.get("culling")
	var k := _cull_sets.find(tracks) if tracks is PackedInt32Array else -1
	if k >= 0 and bool(state.get("whitelist", false)):
		return CULL_LAYERS[k]
	if own & Layers.WORLD != 0:
		for j in _cull_sets.size():
			if j != k:
				mask |= CULL_LAYERS[j]
	return mask


## Every frame: the far plane and cull mask of the world's cameras (a view change resets a
## spectator camera's mask).
func _keep_cameras() -> void:
	var main_state: Dictionary = _properties.get(VivifyPost.MAIN, {})
	for camera in _cameras:
		if not is_instance_valid(camera):
			continue
		if camera.far < FAR:
			camera.far = FAR
		if not _cull_sets.is_empty() or camera.cull_mask & CULL_ALL != 0:
			var own: int = camera.cull_mask
			var mask := _mask_for(own, main_state)
			if mask != own:
				if not _saved_masks.has(camera):
					_saved_masks[camera] = own & ~CULL_ALL
				camera.cull_mask = mask
	for id: String in _secondaries:
		var entry: Dictionary = _secondaries[id]
		for camera: Camera3D in entry["cameras"]:
			camera.cull_mask = _mask_for(Layers.HEADSET_MASK, _properties.get(id, {}))


func _find_cameras() -> void:
	for node in get_tree().root.find_children("*", "Camera3D", true, false):
		_on_node_added(node)


func _on_node_added(node: Node) -> void:
	var camera := node as Camera3D
	if camera == null or _cameras.has(camera) or camera.has_meta(&"vivify_secondary"):
		return
	_cameras.append(camera)
	_saved_far[camera] = camera.far


# --- Second cameras -------------------------------------------------------------------------------

## CreateCamera: from its time, a camera at the player's eyes (one per eye on the headset) renders
## into its textures; its glow follows mainEffect, off by default (CullingCameraController).
func _play_cameras(t: float) -> void:
	for camera in _post.cameras:
		var live := t >= camera.time
		if live and not _secondaries.has(camera.id) and (not camera.texture.is_empty() or not camera.depth_texture.is_empty()):
			_make_secondary(camera)
		elif not live and _secondaries.has(camera.id):
			_free_secondary(camera.id)
	for id: String in _secondaries:
		_follow_eyes(_secondaries[id])


func _make_secondary(data: VivifyPost.Camera) -> void:
	var xr := XRServer.primary_interface
	var stereo := xr != null and xr.is_initialized()
	var eyes := 2 if stereo else 1
	var entry := {"viewports": [] as Array[SubViewport], "cameras": [] as Array[Camera3D], "effects": [] as Array}
	var env: Environment = _environment.duplicate() if _environment != null else null
	var state: Dictionary = _properties.get(data.id, {})
	if env != null:
		env.glow_enabled = state.get("main_effect") == true and _environment.glow_enabled
	for eye in eyes:
		var viewport := SubViewport.new()
		viewport.name = "VivifyCamera_%s_%d" % [data.id, eye]
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		viewport.msaa_3d = Viewport.MSAA_DISABLED
		viewport.size = Vector2i(xr.get_render_target_size() if stereo else get_viewport().get_visible_rect().size)
		var camera := Camera3D.new()
		camera.set_meta(&"vivify_secondary", true)
		camera.near = 0.05
		camera.far = FAR
		camera.environment = env
		var effect := PostEffect.new()
		effect.mode = PostEffect.Mode.CAPTURE
		effect.plan = plan
		effect.camera_id = data.id
		effect.keeps_color = not data.texture.is_empty()
		effect.keeps_depth = not data.depth_texture.is_empty()
		effect.eye = eye
		var compositor := Compositor.new()
		compositor.compositor_effects = [effect]
		camera.compositor = compositor
		viewport.add_child(camera)
		camera.current = true
		add_child(viewport)
		(entry["viewports"] as Array[SubViewport]).append(viewport)
		(entry["cameras"] as Array[Camera3D]).append(camera)
		(entry["effects"] as Array).append(effect)
	_secondaries[data.id] = entry
	_follow_eyes(entry)


## SecondaryCameraController.OnPreCull: the player's camera's place and projection, per eye.
func _follow_eyes(entry: Dictionary) -> void:
	var cameras: Array[Camera3D] = entry["cameras"]
	var xr := XRServer.primary_interface
	if cameras.size() == 2 and xr != null and xr.is_initialized():
		var origin := XRServer.world_origin
		var size := xr.get_render_target_size()
		for eye in 2:
			var camera := cameras[eye]
			camera.global_transform = xr.get_transform_for_view(eye, origin)
			var p := xr.get_projection_for_view(eye, size.x / size.y, camera.near, camera.far)
			var height := 2.0 * camera.near / p.y.y
			var width := 2.0 * camera.near / p.x.x
			camera.set_frustum(height, Vector2(p.z.x * width * 0.5, p.z.y * height * 0.5), camera.near, camera.far)
		return
	var main := get_viewport().get_camera_3d()
	if main == null or cameras.is_empty():
		return
	var own := cameras[0]
	own.global_transform = main.global_transform
	own.fov = main.fov
	own.near = main.near
	var viewport: SubViewport = entry["viewports"][0]
	var wanted := Vector2i(get_viewport().get_visible_rect().size)
	if viewport.size != wanted:
		viewport.size = wanted


func _free_secondary(id: String) -> void:
	var entry: Dictionary = _secondaries[id]
	for effect: PostEffect in entry["effects"]:
		effect.enabled = false
		_release_on_render_thread(effect)
	for viewport: SubViewport in entry["viewports"]:
		viewport.queue_free()
	_secondaries.erase(id)


# --- End ------------------------------------------------------------------------------------------

## Puts the world's environment, cameras and layers back and lets the effect go.
func finish() -> void:
	if get_tree() != null and get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)
	if _environment_holder != null and is_instance_valid(_environment_holder) \
			and _environment_holder.compositor == _compositor:
		_environment_holder.compositor = _old_compositor
	if _environment != null:
		for key: String in _saved_environment:
			_environment.set(key, _saved_environment[key])
	for camera: Camera3D in _saved_far:
		if is_instance_valid(camera):
			camera.far = _saved_far[camera]
	for camera: Camera3D in _saved_masks:
		if is_instance_valid(camera):
			camera.cull_mask = _saved_masks[camera]
	for node: VisualInstance3D in _culled:
		if is_instance_valid(node):
			node.layers = _culled[node]
	_culled.clear()
	for id: String in _secondaries.keys():
		_free_secondary(id)
	for name: String in _readers:
		for material: ShaderMaterial in _readers[name]:
			material.set_shader_parameter(name, null)
	if _effect != null:
		_effect.enabled = false
		plan.mutex.lock()
		plan.steps.clear()
		plan.mutex.unlock()
		_release_on_render_thread(_effect)
		_free_programs()


static func _release_on_render_thread(effect: PostEffect) -> void:
	RenderingServer.call_on_render_thread(func() -> void: effect.release())


## The programs' shaders are compiled on the render thread (`setup` queues it), so they are read and
## freed there, after that compile has run.
func _free_programs() -> void:
	if plan.programs.is_empty():
		return
	var programs := plan.programs
	RenderingServer.call_on_render_thread(func() -> void:
		var rd := RenderingServer.get_rendering_device()
		for program in programs:
			for rid: RID in [program.ubo, program.shader]:
				if rid.is_valid():
					rd.free_rid(rid)
			program.shader = RID()
			program.ubo = RID()
			program.failed = true)


func _warn(text: String) -> void:
	if not warnings.has(text):
		warnings.append(text)
