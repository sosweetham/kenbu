## What a cut leaves behind, all of it brief so it never hides the lanes for long: the note or link
## splits where the blade crossed it, at the swing's angle, and its two pieces part across the cut,
## carry on past the player along the object's flight, tumble and shrink away; a slash of light
## marks the cut, sparks fly out along it and all round, and a dust of motes hangs and falls. A bomb
## bursts into sparks of its core's colour. Blades that touch or pass through each other throw
## sparks of their own (game/sparks.gd). Fixed rings of
## pieces and sparks are reused, the oldest first; motion is a function of song time, so pausing
## freezes it.
extends Node3D

const Looks = preload("res://game/looks.gd")
const Layers = preload("res://game/layers.gd")
const Palette = preload("res://game/palette.gd")
const Sparks = preload("res://game/sparks.gd")

const CAPACITY: int = 48
const LIFE: float = 0.7
## m/s each piece moves away from the cut, and along the swing.
const SEPARATION: float = 1.4
const FOLLOW: float = 1.2
## Fraction of the object's speed the pieces keep along its flight, so they pass the player and
## leave behind them; the parting takes them to either side.
const CARRY: float = 0.6
const GRAVITY: float = 6.0
const TUMBLE: float = 6.0
## The farthest a cut may lie from the centre, as a fraction of the body's extent across it, so
## neither piece is a sliver.
const MAX_OFFSET: float = 0.6

## A cut throws a burst of spark streaks all round the cut, then a dust of small motes that hangs
## and falls for about a second, as cuts do in the footage of the maps Kenbu plays (43a25 Lifelike
## at 10.8 s and 78 s).
const SPARKS: int = 1536
const SPARKS_PER_CUT: int = 40
const SPARKS_PER_LINK: int = 8
const SPARKS_PER_BOMB: int = 28
const SPARK_LIFE: Vector2 = Vector2(0.35, 0.9)
## m/s^2 the sparks fall by.
const SPARK_GRAVITY: float = 5.0
const SPARK_SPEED: Vector2 = Vector2(1.0, 3.5)
const DUST_PER_CUT: int = 36
const DUST_PER_LINK: int = 8
const DUST_LIFE: Vector2 = Vector2(0.8, 1.5)
const DUST_SPEED: Vector2 = Vector2(0.15, 0.9)
const DUST_GRAVITY: float = 0.8
const DUST_SIZE: float = 0.022
## The share of a cut's sparks that leave along the swing; the rest fly out all round.
const SPARKS_ALONG: float = 0.4
## Radians a spark may leave the cut line by.
const SPARK_SPREAD: float = 0.8
const SPARK_WIDTH: float = 0.009
## Seconds of its own flight a spark's streak is long.
const SPARK_STREAK: float = 0.015
const SLASH_LIFE: float = 0.11
const SLASH_LENGTH: float = 0.95
const SLASH_WIDTH: float = 0.03
const HIDDEN := Transform3D(Basis(Vector3.ZERO, Vector3.ZERO, Vector3.ZERO), Vector3.ZERO)

## Sparks where the blades touch each other; game/cutter.gd feeds it the contact.
var clash_sparks: Sparks = null
## A Vivify map's scene (game/vivify/scene.gd), whose cut-piece looks (AssignObjectPrefab
## debrisAsset) a piece shows: per slot the copy, its look and colour, and whether it hides the
## piece's own look.
var vivify: Node = null
var _prefabs: Array[Node3D] = []
var _prefab_keys: PackedVector2Array = PackedVector2Array()
var _hides_own: PackedByteArray = PackedByteArray()
## Per slot, the cut as Beat Saber's debris shaders take it (`_CutPlane`).
var _planes: PackedVector4Array = PackedVector4Array()

var _looks: Looks
var _njs: float = 10.0
## Each slot keeps a piece of each shape and shows one (`_link`), coloured by its surface material:
## setting a node's mesh or material_override disconnects it from the old shared resource's signals
## and connects it to the new one's, which allocates during play (MeshInstance3D.set_mesh,
## GeometryInstance3D.set_material_override); a surface material connects nothing.
var _pieces: Array[MeshInstance3D] = []
var _link_pieces: Array[MeshInstance3D] = []
var _link: PackedByteArray = PackedByteArray()
var _alive: PackedByteArray = PackedByteArray()
var _birth: PackedFloat64Array = PackedFloat64Array()
var _origin: PackedVector3Array = PackedVector3Array()
var _velocity: PackedVector3Array = PackedVector3Array()
var _axis: PackedVector3Array = PackedVector3Array()
var _turn: PackedFloat32Array = PackedFloat32Array()
var _scale: PackedFloat32Array = PackedFloat32Array()
var _rest: Array[Basis] = []
## Each piece's middle in its mesh's space, which it tumbles about.
var _pivot: PackedVector3Array = PackedVector3Array()
var _next: int = 0

var _sparks: MultiMesh = MultiMesh.new()
var _spark_alive: PackedByteArray = PackedByteArray()
var _spark_birth: PackedFloat64Array = PackedFloat64Array()
var _spark_life: PackedFloat32Array = PackedFloat32Array()
var _spark_origin: PackedVector3Array = PackedVector3Array()
## Zero for a slash, which stays where the cut was.
var _spark_velocity: PackedVector3Array = PackedVector3Array()
var _spark_along: PackedVector3Array = PackedVector3Array()
var _spark_color: PackedColorArray = PackedColorArray()
## 1 for a dust mote: a small square that drifts and falls slowly, not a streak.
var _spark_dust: PackedByteArray = PackedByteArray()
var _next_spark: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func setup(looks: Looks, njs: float) -> void:
	_looks = looks
	_njs = njs
	_alive.resize(CAPACITY)
	_birth.resize(CAPACITY)
	_origin.resize(CAPACITY)
	_velocity.resize(CAPACITY)
	_axis.resize(CAPACITY)
	_turn.resize(CAPACITY)
	_scale.resize(CAPACITY)
	_rest.resize(CAPACITY)
	_pivot.resize(CAPACITY)
	_link.resize(CAPACITY)
	_prefabs.resize(CAPACITY)
	_prefab_keys.resize(CAPACITY)
	_hides_own.resize(CAPACITY)
	_planes.resize(CAPACITY)
	for i in CAPACITY:
		_pieces.append(_piece(looks.tile))
		_link_pieces.append(_piece(looks.link))
	_build_sparks()
	clash_sparks = Sparks.new()
	clash_sparks.setup(looks)
	add_child(clash_sparks)


## Splits an object at `centre` along `direction` (a unit vector in the object's face plane, the swing
## across its face) at song time `t`. The cut line lies `offset` from the centre along the direction
## turned a quarter anticlockwise; `roll` is the body's own turn in that plane (Spawner.rolls), so the
## pieces are the body clipped at that line. `tint` is a Chroma map's colour for the object
## (Looks.tint; alpha 0 for its own), which its pieces and sparks take; without `pieces`
## (`disableDebris`) only the slash and sparks show. An object a map turns, moves or sizes (Noodle
## Extensions, lane rotation) gives its `frame` (the spawner's pose basis, scale included) and its
## velocity along its path (`flight`, m/s): its pieces part across the cut in its own plane, at its
## size, and carry on along its path; by default the face is the grid's and the object flies straight
## at the player at the play's note jump speed.
func split(centre: Vector3, direction: Vector2, offset: float, roll: float, color: int, link: bool,
		t: float, tint: Color = Color(0.0, 0.0, 0.0, 0.0), pieces: bool = true,
		frame: Basis = Basis.IDENTITY, flight: Vector3 = Vector3.ZERO, look: int = -1) -> void:
	var line := direction if direction != Vector2.ZERO else Vector2.RIGHT
	var normal := Vector2(-line.y, line.x)
	var framed := frame != Basis.IDENTITY
	var turn := frame.orthonormalized() if framed else Basis.IDENTITY
	var carry := flight * CARRY if flight != Vector3.ZERO else Vector3(0.0, 0.0, _njs * CARRY)
	var half := Vector2(Looks.LINK_SIZE.x, Looks.LINK_SIZE.y) * 0.5 if link else Vector2.ONE * (Looks.TILE_SIZE * 0.5)
	var across := normal.rotated(-roll)
	var cut := clampf(offset, -MAX_OFFSET * _extent(half, across), MAX_OFFSET * _extent(half, across))
	var rest := Basis(Vector3.BACK, roll)
	if framed:
		rest = frame * rest
	for side in (2 if pieces else 0):
		var i := _next
		_next = (_next + 1) % CAPACITY
		var away := normal if side == 0 else -normal
		var outward := across if side == 0 else -across
		var from := cut if side == 0 else -cut
		var pivot := Vector3(outward.x, outward.y, 0.0) * (0.5 * (from + _extent(half, outward)))
		_alive[i] = 1
		_birth[i] = t
		_rest[i] = rest
		_pivot[i] = pivot
		_origin[i] = centre + rest * pivot
		var parting := Vector3(away.x * SEPARATION + line.x * FOLLOW, away.y * SEPARATION + line.y * FOLLOW, 0.0)
		_velocity[i] = (turn * parting if framed else parting) + carry
		_axis[i] = turn * Vector3(line.x, line.y, 0.0) if framed else Vector3(line.x, line.y, 0.0)
		_turn[i] = TUMBLE if side == 0 else -TUMBLE
		_scale[i] = 1.0
		var shape := 1 if link else 0
		if _link[i] != shape:
			_shown(i).visible = false
			_link[i] = shape
		var piece := _shown(i)
		piece.set_surface_override_material(0, _looks.cut_piece[color])
		piece.set_instance_shader_parameter(&"chroma", tint)
		piece.set_instance_shader_parameter(&"clip", Vector3(outward.x, outward.y, from))
		_drop_prefab(i)
		if look >= 0 and vivify != null and is_instance_valid(vivify):
			_dress_prefab(i, look, color, Vector4(outward.x, outward.y, 0.0, -from))
	var hot := (tint if tint.a > 0.0 else _looks.colors[color]).lerp(Color.WHITE, 0.45)
	var along := Vector3(line.x, line.y, 0.0)
	if framed:
		along = turn * along
	var on_cut := centre + frame * Vector3(normal.x, normal.y, 0.0) * cut
	_spark(on_cut, Vector3.ZERO, along, hot, SLASH_LIFE * (0.6 if link else 1.0), t)
	var count := SPARKS_PER_LINK if link else SPARKS_PER_CUT
	for k in count:
		var way := line.rotated(_rng.randf_range(-SPARK_SPREAD, SPARK_SPREAD)) if k < count * SPARKS_ALONG \
			else Vector2.RIGHT.rotated(_rng.randf() * TAU)
		var speed := _rng.randf_range(SPARK_SPEED.x, SPARK_SPEED.y)
		var velocity := Vector3(way.x * speed, way.y * speed, _rng.randf_range(-0.6, 0.6))
		if framed:
			velocity = turn * velocity
		_spark(on_cut, velocity, velocity.normalized(), hot, _rng.randf_range(SPARK_LIFE.x, SPARK_LIFE.y), t)
	for k in (DUST_PER_LINK if link else DUST_PER_CUT):
		var drift := Vector3(_rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0), _rng.randf_range(-1.0, 1.0))
		drift = drift.normalized() * _rng.randf_range(DUST_SPEED.x, DUST_SPEED.y) if drift != Vector3.ZERO else Vector3.UP * DUST_SPEED.x
		var from := on_cut + Vector3(_rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.2, 0.2), _rng.randf_range(-0.1, 0.1))
		_spark(from, drift, Vector3.RIGHT, Color.WHITE, _rng.randf_range(DUST_LIFE.x, DUST_LIFE.y), t, true)


## A bomb going off at `centre` at song time `t`, its sparks the colour of its core: `tint` when a
## Chroma map gives the bomb one (alpha 0 for none). Without `pieces` (`disableDebris`) it goes off
## without them. A turned bomb gives its `frame`, as `split` takes it: its burst spreads in its own plane.
func burst(centre: Vector3, t: float, tint: Color = Color(0.0, 0.0, 0.0, 0.0), pieces: bool = true,
		frame: Basis = Basis.IDENTITY) -> void:
	if not pieces:
		return
	var framed := frame != Basis.IDENTITY
	var turn := frame.orthonormalized() if framed else Basis.IDENTITY
	var core := tint if tint.a > 0.0 else Palette.VOID_CORE
	for k in SPARKS_PER_BOMB:
		var way := Vector2.RIGHT.rotated(_rng.randf() * TAU)
		var speed := _rng.randf_range(SPARK_SPEED.x, SPARK_SPEED.y)
		var velocity := Vector3(way.x * speed, way.y * speed, _rng.randf_range(-1.0, 1.0))
		if framed:
			velocity = turn * velocity
		_spark(centre, velocity, velocity.normalized(), core,
			_rng.randf_range(SPARK_LIFE.x, SPARK_LIFE.y) * 1.3, t)


func update(t: float) -> void:
	for i in CAPACITY:
		if _alive[i] == 0:
			continue
		var age := t - _birth[i]
		var piece := _shown(i)
		if age < 0.0 or age > LIFE:
			_alive[i] = 0
			piece.visible = false
			_drop_prefab(i)
			continue
		var gone := age / LIFE
		var pose := Basis(_axis[i], _turn[i] * age) * _rest[i] * maxf(_scale[i] * (1.0 - gone * gone * gone), 0.001)
		var at := _origin[i] + _velocity[i] * age + Vector3(0.0, -0.5 * GRAVITY * age * age, 0.0)
		piece.transform = Transform3D(pose, at - pose * _pivot[i])
		piece.visible = _hides_own[i] == 0
		if _prefabs[i] != null:
			_prefabs[i].transform = piece.transform
			vivify.call(&"set_look_cut", _prefabs[i], _planes[i], gone)
	for i in SPARKS:
		if _spark_alive[i] == 0:
			continue
		var age := t - _spark_birth[i]
		var life := _spark_life[i]
		if age < 0.0 or age > life:
			_spark_alive[i] = 0
			_sparks.set_instance_transform(i, HIDDEN)
			continue
		var left := 1.0 - age / life
		var along := _spark_along[i]
		var across := Vector3(-along.y, along.x, 0.0)
		if across.length_squared() < 0.0001:
			across = Vector3.UP
		var velocity := _spark_velocity[i]
		var length := SLASH_LENGTH * (0.5 + 0.5 * age / life)
		var width := SLASH_WIDTH * left
		# Drag: a spark covers half the distance its first speed would take it.
		var at := _spark_origin[i] + velocity * (age * (1.0 - 0.5 * age / life))
		if _spark_dust[i] == 1:
			at.y -= 0.5 * DUST_GRAVITY * age * age
			var size := DUST_SIZE * (0.5 + 0.5 * left)
			_sparks.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(size, size, 1.0)), at))
			# Motes flicker in and out as they turn in the light.
			_sparks.set_instance_color(i, Color(_spark_color[i], left * (0.55 + 0.45 * sin(float(i) * 2.3 + age * 25.0))))
			continue
		if velocity != Vector3.ZERO:
			at.y -= 0.5 * SPARK_GRAVITY * age * age
			length = velocity.length() * SPARK_STREAK * (0.4 + left)
			width = SPARK_WIDTH
		_sparks.set_instance_transform(i,
			Transform3D(Basis(along * length, across.normalized() * width, Vector3.BACK), at))
		_sparks.set_instance_color(i, Color(_spark_color[i], left))
	clash_sparks.advance(t)


func clear() -> void:
	clash_sparks.clear()
	for i in CAPACITY:
		_alive[i] = 0
		_drop_prefab(i)
		_pieces[i].visible = false
		_link_pieces[i].visible = false
	for i in SPARKS:
		_spark_alive[i] = 0
		_sparks.set_instance_transform(i, HIDDEN)


## A hidden piece of shape `mesh`, its material and instance parameters set once here: the first
## set of each allocates, and a link's piece may be cut first deep into a play.
func _piece(mesh: Mesh) -> MeshInstance3D:
	var piece := MeshInstance3D.new()
	piece.mesh = mesh
	piece.set_surface_override_material(0, _looks.cut_piece[0])
	piece.set_instance_shader_parameter(&"chroma", Color(0.0, 0.0, 0.0, 0.0))
	piece.set_instance_shader_parameter(&"clip", Vector3.ZERO)
	piece.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	piece.visible = false
	piece.layers = Layers.DEBRIS
	add_child(piece)
	return piece


## Slot `i`'s piece as Vivify's debris prefab too (DebrisPrefabManager: the prefab hangs at the
## piece, the cut plane in its frame); `plane` is the kept side in Kenbu's note frame, which is
## Unity's in x and y.
func _dress_prefab(i: int, look: int, color: int, plane: Vector4) -> void:
	var copy := vivify.call(&"take_look", look, color) as Node3D
	if copy == null:
		return
	_prefabs[i] = copy
	_prefab_keys[i] = Vector2(look, color)
	_planes[i] = plane
	_hides_own[i] = 1 if bool(vivify.call(&"look_hides", look, color)) else 0
	add_child(copy)


func _drop_prefab(i: int) -> void:
	_hides_own[i] = 0
	var copy := _prefabs[i]
	if copy == null:
		return
	_prefabs[i] = null
	remove_child(copy)
	if vivify != null and is_instance_valid(vivify):
		vivify.call(&"give_look", int(_prefab_keys[i].x), int(_prefab_keys[i].y), copy)
	else:
		copy.queue_free()


## The piece slot `i` shows: its link's or its note's.
func _shown(i: int) -> MeshInstance3D:
	return _link_pieces[i] if _link[i] == 1 else _pieces[i]


## How far a box with half extents `half` reaches along the unit vector `along` from its centre.
static func _extent(half: Vector2, along: Vector2) -> float:
	return half.x * absf(along.x) + half.y * absf(along.y)


func _spark(origin: Vector3, velocity: Vector3, along: Vector3, color: Color, life: float, t: float,
		dust: bool = false) -> void:
	var i := _next_spark
	_next_spark = (_next_spark + 1) % SPARKS
	_spark_alive[i] = 1
	_spark_birth[i] = t
	_spark_life[i] = life
	_spark_origin[i] = origin
	_spark_velocity[i] = velocity
	_spark_along[i] = along
	_spark_color[i] = color
	_spark_dust[i] = 1 if dust else 0


func _build_sparks() -> void:
	_spark_alive.resize(SPARKS)
	_spark_birth.resize(SPARKS)
	_spark_life.resize(SPARKS)
	_spark_origin.resize(SPARKS)
	_spark_velocity.resize(SPARKS)
	_spark_along.resize(SPARKS)
	_spark_color.resize(SPARKS)
	_spark_dust.resize(SPARKS)
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	_sparks.transform_format = MultiMesh.TRANSFORM_3D
	_sparks.use_colors = true
	_sparks.mesh = quad
	_sparks.instance_count = SPARKS
	for i in SPARKS:
		_sparks.set_instance_transform(i, HIDDEN)
		_sparks.set_instance_color(i, Color.WHITE)
	var node := MultiMeshInstance3D.new()
	node.multimesh = _sparks
	node.material_override = _looks.spark
	node.layers = Layers.CUT_FX
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Sparks move every frame; fixed bounds around the player save recomputing them.
	node.custom_aabb = AABB(Vector3(-6.0, -2.0, -6.0), Vector3(12.0, 8.0, 12.0))
	add_child(node)
