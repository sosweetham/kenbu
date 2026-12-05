## A translated pass (tools/kenbu-shader, as content/translated/translated.gd completes it) rewritten as
## GLSL for RenderingDevice, to draw as Unity's Graphics.Blit draws a material: a quad from (0, 0) to
## (1, 1) with the same UVs, through an identity model and view and an orthographic projection onto
## the destination, the source bound as `_MainTex`. kenbu-shader's stage functions are plain GLSL;
## only `vertex()` and `fragment()` use Godot's built-ins, and those are given here:
##
## - Destinations are stored the way Unity's are read: row 0 is the bottom of the picture (Vivify's
##   textures and game/vivify/post.gd's copies of the camera image), so the projection maps y = 0 to
##   row 0 and FRAGCOORD counts rows from the top, as kenbu-shader expects Godot's to.
## - The camera's own matrices (`unity_CameraProjection`, `_WorldSpaceCameraPos`, `_ZBufferParams`,
##   unity_CameraToWorld) stay the camera's, as Unity keeps them through OnRenderImage.
## - Uniforms other than samplers live in one std140 block, each member at a 16-byte boundary
##   (`block`); samplers follow it at bindings 2 and up (`samplers`).
extends RefCounted

const VIEW_BINDING: int = 0
const MATERIAL_BINDING: int = 1
const FIRST_SAMPLER_BINDING: int = 2
## Bytes of the KenbuDraw push constant: kb_size, kb_clock.
const PUSH_BYTES: int = 32

## Godot built-ins in `vertex()` and `fragment()` and what stands for them. The camera's projection and
## view are kept where kenbu-shader builds Unity's camera matrices from them (builtins.rs).
const CAMERA_FORMS: Array = [
	["KENBU_GL_FROM_GODOT * PROJECTION_MATRIX", "KENBU_GL_FROM_GODOT * kb_cam_proj"],
	["KENBU_MIRROR_Z * VIEW_MATRIX * KENBU_MIRROR_Z", "KENBU_MIRROR_Z * kb_cam_view * KENBU_MIRROR_Z"],
]
const BUILTINS: Dictionary = {
	"VERTEX": "kb_vertex",
	"UV": "kb_uv",
	"UV2": "kb_uv",
	"NORMAL": "vec3(0.0, 0.0, 1.0)",
	"TANGENT": "vec3(1.0, 0.0, 0.0)",
	"BINORMAL": "vec3(0.0, 1.0, 0.0)",
	"COLOR": "vec4(1.0)",
	"MODEL_MATRIX": "kb_model",
	"VIEW_MATRIX": "kb_view",
	"INV_VIEW_MATRIX": "kb_inv_view",
	"PROJECTION_MATRIX": "kb_proj",
	"INV_PROJECTION_MATRIX": "kb_inv_proj",
	"TIME": "kb_clock.x",
	"VIEWPORT_SIZE": "kb_size.xy",
	"FRAGCOORD": "kb_fragcoord",
	"SCREEN_UV": "kb_screen_uv",
	"FRONT_FACING": "true",
	"VIEW_INDEX": "int(kb_clock.y)",
	"VERTEX_ID": "gl_VertexIndex",
	"INSTANCE_ID": "gl_InstanceIndex",
	"POSITION": "kb_position",
}

const HEADER: String = """#version 450
layout(set = 0, binding = 0, std140) uniform KenbuView {
	mat4 kb_inv_view;
	mat4 kb_inv_proj;
	mat4 kb_cam_proj;
	mat4 kb_cam_view;
};
layout(push_constant, std430) uniform KenbuDraw {
	vec4 kb_size;
	vec4 kb_clock;
};
"""

## Unity's model and view through a blit (identity once kenbu-shader's mirrors are applied) and its
## projection onto a texture read bottom row first: (0, 0) to (1, 1) onto the whole target.
const BLIT_SPACE: String = """const mat4 kb_model = mat4(vec4(-1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, -1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
const mat4 kb_view = mat4(vec4(1.0, 0.0, 0.0, 0.0), vec4(0.0, 1.0, 0.0, 0.0), vec4(0.0, 0.0, -1.0, 0.0), vec4(0.0, 0.0, 0.0, 1.0));
const mat4 kb_proj = mat4(vec4(2.0, 0.0, 0.0, 0.0), vec4(0.0, 2.0, 0.0, 0.0), vec4(0.0, 0.0, 0.0, 0.0), vec4(-1.0, -1.0, 0.5, 1.0));
"""

static var _uniform_re: RegEx = null
static var _varying_re: RegEx = null
static var _target_re: RegEx = null
static var _builtin_res: Dictionary = {}


## The GLSL of `code` (a completed translated pass): {"ok": true, "vertex", "fragment", "block":
## [{name, type, array, offset, color}], "block_size", "samplers": [{name, type, binding, hints}]},
## or {"ok": false, "error"}.
static func convert(code: String) -> Dictionary:
	_compile_patterns()
	var defines := PackedStringArray()
	var consts := PackedStringArray()
	var functions := PackedStringArray()
	var block: Array[Dictionary] = []
	var samplers: Array[Dictionary] = []
	var varyings: Array[Dictionary] = []
	var vertex_body := ""
	var fragment_body := ""
	var lines := code.split("\n")
	var i := 0
	var offset := 16
	while i < lines.size():
		var line := lines[i]
		var stripped := line.strip_edges()
		i += 1
		if stripped.is_empty() or stripped.begins_with("//") or stripped.begins_with("shader_type") \
				or stripped.begins_with("render_mode") or stripped.begins_with("stencil_mode"):
			continue
		if stripped.begins_with("#"):
			defines.append(stripped)
			continue
		if stripped.begins_with("uniform ") or stripped.begins_with("global uniform ") \
				or stripped.begins_with("instance uniform "):
			var m := _uniform_re.search(stripped)
			if m == null:
				return {"ok": false, "error": "uniform not understood: " + stripped}
			var type := m.get_string(1)
			var uname := m.get_string(2)
			var array := m.get_string(4).to_int() if not m.get_string(4).is_empty() else 0
			var hints := m.get_string(6).strip_edges()
			if type.begins_with("sampler"):
				samplers.append({"name": uname, "type": type, "binding": FIRST_SAMPLER_BINDING + samplers.size(),
					"hints": hints})
			else:
				var size := _member_size(type) * maxi(array, 1)
				if size <= 0:
					return {"ok": false, "error": "uniform type not supported in a blit: " + type}
				block.append({"name": uname, "type": type, "array": array, "offset": offset,
					"color": hints.contains("source_color")})
				offset += size
			continue
		if stripped.begins_with("varying "):
			var v := _varying_re.search(stripped)
			if v == null:
				return {"ok": false, "error": "varying not understood: " + stripped}
			varyings.append({"flat": not v.get_string(1).is_empty(), "type": v.get_string(2), "name": v.get_string(3)})
			continue
		if stripped.begins_with("const "):
			consts.append(line)
			continue
		# A function: its lines up to the brace that closes it.
		var text := PackedStringArray([line])
		var depth := line.count("{") - line.count("}")
		while (depth > 0 or not line.contains("{")) and i < lines.size():
			line = lines[i]
			i += 1
			text.append(line)
			depth += line.count("{") - line.count("}")
			if depth == 0 and line.contains("}"):
				break
		var joined := "\n".join(text)
		if stripped.begins_with("void vertex()"):
			vertex_body = _body(joined)
		elif stripped.begins_with("void fragment()"):
			fragment_body = _body(joined)
		elif stripped.begins_with("void light()"):
			continue
		else:
			functions.append(joined)
	if vertex_body.is_empty() or fragment_body.is_empty():
		return {"ok": false, "error": "no vertex() or fragment()"}
	var target := _target_re.search(fragment_body)
	var out_name := target.get_string(1) if target != null else ""

	var common := PackedStringArray([HEADER])
	common.append_array(defines)
	var members := PackedStringArray(["layout(set = 0, binding = 1, std140) uniform KenbuMaterial {",
		"\tlayout(offset = 0) vec4 kb_unused;"])
	for member in block:
		members.append("\tlayout(offset = %d) %s %s%s;" % [member.offset, member.type, member.name,
			"[%d]" % member.array if int(member.array) > 0 else ""])
	members.append("};")
	common.append("\n".join(members))
	for s in samplers:
		common.append("layout(set = 0, binding = %d) uniform %s %s;" % [s.binding, s.type, s.name])
	common.append_array(consts)
	common.append(BLIT_SPACE)

	var vertex := PackedStringArray(common)
	var fragment := PackedStringArray(common)
	for k in varyings.size():
		var v: Dictionary = varyings[k]
		var qualifier := "flat " if bool(v.flat) else ""
		vertex.append("layout(location = %d) %sout %s %s;" % [k, qualifier, v.type, v.name])
		fragment.append("layout(location = %d) %sin %s %s;" % [k, qualifier, v.type, v.name])
	fragment.append("layout(location = 0) out vec4 kb_out;")
	# The pixel stage's function may discard or take derivatives, which a vertex stage cannot.
	for function in functions:
		if not function.contains(" kenbu_fs("):
			vertex.append(function)
		if not function.contains(" kenbu_vs(") and not function.contains(" kenbu_ds("):
			fragment.append(function)
	vertex.append("""void main() {
	vec2 kb_corner = vec2(float((gl_VertexIndex << 1) & 2), float(gl_VertexIndex & 2));
	vec3 kb_vertex = vec3(-kb_corner.x, kb_corner.y, 0.0);
	vec2 kb_uv = kb_corner;
	vec4 kb_position = vec4(0.0);
%s
	gl_Position = kb_position;
}""" % _godot_free(vertex_body))
	var kept := PackedStringArray()
	for line in fragment_body.split("\n"):
		var s := line.strip_edges()
		if s.begins_with("#") or s.begins_with("ALBEDO") or s.begins_with("ALPHA") or s.begins_with("DEPTH") \
				or s.begins_with("EMISSION"):
			continue
		kept.append(line)
	fragment.append("""void main() {
	vec4 kb_fragcoord = vec4(gl_FragCoord.x, kb_size.y - gl_FragCoord.y, gl_FragCoord.z, gl_FragCoord.w);
	vec2 kb_screen_uv = kb_fragcoord.xy * kb_size.zw;
%s
	kb_out = %s;
}""" % [_godot_free("\n".join(kept)), out_name if not out_name.is_empty() else "vec4(0.0)"])
	return {"ok": true, "vertex": "\n".join(vertex), "fragment": "\n".join(fragment), "block": block,
		"block_size": offset, "samplers": samplers}


## Bytes a block member takes at a 16-byte boundary (std140 pads an array's elements to 16), or 0.
static func _member_size(type: String) -> int:
	match type:
		"float", "int", "uint", "bool", "vec2", "vec3", "vec4", "ivec2", "ivec3", "ivec4", "uvec2", "uvec3", \
				"uvec4", "bvec2", "bvec3", "bvec4":
			return 16
		"mat2":
			return 32
		"mat3":
			return 48
		"mat4":
			return 64
	return 0


static func _body(function: String) -> String:
	var open := function.find("{")
	var close := function.rfind("}")
	return function.substr(open + 1, close - open - 1) if open >= 0 and close > open else ""


static func _godot_free(body: String) -> String:
	var out := body
	for pair: Array in CAMERA_FORMS:
		out = out.replace(pair[0], pair[1])
	for name: String in BUILTINS:
		out = (_builtin_res[name] as RegEx).sub(out, BUILTINS[name], true)
	return out


static func _compile_patterns() -> void:
	if _uniform_re != null:
		return
	_uniform_re = RegEx.create_from_string(
		"^(?:global |instance )?uniform\\s+(\\w+)\\s+(\\w+)\\s*(\\[(\\d+)\\])?\\s*(:\\s*([^=;]*))?(=\\s*([^;]*))?;")
	_varying_re = RegEx.create_from_string("^varying\\s+(flat\\s+)?(\\w+)\\s+(\\w+)\\s*;")
	_target_re = RegEx.create_from_string("ALBEDO\\s*=\\s*(?:kenbu_glowing\\()?(o\\d+)\\.rgb")
	for name: String in BUILTINS:
		_builtin_res[name] = RegEx.create_from_string("\\b%s\\b" % name)


## Writes `value` (a ShaderMaterial parameter) into `bytes` for block member `member`.
static func encode(bytes: PackedByteArray, member: Dictionary, value: Variant) -> void:
	var at := int(member.offset)
	var type := String(member.type)
	var count := maxi(int(member.array), 1)
	var stride := _member_size(type)
	for k in count:
		var item: Variant = value
		if int(member.array) > 0:
			item = _element(value, k)
		_encode_one(bytes, at + k * stride, type, item, bool(member.color))


static func _element(value: Variant, k: int) -> Variant:
	if value is Array or value is PackedFloat32Array or value is PackedVector4Array or value is PackedColorArray \
			or value is PackedVector3Array or value is PackedVector2Array or value is PackedInt32Array:
		return value[k] if k < value.size() else null
	return null


static func _encode_one(bytes: PackedByteArray, at: int, type: String, value: Variant, color: bool) -> void:
	var lanes := _lanes(value)
	if color and value is Color:
		var c := (value as Color).srgb_to_linear()
		lanes = PackedFloat32Array([c.r, c.g, c.b, c.a])
	match type:
		"int", "ivec2", "ivec3", "ivec4", "bool", "bvec2", "bvec3", "bvec4":
			for j in _width(type):
				bytes.encode_s32(at + j * 4, int(lanes[j]) if j < lanes.size() else 0)
		"uint", "uvec2", "uvec3", "uvec4":
			for j in _width(type):
				bytes.encode_u32(at + j * 4, maxi(int(lanes[j]), 0) if j < lanes.size() else 0)
		"mat2", "mat3", "mat4":
			var n := 2 if type == "mat2" else (3 if type == "mat3" else 4)
			var m := _matrix(value)
			for col in n:
				for row in n:
					bytes.encode_float(at + col * 16 + row * 4, m[col][row])
		_:
			for j in _width(type):
				bytes.encode_float(at + j * 4, lanes[j] if j < lanes.size() else 0.0)


static func _width(type: String) -> int:
	var last := type.substr(type.length() - 1)
	return last.to_int() if last.is_valid_int() else 1


static func _lanes(value: Variant) -> PackedFloat32Array:
	if value is float or value is int:
		return PackedFloat32Array([float(value)])
	if value is bool:
		return PackedFloat32Array([1.0 if value else 0.0])
	if value is Vector2 or value is Vector2i:
		return PackedFloat32Array([value.x, value.y])
	if value is Vector3 or value is Vector3i:
		return PackedFloat32Array([value.x, value.y, value.z])
	if value is Vector4 or value is Vector4i or value is Quaternion:
		return PackedFloat32Array([value.x, value.y, value.z, value.w])
	if value is Color:
		var c: Color = value
		return PackedFloat32Array([c.r, c.g, c.b, c.a])
	return PackedFloat32Array()


static func _matrix(value: Variant) -> Projection:
	if value is Projection:
		return value
	if value is Transform3D:
		return Projection(value as Transform3D)
	if value is Basis:
		return Projection(Transform3D(value as Basis, Vector3.ZERO))
	return Projection.IDENTITY
