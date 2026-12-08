## One DynamicBone component, run as Will Hong's Dynamic Bone 1.3 computes it (the copy
## CustomSabersLite 1.0.3 carries in its CustomSaber.dll, read from that DLL's IL): a Verlet particle
## per transform below each root (plus an end particle where m_EndLength or m_EndOffset asks), pulled
## back towards the rest shape by elasticity and stiffness, damped, pushed by gravity and force,
## moved with its object by inertia, kept off DynamicBoneColliders and at length, then turned back
## into rotations of the transforms. Godot's SpringBoneSimulator3D is VRM's spring model, so it is
## not used.
##
## This is the maths; an adapter holds the transforms (content/sabers/dynamic_bone.gd: a converted
## model's glTF nodes as Godot keeps them, nodes and Skeleton3D bones alike) and overrides
## `_scene_world`, `_local`, `_set_local`, `_node_or_bone` and `_above_world`, and may override
## `_set_local_rotation`, `_set_local_position`, `_skeleton_holding` and `_bone_index`.
##
## A component whose transforms all take the rigid path (`use_rigid_path`) and keep their glTF
## scale in their local transforms has its transforms turned with quaternions and even scales
## (`_apply_fast`); the others with Unity's rotations composed as bases (`_apply`). The particles
## are the same either way.
##
## Bundles serialize older versions' fields (one m_Root); a field a bundle lacks keeps the DLL
## constructor's value: m_BlendWeight 1, m_Friction 0, and m_UpdateMode Default, one step a frame
## scaled by the frame's time x m_UpdateRate. Normal, AnimatePhysics and UnscaledTime step at
## m_UpdateRate, at most 3 steps a frame, and a frame with no step carries the particles with their
## object (SkipUpdateParticles); AnimatePhysics steps with the frame like Normal. The DLL has no
## DynamicBonePlaneCollider, so a reference to one is a missing script and does nothing.
## m_DistantDisable is left out.
##
## Positions are in Kenbu's world; the component's Unity vectors arrive through content/space.gd.
extends RefCounted

const Space = preload("res://content/space.gd")

enum Mode { NORMAL, ANIMATE_PHYSICS, UNSCALED_TIME, DEFAULT }

## `keep_segment_out` moves a segment's far end as if the closest point were at least this share of
## the way along it, so a touch near the near end does not fling the far one.
const MIN_LEVER: float = 0.25
## A guarded segment is pushed out of the guard's shapes at most this many times a step.
const GUARD_ROUNDS: int = 2
## `bounded`: every segment stays within the cone this stiffness gives about its rest direction (Dynamic
## Bone's own stiffness limit: within 1.4 of its length of its rest place, about 89 degrees), however
## little stiffness its author gave it.
const BOUND_STIFFNESS: float = 0.3
## `bounded`: no particle moves faster than this beyond the way from staying put to going rigidly
## with its rest shape (m/s).
const BOUND_SPEED: float = 4.0
enum Freeze { NONE, X, Y, Z }


## DynamicBoneColliders by sidecar component, each prepared (DynamicBoneCollider.Prepare) into a
## sphere or capsule in Kenbu's world. Components that share one (an avatar's) have it prepared
## once a frame for all of them.
class Colliders extends RefCounted:
	var component: PackedInt32Array = PackedInt32Array()
	var node: PackedInt32Array = PackedInt32Array()
	var enabled: PackedByteArray = PackedByteArray()
	var direction: PackedInt32Array = PackedInt32Array()
	## m_Center in the collider's Godot frame.
	var center: PackedVector3Array = PackedVector3Array()
	var outside: PackedByteArray = PackedByteArray()
	var radius: PackedFloat64Array = PackedFloat64Array()
	var height: PackedFloat64Array = PackedFloat64Array()
	var radius2: PackedFloat64Array = PackedFloat64Array()
	## Prepared: kind (0..5 as the DLL's m_CollideType), the ends c0 and c1, their radii r0 and r1,
	## and c0 to c1's length.
	var kind: PackedInt32Array = PackedInt32Array()
	var c0: PackedVector3Array = PackedVector3Array()
	var c1: PackedVector3Array = PackedVector3Array()
	var r0: PackedFloat32Array = PackedFloat32Array()
	var r1: PackedFloat32Array = PackedFloat32Array()
	var length: PackedFloat32Array = PackedFloat32Array()
	## A sphere about each prepared shape that a particle must reach into to be pushed out:
	## `collide` cannot hit a particle further from `bound_center` than `bound_radius` and its own
	## radius. INF for a shape that holds particles inside, -INF for one turned off.
	var bound_center: PackedVector3Array = PackedVector3Array()
	var bound_radius: PackedFloat32Array = PackedFloat32Array()
	## A sphere about every shape (`enclose`), for skipping them all at once.
	var all_center: Vector3 = Vector3.ZERO
	var all_radius: float = -INF
	## Where the last `collide` or `keep_segment_out` that hit put the particle.
	var pushed: Vector3 = Vector3.ZERO
	var _u: float = 0.0
	var _v: float = 0.0

	func count() -> int:
		return component.size()

	## The slot of DynamicBoneCollider `index` (`entry`, its sidecar component), added once.
	func add(index: int, entry: Dictionary) -> int:
		var found := component.find(index)
		if found >= 0:
			return found
		var f: Dictionary = entry.get("fields", {}) if entry.get("fields") is Dictionary else {}
		component.append(index)
		node.append(int(entry.get("node", -1)))
		enabled.append(1 if bool(entry.get("enabled", true)) else 0)
		direction.append(int(Space.number(f.get("m_Direction", 0), 0.0)))
		center.append(Space.local_point(f.get("m_Center")))
		outside.append(1 if int(Space.number(f.get("m_Bound", 0), 0.0)) == 0 else 0)
		radius.append(Space.number(f.get("m_Radius", 0.5), 0.5))
		height.append(Space.number(f.get("m_Height", 0.0), 0.0))
		radius2.append(Space.number(f.get("m_Radius2", 0.0), 0.0))
		kind.append(0)
		c0.append(Vector3.ZERO)
		c1.append(Vector3.ZERO)
		r0.append(0.0)
		r1.append(0.0)
		length.append(0.0)
		bound_center.append(Vector3.ZERO)
		bound_radius.append(-INF)
		return component.size() - 1

	## DynamicBoneCollider.Prepare: slot `s` as a sphere or capsule this step, in Kenbu's world, for
	## its node at `world` with Unity's |lossyScale.x| `scale`.
	func prepare(s: int, world: Transform3D, scale: float) -> void:
		var half := height[s] * 0.5
		var is_out := outside[s] == 1
		var axis := Vector3.ZERO
		var along := clampi(direction[s], 0, 2)
		# Unity's +X is the model's -X (content/space.gd).
		axis[along] = -1.0 if along == 0 else 1.0
		var at := center[s]
		var ra := radius[s]
		var rb := radius2[s]
		if rb <= 0.0 or absf(ra - rb) < 0.01:
			r0[s] = ra * scale
			var h := half - ra
			if h <= 0.0:
				c0[s] = world * at
				kind[s] = 0 if is_out else 1
			else:
				c0[s] = world * (at + axis * h)
				c1[s] = world * (at - axis * h)
				length[s] = (c1[s] - c0[s]).length()
				kind[s] = 2 if is_out else 3
		else:
			var r := maxf(ra, rb)
			if half - r <= 0.0:
				r0[s] = r * scale
				c0[s] = world * at
				kind[s] = 0 if is_out else 1
			else:
				r0[s] = ra * scale
				r1[s] = rb * scale
				c0[s] = world * (at + axis * (half - ra))
				c1[s] = world * (at - axis * (half - rb))
				length[s] = (c1[s] - c0[s]).length()
				kind[s] = 4 if is_out else 5
		if enabled[s] == 0:
			bound_radius[s] = -INF
		elif not is_out:
			bound_radius[s] = INF
		elif kind[s] == 0:
			bound_center[s] = c0[s]
			bound_radius[s] = r0[s]
		else:
			bound_center[s] = (c0[s] + c1[s]) * 0.5
			bound_radius[s] = length[s] * 0.5 + maxf(r0[s], r1[s] if kind[s] >= 4 else r0[s])

	## DynamicBoneCollider.Collide on a particle at `p` of radius `particle_radius`: whether slot `s`
	## pushes it out of (or back into) its shape, to `pushed`.
	func collide(s: int, p: Vector3, particle_radius: float) -> bool:
		if enabled[s] == 0:
			return false
		var k := kind[s]
		var is_out := k % 2 == 0
		var a := c0[s]
		var ra := r0[s]
		if k <= 1:
			return _sphere(p, a, ra + particle_radius if is_out else ra - particle_radius, is_out)
		var b := c1[s]
		var dir := b - a
		var d := p - a
		var t := d.dot(dir)
		var span := length[s]
		var rb := r1[s] if k >= 4 else ra
		var pad := particle_radius if is_out else -particle_radius
		if t <= 0.0:
			return _sphere(p, a, ra + pad, is_out)
		var span2 := span * span
		if t >= span2:
			return _sphere(p, b, rb + pad, is_out)
		var q := d - dir * (t / span2)
		var q2 := q.length_squared()
		var r := ra + pad
		if k >= 4:
			r = lerpf(ra, rb, d.dot(dir / span) / span) + pad
		if (is_out and q2 > 0.0 and q2 < r * r) or (not is_out and q2 > r * r):
			var ql := sqrt(q2)
			pushed = p + q * ((r - ql) / ql)
			return true
		return false

	## A capsule placed each frame by its owner (`place`), not a DynamicBoneCollider.
	func add_capsule() -> int:
		component.append(-1)
		node.append(-1)
		enabled.append(1)
		direction.append(0)
		center.append(Vector3.ZERO)
		outside.append(1)
		radius.append(0.0)
		height.append(0.0)
		radius2.append(0.0)
		kind.append(2)
		c0.append(Vector3.ZERO)
		c1.append(Vector3.ZERO)
		r0.append(0.0)
		r1.append(0.0)
		length.append(0.0)
		bound_center.append(Vector3.ZERO)
		bound_radius.append(-INF)
		return component.size() - 1

	## Capsule slot `s` from `a` to `b`, radius `r`, in Kenbu's world.
	func place(s: int, a: Vector3, b: Vector3, r: float) -> void:
		c0[s] = a
		c1[s] = b
		r0[s] = r
		r1[s] = r
		length[s] = a.distance_to(b)
		kind[s] = 2
		bound_center[s] = (a + b) * 0.5
		bound_radius[s] = length[s] * 0.5 + r

	## Puts `all_center` and `all_radius` about every enabled outside shape's bounding sphere.
	func enclose() -> void:
		var low := Vector3.INF
		var high := -Vector3.INF
		for s in count():
			if enabled[s] == 1 and is_finite(bound_radius[s]):
				var r := Vector3.ONE * bound_radius[s]
				low = low.min(bound_center[s] - r)
				high = high.max(bound_center[s] + r)
		if low.x > high.x:
			all_radius = -INF
			return
		all_center = (low + high) * 0.5
		all_radius = (high - low).length() * 0.5

	## Whether the segment from `a` (radius `ra`; `a_fixed`: a tree's root) to `b` (radius `rb`) cuts
	## into outside shape `s`; if so `pushed` is where `b` goes, turned about `a`, for the closest part of the segment to
	## reach the shape's surface.
	func keep_segment_out(s: int, a: Vector3, b: Vector3, ra: float, rb: float, a_fixed: bool) -> bool:
		var k := kind[s]
		if enabled[s] == 0 or k % 2 == 1:
			return false
		var ab := b - a
		var reach := bound_radius[s] + ab.length() * 0.5 + maxf(ra, rb)
		if ((a + b) * 0.5 - bound_center[s]).length_squared() >= reach * reach:
			return false
		var core := c1[s] - c0[s] if k >= 2 else Vector3.ZERO
		var core2 := core.length_squared()
		var far := r1[s] if k >= 4 else r0[s]
		# A fixed near end already in the shape (a root on a limb the body has put against it) cannot
		# be turned out: the segment is left as it is.
		if a_fixed:
			var near := clampf((a - c0[s]).dot(core) / core2, 0.0, 1.0) if core2 > 0.0 else 0.0
			if a.distance_to(c0[s] + core * near) < lerpf(r0[s], far, near) + ra:
				return false
		_closest(a, ab, c0[s], core)
		var on_hair := a + ab * _u
		var on_core := c0[s] + core * _v
		var r := lerpf(r0[s], far, _v) + lerpf(ra, rb, _u)
		var off := on_hair - on_core
		var d := off.length()
		# With a wider far end the deepest point may be the far end rather than the closest one.
		if rb > ra:
			var v := clampf((b - c0[s]).dot(core) / core2, 0.0, 1.0) if core2 > 0.0 else 0.0
			var end_core := c0[s] + core * v
			var end_r := lerpf(r0[s], far, v) + rb
			var end_d := b.distance_to(end_core)
			if end_r - end_d > r - d:
				_u = 1.0
				_v = v
				on_hair = b
				on_core = end_core
				r = end_r
				d = end_d
				off = b - end_core
		if d >= r:
			return false
		var normal := off / d if d > 1e-9 else (b - on_core).normalized()
		if not normal.is_finite() or normal == Vector3.ZERO:
			return false
		# Moving `b` moves the point at `_u` along the segment by `_u` of it.
		pushed = b + normal * ((r - d) / maxf(_u, MIN_LEVER))
		return true

	## How far a particle at `p` of radius `particle_radius` lies inside outside shape `s` as last
	## prepared: how far `collide` would push it out (0 when clear, or for any other shape).
	func depth(s: int, p: Vector3, particle_radius: float) -> float:
		var k := kind[s]
		if enabled[s] == 0 or k % 2 == 1:
			return 0.0
		var core := c1[s] - c0[s] if k >= 2 else Vector3.ZERO
		var v := clampf((p - c0[s]).dot(core) / core.length_squared(), 0.0, 1.0) if core != Vector3.ZERO else 0.0
		var r := lerpf(r0[s], r1[s] if k >= 4 else r0[s], v) + particle_radius
		return maxf(r - p.distance_to(c0[s] + core * v), 0.0)

	## Whether the segment from `a` (radius `ra`) to `b` (radius `rb`) reaches into outside shape `s`
	## anywhere.
	func reaches(s: int, a: Vector3, b: Vector3, ra: float, rb: float) -> bool:
		var k := kind[s]
		if k % 2 == 1:
			return false
		var core := c1[s] - c0[s] if k >= 2 else Vector3.ZERO
		var far := r1[s] if k >= 4 else r0[s]
		_closest(a, b - a, c0[s], core)
		if (a + (b - a) * _u).distance_to(c0[s] + core * _v) < lerpf(r0[s], far, _v) + lerpf(ra, rb, _u):
			return true
		for end in 2:
			var p := a if end == 0 else b
			var v := clampf((p - c0[s]).dot(core) / core.length_squared(), 0.0, 1.0) if k >= 2 and core != Vector3.ZERO else 0.0
			if p.distance_to(c0[s] + core * v) < lerpf(r0[s], far, v) + (ra if end == 0 else rb):
				return true
		return false

	## The closest points of the segments p1 + d1 * _u and p2 + d2 * _v, _u and _v in [0, 1]
	## (Ericson, Real-Time Collision Detection, 5.1.9).
	func _closest(p1: Vector3, d1: Vector3, p2: Vector3, d2: Vector3) -> void:
		var r := p1 - p2
		var a := d1.length_squared()
		var e := d2.length_squared()
		var f := d2.dot(r)
		if a <= 1e-12 and e <= 1e-12:
			_u = 0.0
			_v = 0.0
			return
		if a <= 1e-12:
			_u = 0.0
			_v = clampf(f / e, 0.0, 1.0)
			return
		var c := d1.dot(r)
		if e <= 1e-12:
			_v = 0.0
			_u = clampf(-c / a, 0.0, 1.0)
			return
		var b := d1.dot(d2)
		var denominator := a * e - b * b
		_u = clampf((b * f - c * e) / denominator, 0.0, 1.0) if denominator > 1e-12 else 0.0
		_v = (b * _u + f) / e
		if _v < 0.0:
			_v = 0.0
			_u = clampf(-c / a, 0.0, 1.0)
		elif _v > 1.0:
			_v = 1.0
			_u = clampf((b - c) / a, 0.0, 1.0)

	func _sphere(p: Vector3, center: Vector3, r: float, is_out: bool) -> bool:
		var d := p - center
		var d2 := d.length_squared()
		if (is_out and d2 > 0.0 and d2 < r * r) or (not is_out and d2 > r * r):
			pushed = center + d * (r / sqrt(d2))
			return true
		return false


## The sidecar node the component sits on: its activity, scale and movement.
var owner_index: int = -1
## By glTF node, 1 where something else poses it every frame (an avatar's body solver): such a
## transform is never reset nor turned, and the tree is cut above it.
var pinned: PackedByteArray = PackedByteArray()
## The colliders this component's slots point into.
var colliders: Colliders = null
## Whether `colliders` is shared and prepared by its owner (`prepare_colliders`) before the step.
var shares_colliders: bool = false
## Set to reset only the roots before a step (InitTransforms): the step reads no other transform
## (their rest pose comes from `_init_local`) and writes each of them, so it needs them reset only
## where something reads them between steps, as nothing does on an avatar.
var reset_roots_only: bool = false
## Set (before the first step) to keep the motion bounded on top of Dynamic Bone, for a body whose
## limbs sweep through its hair far faster than an author's test pose did: a push out of a collider
## or a guard moves a particle without giving it speed (Dynamic Bone's Verlet step turns the whole
## push into velocity, so an arm swept through a twintail with no stiffness flung it over the head),
## no particle moves faster than BOUND_SPEED beyond what it would staying put or carried rigidly with
## its rest shape (lagging is free), every segment stays within BOUND_STIFFNESS's cone of its rest
## direction, elasticity never overshoots on a long frame, and a particle that is not a number puts
## its tree back on its rest shape. Calm motion is left as Dynamic Bone moves it.
var bounded: bool = false

var _parents: PackedInt32Array = PackedInt32Array()
var _children: Array[PackedInt32Array] = []
## By glTF node, its own scale as serialized, signs kept (content/sabers/asset.gd `node_scales`).
var _scales: PackedVector3Array = PackedVector3Array()
## By glTF node, 2 when it and every node above it are scaled evenly and positively, so Unity's
## rotation is its world basis orthonormalized and its lossyScale that basis' length, 1 when not,
## 0 not yet known (`use_rigid_path`); empty for the general path everywhere.
var _even: PackedByteArray = PackedByteArray()

var _roots: PackedInt32Array = PackedInt32Array()
var _mode: int = Mode.NORMAL
var _rate: float = 60.0
var _damping: float = 0.1
var _elasticity: float = 0.1
var _stiffness: float = 0.1
var _inert: float = 0.0
var _friction: float = 0.0
var _radius: float = 0.0
var _distrib: Dictionary = {}
var _end_length: float = 0.0
## m_EndOffset in the owner's Godot frame.
var _end_offset: Vector3 = Vector3.ZERO
var _gravity: Vector3 = Vector3.ZERO
var _force: Vector3 = Vector3.ZERO
var _weight: float = 1.0
var _freeze: int = Freeze.NONE
var _exclusions: PackedInt32Array = PackedInt32Array()
## m_Colliders in order, as slots of `colliders`.
var _slots: PackedInt32Array = PackedInt32Array()

## Guards (`guard`): shapes of the body whole segments are kept out of, on top of what Dynamic Bone
## does (it keeps only each particle's point out of its colliders, so the bone between two particles
## and the mesh around it pass through a leg). Without them the step is Dynamic Bone's alone.
var _guard: Colliders = null
var _guard_slots: PackedInt32Array = PackedInt32Array()
## Each particle's radius against the guards, in the owner's scale (as m_Radius is).
var _guard_rad: PackedFloat32Array = PackedFloat32Array()
## Each tree's furthest particle from its root along the tree, plus its widest guard radius, in the
## owner's scale; and the guards near enough to some tree to be tried on a frame's last step.
var _guard_reach: PackedFloat32Array = PackedFloat32Array()
var _guard_live: PackedInt32Array = PackedInt32Array()
var _guard_count: int = 0
## Per live guard, its bounding sphere's centre and radius grown by the widest guard radius: a
## particle further from it than that and its segment's length is not tried.
var _guard_center: PackedVector3Array = PackedVector3Array()
var _guard_near: PackedFloat32Array = PackedFloat32Array()
## Per live guard, its core's ends and its radius; and the widest guard radius, in the owner's scale.
var _guard_c0: PackedVector3Array = PackedVector3Array()
var _guard_c1: PackedVector3Array = PackedVector3Array()
var _guard_r: PackedFloat32Array = PackedFloat32Array()
var _guard_widest: float = 0.0
## The guards' enclosing sphere's radius grown by the widest guard radius, this frame.
var _guard_all: float = 0.0
## Each particle's path from its tree's root, and per live guard how far along such a path the guard
## begins (its surface's distance from the nearest root, less the widest guard radius), in the owner's
## scale: a particle nearer its root along the tree cannot reach it.
var _guard_path: PackedFloat32Array = PackedFloat32Array()
var _guard_from: PackedFloat32Array = PackedFloat32Array()

var _set_up: bool = false
var _stepped: bool = false
var _time: float = 0.0
var _object_scale: float = 1.0
var _object_prev: Vector3 = Vector3.ZERO
var _object_move: Vector3 = Vector3.ZERO

# Particles of every tree, tree by tree, each in the asset's depth-first order.
var _tree_of: PackedInt32Array = PackedInt32Array()
var _index: PackedInt32Array = PackedInt32Array()
var _parent: PackedInt32Array = PackedInt32Array()
var _child_count: PackedInt32Array = PackedInt32Array()
var _pos: PackedVector3Array = PackedVector3Array()
var _prev: PackedVector3Array = PackedVector3Array()
var _end: PackedVector3Array = PackedVector3Array()
var _init_local: Array[Transform3D] = []
var _length: PackedFloat32Array = PackedFloat32Array()
var _damp: PackedFloat32Array = PackedFloat32Array()
var _elast: PackedFloat32Array = PackedFloat32Array()
var _stiff: PackedFloat32Array = PackedFloat32Array()
var _inert_of: PackedFloat32Array = PackedFloat32Array()
var _fric: PackedFloat32Array = PackedFloat32Array()
var _rad: PackedFloat32Array = PackedFloat32Array()
var _collide: PackedByteArray = PackedByteArray()
## Each particle's position in its parent's transform at rest (its local position, or the end
## particle's offset), and this step: that offset turned and scaled into the world, its length, and
## for a root where its transform is.
var _local_v: PackedVector3Array = PackedVector3Array()
var _rest_offset: PackedVector3Array = PackedVector3Array()
var _rest_len: PackedFloat32Array = PackedFloat32Array()
var _rest_origin: PackedVector3Array = PackedVector3Array()
## `bounded`: each particle's rest place this step and as of the last step (or reset), and whether
## that is known yet.
var _rest_at: PackedVector3Array = PackedVector3Array()
var _rest_was: PackedVector3Array = PackedVector3Array()
var _rest_known: bool = false
## `bounded`: the sum of every particle's place this frame, which is not a number when one is not.
var _sum: Vector3 = Vector3.ZERO
## The freeze axis' normal at each particle's parent this step (with m_FreezeAxis only).
var _freeze_normal: PackedVector3Array = PackedVector3Array()
## 1 where the particle's transform is turned towards its only child particle (not pinned).
var _turns: PackedByteArray = PackedByteArray()
## `_fast`: every transform's local rotation and even scale at rest, and its world rotation and
## scale as the step turns it.
var _fast: bool = false
var _local_q: Array[Quaternion] = []
var _local_s: PackedFloat32Array = PackedFloat32Array()
## The Skeleton3D `_apply_fast` poses directly, and each particle's bone in it (-1: through
## `_set_local_rotation` and `_set_local_position`).
var _pose_skeleton: Skeleton3D = null
var _pose_bone: PackedInt32Array = PackedInt32Array()
## The current tree's root's world rotation at rest, in `_apply_fast`.
var _root_q: Quaternion = Quaternion.IDENTITY
var _turned_q: Array[Quaternion] = []
var _turned_s: PackedFloat32Array = PackedFloat32Array()
## The transforms' rest pose this step, and their pose as the step turns them.
var _rest: Array[Transform3D] = []
var _world: Array[Transform3D] = []
## Each transform's Unity rotation as the step turns it, and its local rotation at rest.
var _q: Array[Basis] = []
var _init_rotation: Array[Basis] = []
## The DLL's mirror for this step: which of the axes (columns) to mirror particle directions by.
var _mirror_flags: Vector3i = Vector3i.ZERO
var _mirror_axes: Basis = Basis.IDENTITY

# Per tree: first particle, its root's world-to-local at set-up, gravity in that frame, total length.
var _tree_start: PackedInt32Array = PackedInt32Array()
var _tree_inverse: Array[Basis] = []
var _local_gravity: PackedVector3Array = PackedVector3Array()
var _rest_gravity: PackedVector3Array = PackedVector3Array()
var _total_length: PackedFloat32Array = PackedFloat32Array()


## `component` is the sidecar's DynamicBone entry, `components` all of them (colliders are looked up
## there); `parents` and `children` are Unity's hierarchy by glTF node, `scales` the nodes'
## serialized scales (none: no mirrors). `shared` is a collider set several components fill and
## prepare together; without one the component keeps and prepares its own.
func _init(component: Dictionary, components: Array, parents: PackedInt32Array,
		children: Array[PackedInt32Array], scales: PackedVector3Array = PackedVector3Array(),
		shared: Colliders = null) -> void:
	_parents = parents
	_children = children
	_scales = scales
	shares_colliders = shared != null
	colliders = shared if shared != null else Colliders.new()
	owner_index = int(component.get("node", -1))
	var f: Dictionary = component.get("fields", {}) if component.get("fields") is Dictionary else {}
	var root := _node_ref(f.get("m_Root"))
	if root >= 0:
		_roots.append(root)
	if f.get("m_Roots") is Array:
		for ref: Variant in f.m_Roots:
			var r := _node_ref(ref)
			if r >= 0 and not _roots.has(r):
				_roots.append(r)
	_mode = int(Space.number(f.get("m_UpdateMode"), float(Mode.DEFAULT)))
	_rate = Space.number(f.get("m_UpdateRate", 60.0), 60.0)
	_damping = Space.number(f.get("m_Damping", 0.1), 0.1)
	_elasticity = Space.number(f.get("m_Elasticity", 0.1), 0.1)
	_stiffness = Space.number(f.get("m_Stiffness", 0.1), 0.1)
	_inert = Space.number(f.get("m_Inert", 0.0), 0.0)
	_friction = Space.number(f.get("m_Friction", 0.0), 0.0)
	_radius = Space.number(f.get("m_Radius", 0.0), 0.0)
	for key in ["m_DampingDistrib", "m_ElasticityDistrib", "m_StiffnessDistrib", "m_InertDistrib",
			"m_FrictionDistrib", "m_RadiusDistrib"]:
		var curve: Variant = f.get(key)
		if curve is Dictionary and (curve as Dictionary).get("m_Curve") is Array and not (curve.m_Curve as Array).is_empty():
			_distrib[key] = curve.m_Curve
	_end_length = Space.number(f.get("m_EndLength", 0.0), 0.0)
	_end_offset = Space.local_point(f.get("m_EndOffset"))
	_gravity = Space.world_direction(f.get("m_Gravity"))
	_force = Space.world_direction(f.get("m_Force"))
	_weight = Space.number(f.get("m_BlendWeight", 1.0), 1.0)
	_freeze = int(Space.number(f.get("m_FreezeAxis", 0), 0.0))
	if f.get("m_Exclusions") is Array:
		for ref: Variant in f.m_Exclusions:
			var e := _node_ref(ref)
			if e >= 0:
				_exclusions.append(e)
	if f.get("m_Colliders") is Array:
		for ref: Variant in f.m_Colliders:
			if not ref is Dictionary or not (ref as Dictionary).has("component"):
				continue
			var k := int(ref.component)
			if k < 0 or k >= components.size() or String(components[k].get("class", "")) != "DynamicBoneCollider":
				continue
			_slots.append(colliders.add(k, components[k]))


## The DynamicBoneColliders (sidecar component indices) of m_Colliders that hold some particle of
## the rest shape further inside them than that particle's segment to its parent is long, its tree's
## root clear of them: the first step would throw the chain out through them, wherever the rest of
## their surface leaves room. A tree whose root touches one (hair on the head's collider) is not.
## Read after `setup`, on the rest pose, with the colliders prepared (`prepare_colliders`).
func swallowing_colliders() -> PackedInt32Array:
	var found := PackedInt32Array()
	for s in _slots:
		for k in _index.size():
			var p0 := _parent[k]
			var root := _tree_start[_tree_of[k]]
			if p0 < 0 or colliders.depth(s, _pos[root], _rad[root] * _object_scale) > 0.0:
				continue
			if colliders.depth(s, _pos[k], _rad[k] * _object_scale) > _pos[k].distance_to(_pos[p0]):
				found.append(colliders.component[s])
				break
	return found


## Stops colliding with the DynamicBoneColliders `left_out` (sidecar component indices). Call before
## the first step.
func leave_out_colliders(left_out: PackedInt32Array) -> void:
	var kept := PackedInt32Array()
	for s in _slots:
		if not left_out.has(colliders.component[s]):
			kept.append(s)
	_slots = kept


## Keeps each segment between a particle and its parent (radii `radii` by particle, in the owner's
## scale) out of the outside shapes `slots` of `shapes`, which their owner places before each step.
## The particles are those `setup` makes, in its order. Call before the first step.
func guard(shapes: Colliders, slots: PackedInt32Array, radii: PackedFloat32Array) -> void:
	_guard = shapes if not slots.is_empty() else null
	_guard_slots = slots
	_guard_rad = radii
	_guard_live.resize(slots.size())
	_guard_center.resize(slots.size())
	_guard_near.resize(slots.size())
	_guard_from.resize(slots.size())
	_guard_c0.resize(slots.size())
	_guard_c1.resize(slots.size())
	_guard_r.resize(slots.size())
	_guard_widest = 0.0
	for r in radii:
		_guard_widest = maxf(_guard_widest, r)


## The slots of the guards' shapes this component is kept out of.
func guard_slots() -> PackedInt32Array:
	return _guard_slots if _guard != null else PackedInt32Array()


## Particle `k`'s radius against the guards, in the owner's scale.
func guard_radius(k: int) -> float:
	return _guard_rad[k] if k < _guard_rad.size() else _rad[k]


## Particle `k`'s radius as Dynamic Bone collides it (m_Radius along its m_RadiusDistrib), in the
## owner's scale.
func particle_radius(k: int) -> float:
	return _rad[k]


## The owner's |lossyScale.x| as of the last setup or step.
func object_scale() -> float:
	return _object_scale


## Takes the rigid path wherever `_scales` allows it: a node scaled evenly and positively, as every
## node above it is, has Unity's rotation and lossyScale read straight off its world basis instead
## of composed from each local rotation up the hierarchy. Call before the first step.
func use_rigid_path() -> void:
	_even.resize(_parents.size())
	for i in _parents.size():
		_even_at(i)


func _even_at(index: int) -> bool:
	if _even[index] == 0:
		var s := _scales[index] if index < _scales.size() else Vector3.ONE
		var low := minf(s.x, minf(s.y, s.z))
		var high := maxf(s.x, maxf(s.y, s.z))
		var parent := _parents[index]
		var even := low > 0.0 and high - low <= 1e-4 * high and (parent < 0 or _even_at(parent))
		_even[index] = 2 if even else 1
	return _even[index] == 2


func particle_count() -> int:
	return _index.size()


## Where particle `k` is (Kenbu's world), for tests.
func particle(k: int) -> Vector3:
	return _pos[k]


## The glTF node particle `k` moves, -1 for an end particle.
func particle_node(k: int) -> int:
	return _index[k]


## The particle that particle `k` hangs from, -1 for a tree's root.
func particle_parent(k: int) -> int:
	return _parent[k]


## Node `index`'s world transform as the component reads it, for tests.
func world_of(index: int) -> Transform3D:
	return _scene_world(index)


## The slots of `colliders` m_Colliders lists, in order.
func collider_slots() -> PackedInt32Array:
	return _slots


## Start: the particles, from the transforms where they now are. A component whose own or root
## transform is scaled to nothing (one an Animator grows later) has none: Unity's would turn NaN.
func setup() -> void:
	_set_up = true
	var owner_world := _scene_world(owner_index)
	if _flat(owner_world.basis):
		return
	for root in _roots:
		if _node_or_bone(root) and _flat(_scene_world(root).basis):
			return
	for root in _roots:
		if _node_or_bone(root):
			_tree_start.append(0)
			_tree_inverse.append(_scene_world(root).basis.inverse())
			_local_gravity.append(Vector3.ZERO)
			_rest_gravity.append(Vector3.ZERO)
			_total_length.append(0.0)
	_object_scale = _lossy_x(owner_index)
	_object_prev = owner_world.origin
	_object_move = Vector3.ZERO
	var tree := 0
	for root in _roots:
		if _node_or_bone(root):
			_tree_start[tree] = _index.size()
			_append(tree, root, -1, 0.0)
			tree += 1
	_rest.resize(_index.size())
	_world.resize(_index.size())
	_q.resize(_index.size())
	_init_rotation.resize(_index.size())
	for k in _index.size():
		var s := _scale_of(k)
		var b := _init_local[k].basis
		var scaled := absf(s.x) > 1e-12 and absf(s.y) > 1e-12 and absf(s.z) > 1e-12
		_init_rotation[k] = Basis(b.x / s.x, b.y / s.y, b.z / s.z) if scaled and _index[k] >= 0 else Basis.IDENTITY
	for t in _tree_start.size():
		var g := _tree_inverse[t] * _gravity
		_local_gravity[t] = g.normalized() * _gravity.length()
	for k in _index.size():
		# The distributions shape a tree only when it has length; -1 leaves them out.
		var a := _length[k] / _total_length[_tree_of[k]] if _total_length[_tree_of[k]] > 0.0 else -1.0
		_damp[k] = clampf(_damping * _curve("m_DampingDistrib", a), 0.0, 1.0)
		_elast[k] = clampf(_elasticity * _curve("m_ElasticityDistrib", a), 0.0, 1.0)
		_stiff[k] = clampf(_stiffness * _curve("m_StiffnessDistrib", a), 0.0, 1.0)
		_inert_of[k] = clampf(_inert * _curve("m_InertDistrib", a), 0.0, 1.0)
		_fric[k] = clampf(_friction * _curve("m_FrictionDistrib", a), 0.0, 1.0)
		_rad[k] = maxf(_radius * _curve("m_RadiusDistrib", a), 0.0)
	var count := _index.size()
	_local_v.resize(count)
	_rest_offset.resize(count)
	_rest_len.resize(count)
	_rest_origin.resize(count)
	_rest_at.resize(count)
	_rest_was.resize(count)
	_rest_known = false
	_freeze_normal.resize(count if _freeze != Freeze.NONE else 0)
	_turns.resize(count)
	for k in count:
		_local_v[k] = _init_local[k].origin if _index[k] >= 0 else _end[k]
		_turns[k] = 1 if _index[k] >= 0 and _child_count[k] == 1 and not _is_pinned(_index[k]) else 0
	if _guard != null and _guard_rad.size() != count:
		_guard = null
	if _guard != null:
		_guard_reach.resize(_tree_start.size())
		_guard_reach.fill(0.0)
		var scale := maxf(_object_scale, 1e-9)
		_guard_path.resize(count)
		for k in count:
			_guard_path[k] = _length[k] / scale
			var t := _tree_of[k]
			_guard_reach[t] = maxf(_guard_reach[t], (_length[k] + _guard_rad[k] * scale) / scale)
	_fast = _takes_fast_path()
	if _fast:
		_local_q.resize(count)
		_local_s.resize(count)
		_turned_q.resize(count)
		_turned_s.resize(count)
		_pose_bone.resize(count)
		for k in count:
			_local_q[k] = _init_rotation[k].get_rotation_quaternion()
			_local_s[k] = _init_local[k].basis.x.length() if _index[k] >= 0 else 1.0
			var skeleton := _skeleton_holding(_index[k])
			if skeleton != null and _pose_skeleton == null:
				_pose_skeleton = skeleton
			_pose_bone[k] = _bone_index(_index[k]) if skeleton != null and skeleton == _pose_skeleton else -1


## Whether the component's transforms may be turned with quaternions: its owner and every transform
## it moves take the rigid path, and each of those transforms' local transform at rest is a rotation
## and its serialized scale, so the rotations composed from them are Unity's.
func _takes_fast_path() -> bool:
	if _even.is_empty() or not _rigid(owner_index):
		return false
	for k in _index.size():
		var index := _index[k]
		if index < 0:
			continue
		if not _rigid(index):
			return false
		var r := _init_rotation[k]
		if r.determinant() <= 0.0 or not r.is_conformal() or absf(r.x.length() - 1.0) > 1e-4:
			return false
	return true


func _append(tree: int, index: int, parent: int, bone_length: float) -> void:
	var k := _index.size()
	var end := Vector3.ZERO
	var pos := Vector3.ZERO
	var local := Transform3D.IDENTITY
	if index >= 0:
		pos = _scene_world(index).origin
		local = _local(index)
	else:
		var pb := _index[parent]
		var pb_world := _scene_world(pb)
		if _flat(pb_world.basis):
			end = Vector3.ZERO
		elif _end_length > 0.0:
			var ppb := _parents[pb] if pb < _parents.size() else -1
			if ppb >= 0:
				end = (pb_world.affine_inverse() * (pb_world.origin * 2.0 - _scene_world(ppb).origin)) * _end_length
			else:
				end = Vector3(-_end_length, 0.0, 0.0)
		else:
			var direction := _unity_rotation(owner_index) * _end_offset
			end = pb_world.affine_inverse() * (direction + pb_world.origin)
		pos = pb_world * end
	if parent >= 0:
		bone_length += (_scene_world(_index[parent]).origin - pos).length()
		_total_length[tree] = maxf(_total_length[tree], bone_length)
		_child_count[parent] += 1
	_tree_of.append(tree)
	_index.append(index)
	_parent.append(parent)
	_child_count.append(0)
	_pos.append(pos)
	_prev.append(pos)
	_end.append(end)
	_init_local.append(local)
	_length.append(bone_length)
	_damp.append(0.0)
	_elast.append(0.0)
	_stiff.append(0.0)
	_inert_of.append(0.0)
	_fric.append(0.0)
	_rad.append(0.0)
	_collide.append(0)
	if index < 0:
		return
	var kids: PackedInt32Array = _children[index] if index < _children.size() else PackedInt32Array()
	var ends := _end_length > 0.0 or _end_offset != Vector3.ZERO
	for child in kids:
		if _is_pinned(child):
			continue
		if not _exclusions.has(child):
			_append(tree, child, k, bone_length)
		elif ends:
			_append(tree, -1, k, bone_length)
	if kids.is_empty() and ends:
		_append(tree, -1, k, bone_length)


## A frame of the component (Update's InitTransforms, then LateUpdate's step), `delta` seconds on.
func step(delta: float) -> void:
	if not _set_up:
		setup()
	if _index.is_empty() or _weight <= 0.0:
		return
	_reset_for_step()
	_prepare()
	_stepped = true
	var loop := 1
	var time_var := 1.0
	var seconds := delta
	if _mode == Mode.DEFAULT:
		if _rate > 0.0:
			time_var = delta * _rate
	elif _rate > 0.0:
		seconds = 1.0 / _rate
		var frame_time := 1.0 / _rate
		_time += delta
		loop = 0
		while _time >= frame_time:
			_time -= frame_time
			loop += 1
			if loop >= 3:
				_time = 0.0
				break
	_guard_count = 0
	_sum = Vector3.ZERO
	if loop > 0:
		if _guard != null:
			_find_live_guards()
		for i in loop:
			_update(time_var, i, i == loop - 1, seconds)
		if bounded:
			# A lost tree starts again on this step's rest places, before they become the last's.
			if not _sum.is_finite():
				_settle_lost()
			# The rest places become the last step's; `_prepare` writes the next ones over the old.
			var was := _rest_was
			_rest_was = _rest_at
			_rest_at = was
	else:
		if _guard != null:
			_find_live_guards()
		_skip()
		if bounded and not _sum.is_finite():
			_settle_lost()
	if _fast:
		_apply_fast()
	else:
		_apply()


## OnEnable: the particles back on the transforms (set up first when they are not yet).
func reset() -> void:
	if not _set_up:
		setup()
		return
	for k in _index.size():
		if _index[k] >= 0:
			_pos[k] = _scene_world(_index[k]).origin
		else:
			_pos[k] = _scene_world(_index[_parent[k]]) * _end[k]
		_prev[k] = _pos[k]
		_collide[k] = 0
	_object_prev = _scene_world(owner_index).origin
	_rest_known = false


## The body under the component jumped (a recentre, a teleport, a new size): each tree's particles
## go with its root, keeping their shape and speed against it, and the owner's movement starts
## again, so nothing is flung from where the body was. Particles put back on the transforms instead
## (`reset`) would start from the rest shape, which an author's colliders may overlap, and pop out of
## them. Dynamic Bone has no such call: before the first step this is `reset`.
func carry() -> void:
	if not _stepped:
		reset()
		return
	_reset_transforms()
	for t in _tree_start.size():
		var first := _tree_start[t]
		var last := _tree_start[t + 1] if t + 1 < _tree_start.size() else _index.size()
		var moved := _scene_world(_index[first]) * _rest[first].affine_inverse()
		for k in range(first, last):
			_pos[k] = moved * _pos[k]
			_prev[k] = moved * _prev[k]
	_object_prev = _scene_world(owner_index).origin
	_rest_known = false


## OnDisable: the transforms back in their rest pose.
func rest() -> void:
	if _set_up:
		_reset_transforms()


func _reset_transforms() -> void:
	for k in _index.size():
		var index := _index[k]
		if index >= 0 and not _is_pinned(index):
			_set_local(index, _init_local[k])


## InitTransforms before a step: every transform, or with `reset_roots_only` the roots alone (the
## step writes every other transform it moves).
func _reset_for_step() -> void:
	if not reset_roots_only:
		_reset_transforms()
		return
	for t in _tree_start.size():
		var k := _tree_start[t]
		if not _is_pinned(_index[k]):
			_set_local(_index[k], _init_local[k])


## Prepare: the owner's scale and movement, each tree's gravity and the transforms' rest pose.
func _prepare() -> void:
	var owner_world := _scene_world(owner_index)
	_object_scale = (0.0 if _flat(owner_world.basis) else owner_world.basis.x.length()) if _fast else _lossy_x(owner_index)
	_object_move = owner_world.origin - _object_prev
	_object_prev = owner_world.origin
	for t in _tree_start.size():
		var root := _tree_start[t]
		var world := _scene_world(_index[root])
		_rest[root] = world
		_rest_origin[root] = world.origin
		_rest_gravity[t] = (world.basis.orthonormalized() if _fast else _unity_rotation(_index[root])) * _local_gravity[t]
	var bound := bounded
	for k in _index.size():
		var p0 := _parent[k]
		if p0 < 0:
			if bound:
				_rest_at[k] = _rest_origin[k]
			continue
		var parent_rest := _rest[p0]
		var offset := parent_rest.basis * _local_v[k]
		_rest_offset[k] = offset
		if bound:
			_rest_at[k] = parent_rest.origin + offset
		if _index[k] >= 0:
			var at := parent_rest * _init_local[k]
			_rest[k] = at
			_rest_len[k] = (parent_rest.origin - at.origin).length()
		else:
			_rest_len[k] = offset.length()
		if _freeze != Freeze.NONE:
			var basis := parent_rest.basis
			_freeze_normal[k] = (basis.x if _freeze == Freeze.X else (basis.y if _freeze == Freeze.Y else basis.z)).normalized()
	if bound and not _rest_known:
		_rest_known = true
		_rest_was = _rest_at.duplicate()
	if not shares_colliders:
		for s in _slots:
			_prepare_collider(s)


## The guards some tree can reach this step: within its length of its root.
func _find_live_guards() -> void:
	_guard_count = 0
	var shapes := _guard
	var scale := maxf(_object_scale, 1e-9)
	var near_any := false
	for t in _tree_start.size():
		var reach := _guard_reach[t] * scale + shapes.all_radius
		if reach > 0.0 and (_rest_origin[_tree_start[t]] - shapes.all_center).length_squared() < reach * reach:
			near_any = true
			break
	if not near_any:
		return
	_guard_all = shapes.all_radius + _guard_widest * scale
	for s in _guard_slots:
		if shapes.enabled[s] == 0:
			continue
		var from := INF
		var bound := shapes.bound_center[s]
		var bound_radius := shapes.bound_radius[s]
		for t in _tree_start.size():
			var root := _rest_origin[_tree_start[t]]
			var reach := _guard_reach[t] * scale + bound_radius
			if (root - bound).length_squared() >= reach * reach:
				continue
			var core := Geometry3D.get_closest_point_to_segment(root, shapes.c0[s], shapes.c1[s] if shapes.kind[s] >= 2 else shapes.c0[s])
			var gap := root.distance_to(core) - maxf(shapes.r0[s], shapes.r1[s]) - _guard_widest * scale
			if gap < _guard_reach[t] * scale:
				from = minf(from, gap / scale)
		if from < INF:
			_guard_live[_guard_count] = s
			_guard_center[_guard_count] = shapes.bound_center[s]
			_guard_near[_guard_count] = shapes.bound_radius[s] + _guard_widest * _object_scale
			_guard_from[_guard_count] = from
			_guard_c0[_guard_count] = shapes.c0[s]
			_guard_c1[_guard_count] = shapes.c1[s] if shapes.kind[s] >= 2 else shapes.c0[s]
			_guard_r[_guard_count] = maxf(shapes.r0[s], shapes.r1[s])
			_guard_count += 1


## Particle `k` at `p`, hanging `rest_length` from its parent `p0` at `parent_pos`, turned about
## the parent until the segment between them is out of the live guards; a particle they move is
## kept out of its author's colliders again, so one is not pushed into the other.
func _guarded(first: int, k: int, p0: int, p: Vector3, parent_pos: Vector3, rest_length: float) -> Vector3:
	var shapes := _guard
	var ra := _guard_rad[p0] * _object_scale
	var rb := _guard_rad[k] * _object_scale
	var particle_radius := _rad[k] * _object_scale
	var fixed := _parent[p0] < 0
	for round in GUARD_ROUNDS:
		var moved := false
		for i in range(first, _guard_count):
			if i > first or round > 0:
				var near := _guard_near[i] + rest_length
				if _guard_path[k] <= _guard_from[i] or (p - _guard_center[i]).length_squared() >= near * near \
						or not _guard_core_near(i, k, p0, p, rest_length):
					continue
			if shapes.keep_segment_out(_guard_live[i], parent_pos, p, ra, rb, fixed):
				p = shapes.pushed
				moved = true
		if not moved:
			break
		for s in _slots:
			var reach := colliders.bound_radius[s] + particle_radius
			if reach > 0.0 and (p - colliders.bound_center[s]).length_squared() < reach * reach and colliders.collide(s, p, particle_radius):
				p = colliders.pushed
		var d := p - parent_pos
		var apart := d.length()
		if apart > 0.0:
			p = parent_pos + d * (rest_length / apart)
	return p


## Whether the segment from particle `p0` to particle `k` at `p`, `rest_length` long, may reach live
## guard `i`'s core: every point of it is within `rest_length` of `p`.
func _guard_core_near(i: int, k: int, p0: int, p: Vector3, rest_length: float) -> bool:
	var near := _guard_r[i] + maxf(_guard_rad[k], _guard_rad[p0]) * _object_scale + rest_length
	return (Geometry3D.get_closest_point_to_segment(p, _guard_c0[i], _guard_c1[i]) - p).length_squared() < near * near


## UpdateParticles1 then UpdateParticles2, particle by particle: both read a particle and the
## parent before it, which is final by then. A collider is tried only when the particle reaches into
## its bounding sphere.
func _update(time_var: float, loop_index: int, guarding: bool = false, seconds: float = 0.0) -> void:
	var move := _object_move if loop_index == 0 else Vector3.ZERO
	var fdir := _gravity.normalized()
	var weight := _weight
	var shapes := colliders
	var bound_center := shapes.bound_center
	var bound_radius := shapes.bound_radius
	var slots := _slots
	var has_slots := not slots.is_empty()
	var freezes := _freeze != Freeze.NONE
	var force := Vector3.ZERO
	var guards := _guard_count if guarding else 0
	var guard_center := _guard_center
	var guard_near := _guard_near
	var guard_path := _guard_path
	var guard_from := _guard_from
	var guard_all := _guard_all
	var guard_all_center := _guard.all_center if guards > 0 else Vector3.ZERO
	var bound := bounded
	var most_move := BOUND_SPEED * seconds
	var most2 := most_move * most_move
	var cone_share := (1.0 - BOUND_STIFFNESS) * 2.0
	var elastic_most := 1.0 if bound else INF
	for k in _index.size():
		var p0 := _parent[k]
		if p0 < 0:
			_prev[k] = _pos[k]
			_pos[k] = _rest_origin[k]
			var t := _tree_of[k]
			force = _gravity - fdir * maxf(_rest_gravity[t].dot(fdir), 0.0)
			force = (force + _force) * (_object_scale * time_var)
			continue
		var p := _pos[k]
		var v := p - _prev[k]
		var start := p
		var rmove := move * _inert_of[k]
		_prev[k] = p + rmove
		var damping := _damp[k]
		if _collide[k] == 1:
			damping = minf(damping + _fric[k], 1.0)
			_collide[k] = 0
		p += v * (1.0 - damping) + force + rmove
		var parent_pos := _pos[p0]
		var rest_length := _rest_len[k]
		var stiffness := lerpf(1.0, _stiff[k], weight)
		var elasticity := _elast[k]
		if stiffness > 0.0 or elasticity > 0.0:
			var rest_pos := _rest_offset[k] + parent_pos
			p += (rest_pos - p) * minf(elasticity * time_var, elastic_most)
			if stiffness > 0.0:
				var d := rest_pos - p
				var length := d.length()
				var most := rest_length * (1.0 - stiffness) * 2.0
				if length > most:
					p += d * ((length - most) / length)
		# Bounded, what the colliders and guards push is left out of the step's velocity, as far as
		# the bounds below keep it.
		var pushed := Vector3.ZERO
		if has_slots:
			var particle_radius := _rad[k] * _object_scale
			var unpushed := p
			for s in slots:
				var reach := bound_radius[s] + particle_radius
				if reach > 0.0 and (p - bound_center[s]).length_squared() < reach * reach and shapes.collide(s, p, particle_radius):
					p = shapes.pushed
					_collide[k] = 1
			pushed += p - unpushed
		if freezes:
			var normal := _freeze_normal[k]
			p -= normal * normal.dot(p - parent_pos)
		var dd := parent_pos - p
		var apart := dd.length()
		if apart > 0.0:
			p += dd * ((apart - rest_length) / apart)
		var all_near := guard_all + rest_length
		if guards > 0 and (p - guard_all_center).length_squared() < all_near * all_near:
			for i in guards:
				if guard_path[k] <= guard_from[i]:
					continue
				var near := guard_near[i] + rest_length
				if (p - guard_center[i]).length_squared() < near * near and _guard_core_near(i, k, p0, p, rest_length):
					var unguarded := p
					p = _guarded(i, k, p0, p, parent_pos, rest_length)
					pushed += p - unguarded
					break
		if bound:
			# Within BOUND_STIFFNESS's cone of the rest direction, then within `most_move` of the way
			# from where it was to where the rest shape's motion alone carries it this step (lagging is
			# free; nothing on a frame's later steps, as for the root), then at its length again. The
			# step's velocity is what it moved, so that bounds the next step's too.
			var bounded_moved := false
			var off := _rest_offset[k] + parent_pos - p
			var off2 := off.length_squared()
			var cone := rest_length * cone_share
			if off2 > cone * cone:
				var off_length := sqrt(off2)
				p += off * ((off_length - cone) / off_length)
				bounded_moved = true
			var step_move := p - start
			# Within `most_move` of where it was is within `most_move` of the way.
			if step_move.length_squared() > most2:
				var carried := _rest_at[k] - _rest_was[k] if loop_index == 0 else Vector3.ZERO
				var carried2 := carried.length_squared()
				var within := start + (carried * clampf(step_move.dot(carried) / carried2, 0.0, 1.0) if carried2 > 0.0 else Vector3.ZERO)
				var moved := p - within
				var moved2 := moved.length_squared()
				if moved2 > most2:
					p = within + moved * (most_move / sqrt(moved2))
					bounded_moved = true
			if bounded_moved:
				var d := p - parent_pos
				var d_length := d.length()
				if d_length > 0.0:
					p = parent_pos + d * (rest_length / d_length)
				# A bound that pulled the particle back took back some of what the colliders and
				# guards pushed: only what the step still moves along the push stays out of the
				# velocity (all of it would point the next step's velocity back into them). The
				# bound has the last word over the push: given it, a collider swept fast through a
				# chain carries its particles at the sweep's speed, which is the fling bounding stops.
				var push2 := pushed.length_squared()
				if push2 > 0.0:
					pushed *= clampf((p - start - rmove).dot(pushed) / push2, 0.0, 1.0)
			_prev[k] += pushed
			_sum += p
		_pos[k] = p


## `bounded`, when `_sum` is not a number: a tree with a particle that is not a number (a transform
## or a frame time that was not) starts again on its rest shape.
func _settle_lost() -> void:
	for t in _tree_start.size():
		var first := _tree_start[t]
		var last := _tree_start[t + 1] if t + 1 < _tree_start.size() else _index.size()
		var lost := false
		for k in range(first, last):
			if not _pos[k].is_finite():
				lost = true
				break
		if not lost:
			continue
		for k in range(first, last):
			_pos[k] = _rest_at[k]
			_prev[k] = _rest_at[k]
			_collide[k] = 0
		_rest_known = false


## SkipUpdateParticles: a frame between steps carries the particles with their object; a guarded
## component's segments are kept out of its guards here too (`guard`), as on a step.
func _skip() -> void:
	var weight := _weight
	for k in _index.size():
		var p0 := _parent[k]
		if p0 < 0:
			_prev[k] = _pos[k]
			_pos[k] = _rest_origin[k]
			continue
		_prev[k] += _object_move
		var p := _pos[k] + _object_move
		var parent_pos := _pos[p0]
		var rest_length := _rest_len[k]
		var stiffness := lerpf(1.0, _stiff[k], weight)
		if bounded:
			stiffness = maxf(stiffness, BOUND_STIFFNESS)
			_rest_was[k] += _object_move
		if stiffness > 0.0:
			var d := _rest_offset[k] + parent_pos - p
			var length := d.length()
			var most := rest_length * (1.0 - stiffness) * 2.0
			if length > most:
				p += d * ((length - most) / length)
		var dd := parent_pos - p
		var apart := dd.length()
		if apart > 0.0:
			p += dd * ((apart - rest_length) / apart)
		for i in _guard_count:
			if _guard_path[k] <= _guard_from[i]:
				continue
			var near := _guard_near[i] + rest_length
			if (p - _guard_center[i]).length_squared() < near * near and _guard_core_near(i, k, p0, p, rest_length):
				var unguarded := p
				p = _guarded(i, k, p0, p, parent_pos, rest_length)
				if bounded:
					_prev[k] += p - unguarded
				break
		_sum += p
		_pos[k] = p


## ApplyParticlesToTransforms as the DLL runs it, in Unity's terms: a parent with one child particle
## is turned (Transform.rotation = FromToRotation(the child's local position turned by that rotation,
## the particle's direction) x Transform.rotation), then each transform is put on its particle
## (Transform.position). Under a negative lossyScale the DLL mirrors the particle's direction by the
## axes of the nearest transform above the component with a negative scale, as Transform.rotation
## leaves mirrors out. A pinned transform is neither turned nor moved.
func _apply() -> void:
	_find_mirror()
	for k in _index.size():
		var p0 := _parent[k]
		if p0 < 0:
			_world[k] = _rest[k]
			_q[k] = _unity_rotation(_index[k])
			continue
		if _child_count[p0] <= 1 and not _is_pinned(_index[p0]):
			var local := _init_local[k].origin if _index[k] >= 0 else _end[k]
			var from := _q[p0] * local
			var to := _mirrored(_pos[k] - _pos[p0])
			if from.length_squared() > 0.0 and to.length_squared() > 0.0 and not _flat(_world[p0].basis):
				_turn(p0, Basis(Quaternion(from.normalized(), to.normalized())) * _q[p0])
		if _index[k] >= 0:
			_q[k] = _q[p0] * _init_rotation[k]
			var placed := _world[p0] * _init_local[k]
			_world[k] = Transform3D(placed.basis, _pos[k])
			_set_world(k)


## `_apply` on the rigid path: each transform's world rotation is carried down its tree as a
## quaternion, and its local rotation and position are written; scales stay. A transform turned
## towards its only child particle is written when that child is reached; a root, in the frame its
## rest pose implies (what its bone or node hangs from, which need not be its glTF parent).
func _apply_fast() -> void:
	var skeleton := _pose_skeleton
	for k in _index.size():
		var p0 := _parent[k]
		var index := _index[k]
		if p0 < 0:
			var basis := _rest[k].basis
			_root_q = basis.get_rotation_quaternion()
			_turned_q[k] = _root_q
			_turned_s[k] = basis.x.length()
			continue
		var parent_q := _turned_q[p0]
		var parent_s := _turned_s[p0]
		var parent_pos := _pos[p0]
		var flat := parent_s * parent_s * parent_s < 1e-12
		if _turns[p0] == 1:
			var from := parent_q * _local_v[k]
			var to := _pos[k] - parent_pos
			var above := _parent[p0]
			var local := _local_q[p0]
			var turned := from.length_squared() > 0.0 and to.length_squared() > 0.0 and not flat
			if turned:
				parent_q = Quaternion(from.normalized(), to.normalized()) * parent_q
				_turned_q[p0] = parent_q
				local = (_turned_q[above].inverse() if above >= 0 else local * _root_q.inverse()) * parent_q
			if turned or above >= 0:
				var bone := _pose_bone[p0]
				if bone >= 0:
					skeleton.set_bone_pose_rotation(bone, local)
				else:
					_set_local_rotation(_index[p0], local)
		if index >= 0:
			_turned_q[k] = parent_q * _local_q[k]
			_turned_s[k] = parent_s * _local_s[k]
			if not flat:
				var at := parent_q.inverse() * (_pos[k] - parent_pos) / parent_s
				var bone := _pose_bone[k]
				if bone >= 0:
					skeleton.set_bone_pose_position(bone, at)
					if _turns[k] == 0:
						skeleton.set_bone_pose_rotation(bone, _local_q[k])
				else:
					_set_local_position(index, at)
					if _turns[k] == 0:
						_set_local_rotation(index, _local_q[k])


## Gives particle `k`'s transform the Unity rotation `q`; its position and scale stay.
func _turn(k: int, q: Basis) -> void:
	var p0 := _parent[k]
	var parent_basis := _world[p0].basis if p0 >= 0 else _parent_world(_index[k]).basis
	var parent_q := _q[p0] if p0 >= 0 else _rotation_above(_index[k])
	var r := parent_q.inverse() * q
	var s := _scale_of(k)
	_q[k] = q
	_world[k] = Transform3D(parent_basis * Basis(r.x * s.x, r.y * s.y, r.z * s.z), _world[k].origin)
	_set_world(k)


## Writes particle `k`'s transform from `_world[k]`, in its parent's frame.
func _set_world(k: int) -> void:
	var p0 := _parent[k]
	var parent_world := _world[p0] if p0 >= 0 else _rest[k] * _init_local[k].affine_inverse()
	if not _flat(parent_world.basis):
		_set_local(_index[k], parent_world.affine_inverse() * _world[k])


## The DLL's mirror test: the component's lossyScale has a negative axis, and the nearest transform
## at or above it with a negative scale gives the axes to mirror by.
func _find_mirror() -> void:
	_mirror_flags = Vector3i.ZERO
	if _rigid(owner_index):
		return
	var lossy := _unity_rotation(owner_index).transposed() * _scene_world(owner_index).basis
	if lossy.x.x >= 0.0 and lossy.y.y >= 0.0 and lossy.z.z >= 0.0:
		return
	var walk := owner_index
	while walk >= 0 and walk < _parents.size():
		var s := _scales[walk] if walk < _scales.size() else Vector3.ONE
		if s.x < 0.0 or s.y < 0.0 or s.z < 0.0:
			_mirror_axes = _unity_rotation(walk)
			_mirror_flags = Vector3i(1 if s.x < 0.0 else 0, 1 if s.y < 0.0 else 0, 1 if s.z < 0.0 else 0)
			return
		walk = _parents[walk]


func _mirrored(v: Vector3) -> Vector3:
	var out := v
	for axis in 3:
		if _mirror_flags[axis] == 1:
			var a := _mirror_axes[axis]
			out -= a * (out.dot(a) * 2.0)
	return out


static func _flat(basis: Basis) -> bool:
	return absf(basis.determinant()) < 1e-12


func _is_pinned(index: int) -> bool:
	return index >= 0 and index < pinned.size() and pinned[index] == 1


## Whether node `index` takes the rigid path (`use_rigid_path`).
func _rigid(index: int) -> bool:
	return index >= 0 and index < _even.size() and _even[index] == 2


## Unity's Transform.rotation of node `index`, which TransformDirection turns by: its local rotations
## composed, each local transform's serialized scale (sign and all) divided back out. Godot's bases
## fold mirrors and non-uniform scales into the rotation, and skew where they meet.
func _unity_rotation(index: int) -> Basis:
	if _rigid(index):
		return _scene_world(index).basis.orthonormalized()
	var q := Basis.IDENTITY
	var walk := index
	var top := index
	while walk >= 0 and walk < _parents.size():
		q = _local_rotation(walk) * q
		top = walk
		walk = _parents[walk]
	return _parent_world(top).basis.orthonormalized() * q


## Unity's rotation of what node `index` hangs from.
func _rotation_above(index: int) -> Basis:
	var parent := _parents[index] if index < _parents.size() else -1
	return _unity_rotation(parent) if parent >= 0 else _parent_world(index).basis.orthonormalized()


## Node `index`'s Transform.localRotation: its local basis, its serialized scale divided out.
func _local_rotation(index: int) -> Basis:
	var above := _parent_world(index)
	var s := _scales[index] if index < _scales.size() else Vector3.ONE
	if _flat(above.basis) or absf(s.x) < 1e-12 or absf(s.y) < 1e-12 or absf(s.z) < 1e-12:
		return Basis.IDENTITY
	var r := (above.affine_inverse() * _scene_world(index)).basis
	return Basis(r.x / s.x, r.y / s.y, r.z / s.z)


## Unity's |lossyScale.x| of node `index`: its world basis seen from its Unity rotation, along x.
func _lossy_x(index: int) -> float:
	var basis := _scene_world(index).basis
	if _flat(basis):
		return 0.0
	if _rigid(index):
		return basis.x.length()
	return absf((_unity_rotation(index).transposed() * basis).x.x)


## The world transform node `index` hangs from: its glTF parent's, or, at the top of the model's own
## chain, the Godot node above it.
func _parent_world(index: int) -> Transform3D:
	var parent := _parents[index] if index < _parents.size() else -1
	if parent >= 0:
		return _scene_world(parent)
	return _above_world(index)


## Particle `k`'s transform's serialized scale.
func _scale_of(k: int) -> Vector3:
	var index := _index[k]
	return _scales[index] if index >= 0 and index < _scales.size() else Vector3.ONE


## DynamicBoneCollider.Prepare on every collider of the shared set, once a frame before the
## components sharing it step.
func prepare_colliders() -> void:
	for s in colliders.count():
		_prepare_collider(s)


## DynamicBoneCollider.Prepare on collider slot `s`, from its node's world transform and lossyScale.
func _prepare_collider(s: int) -> void:
	var node := colliders.node[s]
	if not _rigid(node):
		colliders.prepare(s, _scene_world(node), _lossy_x(node))
		return
	var world := _scene_world(node)
	colliders.prepare(s, world, 0.0 if _flat(world.basis) else world.basis.x.length())


## AnimationCurve.Evaluate on one of the distributions at `a` (1 without one, or for a negative `a`),
## clamped at its ends as m_PreInfinity / m_PostInfinity 2 do; weighted tangents are Unity's cubic
## Bezier. An infinite tangent (null in the sidecar) holds the key's value to the next key.
func _curve(key: String, a: float) -> float:
	var keys: Array = _distrib.get(key, [])
	if keys.is_empty() or a < 0.0:
		return 1.0
	var first: Dictionary = keys[0]
	var last: Dictionary = keys[keys.size() - 1]
	if keys.size() == 1 or a <= Space.number(first.get("time"), 0.0):
		return Space.number(first.get("value"), 1.0)
	if a >= Space.number(last.get("time"), 0.0):
		return Space.number(last.get("value"), 1.0)
	for i in keys.size() - 1:
		var k0: Dictionary = keys[i]
		var k1: Dictionary = keys[i + 1]
		var t0 := Space.number(k0.get("time"), 0.0)
		var t1 := Space.number(k1.get("time"), 0.0)
		if a > t1:
			continue
		var dt := t1 - t0
		var v0 := Space.number(k0.get("value"), 0.0)
		var v1 := Space.number(k1.get("value"), 0.0)
		var out_slope := Space.number(k0.get("outSlope"), INF)
		var in_slope := Space.number(k1.get("inSlope"), INF)
		if dt <= 0.0 or not is_finite(out_slope) or not is_finite(in_slope):
			return v0
		var third := 1.0 / 3.0
		var w0 := Space.number(k0.get("outWeight"), third) if int(Space.number(k0.get("weightedMode"), 0.0)) & 2 != 0 else third
		var w1 := Space.number(k1.get("inWeight"), third) if int(Space.number(k1.get("weightedMode"), 0.0)) & 1 != 0 else third
		var u := (a - t0) / dt
		if is_equal_approx(w0, third) and is_equal_approx(w1, third):
			var u2 := u * u
			var u3 := u2 * u
			return (2.0 * u3 - 3.0 * u2 + 1.0) * v0 + (u3 - 2.0 * u2 + u) * out_slope * dt \
				+ (-2.0 * u3 + 3.0 * u2) * v1 + (u3 - u2) * in_slope * dt
		# The Bezier's time runs 0, w0, 1 - w1, 1 over the segment: find where it reaches u.
		var s := u
		for n in 24:
			var x := _bezier(0.0, w0, 1.0 - w1, 1.0, s)
			var dx := _bezier_slope(0.0, w0, 1.0 - w1, 1.0, s)
			if absf(x - u) < 1e-6 or absf(dx) < 1e-9:
				break
			s = clampf(s - (x - u) / dx, 0.0, 1.0)
		return _bezier(v0, v0 + w0 * dt * out_slope, v1 - w1 * dt * in_slope, v1, s)
	return Space.number(last.get("value"), 1.0)


static func _bezier(p0: float, p1: float, p2: float, p3: float, s: float) -> float:
	var r := 1.0 - s
	return r * r * r * p0 + 3.0 * r * r * s * p1 + 3.0 * r * s * s * p2 + s * s * s * p3


static func _bezier_slope(p0: float, p1: float, p2: float, p3: float, s: float) -> float:
	var r := 1.0 - s
	return 3.0 * r * r * (p1 - p0) + 6.0 * r * s * (p2 - p1) + 3.0 * s * s * (p3 - p2)


# The transforms, which an adapter holds.

## Node `index`'s world transform (identity for one that is not there).
func _scene_world(_i: int) -> Transform3D:
	return Transform3D.IDENTITY


## Node `index`'s local transform in its glTF parent.
func _local(_i: int) -> Transform3D:
	return Transform3D.IDENTITY


func _set_local(_i: int, _t: Transform3D) -> void:
	pass


## The Skeleton3D whose bone node `index` is, or null.
func _skeleton_holding(_i: int) -> Skeleton3D:
	return null


## Node `index`'s bone in `_skeleton_holding(index)`.
func _bone_index(_i: int) -> int:
	return -1


## Node `index`'s local rotation, its scale and position kept.
func _set_local_rotation(index: int, rotation: Quaternion) -> void:
	var t := _local(index)
	_set_local(index, Transform3D(Basis(rotation) * Basis.from_scale(t.basis.get_scale()), t.origin))


## Node `index`'s local position, its rotation and scale kept.
func _set_local_position(index: int, position: Vector3) -> void:
	var t := _local(index)
	_set_local(index, Transform3D(t.basis, position))


## Whether node `index` is there to move.
func _node_or_bone(_i: int) -> bool:
	return false


## The world transform of what node `index`, at the top of the model's own chain, hangs from.
func _above_world(_i: int) -> Transform3D:
	return Transform3D.IDENTITY


static func _node_ref(ref: Variant) -> int:
	if ref is Dictionary and (ref as Dictionary).has("node") and ref.node != null:
		return int(ref.node)
	return -1


## Every glTF node's scale as the importer wrote Unity's localScale (Godot's basis would fold a
## mirror into a rotation) into `scales`, and its local transform as the glTF holds it into
## `locals`, from the converted model's model.gltf at `path`.
static func read_gltf_nodes(path: String, scales: PackedVector3Array, locals: Array[Transform3D]) -> void:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not parsed is Dictionary:
		return
	for n: Variant in (parsed as Dictionary).get("nodes", []):
		var s: Array = (n as Dictionary).get("scale", [1.0, 1.0, 1.0])
		var scale := Vector3(Space.number(s[0], 1.0), Space.number(s[1], 1.0), Space.number(s[2], 1.0)) if s.size() >= 3 else Vector3.ONE
		scales.append(scale)
		var r: Array = (n as Dictionary).get("rotation", [0.0, 0.0, 0.0, 1.0])
		var t: Array = (n as Dictionary).get("translation", [0.0, 0.0, 0.0])
		var rotation := Quaternion(Space.number(r[0], 0.0), Space.number(r[1], 0.0), Space.number(r[2], 0.0), Space.number(r[3], 1.0)) if r.size() >= 4 else Quaternion.IDENTITY
		var origin := Vector3(Space.number(t[0], 0.0), Space.number(t[1], 0.0), Space.number(t[2], 0.0)) if t.size() >= 3 else Vector3.ZERO
		locals.append(Transform3D(Basis(rotation.normalized()) * Basis.from_scale(scale), origin))
