## An environment preset built from a glTF scene and its sidecar (game/env/presets/sidecar.gd): the
## world's "Preset" node, standing in for Eclipse's scenery while it is chosen (game/world.gd
## `set_preset`). Under it is one holder per scenery role (sidecar.gd HOLDERS); game/world.gd `part`
## hands those out, so a Chroma map's commands, a platform's hide flags and a video screen act on
## the preset as they do on Eclipse.
##
## The scene's nodes that the part rows name are its elements, each moved, turned, scaled and lit
## every frame by its row's drives (game/env/presets/drives.gd) from the world's signals
## (game/env/signals.gd). Nothing of the glTF is drawn as it is: every mesh is drawn as instances of
## one MultiMesh per holder and mesh, written with one buffer a frame, and every material as one of
## Kenbu's five kinds (game/env/presets/kinds/). docs/ARCHITECTURE.md, "Environment presets".
##
## `prepare` reads a preset off the main thread; `build` makes its nodes on the main thread.
extends Node3D

const Sidecar = preload("res://game/env/presets/sidecar.gd")
const Drives = preload("res://game/env/presets/drives.gd")
const Signals = preload("res://game/env/signals.gd")
const Layers = preload("res://game/layers.gd")

const KIND_SHADERS: Dictionary = {
	"body": preload("res://game/env/presets/kinds/body.gdshader"),
	"light": preload("res://game/env/presets/kinds/light.gdshader"),
	"glow": preload("res://game/env/presets/kinds/glow.gdshader"),
	"beam": preload("res://game/env/presets/kinds/beam.gdshader"),
	"panel": preload("res://game/env/presets/kinds/panel.gdshader"),
}
## GLTFDocument flag: no mesh compression on import (content/loader.gd), so meshes keep exact
## vertex colours.
const GLTF_NO_COMPRESSION: int = 64
## Limits on a player's preset (sidecar.gd has those on its sidecar).
const MOST_NODES: int = 2000
const MOST_TRIANGLES: int = 200000
const MOST_DRAWS: int = 48
const MOST_ELEMENTS: int = 4096
## Where nothing of a preset may stand, in the world's space (Y up, -Z ahead, the player's feet at
## the origin): the notes' corridor, the stand with the player and the menus, and the room where
## BeatMods platforms stand.
const KEEP_OUT: Array[AABB] = [
	AABB(Vector3(-3.5, -1.0, -45.0), Vector3(7.0, 5.0, 46.0)),
	AABB(Vector3(-4.0, -10.5, -2.0), Vector3(8.0, 13.5, 4.5)),
	AABB(Vector3(-8.0, -3.5, -8.0), Vector3(16.0, 7.5, 16.0)),
]
## Drawn instances move with their elements, so their bounds are not their meshes': never cull them
## (as game/world.gd `_add_multimesh`).
const UNCULLED := AABB(Vector3(-600.0, -60.0, -600.0), Vector3(1200.0, 700.0, 1200.0))
## Per instance: the transform's 12 floats, a white colour, then the custom light. The colour is
## never read: without it the Compatibility renderer garbles the mesh's vertex colour (COLOR)
## where a MultiMesh carries custom data alone (Godot 4.7 GLES3).
const FLOATS_PER_INSTANCE: int = 20
const CUSTOM_AT: int = 16

var id: String = ""
var title: String = ""
## Kept Eclipse parts (sidecar.gd KEEPABLE) and the air's colours (sidecar.gd `_atmosphere`).
var keep: PackedStringArray = PackedStringArray()
var atmosphere: Dictionary = {}
var warnings: PackedStringArray = PackedStringArray()

var _focal_size: float = 40.0
var _holders: Dictionary = {}
var _drives: Drives = Drives.new()
var _wants_bands: bool = false
var _rings: int = 0

## Per element, parents before children.
var _parent: PackedInt32Array = PackedInt32Array()
var _rest: Array[Transform3D] = []
var _pose: Array[Transform3D] = []
var _row: PackedInt32Array = PackedInt32Array()
var _index: PackedInt32Array = PackedInt32Array()
var _side: PackedFloat32Array = PackedFloat32Array()
var _ring: PackedInt32Array = PackedInt32Array()
var _light_type: PackedInt32Array = PackedInt32Array()
var _light_k: PackedInt32Array = PackedInt32Array()
var _light_n: PackedInt32Array = PackedInt32Array()
var _live: PackedByteArray = PackedByteArray()
## Per element, the light it gives off: linear, its colour times its brightness.
var _glow: PackedColorArray = PackedColorArray()
## Per part row: its element count and its drives.
var _row_count: PackedInt32Array = PackedInt32Array()
var _row_drives: Array[PackedInt32Array] = []
## Per draw (a MultiMesh): its instances' elements (-1 still) and offsets from them, its buffer.
var _draw_rid: Array[RID] = []
var _draw_elements: Array[PackedInt32Array] = []
var _draw_offsets: Array[Array] = []
var _draw_buffers: Array[PackedFloat32Array] = []
var _live_draws: PackedInt32Array = PackedInt32Array()
var _spare: PackedFloat32Array = PackedFloat32Array()
var _triangles: int = 0
var _draws: int = 0
var _additive: int = 0


## Reads the preset in `dir` (its sidecar and glTF scene) and works out its elements and draws, off
## the main thread: {ok, problem, sidecar, ...} for `build`. `user` holds a player's preset to the
## limits.
static func prepare(dir: String, user: bool) -> Dictionary:
	var out := {"ok": false, "problem": "", "dir": dir}
	if user and _folder_bytes(dir) > Sidecar.MOST_BYTES:
		out.problem = "its folder holds more than %d MiB" % (Sidecar.MOST_BYTES / 1048576)
		return out
	var sidecar := Sidecar.read(dir)
	out.sidecar = sidecar
	if not sidecar.ok:
		out.problem = sidecar.problem
		return out
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var err := document.append_from_file(sidecar.scene, state, GLTF_NO_COMPRESSION)
	if err != OK:
		out.problem = "its scene cannot be read (%s)" % error_string(err)
		return out
	var scene := document.generate_scene(state)
	if scene == null:
		out.problem = "its scene has nothing in it"
		return out
	var nodes: Array[Dictionary] = []
	_walk(scene, "", -1, Transform3D.IDENTITY, nodes)
	scene.free()
	out.nodes = nodes
	if user and nodes.size() > MOST_NODES:
		out.problem = "its scene has %d nodes, more than %d" % [nodes.size(), MOST_NODES]
		return out
	var claimed := _claim(nodes, sidecar.parts)
	if claimed.has("problem"):
		out.problem = claimed.problem
		return out
	out.rows = claimed.rows
	var elements := 0
	for row: PackedInt32Array in claimed.rows:
		elements += row.size()
	if user and elements > MOST_ELEMENTS:
		out.problem = "its parts have %d elements, more than %d" % [elements, MOST_ELEMENTS]
		return out
	var reach := _keep_out(nodes)
	if not reach.is_empty():
		out.keep_out = reach
		if user:
			out.problem = reach
			return out
	out.ok = true
	return out


## Every node under `node` (depth first, parents before children): {path, name, parent, xf (in the
## scene's space), mesh}.
static func _walk(node: Node, path: String, parent: int, frame: Transform3D, out: Array[Dictionary]) -> void:
	for child in node.get_children():
		var spatial := child as Node3D
		if spatial == null:
			continue
		var xf := frame * spatial.transform
		var child_path := String(child.name) if path.is_empty() else path + "/" + String(child.name)
		var mesh: Mesh = (child as MeshInstance3D).mesh if child is MeshInstance3D else null
		out.append({"path": child_path, "name": String(child.name), "parent": parent, "xf": xf, "mesh": mesh})
		_walk(child, child_path, out.size() - 1, xf, out)


## The nodes each part row names, in natural order of their paths; a node is the first row's that
## names it. {rows: Array of PackedInt32Array node indices} or {problem}.
static func _claim(nodes: Array[Dictionary], parts: Array) -> Dictionary:
	var taken := {}
	var rows: Array[PackedInt32Array] = []
	for r in parts.size():
		var pattern: String = parts[r].nodes
		var by_path := "/" in pattern
		var found: Array[int] = []
		for n in nodes.size():
			if taken.has(n):
				continue
			var node := nodes[n]
			if String(node.path if by_path else node.name).match(pattern):
				found.append(n)
				taken[n] = true
		if found.is_empty():
			return {"problem": "part row %d names \"%s\", which is no node of its scene" % [r + 1, pattern]}
		found.sort_custom(func(a: int, b: int) -> bool:
			return String(nodes[a].path).naturalnocasecmp_to(String(nodes[b].path)) < 0)
		rows.append(PackedInt32Array(found))
	return {"rows": rows}


## The first keep-out box a mesh reaches into at rest, as a problem, or "". A mesh's corners and the
## middles of its faces are tested, not its bounds: a long ray passing over the runway has bounds
## that take the runway in.
static func _keep_out(nodes: Array[Dictionary]) -> String:
	for node in nodes:
		var mesh: Mesh = node.mesh
		if mesh == null:
			continue
		var xf: Transform3D = node.xf
		var bounds := xf * mesh.get_aabb()
		var near := false
		for box in KEEP_OUT:
			near = near or bounds.intersects(box)
		if not near:
			continue
		for s in mesh.get_surface_count():
			var faces := mesh.get_faces() if s == 0 else PackedVector3Array()
			for k in range(0, faces.size(), 3):
				var middle := xf * ((faces[k] + faces[k + 1] + faces[k + 2]) / 3.0)
				for box in KEEP_OUT:
					if box.has_point(middle) or box.has_point(xf * faces[k]):
						return "%s reaches into the space kept clear around the player and the notes" % node.path
	return ""


static func _folder_bytes(dir: String) -> int:
	var total := 0
	for file in DirAccess.get_files_at(dir):
		var handle := FileAccess.open(dir.path_join(file), FileAccess.READ)
		if handle != null:
			total += handle.get_length()
	for sub in DirAccess.get_directories_at(dir):
		total += _folder_bytes(dir.path_join(sub))
	return total


## Builds the preset `prepare` read (it must be ok): its holders, elements and draws.
func build(prepared: Dictionary, preset_id: String) -> void:
	name = "Preset"
	id = preset_id
	var sidecar: Dictionary = prepared.sidecar
	title = sidecar.name
	keep = sidecar.keep
	atmosphere = sidecar.atmosphere
	_focal_size = sidecar.focal_size
	for text: String in sidecar.warnings:
		warnings.append(text)
	if prepared.has("keep_out"):
		warnings.append(prepared.keep_out)
	var nodes: Array[Dictionary] = prepared.nodes
	var rows: Array[PackedInt32Array] = prepared.rows
	var parts: Array = sidecar.parts
	# Element of each node, and each element's holder.
	var element_of := PackedInt32Array()
	element_of.resize(nodes.size())
	element_of.fill(-1)
	var holder_of := PackedStringArray()
	var element_node := PackedInt32Array()
	var order := PackedInt32Array()
	for r in rows.size():
		for i in rows[r].size():
			order.append(rows[r][i])
	order.sort()
	var index_in_row := {}
	for r in rows.size():
		for i in rows[r].size():
			index_in_row[rows[r][i]] = [r, i]
	for n in order:
		var e := element_node.size()
		element_of[n] = e
		element_node.append(n)
		var place: Array = index_in_row[n]
		var row: Dictionary = parts[place[0]]
		var side := -1.0 if (nodes[n].xf as Transform3D).origin.x < 0.0 else 1.0
		var holders: PackedStringArray = row.holders
		holder_of.append(holders[0] if holders.size() == 1 or side < 0.0 else holders[1])
		_row.append(place[0])
		_index.append(place[1])
		_side.append(side)
		_ring.append(int(place[1]) / int(row.per_ring))
	_make_holders(nodes, element_node, holder_of)
	_rings = 0
	for r in rows.size():
		_row_count.append(rows[r].size())
		if parts[r].rings:
			_rings = maxi(_rings, ceili(float(rows[r].size()) / float(parts[r].per_ring)))
	_lay_elements(nodes, element_of, element_node, holder_of, parts)
	for r in rows.size():
		var drives := PackedInt32Array()
		for spec: Dictionary in parts[r].drives:
			drives.append(_drives.add(spec, rows[r].size()))
		_row_drives.append(drives)
	for d in _drives.count():
		if _drives.source[d] in [Drives.Source.BAND, Drives.Source.BAND_SPREAD]:
			_wants_bands = true
	for e in element_node.size():
		var moving := not _row_drives[_row[e]].is_empty() or _light_type[e] >= 0
		var p := _parent[e]
		_live.append(1 if moving or (p >= 0 and _live[p] == 1) else 0)
	_make_draws(nodes, element_of, element_node, holder_of, sidecar.materials)


func _make_holders(nodes: Array[Dictionary], element_node: PackedInt32Array, holder_of: PackedStringArray) -> void:
	for holder_name in Sidecar.HOLDERS:
		var holder := Node3D.new()
		holder.name = holder_name
		add_child(holder)
		_holders[StringName(holder_name)] = holder
	# The centrepiece's holder stands at its middle, so a Chroma map that moves and scales the moon
	# moves and scales it about itself.
	var middle := Vector3.ZERO
	var count := 0
	for e in element_node.size():
		if holder_of[e] == "Moon":
			middle += (nodes[element_node[e]].xf as Transform3D).origin
			count += 1
	if count > 0:
		(_holders[&"Moon"] as Node3D).position = middle / float(count)


## Each element's rest pose, from its parent element when it hangs under one in the same holder,
## else from its holder; its light binding.
func _lay_elements(nodes: Array[Dictionary], element_of: PackedInt32Array, element_node: PackedInt32Array,
		holder_of: PackedStringArray, parts: Array) -> void:
	var count := element_node.size()
	_rest.resize(count)
	_pose.resize(count)
	_glow.resize(count)
	_light_type.resize(count)
	_light_type.fill(-1)
	_light_k.resize(count)
	_light_n.resize(count)
	for e in count:
		var node := nodes[element_node[e]]
		var p := _element_above(nodes, element_of, int(node.parent))
		if p >= 0 and holder_of[p] != holder_of[e]:
			p = -1
		_parent.append(p)
		var frame: Transform3D = nodes[element_node[p]].xf if p >= 0 \
			else (_holders[StringName(holder_of[e])] as Node3D).transform
		_rest[e] = frame.affine_inverse() * (node.xf as Transform3D)
		_pose[e] = _rest[e] if p < 0 else _pose[p] * _rest[e]
	# Light IDs: per row and type, element k of n in the row's order.
	var groups := {}
	for e in count:
		var row: Dictionary = parts[_row[e]]
		if not row.has("light"):
			continue
		var types: PackedInt32Array = row.light.types
		var type := types[0] if types.size() == 1 or _side[e] < 0.0 else types[1]
		_light_type[e] = type
		var key := "%d/%d" % [_row[e], type]
		if not groups.has(key):
			groups[key] = []
		(groups[key] as Array).append(e)
	for key: String in groups:
		var members: Array = groups[key]
		var row: Dictionary = parts[_row[members[0]]]
		if row.light.order == "near":
			members.sort_custom(func(a: int, b: int) -> bool:
				return (nodes[element_node[a]].xf as Transform3D).origin.length() \
					< (nodes[element_node[b]].xf as Transform3D).origin.length())
		for k in members.size():
			_light_k[members[k]] = k
			_light_n[members[k]] = members.size() if row.light.per_element else 0


static func _element_above(nodes: Array[Dictionary], element_of: PackedInt32Array, n: int) -> int:
	while n >= 0:
		if element_of[n] >= 0:
			return element_of[n]
		n = int(nodes[n].parent)
	return -1


## One MultiMesh per holder and mesh, its instances every node drawing that mesh in that holder,
## each riding on its nearest element (or still in the Decor holder when none is above it).
func _make_draws(nodes: Array[Dictionary], element_of: PackedInt32Array, element_node: PackedInt32Array,
		holder_of: PackedStringArray, materials: Dictionary) -> void:
	var made := {}
	var draws := {}
	for n in nodes.size():
		var mesh: Mesh = nodes[n].mesh
		if mesh == null or mesh.get_surface_count() == 0:
			continue
		var e := _element_above(nodes, element_of, n)
		var holder: String = holder_of[e] if e >= 0 else "Decor"
		var frame: Transform3D = nodes[element_node[e]].xf if e >= 0 \
			else (_holders[StringName(holder)] as Node3D).transform
		var offset := frame.affine_inverse() * (nodes[n].xf as Transform3D)
		if not made.has(mesh):
			_dress(mesh, materials)
			made[mesh] = true
		var key := "%s/%d" % [holder, mesh.get_instance_id()]
		if not draws.has(key):
			draws[key] = [holder, mesh, [], []]
		var draw: Array = draws[key]
		(draw[2] as Array).append(e)
		(draw[3] as Array).append(offset)
		for s in mesh.get_surface_count():
			_triangles += mesh.surface_get_array_index_len(s) / 3 if mesh.surface_get_array_index_len(s) > 0 \
				else mesh.surface_get_array_len(s) / 3
	for key: String in draws:
		var draw: Array = draws[key]
		_add_draw(draw[0], draw[1], PackedInt32Array(draw[2]), draw[3])


func _add_draw(holder: String, mesh: Mesh, elements: PackedInt32Array, offsets: Array) -> void:
	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.use_colors = true
	multimesh.mesh = mesh
	multimesh.instance_count = elements.size()
	var node := MultiMeshInstance3D.new()
	node.name = String(mesh.resource_name).validate_node_name() if not mesh.resource_name.is_empty() else "Draw"
	node.multimesh = multimesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.custom_aabb = UNCULLED
	node.layers = Layers.WORLD
	(_holders[StringName(holder)] as Node3D).add_child(node, true)
	var buffer := PackedFloat32Array()
	buffer.resize(elements.size() * FLOATS_PER_INSTANCE)
	for j in elements.size():
		for c in 4:
			buffer[j * FLOATS_PER_INSTANCE + 12 + c] = 1.0
	var k := _draw_rid.size()
	_draw_rid.append(multimesh.get_rid())
	_draw_elements.append(elements)
	_draw_offsets.append(offsets)
	_draw_buffers.append(buffer)
	var live := false
	for e in elements:
		live = live or (e >= 0 and _live[e] == 1)
	if live:
		_live_draws.append(k)
	_write_draw(k)
	_draws += mesh.get_surface_count()
	for s in mesh.get_surface_count():
		var material := mesh.surface_get_material(s) as ShaderMaterial
		if material != null and material.shader in [KIND_SHADERS["glow"], KIND_SHADERS["beam"]]:
			_additive += 1


## Draws each of `mesh`'s surfaces as the kind its material is named for in the sidecar.
func _dress(mesh: Mesh, materials: Dictionary) -> void:
	var array_mesh := mesh as ArrayMesh
	for s in mesh.get_surface_count():
		var source := mesh.surface_get_material(s)
		var material_name := String(source.resource_name) if source != null else ""
		var spec: Dictionary = materials.get(material_name, {})
		if spec.is_empty():
			if not warnings.has("material \"%s\" is drawn as body" % material_name):
				warnings.append("material \"%s\" is drawn as body" % material_name)
			spec = {"kind": "body"}
		if array_mesh != null:
			array_mesh.surface_set_material(s, kind_material(spec))


## A material of kind `spec.kind` with the sidecar's settings, one per spec (sidecar.gd `_material`).
static func kind_material(spec: Dictionary) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = KIND_SHADERS.get(String(spec.get("kind", "body")), KIND_SHADERS["body"])
	for key: String in spec:
		if key != "kind":
			material.set_shader_parameter(StringName(key), spec[key])
	return material


## The holder of scenery role `part_name` (sidecar.gd HOLDERS), null when the preset keeps Eclipse's.
func holder(part_name: StringName) -> Node3D:
	if part_name == &"Moon" and keep.has("moon"):
		return null
	return _holders.get(part_name) as Node3D


## Whether the preset keeps Eclipse's part `part_name` (Moon, Motes) or its sky's aurora (Aurora).
func keeps(part_name: StringName) -> bool:
	match part_name:
		&"Moon", &"Halo":
			return keep.has("moon") and part_name == &"Moon"
		&"Motes":
			return keep.has("motes")
		&"Aurora":
			return keep.has("aurora")
	return false


func focal_size() -> float:
	return _focal_size


## How many rings the preset turns and spreads with the map's ring events (types 8 and 9).
func rings() -> int:
	return _rings


## Whether any drive follows the music's narrow bands (game/env/spectrum.gd `with_bands`).
func wants_bands() -> bool:
	return _wants_bands


func element_count() -> int:
	return _parent.size()


## Element `e`'s pose in its holder's space and the light it gives off, as last advanced.
func element_pose(e: int) -> Transform3D:
	return _pose[e]


func element_light(e: int) -> Color:
	return _glow[e]


## The scene name of element `e`'s row and its place there, for tests and tools: [row, index].
func element_place(e: int) -> PackedInt32Array:
	return PackedInt32Array([_row[e], _index[e]])


func element_light_type(e: int) -> int:
	return _light_type[e]


## The cost of drawing the preset: {draws (surfaces drawn), additive, triangles, elements, live}.
func cost() -> Dictionary:
	var live := 0
	for flag in _live:
		live += flag
	return {"draws": _draws, "additive": _additive, "triangles": _triangles, "elements": _parent.size(),
		"live": live}


## Starts the machinery over from rest, as at a song's start.
func rewind() -> void:
	_drives.rewind()


## Moves and lights every element for `signals`, `step` seconds after the last frame, and writes the
## draws that changed.
func advance(signals: Signals, step: float) -> void:
	for e in _parent.size():
		if _live[e] == 0:
			continue
		var row := _row[e]
		var light := Color(0.0, 0.0, 0.0, 0.0)
		var type := _light_type[e]
		if type >= 0:
			light = signals.light(type, _light_k[e], _light_n[e])
		var level := light.a
		var shift := Vector3.ZERO
		var turn := Basis.IDENTITY
		var size := Vector3.ONE
		var bright := 1.0
		var drives := _row_drives[row]
		for d in drives:
			var v := _drives.value(d, _index[e], _row_count[row], _side[e], level, _ring[e], signals, step)
			match _drives.channel[d]:
				Drives.Channel.ROTATE:
					turn = turn * Basis(_drives.axis[d], deg_to_rad(v))
				Drives.Channel.TRANSLATE:
					shift += _drives.axis[d] * v
				Drives.Channel.SCALE:
					var along := _drives.axis[d]
					size *= Vector3(v, v, v) if along == Vector3.ZERO else Vector3.ONE + along * (v - 1.0)
				Drives.Channel.LIGHT:
					bright *= maxf(v, 0.0)
				Drives.Channel.VISIBLE:
					if v < 0.5:
						size = Vector3(0.0001, 0.0001, 0.0001)
		var local := _rest[e] * Transform3D(turn * Basis.from_scale(size), shift)
		var p := _parent[e]
		_pose[e] = local if p < 0 else _pose[p] * local
		if type >= 0:
			var linear := Color(light.r, light.g, light.b).srgb_to_linear()
			var amount := level * bright
			_glow[e] = Color(linear.r * amount, linear.g * amount, linear.b * amount, 1.0)
	for k in _live_draws:
		_write_draw(k)


func _write_draw(k: int) -> void:
	# The buffer is taken out of its array while written, so writing it never copies it.
	var buffer := _draw_buffers[k]
	_draw_buffers[k] = _spare
	var elements := _draw_elements[k]
	var offsets := _draw_offsets[k]
	for j in elements.size():
		var e := elements[j]
		var xf: Transform3D = _pose[e] * (offsets[j] as Transform3D) if e >= 0 else offsets[j]
		var glow := _glow[e] if e >= 0 else Color(0.0, 0.0, 0.0, 1.0)
		var o := j * FLOATS_PER_INSTANCE
		var b := xf.basis
		buffer[o] = b.x.x
		buffer[o + 1] = b.y.x
		buffer[o + 2] = b.z.x
		buffer[o + 3] = xf.origin.x
		buffer[o + 4] = b.x.y
		buffer[o + 5] = b.y.y
		buffer[o + 6] = b.z.y
		buffer[o + 7] = xf.origin.y
		buffer[o + 8] = b.x.z
		buffer[o + 9] = b.y.z
		buffer[o + 10] = b.z.z
		buffer[o + 11] = xf.origin.z
		buffer[o + CUSTOM_AT] = glow.r
		buffer[o + CUSTOM_AT + 1] = glow.g
		buffer[o + CUSTOM_AT + 2] = glow.b
		buffer[o + CUSTOM_AT + 3] = glow.a
	RenderingServer.multimesh_set_buffer(_draw_rid[k], buffer)
	_draw_buffers[k] = buffer
