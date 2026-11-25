## A DynamicBone component on a converted model's transforms as Godot keeps them: its glTF nodes as
## Node3Ds and its joints as Skeleton3D bones. The maths is content/dynamic_bone.gd; a custom saber's
## components run on this directly (content/sabers/instance.gd), an avatar's from
## content/avatars/dynamic_bones.gd.
##
## m_DistantDisable never applies to a saber in the player's hands.
extends "res://content/dynamic_bone.gd"

var _nodes: Array[Node3D] = []
## By glTF node, the Skeleton3D and bone that hold it (null and -1 for a node).
var _skeleton_of: Array[Skeleton3D] = []
var _bone_of: PackedInt32Array = PackedInt32Array()
## By glTF node, its local transform as the glTF holds it (content/sabers/asset.gd `node_locals`). A
## node Godot moved away from its glTF parent (a skinned mesh goes under its Skeleton3D, its own
## transform dropped) has its transform kept here instead (`_held`): Unity moves that GameObject,
## while the mesh it skins follows its bones, so nothing Godot draws moves with it.
var _locals: Array[Transform3D] = []
var _held: Array[Transform3D] = []
## By glTF node: 0 not yet known, 1 where Godot keeps it, 2 moved; and 0 not yet known, 1 Godot's
## global transform holds, 2 a bone, a moved node or below one.
var _moved_state: PackedByteArray = PackedByteArray()
var _bone_state: PackedByteArray = PackedByteArray()


## `component` is the sidecar's DynamicBone entry, `components` all of them (colliders are looked up
## there); `nodes`, `bones` (glTF index -> [Skeleton3D, bone]), `parents` and `children` describe
## the model's transforms (Unity's hierarchy: no importer helper nodes among the children),
## `scales` their serialized scales (none: no mirrors) and `locals` their glTF local transforms
## (none: Godot's nodes are taken as they are). `shared`: content/dynamic_bone.gd's.
func _init(component: Dictionary, components: Array, nodes: Array[Node3D], bones: Dictionary,
		parents: PackedInt32Array, children: Array[PackedInt32Array],
		scales: PackedVector3Array = PackedVector3Array(), locals: Array[Transform3D] = [],
		shared: Colliders = null) -> void:
	super(component, components, parents, children, scales, shared)
	_nodes = nodes
	_locals = locals
	_held.resize(nodes.size())
	_moved_state.resize(nodes.size())
	_bone_state.resize(nodes.size())
	_skeleton_of.resize(nodes.size())
	_bone_of.resize(nodes.size())
	_bone_of.fill(-1)
	for index: int in bones:
		if index >= 0 and index < nodes.size():
			_skeleton_of[index] = bones[index][0]
			_bone_of[index] = int(bones[index][1])


# Transforms: a node's own, or a Skeleton3D bone's pose; a node under a bone's BoneAttachment3D is
# read through the bone, which the attachment follows only when the skeleton next updates; a node
# Godot moved away from its glTF parent is kept in `_held`.

func _is_bone(index: int) -> bool:
	return index >= 0 and index < _bone_of.size() and _bone_of[index] >= 0


func _node_or_bone(index: int) -> bool:
	return _is_bone(index) or (index >= 0 and index < _nodes.size() and _nodes[index] != null)


func _scene_world(index: int) -> Transform3D:
	if _is_bone(index):
		var skeleton := _skeleton_of[index]
		return skeleton.global_transform * skeleton.get_bone_global_pose(_bone_of[index])
	var n: Node3D = _nodes[index] if index >= 0 and index < _nodes.size() else null
	if n == null:
		return Transform3D.IDENTITY
	var parent := _parents[index] if index < _parents.size() else -1
	if _moved(index):
		return _scene_world(parent) * _held[index]
	if parent >= 0 and _below_bone(parent):
		return _scene_world(parent) * n.transform
	return n.global_transform


func _local(index: int) -> Transform3D:
	if _is_bone(index):
		return _skeleton_of[index].get_bone_pose(_bone_of[index])
	if _moved(index):
		return _held[index]
	var n: Node3D = _nodes[index] if index >= 0 and index < _nodes.size() else null
	return n.transform if n != null else Transform3D.IDENTITY


func _set_local(index: int, t: Transform3D) -> void:
	if _is_bone(index):
		_skeleton_of[index].set_bone_pose(_bone_of[index], t)
		return
	if _moved(index):
		_held[index] = t
		return
	var n: Node3D = _nodes[index] if index >= 0 and index < _nodes.size() else null
	if n != null:
		n.transform = t


func _skeleton_holding(index: int) -> Skeleton3D:
	return _skeleton_of[index] if _is_bone(index) else null


func _bone_index(index: int) -> int:
	return _bone_of[index] if _is_bone(index) else -1


func _set_local_rotation(index: int, rotation: Quaternion) -> void:
	var bone := _bone_of[index]
	if bone >= 0:
		_skeleton_of[index].set_bone_pose_rotation(bone, rotation)
		return
	if _moved(index):
		var held := _held[index]
		_held[index] = Transform3D(Basis(rotation) * Basis.from_scale(held.basis.get_scale()), held.origin)
		return
	var n: Node3D = _nodes[index]
	if n != null:
		n.quaternion = rotation


func _set_local_position(index: int, position: Vector3) -> void:
	var bone := _bone_of[index]
	if bone >= 0:
		_skeleton_of[index].set_bone_pose_position(bone, position)
		return
	if _moved(index):
		_held[index].origin = position
		return
	var n: Node3D = _nodes[index]
	if n != null:
		n.position = position


## At the top of the model's own chain (a part on its blade, the prefab's root in the play space):
## the Godot node above it.
func _above_world(index: int) -> Transform3D:
	if _is_bone(index):
		return _skeleton_of[index].global_transform
	var n: Node3D = _nodes[index] if index >= 0 and index < _nodes.size() else null
	var above := n.get_parent() as Node3D if n != null else null
	return above.global_transform if above != null and above.is_inside_tree() else Transform3D.IDENTITY


## Whether node `index` is a bone or a moved node, or hangs below one: Godot's global transforms there
## lag the poses, so they are composed along the glTF chain.
func _below_bone(index: int) -> bool:
	if index < 0 or index >= _bone_state.size():
		return false
	if _bone_state[index] == 0:
		var parent := _parents[index] if index < _parents.size() else -1
		var below := _is_bone(index) or _moved(index) or (parent >= 0 and _below_bone(parent))
		_bone_state[index] = 2 if below else 1
	return _bone_state[index] == 2


## Whether Godot put node `index` under another node than its glTF parent's (a BoneAttachment3D of
## its parent bone aside), keeping its glTF transform in `_held` from then on.
func _moved(index: int) -> bool:
	if index < 0 or index >= _moved_state.size():
		return false
	if _moved_state[index] == 0:
		var n := _nodes[index]
		var parent := _parents[index] if index < _parents.size() else -1
		var away := n != null and parent >= 0 and index < _locals.size() and not _is_bone(index) \
			and n.get_parent() != _nodes[parent] and not n.get_parent() is BoneAttachment3D
		_moved_state[index] = 2 if away else 1
		if away:
			_held[index] = _locals[index]
	return _moved_state[index] == 2
