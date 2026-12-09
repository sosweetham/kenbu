## The worn body's shape as an avatar's skinned meshes give it, for keeping its Dynamic Bones out of
## the body (content/avatars/dynamic_bones.gd): a capsule inside the skin of each thigh and shin and
## across the hips, and how far each bone's own mesh reaches from it (a hair strand's mesh is
## usually far wider than its Dynamic Bone particle: Chocola's twintails reach 10 to 13 cm from
## their bones, her particles 4.6 cm). Measured once, in the skeleton's rest space, from the vertices
## each bone carries most of.
extends RefCounted

## A capsule's radius is this share of the median distance of its bone's vertices from its axis:
## slightly inside the skin, so what rests on the body is not pushed off it.
const SKIN_SHARE: float = 0.9
## A bone's own mesh reaches this quantile of its vertices' distances from it.
const REACH_QUANTILE: float = 0.9
## A vertex belongs to the bone carrying at least this much of it.
const OWN_WEIGHT: float = 0.5

## The capsules: the bone each moves with, its ends in that bone's rest frame, its radius (skeleton
## rest units), and the humanoid bone it stands for.
var bone: PackedInt32Array = PackedInt32Array()
var from: PackedVector3Array = PackedVector3Array()
var to: PackedVector3Array = PackedVector3Array()
var radius: PackedFloat32Array = PackedFloat32Array()
var part: PackedStringArray = PackedStringArray()
## By skeleton bone, how far its own vertices reach from it (towards its only child bone, else from
## its origin), skeleton rest units; 0 for a bone carrying none.
var reach: PackedFloat32Array = PackedFloat32Array()


## Measures `skeleton`'s body from `meshes` (the MeshInstance3Ds it skins): the capsules for the
## humanoid `bones` (Unity's names to bone names), and every bone's reach where `reaching[bone]` is 1.
## `surfaces` may give a mesh's surface arrays (MeshInstance3D -> Array of Mesh arrays, as the
## glTF's ImporterMesh holds them), which are otherwise read back from its mesh. Needs no scene tree.
func measure(skeleton: Skeleton3D, meshes: Array[MeshInstance3D], bones: Dictionary, reaching: PackedByteArray,
		surfaces: Dictionary = {}) -> void:
	var count := skeleton.get_bone_count()
	reach.resize(count)
	reach.fill(0.0)
	var legs: Array[PackedInt32Array] = []
	for side: String in ["Left", "Right"]:
		var upper := skeleton.find_bone(String(bones.get(side + "UpperLeg", "")))
		var lower := skeleton.find_bone(String(bones.get(side + "LowerLeg", "")))
		var foot := skeleton.find_bone(String(bones.get(side + "Foot", "")))
		if upper >= 0 and lower >= 0 and foot >= 0:
			legs.append(PackedInt32Array([upper, lower, foot]))
	var hips := skeleton.find_bone(String(bones.get("Hips", "")))
	# Each body bone's vertices in its rest frame, each reaching bone's distances (Arrays: a packed
	# array held in a Dictionary is copied on append).
	var body_points: Dictionary = {}
	for leg in legs:
		body_points[leg[0]] = []
		body_points[leg[1]] = []
	var distances: Dictionary = {}
	var rest: Array[Transform3D] = []
	rest.resize(count)
	for b in count:
		rest[b] = skeleton.get_bone_global_rest(b)
	var only_child := PackedInt32Array()
	only_child.resize(count)
	for b in count:
		var kids := skeleton.get_bone_children(b)
		only_child[b] = kids[0] if kids.size() == 1 else -1
	for mesh in meshes:
		var skin := mesh.skin
		var binds: Array[Transform3D] = []
		var bound := PackedInt32Array()
		for i in skin.get_bind_count():
			var b := skin.get_bind_bone(i)
			if b < 0:
				b = skeleton.find_bone(skin.get_bind_name(i))
			bound.append(b)
			binds.append(skin.get_bind_pose(i))
		var given: Array = surfaces.get(mesh, [])
		for s in mesh.mesh.get_surface_count():
			var arrays: Array = given[s] if s < given.size() else mesh.mesh.surface_get_arrays(s)
			var imported := s < given.size()
			var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_BONES] if arrays[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS] if arrays[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			if vertices.is_empty() or indices.size() < vertices.size():
				continue
			var per := indices.size() / vertices.size()
			for v in vertices.size():
				var best := -1
				var most := OWN_WEIGHT
				for j in per:
					var w := weights[v * per + j]
					if imported:
						w = stored_weight(w)
					if w >= most and indices[v * per + j] < bound.size():
						most = w
						best = indices[v * per + j]
				if best < 0:
					continue
				var b := bound[best]
				if b < 0:
					continue
				var local := binds[best] * vertices[v]
				if body_points.has(b):
					(body_points[b] as Array).append(local)
				if b < reaching.size() and reaching[b] == 1:
					var child := only_child[b]
					var d := local.length()
					if child >= 0:
						d = _segment_distance(local, Vector3.ZERO, rest[b].affine_inverse() * rest[child].origin)
					if not distances.has(b):
						distances[b] = []
					(distances[b] as Array).append(d)
	for b: int in distances:
		var sorted := PackedFloat32Array(distances[b])
		sorted.sort()
		reach[b] = sorted[int((sorted.size() - 1) * REACH_QUANTILE)]
	var thigh_radius := 0.0
	for leg in legs:
		for i in 2:
			var b := leg[i]
			var end := rest[b].affine_inverse() * rest[leg[i + 1]].origin
			var r := _fit(PackedVector3Array(body_points[b]), end)
			if r.is_empty():
				continue
			_add(b, r[0], r[1], r[2], "thigh" if i == 0 else "shin")
			if i == 0:
				thigh_radius = maxf(thigh_radius, float(r[2]))
	# The hips' own vertices take in whatever the pelvis wears (a skirt's top is weighted to it), so
	# the pelvis is the capsule between the hip joints with the thighs' radius.
	if hips >= 0 and legs.size() == 2 and thigh_radius > 0.0:
		var inverse := rest[hips].affine_inverse()
		_add(hips, inverse * rest[legs[0][0]].origin, inverse * rest[legs[1][0]].origin, thigh_radius, "hips")


func count() -> int:
	return bone.size()


## A weight as a built mesh holds it: Godot keeps bone weights as 16-bit unorm, truncated
## (servers/rendering/rendering_server.cpp, `_surface_set_data`, ARRAY_WEIGHTS), so a vertex an
## ImporterMesh's arrays give belongs to the bone it would in the built mesh's.
static func stored_weight(w: float) -> float:
	return floorf(w * 65535.0) / 65535.0


## Leaves the reach of the bones `reaching` does not name at 0, as `measure` given it would.
func keep_reach(reaching: PackedByteArray) -> void:
	for b in reach.size():
		if b >= reaching.size() or reaching[b] != 1:
			reach[b] = 0.0


func copy() -> RefCounted:
	var made: RefCounted = get_script().new()
	made.bone = bone.duplicate()
	made.from = from.duplicate()
	made.to = to.duplicate()
	made.radius = radius.duplicate()
	made.part = part.duplicate()
	made.reach = reach.duplicate()
	return made


func _add(b: int, a: Vector3, c: Vector3, r: float, name: String) -> void:
	bone.append(b)
	from.append(a)
	to.append(c)
	radius.append(r)
	part.append(name)


## A limb's capsule from its bone's origin to `end` (its rest frame), its axis moved onto the middle
## of its vertices (a bone often runs nearer the back of the leg than its middle): [from, to, radius],
## or empty with too few vertices.
static func _fit(points: PackedVector3Array, end: Vector3) -> Array:
	var axis := end
	var length2 := axis.length_squared()
	if points.size() < 16 or length2 <= 0.0:
		return []
	var low := Vector3.ZERO
	var high := Vector3.ZERO
	var lows := 0
	var highs := 0
	for p in points:
		var t := p.dot(axis) / length2
		var off := p - axis * t
		if t > 0.1 and t < 0.4:
			low += off
			lows += 1
		elif t > 0.6 and t < 0.9:
			high += off
			highs += 1
	var a := Vector3.ZERO
	var c := end
	if lows > 0 and highs > 0:
		low /= lows
		high /= highs
		# The middles at a quarter and three quarters along, carried to the ends.
		a += low + (low - high) * 0.5
		c += high + (high - low) * 0.5
	var distances := PackedFloat32Array()
	var ac := c - a
	for p in points:
		var t := (p - a).dot(ac) / ac.length_squared()
		if t > 0.05 and t < 0.95:
			distances.append(_segment_distance(p, a, c))
	if distances.size() < 8:
		return []
	distances.sort()
	return [a, c, distances[distances.size() / 2] * SKIN_SHARE]


static func _segment_distance(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var length2 := ab.length_squared()
	var t := clampf((p - a).dot(ab) / length2, 0.0, 1.0) if length2 > 0.0 else 0.0
	return p.distance_to(a + ab * t)
