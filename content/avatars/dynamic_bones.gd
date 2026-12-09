## An imported avatar's DynamicBone components (hair, cloth, tails, accessories), each run as
## Dynamic Bone computes it (content/dynamic_bone.gd on content/sabers/dynamic_bone.gd's transforms)
## in the skeleton's update, after the body solver's modifiers, with every setting the author gave:
## m_UpdateMode and m_UpdateRate (the avatars' Normal mode at 60 Hz steps on some of Kenbu's 90 Hz
## frames and carries the particles along on the others), Inert, Stiffness, the end particles, the
## exclusions, the freeze axis and the curves along each tree. A component with no m_Root moves
## nothing, as in Unity.
##
## The bones the body solver poses (the humanoid's and every bone above them) are its own: a
## component rooted on one moves only what hangs below it that the solver leaves alone. Each
## component's tree is the model's Unity hierarchy, so it needs the glTF's own node scales and local
## transforms (model.gltf): Godot's bases fold an armature's 100x import scale into every bone, and
## read as Unity's localScale they would square the lossyScale that sizes the colliders and forces.
## A component runs while it is enabled and its GameObject active in the hierarchy (the
## EventManager's set_enabled and SetActive: content/avatars/events.gd); turned on again, its
## particles start on its transforms (OnEnable). A collider pushes while it is enabled.
## The particles start on their transforms on the first frame the solver poses the body; when the
## body is reset (`reset`: a recentre, a teleport, a new size) each tree is carried with its root
## instead (content/dynamic_bone.gd `carry`), so nothing whips or flings from where the body was.
## On top of Dynamic Bone, whole segments are kept out of the legs and hips (`_guard_with_body`), and
## an author's collider that swallows a component's rest shape is left out for it
## (`_leave_out_swallowing`), and the motion is kept bounded (content/dynamic_bone.gd `bounded`): a
## player's arms sweep through the hair far faster than an author's test pose, and Miku V3's
## twintails (no stiffness, no elasticity past their second particle) were flung over her head by
## her own arm colliders whenever both arms swung up from behind her.
extends SkeletonModifier3D

const Model = preload("res://content/model.gd")
const Core = preload("res://content/dynamic_bone.gd")
const NodeBone = preload("res://content/sabers/dynamic_bone.gd")
const Solver = preload("res://avatar/solver.gd")
const BodyShape = preload("res://content/avatars/body_shape.gd")

## Unity's Time.maximumDeltaTime: the most a frame steps, however long it took.
const MAX_STEP: float = 1.0 / 3.0

## The DynamicBoneColliders every component shares, prepared once a frame.
var colliders: Core.Colliders = Core.Colliders.new()
var components: Array[NodeBone] = []
## The body the components' segments are kept out of (content/avatars/body_shape.gd), placed on its
## bones once a frame: slot i is the shape's capsule i.
var body: Core.Colliders = Core.Colliders.new()
var body_shape: BodyShape = BodyShape.new()

var _model: Model = null
var _body: Solver = null
## Each component's index among the sidecar's components.
var _component: PackedInt32Array = PackedInt32Array()
var _enabled: PackedByteArray = PackedByteArray()
var _on: PackedByteArray = PackedByteArray()
## Each component's GameObject active in the hierarchy, as of the model's `active_version` (which
## `_enabled` and the colliders' enabled follow too).
var _active: PackedByteArray = PackedByteArray()
var _active_version: int = -1
var _fresh: bool = true


func _init() -> void:
	name = "DynamicBones"


## The part of `setup` that needs no scene tree, on the worker that reads the model
## (content/avatars/wear.gd `prepare`): the glTF's node scales and local transforms, and the body's
## shape with every bone's reach (`setup` keeps those its components reach). `skeleton` is the
## humanoid's, already made rigid.
static func prepare(model: Model, skeleton: Skeleton3D) -> void:
	var scales := PackedVector3Array()
	var locals: Array[Transform3D] = []
	Core.read_gltf_nodes(model.dir.path_join("model.gltf"), scales, locals)
	model.prepared["scales"] = scales
	model.prepared["locals"] = locals
	var meshes: Array[MeshInstance3D] = []
	var surfaces: Dictionary = {}
	for r: Variant in model.sidecar.get("renderers", []):
		var record: Dictionary = r
		var node := int(record.get("instance", record.get("node", -1)))
		var instance: MeshInstance3D = model._instances.get(node) if record.get("gltf_mesh") != null else null
		# As finished (content/model.gd `_refresh`): a renderer under an inactive object has no mesh.
		if instance == null or not bool(record.get("enabled", true)) or instance.skin == null \
				or instance.mesh == null or instance.get_node_or_null(instance.skeleton) != skeleton \
				or not model.active_in_hierarchy(int(record.get("node", -1))):
			continue
		meshes.append(instance)
		var arrays := _importer_arrays(model.gltf_state, node, instance.mesh.get_surface_count())
		if not arrays.is_empty():
			surfaces[instance] = arrays
	var every := PackedByteArray()
	every.resize(skeleton.get_bone_count())
	every.fill(1)
	var shape := BodyShape.new()
	shape.measure(skeleton, meshes, model.humanoid_bone_names(), every, surfaces)
	model.prepared["body"] = shape


## The surface arrays of glTF node `node`'s mesh as the glTF's ImporterMesh holds them, when it has
## `count` surfaces as the built mesh does; else none.
static func _importer_arrays(state: GLTFState, node: int, count: int) -> Array:
	if state == null or node < 0 or node >= state.get_nodes().size():
		return []
	var index := state.get_nodes()[node].mesh
	if index < 0 or index >= state.get_meshes().size():
		return []
	var importer := state.get_meshes()[index].mesh
	if importer == null or importer.get_surface_count() != count:
		return []
	var out: Array = []
	for s in count:
		out.append(importer.get_surface_arrays(s))
	return out


## Takes the DynamicBone components of `model` on `skeleton`, whose body `body` poses (`posed[bone]`
## 1 for the bones it sets: wear.gd `posed_bones`). Returns whether there are any.
func setup(model: Model, skeleton: Skeleton3D, posed: PackedByteArray, body: Solver) -> bool:
	_model = model
	_body = body
	var infos: Array = model.sidecar.get("nodes", [])
	var count := model.nodes.size()
	var parents := PackedInt32Array()
	parents.resize(count)
	var children: Array[PackedInt32Array] = []
	children.resize(count)
	var bones: Dictionary = {}
	var pinned := PackedByteArray()
	pinned.resize(count)
	for i in count:
		var info: Dictionary = infos[i] if i < infos.size() else {}
		parents[i] = int(info.parent) if info.get("parent") != null else -1
		var b := model.bone(i)
		if not b.is_empty():
			bones[i] = b
			if b[0] == skeleton and posed[int(b[1])] == 1:
				pinned[i] = 1
	# Unity's hierarchy: the importer's helper nodes (a skinned mesh's own node under a GameObject
	# with children) are not among a transform's children.
	for i in count:
		if parents[i] >= 0 and parents[i] < count and not bool((infos[i] as Dictionary).get("helper", false)):
			var kids := children[parents[i]]
			kids.append(i)
			children[parents[i]] = kids
	var scales := PackedVector3Array()
	var locals: Array[Transform3D] = []
	if model.prepared.has("scales"):
		scales = (model.prepared["scales"] as PackedVector3Array).duplicate()
		locals.assign(model.prepared["locals"])
	else:
		Core.read_gltf_nodes(model.dir.path_join("model.gltf"), scales, locals)
	scales.resize(count)
	_take_rigid_scales(skeleton, bones, scales, locals)
	var list: Array = model.sidecar.get("components", [])
	for index in list.size():
		var component: Dictionary = list[index]
		if String(component.get("class", "")) != "DynamicBone":
			continue
		var bone := NodeBone.new(component, list, model.nodes, bones, parents, children, scales, locals, colliders)
		bone.pinned = pinned
		bone.reset_roots_only = true
		bone.bounded = true
		bone.use_rigid_path()
		components.append(bone)
		_component.append(index)
		var enabled := model.behaviour_enabled(index)
		_enabled.append(1 if enabled else 0)
		_on.append(1 if enabled and model.active_in_hierarchy(bone.owner_index) else 0)
	_active.resize(components.size())
	if not components.is_empty():
		var probes: Array[NodeBone] = []
		for i in components.size():
			var probe := NodeBone.new(list[_component[i]], list, model.nodes, bones, parents, children, scales, locals)
			probe.pinned = pinned
			probe.setup()
			probes.append(probe)
		_leave_out_swallowing(probes)
		_guard_with_body(model, skeleton, probes, parents, pinned)
	return not components.is_empty()


## Leaves out, for each component, the author's colliders that swallow its rest shape (content/
## dynamic_bone.gd `swallowing_colliders`): Dynamic Bone would throw the chain out of one on its first
## step, wherever its surface leaves room. Miku V3's twintails rest up to 0.9 m inside her 'hair
## sphere cap', a capsule of 1 m radius lying across her shins with its top at her shoulders: they
## flew up over her head and settled on its top, in front of her face. `probes` are the components'
## own copies, set up on the rest pose.
func _leave_out_swallowing(probes: Array[NodeBone]) -> void:
	for i in components.size():
		var probe := probes[i]
		probe.prepare_colliders()
		var swallowing := probe.swallowing_colliders()
		if not swallowing.is_empty():
			components[i].leave_out_colliders(swallowing)


## Keeps each component's segments, as wide as their bones' mesh reaches (never thinner than their
## particles), out of the body capsules its rest shape is clear of: Dynamic Bone keeps only
## particles' points out of the author's colliders, so a strand's bones and its mesh (often far wider
## than its particles) cut through a leg. A capsule a component's mesh already reaches into at rest
## (a skirt's top or a necktie lying on the hips, a tail rooted in them, breasts in the chest) is
## left to the author's colliders for that component, so nothing is pushed from where its author
## made it rest; and so are skirts (`_skirt`). The skeleton is at rest, as loaded.
func _guard_with_body(model: Model, skeleton: Skeleton3D, probes: Array[NodeBone], parents: PackedInt32Array,
		pinned: PackedByteArray) -> void:
	var reaching := PackedByteArray()
	reaching.resize(skeleton.get_bone_count())
	for probe in probes:
		for k in probe.particle_count():
			var b := model.bone(probe.particle_node(k))
			if not b.is_empty() and b[0] == skeleton:
				reaching[int(b[1])] = 1
	var measured := model.prepared.get("body") as BodyShape
	if measured != null and measured.reach.size() == skeleton.get_bone_count():
		body_shape = measured.copy() as BodyShape
		body_shape.keep_reach(reaching)
	else:
		var meshes: Array[MeshInstance3D] = []
		for r: Dictionary in model.renderers:
			var instance := r.instance as MeshInstance3D
			if instance != null and bool(r.enabled) and instance.skin != null and instance.mesh != null \
					and instance.get_node_or_null(instance.skeleton) == skeleton:
				meshes.append(instance)
		body_shape.measure(skeleton, meshes, model.humanoid_bone_names(), reaching)
	if body_shape.count() == 0:
		return
	for c in body_shape.count():
		body.add_capsule()
	_place_body(skeleton)
	var rest_scale := skeleton.global_basis.x.length()
	var names := model.humanoid_bone_names()
	var pelvis := PackedInt32Array()
	var lower := PackedInt32Array()
	for human: String in ["Hips", "LeftUpperLeg", "RightUpperLeg", "LeftLowerLeg", "RightLowerLeg"]:
		var b := skeleton.find_bone(String(names.get(human, "")))
		lower.append(b)
		if human.ends_with("UpperLeg") or human == "Hips":
			pelvis.append(b)
	for i in components.size():
		var probe := probes[i]
		var count := probe.particle_count()
		if count == 0 or _skirt(probe, model, skeleton, parents, pinned, pelvis, lower):
			continue
		var scale := probe.object_scale()
		var radii := PackedFloat32Array()
		radii.resize(count)
		for k in count:
			var b := model.bone(probe.particle_node(k))
			var mesh := body_shape.reach[int(b[1])] * rest_scale if not b.is_empty() and b[0] == skeleton else 0.0
			radii[k] = maxf(probe.particle_radius(k) * scale, mesh)
		var kept := PackedInt32Array()
		for s in body.count():
			if _clear_at_rest(probe, s, radii):
				kept.append(s)
		if kept.is_empty():
			continue
		for k in count:
			radii[k] /= maxf(scale, 1e-9)
		components[i].guard(body, kept, radii)


## Whether `probe` is a skirt: it hangs from the pelvis (`pelvis`: the hips and thighs) and its
## author already keeps it off the hips or legs (`lower`) with colliders. A skirt's panels are wide
## sheets, which a segment as wide as its mesh would stand off the legs, and testing its many chains
## against them every step costs more than the body's whole budget on heavy avatars.
func _skirt(probe: NodeBone, model: Model, skeleton: Skeleton3D, parents: PackedInt32Array,
		pinned: PackedByteArray, pelvis: PackedInt32Array, lower: PackedInt32Array) -> bool:
	if not pelvis.has(_posed_above(probe.particle_node(0), model, skeleton, parents, pinned)):
		return false
	var shapes := probe.colliders
	for s in probe.collider_slots():
		if shapes.outside[s] == 1 and lower.has(_posed_above(shapes.node[s], model, skeleton, parents, pinned)):
			return true
	return false


## The skeleton bone of the nearest transform at or above glTF node `node` the body poses, else -1.
static func _posed_above(node: int, model: Model, skeleton: Skeleton3D, parents: PackedInt32Array,
		pinned: PackedByteArray) -> int:
	var walk := node
	while walk >= 0 and walk < parents.size():
		if walk < pinned.size() and pinned[walk] == 1:
			var b := model.bone(walk)
			return int(b[1]) if not b.is_empty() and b[0] == skeleton else -1
		walk = parents[walk]
	return -1


## Whether no segment of `probe`'s particles at rest, each as wide as `radii`, reaches into body
## capsule `s`.
func _clear_at_rest(probe: NodeBone, s: int, radii: PackedFloat32Array) -> bool:
	for k in probe.particle_count():
		var p0 := probe.particle_parent(k)
		if p0 < 0:
			continue
		if body.reaches(s, probe.particle(p0), probe.particle(k), radii[p0], radii[k]):
			return false
	return true


## The body capsules on their bones as now posed.
func _place_body(skeleton: Skeleton3D) -> void:
	var to_world := skeleton.global_transform
	for s in body_shape.count():
		var world := to_world * skeleton.get_bone_global_pose(body_shape.bone[s])
		body.place(s, world * body_shape.from[s], world * body_shape.to[s], body_shape.radius[s] * world.basis.x.length())
	body.enclose()


## content/avatars/wear.gd `make_rigid` gives a bone of an unevenly scaled rig a rest with no scale
## at all: such a bone's Unity scale is the one its rest now has.
static func _take_rigid_scales(skeleton: Skeleton3D, bones: Dictionary, scales: PackedVector3Array,
		locals: Array[Transform3D]) -> void:
	for index: int in bones:
		if bones[index][0] != skeleton or index >= locals.size():
			continue
		var rest := skeleton.get_bone_rest(int(bones[index][1])).basis
		if not rest.is_equal_approx(locals[index].basis):
			scales[index] = rest.get_scale()


## Stops for good and lets go of the model, whose nodes the components move: the model is released
## once its avatar is taken off (avatar/avatar.gd `_take_off`), and never stepped after.
func release() -> void:
	active = false
	_model = null
	_body = null
	components.clear()


## The body starts afresh: on the next posed frame the particles go with it.
func reset() -> void:
	_fresh = true


func particle_count() -> int:
	var count := 0
	for bone in components:
		count += bone.particle_count()
	return count


func _process_modification_with_delta(delta: float) -> void:
	if _model == null or _body == null or not _body.has_targets:
		return
	var step := minf(delta, MAX_STEP)
	if _active_version != _model.active_version:
		_active_version = _model.active_version
		for i in components.size():
			_active[i] = 1 if _model.active_in_hierarchy(components[i].owner_index) else 0
			_enabled[i] = 1 if _model.behaviour_enabled(_component[i]) else 0
		for s in colliders.count():
			colliders.enabled[s] = 1 if _model.behaviour_enabled(colliders.component[s]) else 0
	if colliders.count() > 0 and not components.is_empty():
		components[0].prepare_colliders()
	if body_shape.count() > 0:
		_place_body(get_skeleton())
	for i in components.size():
		var bone := components[i]
		var on := _enabled[i] == 1 and _active[i] == 1
		if on != (_on[i] == 1):
			_on[i] = 1 if on else 0
			if on:
				bone.reset()
			else:
				bone.rest()
		elif on and _fresh:
			bone.carry()
		if on:
			bone.step(step)
	_fresh = false
