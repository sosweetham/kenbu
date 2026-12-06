## A Unity ParticleSystem of a Vivify bundle's prefab (its ParticleSystem and ParticleSystemRenderer
## components as kenbu-import keeps them in the sidecar), played as a function of the system's own
## time (`play`, seconds since its prefab was placed), so seeking and pausing need nothing kept.
##
## Each particle is worked out in closed form from its birth: Unity's modules as
## docs.unity3d.com/Manual/ParticleSystemModules describes them, for what they give at a constant
## setting. Played: the main module (lifetime, speed, size, rotation, colour, gravity, looping,
## prewarm, start delay), emission over time and bursts, the shapes Sphere, Hemisphere, Cone, Box and
## Circle, velocity over lifetime (linear, orbital about an offset, speed modifier), size and rotation
## over lifetime, and the Mesh and Billboard render modes with the renderer's first material.
## Everything else is named in `warnings`.
##
## Space: the system's node is a glTF node (Unity's frame with x mirrored, content/space.gd); a
## particle's Unity pose becomes a MultiMesh instance the way kenbu-shader reads a model matrix
## (unity_ObjectToWorld = S_z * MODEL_MATRIX * S_x).
extends MultiMeshInstance3D

## ParticleSystemShapeType.
const SPHERE: int = 0
const SPHERE_SHELL: int = 1
const HEMISPHERE: int = 2
const HEMISPHERE_SHELL: int = 3
const CONE: int = 4
const BOX: int = 5
const CONE_SHELL: int = 7
const CONE_VOLUME: int = 8
const CONE_VOLUME_SHELL: int = 9
const CIRCLE: int = 10
const CIRCLE_EDGE: int = 11
## ParticleSystemRenderMode.
const BILLBOARD: int = 0
const MESH: int = 4
## ParticleSystemRenderSpace (m_RenderAlignment).
const ALIGN_VIEW: int = 0
const ALIGN_WORLD: int = 1
const ALIGN_LOCAL: int = 2
## MinMaxCurve states.
const CONSTANT: int = 0
const CURVE: int = 1
const TWO_CURVES: int = 2
const TWO_CONSTANTS: int = 3
const GRAVITY: float = 9.81
const S_X := Basis(Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, 1.0))
const S_Z := Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0), Vector3(0.0, 0.0, -1.0))
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

var warnings: PackedStringArray = PackedStringArray()

var _duration: float = 5.0
var _looping: bool = true
var _prewarm: bool = false
var _delay: float = 0.0
var _speed_scale: float = 1.0
var _max: int = 1000
var _world_space: bool = false
var _lifetime: Dictionary = {}
var _speed: Dictionary = {}
var _size: Dictionary = {}
var _size_y: Dictionary = {}
var _size_z: Dictionary = {}
var _size_3d: bool = false
var _start_spin: Array[Dictionary] = []
var _rotation_3d: bool = false
var _start_color: Color = Color.WHITE
var _gravity: Dictionary = {}
var _rate: float = 0.0
## [time, count, cycles, interval].
var _bursts: Array[PackedFloat32Array] = []
var _shape: int = -1
var _shape_pose: Transform3D = Transform3D.IDENTITY
## `_emit`'s answer.
var _emit_point: Vector3 = Vector3.ZERO
var _emit_dir: Vector3 = Vector3.ZERO
var _radius: float = 1.0
var _thickness: float = 1.0
var _angle: float = 0.0
var _arc: float = TAU
var _box: Vector3 = Vector3.ONE
var _velocity: Vector3 = Vector3.ZERO
var _velocity_world: bool = false
var _orbital: Vector3 = Vector3.ZERO
var _offset: Vector3 = Vector3.ZERO
var _speed_modifier: float = 1.0
var _size_curve: Dictionary = {}
var _spin: Array[Dictionary] = []
var _spin_3d: bool = false
var _mode: int = MESH
var _align: int = ALIGN_VIEW
var _seed: int = 0
var _capacity: int = 0


## From the sidecar's `system` and `renderer` fields; false (with `warnings`) when nothing can be drawn.
func setup(system: Dictionary, renderer: Dictionary, mesh: Mesh, material: Material, random_seed: int) -> bool:
	_seed = random_seed
	_duration = maxf(_num(system.get("lengthInSec"), 5.0), 0.05)
	_looping = bool(system.get("looping", true))
	_prewarm = bool(system.get("prewarm", false))
	_speed_scale = _num(system.get("simulationSpeed"), 1.0)
	_world_space = int(_num(system.get("moveWithTransform"), 0.0)) == 1
	if _world_space:
		_warn("a world space particle system follows its emitter")
	var initial: Dictionary = _dict(system.get("InitialModule"))
	_delay = _constant(_dict(system.get("startDelay")), 0.0)
	_lifetime = _dict(initial.get("startLifetime"))
	_speed = _dict(initial.get("startSpeed"))
	_size = _dict(initial.get("startSize"))
	_size_y = _dict(initial.get("startSizeY"))
	_size_z = _dict(initial.get("startSizeZ"))
	_size_3d = bool(initial.get("size3D", false))
	_rotation_3d = bool(initial.get("rotation3D", false))
	_start_spin = [_dict(initial.get("startRotationX")), _dict(initial.get("startRotationY")),
		_dict(initial.get("startRotation"))]
	_gravity = _dict(initial.get("gravityModifier"))
	_max = maxi(int(_num(initial.get("maxNumParticles"), 1000.0)), 1)
	var color: Dictionary = _dict(initial.get("startColor"))
	_start_color = _color(color.get("maxColor"))
	if int(_num(color.get("minMaxState"), 0.0)) != CONSTANT:
		_warn("a start colour gradient or random colour is shown as its first colour")
	_read_emission(_dict(system.get("EmissionModule")))
	_read_shape(_dict(system.get("ShapeModule")))
	_read_velocity(_dict(system.get("VelocityModule")))
	var size: Dictionary = _dict(system.get("SizeModule"))
	if _on(size):
		_size_curve = _dict(size.get("curve"))
		if bool(size.get("separateAxes", false)):
			_warn("size over lifetime on separate axes is shown on x")
	var rotation: Dictionary = _dict(system.get("RotationModule"))
	if _on(rotation):
		_spin_3d = bool(rotation.get("separateAxes", false))
		_spin = [_dict(rotation.get("x")), _dict(rotation.get("y")), _dict(rotation.get("curve"))]
	for name: String in ["ColorModule", "ForceModule", "NoiseModule", "ClampVelocityModule", "InheritVelocityModule",
			"ExternalForcesModule", "SizeBySpeedModule", "RotationBySpeedModule", "ColorBySpeedModule",
			"CollisionModule", "TriggerModule", "SubModule", "LightsModule", "TrailModule", "UVModule",
			"CustomDataModule"]:
		if _on(_dict(system.get(name))):
			_warn("the particle %s is not played" % name)
	_mode = int(_num(renderer.get("m_RenderMode"), BILLBOARD))
	_align = int(_num(renderer.get("m_RenderAlignment"), ALIGN_VIEW))
	if _mode != MESH and _mode != BILLBOARD:
		_warn("particle render mode %d is drawn as billboards" % _mode)
		_mode = BILLBOARD
	if mesh == null or material == null:
		_warn("a particle system has no mesh or material to draw")
		return false
	var span := _max_of(_lifetime, 5.0)
	var per_loop := _rate * span + _burst_total() * ceilf(span / _duration + 1.0)
	_capacity = clampi(int(ceilf(per_loop)) + 2, 1, _max)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = _capacity
	mm.visible_instance_count = 0
	multimesh = mm
	material_override = material
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The particles fly far past the mesh's own bounds.
	custom_aabb = AABB(Vector3.ONE * -1.0e4, Vector3.ONE * 2.0e4)
	return true


func _read_emission(emission: Dictionary) -> void:
	if not _on(emission):
		return
	var rate := _dict(emission.get("rateOverTime"))
	_rate = maxf(_constant(rate, 0.0), 0.0)
	if int(_num(rate.get("minMaxState"), 0.0)) == CURVE or int(_num(rate.get("minMaxState"), 0.0)) == TWO_CURVES:
		_warn("an emission rate curve is played at its scalar")
	if _num(_dict(emission.get("rateOverDistance")).get("scalar"), 0.0) > 0.0:
		_warn("emission over distance is not played")
	for raw: Variant in emission.get("m_Bursts", []):
		var burst := _dict(raw)
		var count := _constant(_dict(burst.get("countCurve")), _num(burst.get("minCount"), 0.0))
		_bursts.append(PackedFloat32Array([_num(burst.get("time"), 0.0), maxf(count, 0.0),
			maxf(_num(burst.get("cycleCount"), 1.0), 1.0), maxf(_num(burst.get("repeatInterval"), 0.01), 0.01)]))


func _read_shape(shape: Dictionary) -> void:
	if not _on(shape):
		return
	_shape = int(_num(shape.get("type"), CONE))
	if not _shape in [SPHERE, SPHERE_SHELL, HEMISPHERE, HEMISPHERE_SHELL, CONE, CONE_SHELL, CONE_VOLUME,
			CONE_VOLUME_SHELL, BOX, CIRCLE, CIRCLE_EDGE]:
		_warn("particle shape %d emits from its centre" % _shape)
	var radius: Variant = shape.get("radius")
	_radius = _num(_dict(radius).get("value"), 1.0) if radius is Dictionary else _num(radius, 1.0)
	var arc: Variant = shape.get("arc")
	_arc = deg_to_rad(_num(_dict(arc).get("value"), 360.0) if arc is Dictionary else _num(arc, 360.0))
	_thickness = clampf(_num(shape.get("radiusThickness"), 1.0), 0.0, 1.0)
	if _shape in [SPHERE_SHELL, HEMISPHERE_SHELL, CONE_SHELL, CONE_VOLUME_SHELL, CIRCLE_EDGE]:
		_thickness = 0.0
	_angle = deg_to_rad(clampf(_num(shape.get("angle"), 25.0), 0.0, 90.0))
	var place := _vector(shape.get("m_Position"), Vector3.ZERO)
	var turn := _vector(shape.get("m_Rotation"), Vector3.ZERO)
	_box = _vector(shape.get("m_Scale"), Vector3.ONE)
	var basis := _euler(turn * (PI / 180.0))
	if _shape != BOX:
		basis = basis * Basis.from_scale(_box)
	_shape_pose = Transform3D(basis, place)


func _read_velocity(velocity: Dictionary) -> void:
	if not _on(velocity):
		return
	_velocity = Vector3(_constant(_dict(velocity.get("x")), 0.0), _constant(_dict(velocity.get("y")), 0.0),
		_constant(_dict(velocity.get("z")), 0.0))
	_velocity_world = bool(velocity.get("inWorldSpace", false))
	_orbital = Vector3(_constant(_dict(velocity.get("orbitalX")), 0.0), _constant(_dict(velocity.get("orbitalY")), 0.0),
		_constant(_dict(velocity.get("orbitalZ")), 0.0))
	_offset = Vector3(_constant(_dict(velocity.get("orbitalOffsetX")), 0.0),
		_constant(_dict(velocity.get("orbitalOffsetY")), 0.0), _constant(_dict(velocity.get("orbitalOffsetZ")), 0.0))
	_speed_modifier = _constant(_dict(velocity.get("speedModifier")), 1.0)
	if absf(_constant(_dict(velocity.get("radial")), 0.0)) > 0.0:
		_warn("radial velocity over lifetime is not played")
	if _velocity_world:
		_warn("velocity over lifetime in world space is taken as local")


## Shows the particles alive `t` seconds after the system started playing (play on awake: when its
## prefab was placed). Unity's frame: positions in the system's local frame, as simulated in local
## space.
func play(t: float) -> void:
	if multimesh == null:
		return
	var time := (t - _delay) * _speed_scale + (_duration if _prewarm and _looping else 0.0)
	var shown := 0
	if time >= 0.0:
		var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
		var to_local := global_transform.affine_inverse() if is_inside_tree() else Transform3D.IDENTITY
		var longest := _max_of(_lifetime, 5.0)
		var emit_end := INF if _looping else _duration
		if _rate > 0.0:
			var first := maxi(1, int(floorf((time - longest) * _rate)))
			var last := int(floorf(minf(time, emit_end) * _rate))
			for k in range(first, last + 1):
				if shown >= _capacity:
					break
				if _show(k, float(k) / _rate, time, camera, to_local, shown):
					shown += 1
		for b in _bursts.size():
			var burst := _bursts[b]
			var loops := int(floorf(minf(time, emit_end) / _duration)) if _looping else 0
			for loop in range(maxi(0, loops - int(ceilf(longest / _duration)) - 1), loops + 1):
				for cycle in int(burst[2]):
					var born := loop * _duration + burst[0] + cycle * burst[3]
					if born > time or born > emit_end:
						continue
					for n in int(burst[1]):
						if shown >= _capacity:
							break
						if _show(1000003 * (b + 1) + 7919 * (loop * 64 + cycle) + n, born, time, camera, to_local, shown):
							shown += 1
	multimesh.visible_instance_count = shown


## Places particle `id`, born at `born`, at `time` into slot `slot`; false once it has died.
func _show(id: int, born: float, time: float, camera: Camera3D, to_local: Transform3D, slot: int) -> bool:
	var age := time - born
	var life := _pick(_lifetime, id, 1, 0.0, 5.0)
	if age < 0.0 or age >= life or life <= 0.0:
		return false
	var u := age / life
	# Start: a point and a direction of the shape.
	_emit(id)
	var p0 := _emit_point
	var dir := _emit_dir
	var speed := _pick(_speed, id, 2, 0.0, 5.0)
	var v := (dir * speed + _velocity) * _speed_modifier
	var p := _orbit(p0, v, age)
	var g := _pick(_gravity, id, 3, 0.0, 0.0)
	if g != 0.0:
		p.y -= 0.5 * GRAVITY * g * age * age
	# Size and turn.
	var s := _pick(_size, id, 4, 0.0, 1.0)
	var size := Vector3(s, s, s)
	if _size_3d:
		size = Vector3(s, _pick(_size_y, id, 5, 0.0, 1.0), _pick(_size_z, id, 6, 0.0, 1.0))
	if not _size_curve.is_empty():
		size *= _pick(_size_curve, id, 7, u, 1.0)
	var spin := Vector3(0.0, 0.0, _pick(_start_spin[2], id, 8, 0.0, 0.0))
	if _rotation_3d:
		spin.x = _pick(_start_spin[0], id, 9, 0.0, 0.0)
		spin.y = _pick(_start_spin[1], id, 10, 0.0, 0.0)
	if not _spin.is_empty():
		spin.z += _pick(_spin[2], id, 11, u, 0.0) * age
		if _spin_3d:
			spin.x += _pick(_spin[0], id, 12, u, 0.0) * age
			spin.y += _pick(_spin[1], id, 13, u, 0.0) * age
	# Unity's pose of the particle, as a basis in the system's local frame (Unity axes).
	var turn := _euler(spin)
	var unity_basis := turn
	match _align:
		ALIGN_WORLD:
			# World axes: undo the system's own turn (Unity's world is Godot's with z mirrored).
			unity_basis = (S_X * to_local.basis.orthonormalized() * S_Z) * turn
		_:
			if _mode == BILLBOARD or _align == ALIGN_VIEW:
				var facing := Basis.IDENTITY
				if camera != null:
					facing = S_X * to_local.basis.orthonormalized() * camera.global_basis.orthonormalized() * S_Z
				unity_basis = facing * Basis(Vector3(0.0, 0.0, 1.0), -spin.z)
	var local := Transform3D(S_X * unity_basis * Basis.from_scale(size) * S_X, S_X * p)
	multimesh.set_instance_transform(slot, local)
	multimesh.set_instance_color(slot, _start_color)
	return true


## Velocity `v` with orbital velocity over lifetime about `_offset`: dq/dt = v + w x q (q from the
## offset), a turn about w through the point the drift balances, plus the drift along w.
func _orbit(p0: Vector3, v: Vector3, age: float) -> Vector3:
	var w := _orbital
	var w2 := w.length_squared()
	if w2 < 1e-12:
		return p0 + v * age
	var axis := w / sqrt(w2)
	var along := axis * axis.dot(v)
	var across := v - along
	var centre := w.cross(across) / w2
	var q0 := p0 - _offset
	var q := (q0 - centre).rotated(axis, sqrt(w2) * age) + centre + along * age
	return q + _offset


## The point and direction a particle starts with, from the shape, in the system's frame, into
## `_emit_point` and `_emit_dir`.
func _emit(id: int) -> void:
	var a := _random(id, 20)
	var b := _random(id, 21)
	var c := _random(id, 22)
	var point := Vector3.ZERO
	var dir := Vector3(0.0, 0.0, 1.0)
	match _shape:
		SPHERE, SPHERE_SHELL, HEMISPHERE, HEMISPHERE_SHELL:
			var z := 1.0 - 2.0 * a
			if _shape == HEMISPHERE or _shape == HEMISPHERE_SHELL:
				z = absf(z)
			var r := sqrt(maxf(1.0 - z * z, 0.0))
			var phi := b * _arc
			dir = Vector3(r * cos(phi), r * sin(phi), z)
			point = dir * _radius * _shell(c, 3.0)
		CONE, CONE_SHELL, CONE_VOLUME, CONE_VOLUME_SHELL:
			var phi := a * _arc
			var rr := _shell(b, 2.0)
			var out := Vector3(cos(phi), sin(phi), 0.0)
			point = out * rr * _radius
			dir = (out * sin(_angle * rr) + Vector3(0.0, 0.0, cos(_angle * rr))).normalized()
		BOX:
			point = Vector3(a - 0.5, b - 0.5, c - 0.5) * _box
		CIRCLE, CIRCLE_EDGE:
			var phi := a * _arc
			var out := Vector3(cos(phi), sin(phi), 0.0)
			point = out * _shell(b, 2.0) * _radius
			dir = out
	_emit_point = _shape_pose * point
	_emit_dir = (_shape_pose.basis * dir).normalized()


## A random radius fraction in a shell `_thickness` thick, even over a space of `dims` dimensions.
func _shell(r: float, dims: float) -> float:
	var inner := pow(1.0 - _thickness, dims)
	return pow(lerpf(inner, 1.0, r), 1.0 / dims)


## Quaternion.Euler as Unity applies it (z, then x, then y), from radians.
static func _euler(e: Vector3) -> Basis:
	return Basis(Vector3(0.0, 1.0, 0.0), e.y) * Basis(Vector3(1.0, 0.0, 0.0), e.x) * Basis(Vector3(0.0, 0.0, 1.0), e.z)


## A MinMaxCurve's value for particle `id` at lifetime fraction `u`.
func _pick(curve: Dictionary, id: int, lane: int, u: float, fallback: float) -> float:
	if curve.is_empty():
		return fallback
	var scalar := _num(curve.get("scalar"), fallback)
	match int(_num(curve.get("minMaxState"), 0.0)):
		CURVE:
			return scalar * _sample(_dict(curve.get("maxCurve")), u)
		TWO_CURVES:
			return scalar * lerpf(_sample(_dict(curve.get("minCurve")), u), _sample(_dict(curve.get("maxCurve")), u),
				_random(id, lane))
		TWO_CONSTANTS:
			return lerpf(_num(curve.get("minScalar"), scalar), scalar, _random(id, lane))
	return scalar


## An AnimationCurve at `u`: Hermite between keys with their slopes, held past the ends.
static func _sample(curve: Dictionary, u: float) -> float:
	var found: Variant = curve.get("m_Curve")
	if not found is Array or (found as Array).is_empty():
		return 1.0
	var keys: Array = found
	var first := _dict(keys[0])
	if keys.size() == 1 or u <= _num(first.get("time"), 0.0):
		return _num(first.get("value"), 1.0)
	for i in range(1, keys.size()):
		var k1 := _dict(keys[i])
		var t1 := _num(k1.get("time"), 1.0)
		if u <= t1:
			var k0 := _dict(keys[i - 1])
			var t0 := _num(k0.get("time"), 0.0)
			var dt := maxf(t1 - t0, 1e-6)
			var x := (u - t0) / dt
			var x2 := x * x
			var x3 := x2 * x
			var m0 := _num(k0.get("outSlope"), 0.0) * dt
			var m1 := _num(k1.get("inSlope"), 0.0) * dt
			return (2.0 * x3 - 3.0 * x2 + 1.0) * _num(k0.get("value"), 0.0) + (x3 - 2.0 * x2 + x) * m0 \
				+ (-2.0 * x3 + 3.0 * x2) * _num(k1.get("value"), 0.0) + (x3 - x2) * m1
	return _num(_dict(keys[keys.size() - 1]).get("value"), 1.0)


func _max_of(curve: Dictionary, fallback: float) -> float:
	if curve.is_empty():
		return fallback
	var scalar := _num(curve.get("scalar"), fallback)
	if int(_num(curve.get("minMaxState"), 0.0)) == TWO_CONSTANTS:
		return maxf(scalar, _num(curve.get("minScalar"), scalar))
	return scalar


func _burst_total() -> float:
	var n := 0.0
	for burst in _bursts:
		n += burst[1] * burst[2]
	return n


## Particle `id`'s random number for `lane`, in [0, 1): the same every time it is asked.
func _random(id: int, lane: int) -> float:
	return float(hash(Vector3i(_seed, id, lane)) & 0xFFFFFF) / float(0x1000000)


static func _constant(curve: Dictionary, fallback: float) -> float:
	return _num(curve.get("scalar"), fallback) if not curve.is_empty() else fallback


static func _on(module: Dictionary) -> bool:
	return not module.is_empty() and bool(module.get("enabled", false))


static func _num(v: Variant, fallback: float) -> float:
	return float(v) if v is float or v is int or v is bool else fallback


static func _dict(v: Variant) -> Dictionary:
	return v if v is Dictionary else {}


static func _vector(v: Variant, fallback: Vector3) -> Vector3:
	if not v is Dictionary:
		return fallback
	var d: Dictionary = v
	return Vector3(_num(d.get("x"), fallback.x), _num(d.get("y"), fallback.y), _num(d.get("z"), fallback.z))


static func _color(v: Variant) -> Color:
	if not v is Dictionary:
		return Color.WHITE
	var d: Dictionary = v
	return Color(_num(d.get("r"), 1.0), _num(d.get("g"), 1.0), _num(d.get("b"), 1.0), _num(d.get("a"), 1.0))


func _warn(text: String) -> void:
	var line := "Vivify: " + text
	if not warnings.has(line):
		warnings.append(line)
