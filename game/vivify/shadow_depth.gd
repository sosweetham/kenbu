## The light camera's depth (game/vivify/shadow.gd), kept after its opaque and transparent passes in a
## texture materials sample: a compute copy of the camera's depth buffer into an R32 float picture,
## Godot's reversed depth (1 at the near plane).
extends CompositorEffect

const FORMAT: int = RenderingDevice.DATA_FORMAT_R32_SFLOAT
const GROUP: int = 8
const COPY: String = """
#version 450
layout(local_size_x = 8, local_size_y = 8, local_size_z = 1) in;
layout(set = 0, binding = 0) uniform sampler2D depth_in;
layout(r32f, set = 0, binding = 1) uniform restrict writeonly image2D depth_out;

void main() {
	ivec2 p = ivec2(gl_GlobalInvocationID.xy);
	ivec2 size = imageSize(depth_out);
	if (p.x >= size.x || p.y >= size.y) {
		return;
	}
	imageStore(depth_out, p, vec4(texelFetch(depth_in, p, 0).r));
}
"""

## The picture; black (all far) until the camera first draws.
var texture: Texture2DRD = Texture2DRD.new()

var _rd: RenderingDevice = null
var _shader: RID = RID()
var _pipeline: RID = RID()
var _sampler: RID = RID()
var _picture: RID = RID()
var _size: int = 0
var _input: RDUniform = null
var _output: RDUniform = null
var _failed: bool = false


func _init() -> void:
	effect_callback_type = CompositorEffect.EFFECT_CALLBACK_TYPE_POST_TRANSPARENT


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and _rd != null:
		for rid: RID in [_picture, _pipeline, _shader, _sampler]:
			if rid.is_valid():
				_rd.free_rid(rid)


## Makes the picture `size` texels square, on the rendering thread.
func resize(size: int) -> void:
	RenderingServer.call_on_render_thread(_make_picture.bind(size))


func _make_picture(size: int) -> void:
	if not _ready_device() or size == _size:
		return
	var old := _picture
	var format := RDTextureFormat.new()
	format.format = FORMAT
	format.width = size
	format.height = size
	format.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT \
		| RenderingDevice.TEXTURE_USAGE_CAN_UPDATE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	var zeros := PackedByteArray()
	zeros.resize(size * size * 4)
	_picture = _rd.texture_create(format, RDTextureView.new(), [zeros])
	_size = size
	texture.texture_rd_rid = _picture
	if old.is_valid():
		_rd.free_rid(old)


func _render_callback(_type: int, render_data: RenderData) -> void:
	if not _picture.is_valid() or not _ready_device():
		return
	var buffers := render_data.get_render_scene_buffers() as RenderSceneBuffersRD
	if buffers == null:
		return
	var size := buffers.get_internal_size()
	if size.x != _size or size.y != _size:
		return
	_input.clear_ids()
	_input.add_id(_sampler)
	_input.add_id(buffers.get_depth_layer(0))
	_output.clear_ids()
	_output.add_id(_picture)
	var uniform_set := UniformSetCacheRD.get_cache(_shader, 0, [_input, _output])
	var list := _rd.compute_list_begin()
	_rd.compute_list_bind_compute_pipeline(list, _pipeline)
	_rd.compute_list_bind_uniform_set(list, uniform_set, 0)
	_rd.compute_list_dispatch(list, (_size + GROUP - 1) / GROUP, (_size + GROUP - 1) / GROUP, 1)
	_rd.compute_list_end()


func _ready_device() -> bool:
	if _rd != null:
		return true
	if _failed:
		return false
	_rd = RenderingServer.get_rendering_device()
	if _rd == null:
		_failed = true
		return false
	var source := RDShaderSource.new()
	source.source_compute = COPY
	var spirv := _rd.shader_compile_spirv_from_source(source)
	if not spirv.compile_error_compute.is_empty():
		push_error("Vivify: the shadow depth copy does not compile: " + spirv.compile_error_compute)
		_rd = null
		_failed = true
		return false
	_shader = _rd.shader_create_from_spirv(spirv, "KenbuShadowDepth")
	_pipeline = _rd.compute_pipeline_create(_shader)
	var state := RDSamplerState.new()
	state.min_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	state.mag_filter = RenderingDevice.SAMPLER_FILTER_NEAREST
	_sampler = _rd.sampler_create(state)
	_input = RDUniform.new()
	_input.uniform_type = RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
	_input.binding = 0
	_output = RDUniform.new()
	_output.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE
	_output.binding = 1
	return true

