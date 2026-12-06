## The blades a "Bytesized/Grass" material grows (Roystan's tessellated geometry-shader grass, which
## Lifelike's bundle carries): Godot has no geometry or tessellation stages, so they are worked out
## here once from the base mesh and drawn as one MultiMesh of blades.
##
## What the bundle's stages do (its DXBC, read for this):
## - Hull: each edge is cut into min(length x _ViewLOD / distance to the camera, _MaxStages) +
##   _BaseStages parts, integer partitioning (rounded up), the inside into the edges' mean. The
##   triangle is cut the Direct3D way, in rings: a ring of n parts holds 3 (n + n - 2) triangles round
##   a ring of n - 2 parts, down to one triangle (odd n) or a point (even n). Every triangle grows one
##   blade at its first corner. Here each base triangle takes its inside count all round, and the
##   camera stands at the mesh's origin: Lifelike's edges reach _MaxStages within 250 edge lengths of
##   the camera (_ViewLOD 500, _MaxStages 2), which takes in the whole field wherever the player is.
## - Geometry, per blade at the corner's position p, normal N and tangent T (w the handedness):
##   p.xy += rand(N) x _RandomPositions; the blade turns rand(p) x 2 pi about the normal and bends
##   rand(p.zzx) x _BendRotationRandom x pi/2 about -tangent; it is (rand(p.zyx) x 2 - 1) x
##   _BladeHeightRandom + _BladeHeight tall, (rand(p.xzy) x 2 - 1) x _BladeWidthRandom + _BladeWidth
##   wide and leans rand(p.yyz) x _BladeForward forward. Three segments at t = 0, 1/3, 2/3 put
##   (+-width (1 - t), forward t^_BladeCurve, height t) through tangent frame x turn x bend, and a tip
##   (0, forward, height); the whole offset grows by saturate(distance to the camera / _ViewLOD) x 2 + 1.
##   rand(v) = frac(sin(dot(v, (12.9898, 78.233, 53.539))) x 43758.547).
## - Wind: before the turn, the blade rotates in the tangent frame by _WindStrength x pi / 4 x cos(a)
##   about (cos a, sin a, 0), a = p.x + p.z + _Time.y. The vertex shader does it each frame from the
##   tangent frame's first two axes in the blade's own space (custom data and colour) and p.x + p.z.
## - Fragment: lerp(_BottomColor, _TopColor, v), unlit, its alpha the glow of Beat Saber's bloom
##   (Shaders.SCENE_GLOW_ENERGY, as the bundle's translated shaders glow).
##
## Space: positions are worked in Unity's object space and stored in the glTF node's (x negated).
extends RefCounted

const Shaders = preload("res://content/shaders.gd")

const SHADER_NAME: String = "Bytesized/Grass"
## The shader's own segment count (its loop runs three times; _BladeSegments is not read).
const SEGMENTS: int = 3
const MIRROR_X := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))

const BODY: String = """
uniform vec4 top_color : source_color = vec4(0.57, 0.84, 0.32, 1.0);
uniform vec4 bottom_color : source_color = vec4(0.0625, 0.375, 0.07, 1.0);
uniform float view_lod = 48.0;
uniform float wind_strength = 0.0;

void vertex() {
	vec3 root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	mat3 to_world = mat3(MODEL_MATRIX);
	vec3 offset = VERTEX - root;
	offset *= clamp(distance(root, CAMERA_POSITION_WORLD) / max(view_lod, 1e-4), 0.0, 1.0) * 2.0 + 1.0;
	float a = INSTANCE_CUSTOM.w + TIME;
	vec3 axis = to_world * (cos(a) * INSTANCE_CUSTOM.xyz + sin(a) * COLOR.rgb);
	if (dot(axis, axis) > 1e-12) {
		axis = normalize(axis);
		// Unity's object space is mirrored in Godot's, which turns a rotation the other way.
		float angle = -wind_strength * 0.78539816 * cos(a);
		offset = offset * cos(angle) + cross(axis, offset) * sin(angle) + axis * dot(axis, offset) * (1.0 - cos(angle));
	}
	VERTEX = root + offset;
}

void fragment() {
	vec4 c = mix(bottom_color, top_color, UV.y);
	ALBEDO = glowing(c.rgb, c.a);
}
"""

static var _shader: Shader = null

var _positions: PackedVector3Array = PackedVector3Array()
var _normals: PackedVector3Array = PackedVector3Array()
var _tangents: PackedFloat32Array = PackedFloat32Array()
var _indices: PackedInt32Array = PackedInt32Array()
var _floats: Dictionary = {}
var _colors: Dictionary = {}
var _at: int = 0
var _transforms: PackedFloat32Array = PackedFloat32Array()
var _count: int = 0
var _tallest: float = 0.0


## Whether the sidecar material `entry` is this grass.
static func grows(entry: Dictionary) -> bool:
	var shader: Variant = entry.get("shader")
	return shader is Dictionary and String((shader as Dictionary).get("name", "")) == SHADER_NAME


## The grass of `mesh` (its first surface, in the glTF node's space) with the sidecar material
## `entry`; null when the mesh has no triangles to grow on.
static func start(mesh: Mesh, entry: Dictionary) -> RefCounted:
	if mesh == null or mesh.get_surface_count() == 0:
		return null
	var arrays := mesh.surface_get_arrays(0)
	var positions: Variant = arrays[Mesh.ARRAY_VERTEX]
	var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
	if not positions is PackedVector3Array or not normals is PackedVector3Array \
			or (normals as PackedVector3Array).size() != (positions as PackedVector3Array).size():
		return null
	var grass: RefCounted = new()
	grass.call(&"_take", arrays, entry)
	return grass


func _take(arrays: Array, entry: Dictionary) -> void:
	_floats = entry.get("floats", {}) if entry.get("floats") is Dictionary else {}
	_colors = entry.get("colors", {}) if entry.get("colors") is Dictionary else {}
	# To Unity's object space: x negated, and the tangent's handedness with it.
	for p: Vector3 in arrays[Mesh.ARRAY_VERTEX]:
		_positions.append(MIRROR_X * p)
	for n: Vector3 in arrays[Mesh.ARRAY_NORMAL]:
		_normals.append(MIRROR_X * n)
	var tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
	if tangents is PackedFloat32Array and (tangents as PackedFloat32Array).size() == _positions.size() * 4:
		var t: PackedFloat32Array = tangents
		for i in _positions.size():
			_tangents.append_array([-t[i * 4], t[i * 4 + 1], t[i * 4 + 2], -signf(t[i * 4 + 3]) if t[i * 4 + 3] != 0.0 else 1.0])
	else:
		for i in _positions.size():
			var n := _normals[i]
			var t := (Vector3.RIGHT if absf(n.x) < 0.9 else Vector3.UP).cross(n).normalized()
			_tangents.append_array([t.x, t.y, t.z, 1.0])
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]
	if indices is PackedInt32Array and not (indices as PackedInt32Array).is_empty():
		_indices = indices
	else:
		for i in _positions.size():
			_indices.append(i)


## Grows the blades of base triangles until `until_usec` (Time.get_ticks_usec; -1 runs to the end).
## True once every triangle has grown its blades.
func grow_some(until_usec: int) -> bool:
	while _at + 2 < _indices.size():
		_grow_triangle(_indices[_at], _indices[_at + 1], _indices[_at + 2])
		_at += 3
		if until_usec >= 0 and Time.get_ticks_usec() >= until_usec:
			break
	return _at + 2 >= _indices.size()


## The blades as one instance in the glTF node's space.
func instance() -> MultiMeshInstance3D:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.use_custom_data = true
	multimesh.mesh = _blade()
	multimesh.instance_count = _count
	if _count > 0:
		multimesh.buffer = _transforms
	var shown := MultiMeshInstance3D.new()
	shown.name = "KenbuGrass"
	shown.multimesh = multimesh
	shown.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The blades grow up to three times taller away from the camera (in the shader).
	shown.extra_cull_margin = _tallest * 2.0
	var material := ShaderMaterial.new()
	if _shader == null:
		_shader = Shader.new()
		_shader.code = "shader_type spatial;\nrender_mode unshaded, fog_disabled, cull_disabled, world_vertex_coords;\n\nconst float GLOW_ENERGY = %s;\nconst float GLOW_WHITEN = %s;\n%s\n%s" % [
			str(Shaders.SCENE_GLOW_ENERGY), str(Shaders.SCENE_GLOW_WHITEN), Shaders.HELPERS, BODY]
	material.shader = _shader
	material.set_shader_parameter(&"top_color", _color("_TopColor", Color(0.57, 0.84, 0.32, 1.0)))
	material.set_shader_parameter(&"bottom_color", _color("_BottomColor", Color(0.0625, 0.375, 0.07, 1.0)))
	material.set_shader_parameter(&"view_lod", _float("_ViewLOD", 48.0))
	material.set_shader_parameter(&"wind_strength", _float("_WindStrength", 0.0))
	shown.material_override = material
	return shown


func blade_count() -> int:
	return _count


func _grow_triangle(a: int, b: int, c: int) -> void:
	var corners: Array[Vector3] = [_positions[a], _positions[b], _positions[c]]
	var stages := 0.0
	for k in 3:
		var p := corners[k]
		var q := corners[(k + 1) % 3]
		var dist := maxf(((p + q) * 0.5).length(), 1e-4)
		stages += minf(p.distance_to(q) * _float("_ViewLOD", 48.0) / dist, _float("_MaxStages", 7.0)) \
			+ _float("_BaseStages", -0.5)
	var n := maxi(ceili(stages / 3.0), 1)
	var ring := 0
	while n - 2 * ring >= 1:
		var parts := n - 2 * ring
		var inner := float(ring) / float(n)
		if parts == 1:
			_blade_at(a, b, c, Vector3(1.0 - 2.0 * inner, inner, inner))
			break
		var outer_corners := _ring(inner)
		var inner_corners := _ring(float(ring + 1) / float(n))
		for side in 3:
			var from: Vector3 = outer_corners[side]
			var to: Vector3 = outer_corners[(side + 1) % 3]
			for i in parts:
				_blade_at(a, b, c, from.lerp(to, float(i) / float(parts)))
			var inner_from: Vector3 = inner_corners[side]
			var inner_to: Vector3 = inner_corners[(side + 1) % 3]
			for j in parts - 2:
				_blade_at(a, b, c, inner_from.lerp(inner_to, float(j) / float(parts - 2)))
		ring += 1


## The corners of the ring `inset` (a share of the triangle) in from the edges, as barycentrics.
static func _ring(inset: float) -> Array[Vector3]:
	return [Vector3(1.0 - 2.0 * inset, inset, inset), Vector3(inset, 1.0 - 2.0 * inset, inset),
		Vector3(inset, inset, 1.0 - 2.0 * inset)]


func _blade_at(a: int, b: int, c: int, w: Vector3) -> void:
	var pos := _positions[a] * w.x + _positions[b] * w.y + _positions[c] * w.z
	var normal := _normals[a] * w.x + _normals[b] * w.y + _normals[c] * w.z
	var tangent := _tangent(a) * w.x + _tangent(b) * w.y + _tangent(c) * w.z
	var handed := _tangents[a * 4 + 3] * w.x + _tangents[b * 4 + 3] * w.y + _tangents[c * 4 + 3] * w.z
	var offset := _rand(normal) * _float("_RandomPositions", 10.0)
	pos.x += offset
	pos.y += offset
	var binormal := normal.cross(tangent) * handed
	var frame := Basis(tangent, binormal, normal)
	var turn := Basis(Vector3(0.0, 0.0, 1.0), _rand(pos) * TAU)
	var bend := Basis(Vector3(-1.0, 0.0, 0.0), _rand(Vector3(pos.z, pos.z, pos.x)) * _float("_BendRotationRandom", 0.2) * PI * 0.5)
	var height := (_rand(Vector3(pos.z, pos.y, pos.x)) * 2.0 - 1.0) * _float("_BladeHeightRandom", 0.3) + _float("_BladeHeight", 0.5)
	var width := (_rand(Vector3(pos.x, pos.z, pos.y)) * 2.0 - 1.0) * _float("_BladeWidthRandom", 0.02) + _float("_BladeWidth", 0.05)
	var forward := maxf(_rand(Vector3(pos.y, pos.y, pos.z)) * _float("_BladeForward", 0.38), 1e-4)
	var rest := turn * bend * Basis.from_scale(Vector3(width, forward, height))
	var blade := MIRROR_X * frame * rest
	var origin := MIRROR_X * pos
	# The tangent frame's x and y axes in the blade's own space, about which the wind turns it.
	var back := rest.inverse()
	_transforms.append_array([blade.x.x, blade.y.x, blade.z.x, origin.x, blade.x.y, blade.y.y, blade.z.y, origin.y,
		blade.x.z, blade.y.z, blade.z.z, origin.z, back.y.x, back.y.y, back.y.z, 1.0,
		back.x.x, back.x.y, back.x.z, pos.x + pos.z])
	_count += 1
	_tallest = maxf(_tallest, absf(height))


func _tangent(i: int) -> Vector3:
	return Vector3(_tangents[i * 4], _tangents[i * 4 + 1], _tangents[i * 4 + 2])


## The shader's hash: frac(sin(dot(v, (12.9898, 78.233, 53.539))) x 43758.547).
static func _rand(v: Vector3) -> float:
	var s := sin(v.dot(Vector3(12.9898, 78.233, 53.539))) * 43758.547
	return s - floorf(s)


## One blade in its own frame (x across, y forward, z up): SEGMENTS pairs of corners and the tip,
## u 0 on the +x side, v up the blade, forward bent by t^_BladeCurve.
func _blade() -> ArrayMesh:
	var curve := _float("_BladeCurve", 2.0)
	var vertices := PackedVector3Array()
	var uvs := PackedVector2Array()
	for i in SEGMENTS:
		var t := float(i) / float(SEGMENTS)
		var lean := pow(t, curve) if t > 0.0 else 0.0
		vertices.append(Vector3(1.0 - t, lean, t))
		uvs.append(Vector2(0.0, t))
		vertices.append(Vector3(-(1.0 - t), lean, t))
		uvs.append(Vector2(1.0, t))
	vertices.append(Vector3(0.0, 1.0, 1.0))
	uvs.append(Vector2(0.5, 1.0))
	var indices := PackedInt32Array()
	for i in vertices.size() - 2:
		indices.append_array([i, i + 1, i + 2])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _float(name: String, fallback: float) -> float:
	var v: Variant = _floats.get(name)
	return float(v) if v is float or v is int else fallback


func _color(name: String, fallback: Color) -> Color:
	var v: Variant = _colors.get(name)
	if v is Array and (v as Array).size() >= 4:
		return Color(float(v[0]), float(v[1]), float(v[2]), float(v[3]))
	return fallback
