## The render-thread half of Vivify's post-processing (game/vivify/post.gd plans it on the main thread):
## a CompositorEffect after the transparent pass that runs Vivify's PostProcessingController.RenderImage
## on each eye of a camera. The camera's image is copied into a texture read the way Unity reads its
## render textures (bottom row first, true linear values), the planned blits run over it, over the
## map's screen textures and over the second cameras' pictures, and it is copied back.
##
## Unity's image effects run at fixed points of the frame (BeforeSkybox ... AfterMainEffect). The
## Mobile renderer gives an effect no point before the transparent pass that survives MSAA (the
## transparent pass resolves its multisampled colour over the effect's work), so every order runs here,
## in Unity's order; AfterMainEffect comes before Kenbu's glow rather than after the game's bloom.
##
## In CAPTURE mode it is a second camera's (CreateCamera): it keeps that camera's picture and depth,
## per eye, for blits and for shaders that read them.
extends CompositorEffect

const BlitShader = preload("res://game/vivify/blit_shader.gd")
const VivifyPost = preload("res://maps/vivify_post.gd")

enum Mode { MAIN, CAPTURE }

## The image's own format when it is not half float: the Mobile renderer then keeps colour halved,
## in a unorm target (RenderSceneBuffersRD::get_luminance_multiplier).
const HALF_FLOAT: int = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
const WORK_FORMAT: int = RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT
const DEPTH_FORMAT: int = RenderingDevice.DATA_FORMAT_R32_SFLOAT
## Unity's RenderTextureFormat names, as RenderingDevice formats.
const FORMATS: Dictionary = {
	"ARGB32": RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,
	"BGRA32": RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM,
	"ARGBHalf": RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT,
	"ARGBFloat": RenderingDevice.DATA_FORMAT_R32G32B32A32_SFLOAT,
	"ARGB64": RenderingDevice.DATA_FORMAT_R16G16B16A16_UNORM,
	"ARGB2101010": RenderingDevice.DATA_FORMAT_A2B10G10R10_UNORM_PACK32,
	"RGB111110Float": RenderingDevice.DATA_FORMAT_B10G11R11_UFLOAT_PACK32,
	"RFloat": RenderingDevice.DATA_FORMAT_R32_SFLOAT,
	"RHalf": RenderingDevice.DATA_FORMAT_R16_SFLOAT,
	"RGFloat": RenderingDevice.DATA_FORMAT_R32G32_SFLOAT,
	"RGHalf": RenderingDevice.DATA_FORMAT_R16G16_SFLOAT,
	"R8": RenderingDevice.DATA_FORMAT_R8_UNORM,
	"RG16": RenderingDevice.DATA_FORMAT_R8G8_UNORM,
	"R16": RenderingDevice.DATA_FORMAT_R16_UNORM,
	"RGBAUShort": RenderingDevice.DATA_FORMAT_R16G16B16A16_UINT,
	"RInt": RenderingDevice.DATA_FORMAT_R32_SINT,
	"RGInt": RenderingDevice.DATA_FORMAT_R32G32_SINT,
	"ARGBInt": RenderingDevice.DATA_FORMAT_R32G32B32A32_SINT,
	"Depth": RenderingDevice.DATA_FORMAT_R32_SFLOAT,
	"Shadowmap": RenderingDevice.DATA_FORMAT_R32_SFLOAT,
}
## Unity's BlendMode to RenderingDevice's BlendFactor (index = Unity's value).
const BLEND_FACTORS: PackedInt32Array = [
	RenderingDevice.BLEND_FACTOR_ZERO, RenderingDevice.BLEND_FACTOR_ONE, RenderingDevice.BLEND_FACTOR_DST_COLOR,
	RenderingDevice.BLEND_FACTOR_SRC_COLOR, RenderingDevice.BLEND_FACTOR_ONE_MINUS_DST_COLOR,
	RenderingDevice.BLEND_FACTOR_SRC_ALPHA, RenderingDevice.BLEND_FACTOR_ONE_MINUS_SRC_COLOR,
	RenderingDevice.BLEND_FACTOR_DST_ALPHA, RenderingDevice.BLEND_FACTOR_ONE_MINUS_DST_ALPHA,
	RenderingDevice.BLEND_FACTOR_SRC_ALPHA_SATURATE, RenderingDevice.BLEND_FACTOR_ONE_MINUS_SRC_ALPHA,
]

const COPY_VERTEX: String = """#version 450
layout(location = 0) out vec2 uv;
void main() {
	vec2 c = vec2(float((gl_VertexIndex << 1) & 2), float(gl_VertexIndex & 2));
	uv = c;
	gl_Position = vec4(c * 2.0 - 1.0, 0.5, 1.0);
}
"""
## x: read upside down, y: colour scale, z > 0: bound by `scene`. A half-float target overflows to
## infinity where Kenbu's glow runs hot, and a filtered read of infinity is NaN: values are held to the
## largest half float.
## Bound by the scene, a blit's colour is held to max(the scene's own, 1): Beat Saber's bloom reads the
## alpha the scene's shaders wrote, never a colour past 1 that a blit made (its camera image is read
## back as a low range one), while Kenbu's glow is the energy past 1 its translated shaders give that
## alpha (kenbu-shader `kenbu_glowing`), which must live through the blits.
const COPY_FRAGMENT: String = """#version 450
layout(location = 0) in vec2 uv;
layout(set = 0, binding = 0) uniform sampler2D source;
layout(set = 0, binding = 1) uniform sampler2D scene;
layout(push_constant, std430) uniform Copy { vec4 how; };
layout(location = 0) out vec4 colour;
void main() {
	vec2 at = vec2(uv.x, how.x > 0.5 ? 1.0 - uv.y : uv.y);
	vec4 c = texture(source, at);
	vec3 rgb = any(isnan(c.rgb)) ? vec3(0.0) : clamp(c.rgb, vec3(0.0), vec3(65504.0));
	if (how.z > 0.5) {
		rgb = min(rgb, max(texture(scene, at).rgb, vec3(1.0)));
	}
	colour = vec4(rgb * how.y, isnan(c.a) ? 1.0 : clamp(c.a, 0.0, 1.0));
}
"""


## What a sampler of a pass reads.
enum Feed { SOURCE, DEPTH, TEXTURE, NAMED }


## One translated pass as a blit program. Built on the main thread (game/vivify/post.gd `program`);
## compiled and drawn on the render thread.
class Program:
	extends RefCounted
	var label: String = ""
	var vertex: String = ""
	var fragment: String = ""
	var block: Array[Dictionary] = []
	var block_size: int = 16
	## Per sampler: {name, type, binding, hints, feed, texture (RID), filter, repeat, mipmaps}.
	var samplers: Array[Dictionary] = []
	## Unity's resolved pass state (blend, blend_alpha, blend_op, color_mask).
	var state: Dictionary = {}
	## The block as the material last set it; the render thread fills the texel sizes in.
	var bytes: PackedByteArray = PackedByteArray()
	## Texture name -> offset of its `_TexelSize` member.
	var texel_sizes: Dictionary = {}
	var shader: RID = RID()
	var ubo: RID = RID()
	var pipelines: Dictionary = {}
	var uniforms: Array[RDUniform] = []
	var failed: bool = false
	var error: String = ""


## A blit as the frame runs it: `passes` (none: a copy) draw `source` into `destination`.
class Step:
	extends RefCounted
	var passes: Array[Program] = []
	var source: String = ""
	var destination: String = ""
	var filter_point: bool = false


## What the main thread hands the render thread, behind `mutex`.
class Plan:
	extends RefCounted
	var mutex: Mutex = Mutex.new()
	var steps: Array[Step] = []
	## Screen texture id -> {x_ratio, y_ratio, width, height, format, filter}.
	var textures: Dictionary = {}
	## Second camera id -> {color: Array[RID], depth: Array[RID], size: Vector2i}, per eye.
	var cameras: Dictionary = {}
	## Global texture name -> [camera id, false for its picture or true for its depth].
	var camera_names: Dictionary = {}
	var time: float = 0.0
	## Screen texture id -> its left and right eye's textures (Array[RID] of two, the same one twice on
	## the desktop), a copy for the main thread to show to materials.
	var exposed: Dictionary = {}
	var programs: Array[Program] = []


var mode: int = Mode.MAIN
var plan: Plan = null
## CAPTURE: the camera id and whether it keeps the picture and the depth.
var camera_id: String = ""
var keeps_color: bool = false
var keeps_depth: bool = false
## CAPTURE: the eye this camera renders (one camera per eye on the headset).
var eye: int = 0

var _rd: RenderingDevice = null
var _copy_shader: RID = RID()
var _copy_pipelines: Dictionary = {}
var _copy_uniform: RDUniform = null
var _copy_scene_uniform: RDUniform = null
var _copy_push: PackedByteArray = PackedByteArray()
var _draw_push: PackedByteArray = PackedByteArray()
var _view_ubos: Array[RID] = []
var _view_bytes: PackedByteArray = PackedByteArray()
var _samplers: Dictionary = {}
## Work textures by Vector4i(width, height, format, slot).
var _work: Dictionary = {}
## Render target -> screen texture id -> {size: Vector2i, rids: Array[RID] per eye}.
var _declared: Dictionary = {}
var _white: RID = RID()
var _black: RID = RID()
var _far: RID = RID()
var _current: Dictionary = {}
var _released: bool = false


func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT
	access_resolved_color = true
	_copy_push.resize(16)
	_draw_push.resize(BlitShader.PUSH_BYTES)
	_view_bytes.resize(256)


func _render_callback(_type: int, render_data: RenderData) -> void:
	if plan == null or _released:
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	if not _ready_device():
		return
	plan.mutex.lock()
	if mode == Mode.CAPTURE:
		_capture(buffers)
	elif not plan.steps.is_empty():
		_post(buffers, render_data.get_render_scene_data())
	plan.mutex.unlock()


# --- The camera's image ---------------------------------------------------------------------------

func _post(buffers: RenderSceneBuffersRD, scene: RenderSceneData) -> void:
	var size := buffers.get_internal_size()
	var views := buffers.get_view_count()
	var target := buffers.get_render_target()
	var first := buffers.get_color_layer(0)
	var scale := 1.0 if _rd.texture_get_format(first).format == HALF_FLOAT else 2.0
	var declared: Dictionary = _declared.get(target, {})
	_declared[target] = declared
	_current["target"] = target
	if views > 1:
		_current["stereo_target"] = target
	var exposes := views > 1 or not _has_stereo_target()
	_forget_textures(declared)
	var writes_main := false
	for step in plan.steps:
		if step.destination == "_Main" and not (step.source == "_Main" and step.passes.is_empty()):
			writes_main = true
	var msaa := buffers.get_msaa_3d() != RenderingServer.VIEWPORT_MSAA_DISABLED
	var back_depth := buffers.has_texture(&"render_buffers", &"back_depth")
	for view in views:
		_update_view(scene, view)
		var color := buffers.get_color_layer(view)
		var depth := RID()
		if back_depth:
			depth = buffers.get_texture_slice(&"render_buffers", &"back_depth", view, 0, 1, 1)
		elif not msaa:
			depth = buffers.get_depth_layer(view)
		_current["depth"] = depth if depth.is_valid() else _far
		_current["view"] = view
		_current["size"] = size
		var main := _work_texture(size, WORK_FORMAT, view * 4)
		var spare := _work_texture(size, WORK_FORMAT, view * 4 + 1)
		_copy(color, main, true, scale)
		var scene_image := RID()
		if writes_main:
			scene_image = _work_texture(size, WORK_FORMAT, view * 4 + 3)
			_copy(main, scene_image, false, 1.0, false)
		for step in plan.steps:
			var swapped := _run(step, main, spare, declared, view)
			if swapped:
				var t := main
				main = spare
				spare = t
		if writes_main:
			_copy(main, color, true, 1.0 / scale, true, scene_image)
		if exposes:
			for id: String in declared:
				_expose(id, declared[id]["rids"])


## Publishes screen texture `id`'s textures as the left and right eye's (the desktop's one serves
## both), in a pair of its own: the render thread grows and frees `rids` as it goes.
func _expose(id: String, rids: Array[RID]) -> void:
	if rids.is_empty():
		return
	if not plan.exposed.has(id):
		var made: Array[RID] = [RID(), RID()]
		plan.exposed[id] = made
	var pair: Array[RID] = plan.exposed[id]
	pair[0] = rids[0]
	pair[1] = rids[mini(1, rids.size() - 1)]


func _has_stereo_target() -> bool:
	var stereo: Variant = _current.get("stereo_target")
	return stereo is RID and _declared.has(stereo)


## Runs one blit for eye `view`; true when `main` and `spare` swap (the image went through a material).
func _run(step: Step, main: RID, spare: RID, declared: Dictionary, view: int) -> bool:
	var size: Vector2i = _current["size"]
	if step.source == "_Main" and step.destination == "_Main":
		if step.passes.is_empty():
			return false
		_current["source_filter"] = -1
		return _draw(step.passes, main, size, spare, size, view)
	var source := main if step.source == "_Main" else _named(step.source, declared, view)
	var source_size := size if step.source == "_Main" else _named_size(step.source, declared)
	if not source.is_valid():
		return false
	var destination := main if step.destination == "_Main" else _named(step.destination, declared, view)
	var destination_size := size if step.destination == "_Main" else _named_size(step.destination, declared)
	if not destination.is_valid():
		return false
	if source == destination:
		if step.passes.is_empty():
			return false
		var scratch := _work_texture(source_size, _rd.texture_get_format(source).format, view * 4 + 2)
		_current["source_filter"] = _filter_of(step.source)
		_draw(step.passes, source, source_size, scratch, source_size, view)
		_copy(scratch, source, false, 1.0)
		return false
	var filter := _filter_of(step.source)
	if step.passes.is_empty():
		_copy(source, destination, false, 1.0, filter != 0)
	else:
		_current["source_filter"] = filter
		_draw(step.passes, source, source_size, destination, destination_size, view)
	return false


## A screen texture or a second camera's picture for eye `view`, made at this camera's size when new.
func _named(id: String, declared: Dictionary, view: int) -> RID:
	if plan.textures.has(id):
		var spec: Dictionary = plan.textures[id]
		var size := _texture_size(spec)
		var entry: Variant = declared.get(id)
		if entry == null or entry["size"] != size or entry["format"] != _format_of(spec):
			if entry != null:
				for rid: RID in entry["rids"]:
					_rd.free_rid(rid)
			entry = {"size": size, "format": _format_of(spec), "rids": [] as Array[RID]}
			declared[id] = entry
		var rids: Array[RID] = entry["rids"]
		while rids.size() <= view:
			rids.append(_make_texture(size, int(entry["format"])))
		return rids[view]
	if plan.camera_names.has(id):
		var pair: Array = plan.camera_names[id]
		var camera: Variant = plan.cameras.get(pair[0])
		if camera == null:
			return RID()
		var list: Array = camera["depth"] if bool(pair[1]) else camera["color"]
		return list[mini(view, list.size() - 1)] if not list.is_empty() else RID()
	if plan.cameras.has(id):
		var color: Array = plan.cameras[id]["color"]
		return color[mini(view, color.size() - 1)] if not color.is_empty() else RID()
	return RID()


func _named_size(id: String, declared: Dictionary) -> Vector2i:
	if declared.has(id):
		return declared[id]["size"]
	if plan.textures.has(id):
		return _texture_size(plan.textures[id])
	var camera_key: String = plan.camera_names[id][0] if plan.camera_names.has(id) else id
	if plan.cameras.has(camera_key):
		return plan.cameras[camera_key]["size"]
	return _current["size"]


## A screen texture's filterMode (maps/vivify_post.gd Filter), or -1 for the camera's image or none.
func _filter_of(id: String) -> int:
	if not plan.textures.has(id):
		return -1
	return int((plan.textures[id] as Dictionary).get("filter", -1))


## CreateDeclaredTextures: (width or the image's) / ratio.
func _texture_size(spec: Dictionary) -> Vector2i:
	var size: Vector2i = _current["size"]
	var w := float(spec.width) if int(spec.width) > 0 else float(size.x)
	var h := float(spec.height) if int(spec.height) > 0 else float(size.y)
	return Vector2i(maxi(int(w / float(spec.x_ratio)), 1), maxi(int(h / float(spec.y_ratio)), 1))


func _format_of(spec: Dictionary) -> int:
	return int(FORMATS.get(String(spec.format), WORK_FORMAT))


## Frees this camera's textures of screen textures the plan no longer has (DestroyTexture).
func _forget_textures(declared: Dictionary) -> void:
	var stale := false
	for id: String in declared:
		stale = stale or not plan.textures.has(id)
	if not stale:
		return
	for id: String in declared.keys():
		if not plan.textures.has(id):
			for rid: RID in declared[id]["rids"]:
				_rd.free_rid(rid)
			declared.erase(id)
			plan.exposed.erase(id)


# --- Second cameras -------------------------------------------------------------------------------

func _capture(buffers: RenderSceneBuffersRD) -> void:
	var size := buffers.get_internal_size()
	var views := buffers.get_view_count()
	var first := buffers.get_color_layer(0)
	var scale := 1.0 if _rd.texture_get_format(first).format == HALF_FLOAT else 2.0
	var entry: Variant = plan.cameras.get(camera_id)
	if entry == null or entry["size"] != size:
		if entry != null:
			for rid: RID in entry["color"] + entry["depth"]:
				_rd.free_rid(rid)
		entry = {"size": size, "color": [] as Array[RID], "depth": [] as Array[RID]}
		plan.cameras[camera_id] = entry
	for view in views:
		var color: Array[RID] = entry["color"]
		var depth: Array[RID] = entry["depth"]
		var at := eye + view
		if keeps_color:
			while color.size() <= at:
				color.append(_make_texture(size, WORK_FORMAT))
			_copy(buffers.get_color_layer(view), color[at], true, scale)
		if keeps_depth:
			while depth.size() <= at:
				depth.append(_make_texture(size, DEPTH_FORMAT))
			_copy(buffers.get_depth_layer(view), depth[at], true, 1.0, false)


# --- Drawing --------------------------------------------------------------------------------------

func _draw(passes: Array[Program], source: RID, source_size: Vector2i, destination: RID,
		destination_size: Vector2i, view: int) -> bool:
	var framebuffer := FramebufferCacheRD.get_cache_multipass([destination], [], 1)
	var format := _rd.framebuffer_get_format(framebuffer)
	_draw_push.encode_float(0, destination_size.x)
	_draw_push.encode_float(4, destination_size.y)
	_draw_push.encode_float(8, 1.0 / destination_size.x)
	_draw_push.encode_float(12, 1.0 / destination_size.y)
	_draw_push.encode_float(16, plan.time)
	_draw_push.encode_float(20, view)
	var drew := false
	for program in passes:
		if not _compiled(program):
			continue
		var pipeline := _pipeline(program, format)
		if not pipeline.is_valid():
			continue
		_fill_texel_sizes(program, source_size)
		_rd.buffer_update(program.ubo, 0, program.block_size, program.bytes)
		var uniform_set := _uniform_set(program, source, view)
		if not uniform_set.is_valid():
			continue
		var list := _rd.draw_list_begin(framebuffer)
		_rd.draw_list_bind_render_pipeline(list, pipeline)
		_rd.draw_list_bind_uniform_set(list, uniform_set, 0)
		_rd.draw_list_set_push_constant(list, _draw_push, BlitShader.PUSH_BYTES)
		_rd.draw_list_draw(list, false, 1, 3)
		_rd.draw_list_end()
		drew = true
	return drew


func _copy(source: RID, destination: RID, flip: bool, scale: float, linear: bool = true, scene: RID = RID()) -> void:
	var framebuffer := FramebufferCacheRD.get_cache_multipass([destination], [], 1)
	var format := _rd.framebuffer_get_format(framebuffer)
	var pipeline: RID = _copy_pipelines.get(format, RID())
	if not pipeline.is_valid():
		pipeline = _rd.render_pipeline_create(_copy_shader, format, -1, RenderingDevice.RENDER_PRIMITIVE_TRIANGLES,
			RDPipelineRasterizationState.new(), RDPipelineMultisampleState.new(), RDPipelineDepthStencilState.new(),
			_blend_state({}))
		_copy_pipelines[format] = pipeline
	_copy_uniform.clear_ids()
	_copy_uniform.add_id(_sampler(linear, false, false))
	_copy_uniform.add_id(source)
	_copy_scene_uniform.clear_ids()
	_copy_scene_uniform.add_id(_sampler(false, false, false))
	_copy_scene_uniform.add_id(scene if scene.is_valid() else source)
	var uniform_set := UniformSetCacheRD.get_cache(_copy_shader, 0, [_copy_uniform, _copy_scene_uniform])
	_copy_push.encode_float(0, 1.0 if flip else 0.0)
	_copy_push.encode_float(4, scale)
	_copy_push.encode_float(8, 1.0 if scene.is_valid() else 0.0)
	var list := _rd.draw_list_begin(framebuffer)
	_rd.draw_list_bind_render_pipeline(list, pipeline)
	_rd.draw_list_bind_uniform_set(list, uniform_set, 0)
	_rd.draw_list_set_push_constant(list, _copy_push, 16)
	_rd.draw_list_draw(list, false, 1, 3)
	_rd.draw_list_end()


## Unity sets `<texture>_TexelSize` of the textures a blit binds: the source, screen textures and
## second cameras' pictures.
func _fill_texel_sizes(program: Program, source_size: Vector2i) -> void:
	for name: String in program.texel_sizes:
		var size := source_size if name == "_MainTex" else Vector2i.ZERO
		if size == Vector2i.ZERO and (plan.textures.has(name) or plan.camera_names.has(name) or plan.cameras.has(name)):
			size = _named_size(name, _declared.get(_current.get("target", RID()), {}))
		if size == Vector2i.ZERO:
			continue
		var at: int = program.texel_sizes[name]
		program.bytes.encode_float(at, 1.0 / size.x)
		program.bytes.encode_float(at + 4, 1.0 / size.y)
		program.bytes.encode_float(at + 8, size.x)
		program.bytes.encode_float(at + 12, size.y)


func _uniform_set(program: Program, source: RID, view: int) -> RID:
	if program.uniforms.is_empty():
		var view_uniform := RDUniform.new()
		view_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
		view_uniform.binding = BlitShader.VIEW_BINDING
		program.uniforms.append(view_uniform)
		var material_uniform := RDUniform.new()
		material_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_UNIFORM_BUFFER
		material_uniform.binding = BlitShader.MATERIAL_BINDING
		material_uniform.add_id(program.ubo)
		program.uniforms.append(material_uniform)
		for s in program.samplers:
			var u := RDUniform.new()
			u.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			u.binding = int(s.binding)
			program.uniforms.append(u)
	program.uniforms[0].clear_ids()
	program.uniforms[0].add_id(_view_ubos[view])
	var declared: Dictionary = _declared.get(_current.get("target", RID()), {})
	for k in program.samplers.size():
		var s: Dictionary = program.samplers[k]
		var texture := RID()
		match int(s.feed):
			Feed.SOURCE:
				texture = source
			Feed.DEPTH:
				texture = _current["depth"]
			Feed.NAMED:
				texture = _named(String(s.id), declared, view)
		if not texture.is_valid():
			texture = s.texture if (s.texture as RID).is_valid() else (_black if String(s.hints).contains("black") else _white)
		# A RenderTexture is sampled with its own filterMode (CreateScreenTexture's), whatever the
		# shader's sampler would do with an ordinary texture.
		var linear := bool(s.filter)
		var filter := -1
		match int(s.feed):
			Feed.SOURCE:
				filter = int(_current.get("source_filter", -1))
			Feed.NAMED:
				filter = _filter_of(String(s.id))
		if filter >= 0:
			linear = filter != VivifyPost.Filter.POINT
		var u := program.uniforms[k + 2]
		u.clear_ids()
		u.add_id(_sampler(linear, bool(s.repeat), bool(s.mipmaps)))
		u.add_id(texture)
	return UniformSetCacheRD.get_cache(program.shader, 0, program.uniforms)


func _update_view(scene: RenderSceneData, view: int) -> void:
	while _view_ubos.size() <= view:
		_view_ubos.append(_rd.uniform_buffer_create(256))
	var camera := scene.get_cam_transform()
	var projection := Projection.create_depth_correction(true) * scene.get_view_projection(view)
	_encode_matrix(0, Projection(camera))
	_encode_matrix(64, projection.inverse())
	_encode_matrix(128, projection)
	_encode_matrix(192, Projection(camera.affine_inverse()))
	_rd.buffer_update(_view_ubos[view], 0, 256, _view_bytes)


func _encode_matrix(at: int, m: Projection) -> void:
	for col in 4:
		for row in 4:
			_view_bytes.encode_float(at + col * 16 + row * 4, m[col][row])


# --- Resources ------------------------------------------------------------------------------------

func _ready_device() -> bool:
	if _rd != null:
		return true
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		return false
	var source := RDShaderSource.new()
	source.source_vertex = COPY_VERTEX
	source.source_fragment = COPY_FRAGMENT
	var spirv := _rd.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_vertex.is_empty() or not spirv.compile_error_fragment.is_empty():
		push_error("Vivify: the copy shader does not compile: %s %s" % [spirv.compile_error_vertex, spirv.compile_error_fragment])
		_rd = null
		return false
	_copy_shader = _rd.shader_create_from_spirv(spirv, "VivifyCopy")
	_copy_uniform = RDUniform.new()
	_copy_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	_copy_uniform.binding = 0
	_copy_scene_uniform = RDUniform.new()
	_copy_scene_uniform.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	_copy_scene_uniform.binding = 1
	_white = _solid(PackedByteArray([255, 255, 255, 255]), RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
	_black = _solid(PackedByteArray([0, 0, 0, 255]), RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM)
	# Godot's depth is reversed: 0 is the far plane.
	_far = _solid(PackedByteArray([0, 0, 0, 0]), RenderingDevice.DATA_FORMAT_R32_SFLOAT)
	return true


## Compiles a program on first use (game/vivify/post.gd asks for it ahead, before the music).
func _compiled(program: Program) -> bool:
	if program.failed:
		return false
	if program.shader.is_valid():
		return true
	var source := RDShaderSource.new()
	source.source_vertex = program.vertex
	source.source_fragment = program.fragment
	var spirv := _rd.shader_compile_spirv_from_source(source)
	var error := spirv.compile_error_vertex + spirv.compile_error_fragment
	if not error.is_empty():
		program.failed = true
		program.error = error.strip_edges().substr(0, 400)
		push_warning("Vivify: blit shader %s does not compile: %s" % [program.label, program.error])
		return false
	program.shader = _rd.shader_create_from_spirv(spirv, "Vivify " + program.label)
	program.ubo = _rd.uniform_buffer_create(program.block_size)
	return program.shader.is_valid()


## Compiles `programs` now: called on the render thread while the scene is built.
func compile(programs: Array[Program]) -> void:
	if not _ready_device():
		return
	for program in programs:
		_compiled(program)


func _pipeline(program: Program, format: int) -> RID:
	var pipeline: RID = program.pipelines.get(format, RID())
	if pipeline.is_valid():
		return pipeline
	pipeline = _rd.render_pipeline_create(program.shader, format, -1, RenderingDevice.RENDER_PRIMITIVE_TRIANGLES,
		RDPipelineRasterizationState.new(), RDPipelineMultisampleState.new(), RDPipelineDepthStencilState.new(),
		_blend_state(program.state))
	program.pipelines[format] = pipeline
	return pipeline


## The pass's Blend, BlendOp and ColorMask (ShaderLab), Blend One Zero when it has none.
static func _blend_state(state: Dictionary) -> RDPipelineColorBlendState:
	var blend: Array = state.get("blend", [1, 0])
	var blend_alpha: Array = state.get("blend_alpha", blend)
	var src := int(blend[0]) if blend.size() > 0 else 1
	var dst := int(blend[1]) if blend.size() > 1 else 0
	var src_alpha := int(blend_alpha[0]) if blend_alpha.size() > 0 else src
	var dst_alpha := int(blend_alpha[1]) if blend_alpha.size() > 1 else dst
	var op := clampi(int(state.get("blend_op", 0)), 0, 4)
	var mask := int(state.get("color_mask", 15))
	var attachment := RDPipelineColorBlendStateAttachment.new()
	attachment.enable_blend = not (src == 1 and dst == 0 and src_alpha == 1 and dst_alpha == 0 and op == 0)
	attachment.src_color_blend_factor = BLEND_FACTORS[clampi(src, 0, 10)]
	attachment.dst_color_blend_factor = BLEND_FACTORS[clampi(dst, 0, 10)]
	attachment.src_alpha_blend_factor = BLEND_FACTORS[clampi(src_alpha, 0, 10)]
	attachment.dst_alpha_blend_factor = BLEND_FACTORS[clampi(dst_alpha, 0, 10)]
	attachment.color_blend_op = op
	attachment.alpha_blend_op = op
	attachment.write_r = mask & 8 != 0
	attachment.write_g = mask & 4 != 0
	attachment.write_b = mask & 2 != 0
	attachment.write_a = mask & 1 != 0
	var out := RDPipelineColorBlendState.new()
	out.attachments = [attachment]
	return out


func _sampler(linear: bool, repeat: bool, mipmaps: bool) -> RID:
	var key := int(linear) | int(repeat) << 1 | int(mipmaps) << 2
	var found: RID = _samplers.get(key, RID())
	if found.is_valid():
		return found
	var state := RDSamplerState.new()
	var filter := RenderingDevice.SAMPLER_FILTER_LINEAR if linear else RenderingDevice.SAMPLER_FILTER_NEAREST
	state.min_filter = filter
	state.mag_filter = filter
	state.mip_filter = filter if mipmaps else RenderingDevice.SAMPLER_FILTER_NEAREST
	if not mipmaps:
		state.max_lod = 0.0
	var wrap := RenderingDevice.SAMPLER_REPEAT_MODE_REPEAT if repeat else RenderingDevice.SAMPLER_REPEAT_MODE_CLAMP_TO_EDGE
	state.repeat_u = wrap
	state.repeat_v = wrap
	state.repeat_w = wrap
	found = _rd.sampler_create(state)
	_samplers[key] = found
	return found


func _work_texture(size: Vector2i, format: int, slot: int) -> RID:
	var key := Vector4i(size.x, size.y, format, slot)
	var found: RID = _work.get(key, RID())
	if found.is_valid():
		return found
	# A size the camera no longer has (a resized window) is let go.
	for old: Vector4i in _work.keys():
		if old.w == slot and old.z == format:
			_rd.free_rid(_work[old])
			_work.erase(old)
	found = _make_texture(size, format)
	_work[key] = found
	return found


func _make_texture(size: Vector2i, format: int) -> RID:
	var spec := RDTextureFormat.new()
	spec.width = maxi(size.x, 1)
	spec.height = maxi(size.y, 1)
	spec.format = format
	spec.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_COLOR_ATTACHMENT_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_TO_BIT
	return _rd.texture_create(spec, RDTextureView.new())


func _solid(pixel: PackedByteArray, format: int) -> RID:
	var spec := RDTextureFormat.new()
	spec.width = 1
	spec.height = 1
	spec.format = format
	spec.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT
	return _rd.texture_create(spec, RDTextureView.new(), [pixel])


## Frees what the effect made (game/vivify/post.gd `finish`); it draws nothing afterwards.
func release() -> void:
	if _rd == null:
		return
	var rids: Array[RID] = []
	for key: Vector4i in _work:
		rids.append(_work[key])
	for target: RID in _declared:
		for id: String in _declared[target]:
			rids.append_array(_declared[target][id]["rids"])
	rids.append_array(_view_ubos)
	for key: int in _samplers:
		rids.append(_samplers[key])
	for rid in [_white, _black, _far, _copy_shader]:
		rids.append(rid)
	# The main thread reads the plan's cameras (game/vivify/post.gd `_show_textures`).
	if mode == Mode.CAPTURE and plan != null:
		plan.mutex.lock()
		if plan.cameras.has(camera_id):
			rids.append_array(plan.cameras[camera_id]["color"])
			rids.append_array(plan.cameras[camera_id]["depth"])
			plan.cameras.erase(camera_id)
		plan.mutex.unlock()
	var rd := _rd
	_rd = null
	_released = true
	# Freed where the device is used; pipelines and uniform sets go with their shaders and textures.
	RenderingServer.call_on_render_thread(func() -> void:
		for rid in rids:
			if rid.is_valid():
				rd.free_rid(rid))
