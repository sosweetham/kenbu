## Keeps a static view's camera (Behind, Over the shoulder, Side) on the player's side of a Vivify
## scene's geometry (game/vivify/scene.gd): a map that moves the player can carry the camera into a
## wall, which then fills the picture (Turret Orchestra's shaft at 95 s, Behind). The camera is pulled
## in along the line from the player's head to it, to just short of the first surface on that line.
## A Vivify mesh has no collision shape, so the line meets its triangles (Mesh.generate_triangle_mesh,
## one mesh a frame at most: 1 to 8 ms each in Turret Orchestra's bundle).
extends RefCounted

const VivifyScene = preload("res://game/vivify/scene.gd")

## Metres the camera stays short of a surface, and the closest it comes to the head.
const MARGIN: float = 0.25
const NEAREST: float = 0.3
## Frames between looks for the scenes' meshes: prefabs appear and go as the map plays.
const REFRESH_FRAMES: int = 30

var _meshes: Array[MeshInstance3D] = []
var _collected_at: int = -REFRESH_FRAMES
var _triangles: Dictionary = {}


## `pose` moved in towards `head` (world space) if a Vivify surface stands between them; `frame`
## counts the calls.
func clear(tree: SceneTree, frame: int, head: Vector3, pose: Transform3D) -> Transform3D:
	if frame - _collected_at >= REFRESH_FRAMES or frame < _collected_at:
		_collect(tree)
		_collected_at = frame
	if _meshes.is_empty():
		return pose
	var to := pose.origin
	var nearest := INF
	var made := false
	for node in _meshes:
		# DestroyObject takes a prefab out of the tree before this list is collected again.
		if not is_instance_valid(node) or not node.is_inside_tree() or not node.is_visible_in_tree():
			continue
		var place := node.global_transform
		if not (place * node.get_aabb()).intersects_segment(head, to):
			continue
		var triangles: TriangleMesh = _triangles.get(node.mesh)
		if triangles == null:
			if made:
				continue
			triangles = node.mesh.generate_triangle_mesh()
			_triangles[node.mesh] = triangles
			made = true
			if triangles == null:
				continue
		var inverse := place.affine_inverse()
		var hit := triangles.intersect_segment(inverse * head, inverse * to)
		if not hit.is_empty():
			nearest = minf(nearest, head.distance_to(place * (hit["position"] as Vector3)))
	if nearest == INF:
		return pose
	var along := (to - head).normalized()
	return Transform3D(pose.basis, head + along * maxf(nearest - MARGIN, NEAREST))


## The meshes of every placed prefab (not the note prefabs' pools, which fly past the player).
func _collect(tree: SceneTree) -> void:
	_meshes.clear()
	for scene: Node in tree.get_nodes_in_group(VivifyScene.GROUP):
		for i in int(scene.call(&"instance_count")):
			var pivot := scene.call(&"instance", i) as Node3D
			for found in pivot.find_children("*", "MeshInstance3D", true, false):
				var mesh := found as MeshInstance3D
				if mesh.mesh != null:
					_meshes.append(mesh)
	if _meshes.is_empty():
		_triangles.clear()
