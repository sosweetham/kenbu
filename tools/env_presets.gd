## Writes Kenbu's environment presets (docs/ARCHITECTURE.md, "Environment presets"): for each, its
## glTF scene (scene.glb), its sidecar (preset.json) and a scene.glb.import that keeps Godot's editor
## from importing the scene, into res://assets/environments/<id>/ (or `--out <dir>`). Everything is
## built from parametric shapes (tools/env_builder.gd) with fixed numbers, so a run writes the same
## presets every time. Written with Godot 4.7.2; commit what it writes with it.
##   godot --headless --xr-mode off --path . --script res://tools/env_presets.gd -- [id ...] [--out <dir>]
##
## Before a preset is written it is read back as the game reads it and checked: no part may reach,
## anywhere in its motion, into the view down the lanes or the spaces kept clear
## (game/env/presets/sight_line.gd), and every moving part must stay fixed to what drives it at
## both ends of its travel (`_attach`: a rod in its sleeve, a shoe on its rail). A preset that fails
## is not written and the run exits 1.
##
## World space as the game's: metres, Y up, -Z ahead of the player, whose feet are at the origin on
## a stand above the ground (GROUND, game/world.gd GROUND_DROP). A node's origin is its pivot.
## Everything is laid out from the guard's edges (`_clear_x`, `_clear_y`, `_frame_radius`) rather
## than by eye, so the machinery stands beside and above the lanes by construction.
extends SceneTree

const Builder = preload("res://tools/env_builder.gd")
const SightLine = preload("res://game/env/presets/sight_line.gd")
const GltfPreset = preload("res://game/env/presets/gltf_preset.gd")
const Signals = preload("res://game/env/signals.gd")
const Drives = preload("res://game/env/presets/drives.gd")

const IDS: PackedStringArray = ["foundry", "loom", "orrery", "berth"]
const OUT: String = "res://assets/environments"
const CHECK_DIR: String = "user://env_presets_check"
const GROUND: float = -10.0
## Metres every part keeps outside the guard beyond what the guard already allows.
const MARGIN: float = 0.8
## Where the drives are held when attachments are checked (drives.gd `force`).
const ATTACH_SAMPLES: PackedFloat32Array = [0.0, 0.25, 0.5, 0.75, 1.0]

var _root: Node3D = null
var _meshes: Dictionary = {}
## Each moving part's fixings: {node, point (in its space), in (a node), box (in that node's space)}.
var _attachments: Array[Dictionary] = []
var _errors: ErrorCounter = ErrorCounter.new()


## A script error stops only the function it happens in; counted, it fails the run.
class ErrorCounter:
	extends Logger
	var count: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			count += 1


func _initialize() -> void:
	OS.add_logger(_errors)
	var ids := PackedStringArray()
	var out := OUT
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if args[i] == "--out" and i + 1 < args.size():
			out = args[i + 1]
			i += 2
			continue
		ids.append(args[i])
		i += 1
	if ids.is_empty():
		ids = IDS
	var failed := false
	for id in ids:
		if not id in IDS:
			push_error("no preset %s" % id)
			quit(2)
			return
		var errors := _errors.count
		var made: Dictionary = call("_" + id)
		made.sidecar.attachments = _attachment_rows()
		var problems := check(id, made.root, made.sidecar)
		if _errors.count > errors:
			problems.append("%d script errors while building and checking it" % (_errors.count - errors))
		if not problems.is_empty():
			for line in problems:
				printerr("%s: %s" % [id, line])
			printerr("%s: not written, %d problems" % [id, problems.size()])
			made.root.free()
			failed = true
			continue
		var err := write(out.path_join(id), made.root, made.sidecar)
		made.root.free()
		if err != OK:
			push_error("could not write %s: %s" % [id, error_string(err)])
			failed = true
			continue
		print("wrote ", out.path_join(id))
	quit(1 if failed else 0)


## Reads `root` and `sidecar` back as the game would and lists what is wrong with them: sidecar
## warnings, parts reaching into the view down the lanes or the spaces kept clear, parts moving
## without end, and fixings that come apart. Prints the preset's cost.
static func check(id: String, root: Node3D, sidecar: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var dir := CHECK_DIR.path_join(id)
	var err := write(dir, root, sidecar)
	if err != OK:
		problems.append("could not be written to check: %s" % error_string(err))
		return problems
	var prepared := GltfPreset.prepare(dir, false, true)
	if not bool(prepared.get("ok", false)) or not prepared.has("sight"):
		problems.append(String(prepared.problem))
		return problems
	for text: String in prepared.sidecar.warnings:
		problems.append(text)
	problems.append_array(SightLine.describe(prepared.sight))
	problems.append_array(attachment_problems(prepared))
	var preset: Node3D = GltfPreset.new()
	preset.call(&"build", prepared, "kenbu/" + id)
	print("%s: %s, %d sight-line triangle tests" % [id, preset.call(&"cost"), int(prepared.sight.tests)])
	preset.free()
	return problems


## The fixings in `prepared`'s sidecar that come apart with every drive held at each of
## ATTACH_SAMPLES of its range: a point of one node that leaves its box on another.
static func attachment_problems(prepared: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var nodes: Array[Dictionary] = prepared.nodes
	var layout: Dictionary = prepared.layout
	var by_name := {}
	for n in nodes.size():
		by_name[String(nodes[n].name)] = n
	var raw: Array = prepared.sidecar.get("attachments", [])
	var drives: Drives = layout.drives
	var signals := Signals.new()
	for t in ATTACH_SAMPLES:
		drives.force(t)
		for item: Dictionary in raw:
			if not by_name.has(item.node) or not by_name.has(item.in):
				problems.append("fixing %s in %s names no node" % [item.node, item.in])
				continue
			var a := placed(by_name[item.node], nodes, layout, signals)
			var b := placed(by_name[item.in], nodes, layout, signals)
			var point := Vector3(item.point[0], item.point[1], item.point[2])
			var box := AABB(Vector3(item.box[0], item.box[1], item.box[2]), Vector3(item.box[3], item.box[4], item.box[5]))
			var local := b.affine_inverse() * (a * point)
			if not box.grow(0.02).has_point(local):
				problems.append("%s comes off %s with its drives at %.2f of their range (%s against %s)"
					% [item.node, item.in, t, local, box])
	drives.force(-1.0)
	return problems


## Node `n`'s place in the world with every drive at its forced value (drives.gd `force`).
static func placed(n: int, nodes: Array[Dictionary], layout: Dictionary, signals: Signals) -> Transform3D:
	var e: int = layout.node_element[n]
	var offset: Transform3D = layout.offsets[n]
	if e < 0:
		return offset
	var chain := PackedInt32Array()
	var at := e
	while at >= 0:
		chain.insert(0, at)
		at = layout.parent[at]
	var drives: Drives = layout.drives
	var xf: Transform3D = (layout.holder_xf as Dictionary).get(layout.holder_of[chain[0]], Transform3D.IDENTITY)
	for c in chain:
		var row: int = layout.row[c]
		var turn := Basis.IDENTITY
		var shift := Vector3.ZERO
		var size := Vector3.ONE
		for d in (layout.row_drives[row] as PackedInt32Array):
			var v := drives.value(d, layout.index[c], layout.row_count[row], layout.side[c], 0.0, layout.ring[c],
				signals, 0.0)
			match drives.channel[d]:
				Drives.Channel.ROTATE:
					turn = turn * Basis(drives.axis[d], deg_to_rad(v))
				Drives.Channel.TRANSLATE:
					shift += drives.axis[d] * v
				Drives.Channel.SCALE:
					var along := drives.axis[d]
					size *= Vector3(v, v, v) if along == Vector3.ZERO else Vector3.ONE + along * (v - 1.0)
		xf = xf * (layout.rest[c] as Transform3D) * Transform3D(turn * Basis.from_scale(size), shift)
	return xf * offset


## Writes `root` as `dir`/scene.glb (nodes drawing the same mesh share it in the file), `sidecar` as
## `dir`/preset.json and the scene's keep-import file.
static func write(dir: String, root: Node3D, sidecar: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(dir)
	var document := GLTFDocument.new()
	var state := GLTFState.new()
	var err := document.append_from_scene(root, state)
	if err != OK:
		return err
	var by_name := {}
	_names(root, by_name)
	# The exporter writes one mesh per node; point every node drawing one mesh at a single copy.
	var meshes := state.get_meshes()
	var first := {}
	var kept: Array[GLTFMesh] = []
	for node: GLTFNode in state.get_nodes():
		if node.mesh < 0:
			continue
		var source: Mesh = (by_name[node.original_name] as MeshInstance3D).mesh
		if not first.has(source):
			first[source] = kept.size()
			kept.append(meshes[node.mesh])
		node.mesh = first[source]
	state.set_meshes(kept)
	err = document.write_to_filesystem(state, dir.path_join("scene.glb"))
	if err != OK:
		return err
	var json := FileAccess.open(dir.path_join("preset.json"), FileAccess.WRITE)
	if json == null:
		return FileAccess.get_open_error()
	json.store_string(JSON.stringify(sidecar, "  ", true) + "\n")
	json.close()
	var keep := dir.path_join("scene.glb.import")
	if not FileAccess.file_exists(keep):
		var file := FileAccess.open(keep, FileAccess.WRITE)
		file.store_string("[remap]\n\nimporter=\"keep\"\n")
		file.close()
	return OK


static func _names(node: Node, out: Dictionary) -> void:
	for child in node.get_children():
		out[String(child.name)] = child
		_names(child, out)


func _begin() -> void:
	_root = Node3D.new()
	_root.name = "Root"
	_meshes.clear()
	_attachments.clear()


## A node of the scene under `parent` (the root for null), drawing `mesh` when one is given.
func _node(parent: Node3D, node_name: String, xf: Transform3D, mesh: Mesh = null) -> Node3D:
	var node: Node3D = MeshInstance3D.new() if mesh != null else Node3D.new()
	if mesh != null:
		(node as MeshInstance3D).mesh = mesh
	node.name = node_name
	node.transform = xf
	(parent if parent != null else _root).add_child(node)
	node.owner = _root
	return node


## The mesh `key` names, built by `make` (taking a Builder) the first time.
func _mesh(key: String, make: Callable) -> ArrayMesh:
	if not _meshes.has(key):
		var builder := Builder.new()
		make.call(builder)
		_meshes[key] = builder.commit(key + "Mesh")
	return _meshes[key]


## Records that `point` of node `node_name` (in its own space) stays inside `box` of node
## `in_name` (in that node's space) however the drives move them.
func _attach(node_name: String, point: Vector3, in_name: String, box: AABB) -> void:
	_attachments.append({"node": node_name, "point": point, "in": in_name, "box": box})


func _attachment_rows() -> Array:
	var rows: Array = []
	for item in _attachments:
		var p: Vector3 = item.point
		var box: AABB = item.box
		rows.append({"node": item.node, "point": [snappedf(p.x, 0.001), snappedf(p.y, 0.001), snappedf(p.z, 0.001)],
			"in": item.in, "box": [snappedf(box.position.x, 0.001), snappedf(box.position.y, 0.001),
				snappedf(box.position.z, 0.001), snappedf(box.size.x, 0.001), snappedf(box.size.y, 0.001),
				snappedf(box.size.z, 0.001)]})
	return rows


static func _at(origin: Vector3, basis: Basis = Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, origin)


## A basis whose -Z looks along `forward`.
static func _facing(forward: Vector3) -> Basis:
	return Basis.looking_at(forward.normalized(), Vector3.UP if absf(forward.normalized().y) < 0.98 else Vector3.BACK)


static func _deg(x: float, y: float, z: float) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(x), deg_to_rad(y), deg_to_rad(z)))


# --- Laying out from the guard --------------------------------------------------------------------

## The least |x| a body spanning heights `y_lo`..`y_hi` may keep out to depth `z` (its farthest
## point; world space): beside the guard with MARGIN to spare, or 0 when its heights miss the guard
## there.
static func _clear_x(z: float, y_lo: float, y_hi: float) -> float:
	if y_lo >= SightLine.top(z) + MARGIN or y_hi <= maxf(SightLine.bottom(z), GROUND) - MARGIN:
		return 0.0
	return SightLine.half_width(z) + MARGIN


## The least underside height over the lanes out to depth `z`.
static func _clear_y(z: float) -> float:
	return SightLine.top(z) + MARGIN


## A ring standing across the lanes at depth `z` frames them when its hole holds the guard's whole
## cross-section there (above the floor when `floor`): Vector2(centre height, least inner radius).
static func _frame_radius(z: float, floor: bool = true) -> Vector2:
	var low := GROUND if floor else SightLine.bottom(z)
	var high := SightLine.top(z)
	return Vector2((high + low) * 0.5, Vector2(SightLine.half_width(z), (high - low) * 0.5).length() + 2.0)


# --- Mechanisms: nothing just ends ----------------------------------------------------------------

## A hydraulic cylinder's sleeve from its mouth `a` to its cap end `b`: the barrel, a gland collar
## and flange at the mouth, a flange and a domed cap at the far end.
static func _sleeve(b: Builder, material: String, a: Vector3, c: Vector3, radius: float) -> void:
	var dir := (c - a).normalized()
	b.tube(material, a, c, radius, 14)
	b.tube(material, a - dir * 0.15, a + dir * 0.35, radius * 1.35, 14, -1.0, 1.0, 0.8)
	b.tube(material, a + dir * 0.35, a + dir * 0.6, radius * 1.15, 14)
	b.tube(material, c - dir * 0.45, c - dir * 0.15, radius * 1.3, 14, -1.0, 1.0, 0.8)
	b.tube(material, c - dir * 0.15, c + dir * 0.25, radius * 1.05, 14, radius * 0.6)


## A piston rod from `a` (the end fixed to what it drives) to `c` (inside its sleeve): the rod, a
## clevis block with its pin boss at `a`, and a piston head at `c`.
static func _rod(b: Builder, material: String, a: Vector3, c: Vector3, radius: float, pin: Vector3) -> void:
	var dir := (c - a).normalized()
	b.tube(material, a + dir * radius * 1.2, c, radius, 12)
	b.tube(material, c - dir * 0.3, c, radius * 1.6, 12)
	b.tube(material, a, a + dir * radius * 2.4, radius * 1.5, 12)
	_boss(b, material, a, pin, radius * 1.1, radius * 4.0)


## A joint boss: a short round bar `length` long through `centre` along `axis`, so a hinge reads.
static func _boss(b: Builder, material: String, centre: Vector3, axis: Vector3, radius: float, length: float) -> void:
	var half := axis.normalized() * length * 0.5
	b.tube(material, centre - half, centre + half, radius, 12, -1.0, 1.0, 0.85)


## A rail or girder from `a` to `c`, `width` square, ending in a plate or stop at each end.
static func _rail(b: Builder, material: String, a: Vector3, c: Vector3, width: float) -> void:
	var dir := (c - a).normalized()
	b.strut(material, a, c, width)
	for end: Vector3 in [a, c]:
		var out := dir * (-1.0 if end == a else 1.0)
		b.strut(material, end - out * 0.05, end + out * width * 0.6, width * 1.8, 0.8, 0.6)


# --- Foundry --------------------------------------------------------------------------------------

## A forge hall: the player stands on a gallery above its floor. Drop presses line both sides and
## slam on the beat, their flywheels turning on the map's ring events; bridge cranes run overhead on
## ring zooms, their trolleys' work lamps swinging with the lasers onto the side floor; furnace doors
## lift on the back lights; gauge columns rise with the music's bands; clerestory and roof lights
## carry the sky's colours; a steam engine's flywheel and governor turn behind. Straight ahead only
## the hall's plain far wall with a closed door stands, dark.
func _foundry() -> Dictionary:
	_begin()
	var half := 30.0
	var back := 28.0
	var far := -72.0
	var eave := 26.0
	var ridge := 33.0
	var bay := 9.0
	var bays: Array[float] = []
	for k in 12:
		bays.append(27.0 - bay * k)
	var roof_y := func(x: float) -> float:
		return eave + (ridge - eave) * (1.0 - absf(x) / half)
	# The hall itself, still and dark.
	_node(null, "Hall", Transform3D.IDENTITY, _mesh("Hall", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			b.box("Brick", _at(Vector3((half + 0.6) * side, (GROUND + eave + 0.6) * 0.5, (back + far) * 0.5)),
				Vector3(1.2, eave + 0.6 - GROUND, back - far + 2.0), 0.85, 0.5)
			# Courses of the brickwork in the side walls, every 4 m.
			for y in range(-6, 26, 4):
				b.box("Wall", _at(Vector3((half - 0.02) * side, float(y), (back + far) * 0.5)), Vector3(0.1, 0.12, back - far), 0.7, 0.7)
			b.box("Wall", _at(Vector3((half - 0.15) * side, GROUND + 0.75, (back + far) * 0.5)),
				Vector3(0.5, 1.5, back - far), 0.6, 0.45)
			for z in bays:
				b.box("Iron", _at(Vector3((half - 0.5) * side, (GROUND + eave) * 0.5, z)), Vector3(1.2, eave - GROUND, 1.4), 0.9, 0.45)
				# Knee braces from the column to the truss.
				b.strut("Iron", Vector3((half - 0.9) * side, eave - 5.0, z), Vector3((half - 5.0) * side, eave - 0.3, z), 0.45)
			for k in bays.size() - 1:
				var mid := (bays[k] + bays[k + 1]) * 0.5
				b.box("Iron", _at(Vector3((half - 0.25) * side, 14.6, mid)), Vector3(0.8, 0.5, bay - 1.4), 0.9, 0.6)
				b.box("Iron", _at(Vector3((half - 0.25) * side, 24.4, mid)), Vector3(0.8, 0.5, bay - 1.4), 0.9, 0.6)
			# The cranes' runway: girders on corbels, a rail on top and a buffer stop at each end.
			var rx := (half - 1.6) * side
			_rail(b, "Iron", Vector3(rx, 19.2, 24.0), Vector3(rx, 19.2, -46.0), 1.2)
			b.box("Iron", _at(Vector3(rx, 20.0, -11.0)), Vector3(0.3, 0.4, 70.0), 1.0, 0.8)
			for z in bays:
				if z <= 24.0 and z >= -46.0:
					b.box("Iron", _at(Vector3((half - 1.1) * side, 18.2, z)), Vector3(2.2, 1.0, 1.2), 0.8, 0.5)
			for z: float in [23.2, -45.2]:
				b.box("Iron", _at(Vector3(rx, 20.6, z)), Vector3(1.2, 1.0, 0.8), 1.0, 0.7)
		b.box("Wall", _at(Vector3(0.0, (GROUND + eave + 0.6) * 0.5, back + 0.6)), Vector3(half * 2.0 + 2.4, eave + 0.6 - GROUND, 1.2), 0.8, 0.5)
		b.extrude("Wall", Transform3D(Basis.IDENTITY, Vector3(0, 0, back)), PackedVector2Array([
			Vector2(-half - 1.2, eave + 0.6), Vector2(half + 1.2, eave + 0.6), Vector2(0, ridge + 1.2)]), 1.2, 0.8, 0.6)
		# Roof trusses on every column line but the far wall's, purlins and the roof over them.
		for z in bays:
			if z <= far + 1.0:
				continue
			b.box("Iron", _at(Vector3(0, eave, z)), Vector3(half * 2.0, 0.7, 0.5), 1.0, 0.7)
			for side: float in [-1.0, 1.0]:
				b.strut("Iron", Vector3(half * side, eave, z), Vector3(0, ridge, z), 0.6)
				var xs := [6.0, 12.0, 18.0, 24.0]
				for k in xs.size():
					var x: float = xs[k] * side
					b.strut("Iron", Vector3(x, eave, z), Vector3(x, roof_y.call(x), z), 0.3)
					var inner: float = (xs[k] - 6.0) * side
					b.strut("Iron", Vector3(x, eave, z), Vector3(inner, roof_y.call(inner), z), 0.25)
			b.strut("Iron", Vector3(0, eave, z), Vector3(0, ridge, z), 0.35)
		for x: float in [-24.0, -16.0, -8.0, 8.0, 16.0, 24.0]:
			b.strut("Iron", Vector3(x, roof_y.call(x) + 0.5, back), Vector3(x, roof_y.call(x) + 0.5, far), 0.4)
		for side: float in [-1.0, 1.0]:
			var lo := Vector3((half + 1.2) * side, eave + 0.9, 0)
			var hi := Vector3(0, ridge + 0.9, 0)
			b.quad("Wall", lo + Vector3(0, 0, back + 1.2), hi + Vector3(0, 0, back + 1.2), hi + Vector3(0, 0, far - 1.2),
				lo + Vector3(0, 0, far - 1.2), Vector3(0, -1, 0), PackedColorArray([Color(0.6, 0.6, 0.6)]))))
	# The far wall stands alone so a video screen past it can take it away: plain and dark, with a
	# tall rolling door closed in its middle.
	_node(null, "FarWall", Transform3D.IDENTITY, _mesh("FarWall", func(b: Builder) -> void:
		var z := far - 0.6
		var door := 7.5
		var door_top := 6.0
		b.box("Wall", _at(Vector3(-(half + door) * 0.5 - 0.6, (GROUND + eave + 0.6) * 0.5, z)),
			Vector3(half - door + 1.2, eave + 0.6 - GROUND, 1.2), 0.7, 0.45)
		b.box("Wall", _at(Vector3((half + door) * 0.5 + 0.6, (GROUND + eave + 0.6) * 0.5, z)),
			Vector3(half - door + 1.2, eave + 0.6 - GROUND, 1.2), 0.7, 0.45)
		b.box("Wall", _at(Vector3(0, (door_top + eave + 0.6) * 0.5, z)), Vector3(door * 2.0, eave + 0.6 - door_top, 1.2), 0.7, 0.55)
		b.extrude("Wall", Transform3D(Basis.IDENTITY, Vector3(0, 0, far - 1.2)), PackedVector2Array([
			Vector2(-half - 1.2, eave + 0.6), Vector2(half + 1.2, eave + 0.6), Vector2(0, ridge + 1.2)]), 1.2, 0.65, 0.5)
		for x: float in [-door - 0.5, door + 0.5]:
			b.box("Wall", _at(Vector3(x, (GROUND + door_top) * 0.5, far + 0.1)), Vector3(1.0, door_top - GROUND, 0.6), 0.75, 0.5)
		b.box("Wall", _at(Vector3(0, door_top + 0.6, far + 0.1)), Vector3(door * 2.0 + 2.0, 1.2, 0.6), 0.75, 0.55)
		b.box("Wall", _at(Vector3(0, (GROUND + door_top) * 0.5, far - 0.5)), Vector3(door * 2.0, door_top - GROUND, 0.3), 0.45, 0.3)
		for k in 8:
			b.box("Wall", _at(Vector3(0, GROUND + 1.0 + 2.0 * k, far - 0.3)), Vector3(door * 2.0 - 0.4, 0.15, 0.15), 0.55, 0.5)))
	# Clerestory windows and the roof's lights, lit by the sky's colours.
	var window := _mesh("Window", func(b: Builder) -> void:
		b.quad("Glass", Vector3(0, 15.0, -3.6), Vector3(0, 15.0, 3.6), Vector3(0, 24.0, 3.6), Vector3(0, 24.0, -3.6),
			Vector3(-1, 0, 0), PackedColorArray([Color(0.55, 0.55, 0.55), Color(0.55, 0.55, 0.55), Color(1, 1, 1), Color(1, 1, 1)]))
		for k in 5:
			b.box("Iron", _at(Vector3(-0.1, 19.5, -3.6 + 1.8 * k)), Vector3(0.2, 9.0, 0.18), 0.9, 0.7)
		for y: float in [17.25, 19.5, 21.75]:
			b.box("Iron", _at(Vector3(-0.1, y, 0)), Vector3(0.2, 0.15, 7.2), 0.9, 0.7))
	var skylight := _mesh("Skylight", func(b: Builder) -> void:
		b.quad("Glass", Vector3(1.2, 0, -3.5), Vector3(1.2, 0, 3.5), Vector3(4.8, 0, 3.5), Vector3(4.8, 0, -3.5),
			Vector3(0, -1, 0)))
	var slope := atan2(ridge - eave, half)
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in bays.size() - 1:
			var mid := (bays[k] + bays[k + 1]) * 0.5
			var basis := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
			_node(null, "Window_%s%02d" % [letter, k], _at(Vector3((half - 0.05) * side, 0, mid), basis), window)
			var tilt := Basis(Vector3.BACK, -slope * side) if side > 0.0 else Basis(Vector3.UP, PI) * Basis(Vector3.BACK, -slope)
			_node(null, "Skylight_%s%02d" % [letter, k], _at(Vector3(0, ridge + 0.75, mid), tilt), skylight)
	# Light bars under each truss's bottom chord.
	var bar := _mesh("TrussLamp", func(b: Builder) -> void:
		b.box("Lamp", _at(Vector3(0, -0.55, 0)), Vector3(44.0, 0.22, 0.3), 1.0, 1.0)
		for x: float in [-20.0, -10.0, 0.0, 10.0, 20.0]:
			b.box("Iron", _at(Vector3(x, -0.4, 0)), Vector3(0.3, 0.3, 0.5), 0.9, 0.7))
	for k in bays.size() - 1:
		_node(null, "TrussLamp_%02d" % k, _at(Vector3(0, eave, bays[k])), bar)
	# A lamp on every column, its glow on the wall around it.
	var lamp := _mesh("WallLamp", func(b: Builder) -> void:
		b.box("Iron", _at(Vector3(-0.5, 0.6, 0)), Vector3(1.0, 0.25, 0.25), 1.0, 0.7)
		b.box("Iron", _at(Vector3(-1.0, 0.25, 0)), Vector3(0.9, 0.5, 0.9), 1.0, 0.6)
		b.box("Lamp", _at(Vector3(-1.0, -0.04, 0)), Vector3(0.7, 0.08, 0.7), 1.0, 1.0)
		b.glow("Bloom", Transform3D(Basis.IDENTITY, Vector3(-1.0, -0.3, 0)), 7.0))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		var basis := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
		for k in bays.size() - 1:
			_node(null, "WallLamp_%s%02d" % [letter, k], _at(Vector3((half - 1.1) * side, 8.0, bays[k]), basis), lamp)
	_foundry_presses(half)
	_foundry_furnaces(half)
	_foundry_cranes(half)
	_foundry_gauges(half)
	_foundry_engine(back)
	# Molten channels along the side aisles, each ending in a pour basin.
	var channel := _mesh("Channel", func(b: Builder) -> void:
		b.box("Hot", _at(Vector3(0, 0.1, -28.0)), Vector3(0.9, 0.2, 56.0), 1.0, 1.0)
		b.box("Hot", _at(Vector3(0, 0.92, -57.2)), Vector3(2.6, 0.05, 1.4), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		_node(null, "Channel_%s" % ("L" if side < 0.0 else "R"), _at(Vector3(15.5 * side, GROUND, 18.0)), channel)
	var sidecar := {
		"format": 1, "name": "Foundry", "author": "Kenbu",
		"about": "A forge hall: presses slam on the beat, cranes ride the ring zooms, furnaces open on the back lights.",
		"scene": "scene.glb", "preview": "preview.png", "keep": [], "focal_size": 20.0, "far_wall": -far,
		"atmosphere": {"background": "#090605", "zenith": "#050302", "haze": "#1d130d", "fog": [60.0, 260.0],
			"floor_line": "#2a1a10", "floor_base": "#0b0706", "floor_react": 0.0, "clear_cone": true},
		"materials": {
			"Wall": {"kind": "body", "tone": "#17120f", "rim_color": "#2e1d12", "rim": 0.18, "spill": 0.0},
			"Brick": {"kind": "body", "tone": "#2c1f18", "rim_color": "#4a2a18", "rim": 0.25, "spill": 0.0},
			"Iron": {"kind": "body", "tone": "#2f2822", "rim_color": "#8a4a22", "rim": 0.45, "spill": 0.025},
			"Bloom": {"kind": "glow", "gain": 0.35},
			"Lamp": {"kind": "light", "gain": 1.6, "rest": "#120c08"},
			"Hot": {"kind": "light", "gain": 1.9, "rest": "#1a0904"},
			"Fire": {"kind": "light", "gain": 2.2, "rest": "#1c0703"},
			"Glass": {"kind": "light", "gain": 0.75, "rest": "#0b0c11"},
			"Ray": {"kind": "beam", "gain": 0.32, "taper": 1.3},
		},
		"parts": [
			{"nodes": "Hall", "part": "Shell"},
			{"nodes": "FarWall", "part": "Shell"},
			{"nodes": "Window_*", "part": "Aurora", "light": {"type": [10, 11], "order": "near"}},
			{"nodes": "Skylight_*", "part": "Aurora", "light": {"type": [10, 11], "order": "near"}},
			{"nodes": "TrussLamp_*", "part": "Strips", "light": {"type": 4, "order": "near"},
				"drives": [{"channel": "light", "source": "bar_phase", "spread": 0.09, "shape": "sin", "range": [0.55, 1.15]}]},
			{"nodes": "WallLamp_*", "part": "Strips", "light": {"type": 4, "order": "near"}},
			{"nodes": "Channel_*", "part": "Strips", "light": {"type": 4, "ids": "group"},
				"drives": [{"channel": "light", "source": "bass", "range": [0.35, 1.0], "spring": 0.1}]},
			{"nodes": "Press_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7], "order": "near"},
				"drives": [{"channel": "light", "source": "beat_slam", "range": [1.6, 0.55], "flash": true}]},
			{"nodes": "Ram_*", "part": "ShardsLeft|ShardsRight",
				"drives": [{"channel": "translate", "axis": [0, 1, 0], "source": "beat_slam", "shape": "abs",
					"range": [-7.1, 0.0], "idle": {"source": "clock", "gain": 0.25, "spread": 0.13, "shape": "sin",
						"range": [-0.6, 0.0]}}]},
			{"nodes": "Wheel_*", "part": "Halo", "rings": true, "light": {"type": 1, "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "ring:spin", "ratio": "alternate",
					"max_rate": 60.0, "spring": 0.25, "idle": {"source": "clock", "gain": 5.0, "ratio": "alternate"}}]},
			{"nodes": "Bridge_*", "part": "Halo",
				"drives": [{"channel": "translate", "axis": [0, 0, 1], "source": "ring:zoom", "gain": 2.0, "clamp": true,
					"range": [0.0, -14.0], "spring": 0.6,
					"idle": {"source": "clock", "gain": 0.02, "spread": 0.5, "shape": "sin", "range": [0.0, -4.0]}}]},
			_trolleys("Trolley_L*", "BladesLeft", 2, -1.0),
			_trolleys("Trolley_R*", "BladesRight", 3, 1.0),
			{"nodes": "Furnace_*", "part": "Fans", "light": {"type": 0, "order": "near"}},
			{"nodes": "Door_*", "part": "Fans", "light": {"type": 0, "order": "near"},
				"drives": [{"channel": "translate", "axis": [0, 1, 0], "source": "light", "clamp": true,
					"range": [0.0, 4.4], "spring": 0.14,
					"idle": {"source": "clock", "gain": 0.06, "spread": 0.27, "shape": "sin", "range": [0.0, 1.2]}}]},
			{"nodes": "Gauge_*", "part": "Spectrum", "light": {"type": [6, 7], "ids": "group"},
				"drives": [{"channel": "scale", "axis": [0, 1, 0], "source": "band:spread", "range": [0.08, 1.0],
					"spring": 0.06, "idle": {"source": "clock", "gain": 0.1, "spread": 0.04, "shape": "sin",
						"range": [0.1, 0.35]}}]},
			{"nodes": "Engine", "part": "Moon", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "clock", "gain": -14.0,
					"idle": {"source": "clock", "gain": -5.0}}]},
			{"nodes": "Governor", "part": "SmallRings", "light": {"type": 4, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 70.0,
					"idle": {"source": "clock", "gain": 30.0}}]},
			{"nodes": "Flyball_*", "part": "SmallRings",
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "mids", "range": [8.0, 38.0],
					"spring": 0.25, "idle": {"source": "const", "range": [12.0, 12.0]}}]},
			{"nodes": "Fixtures", "part": "Decor"},
		],
	}
	return {"root": _root, "sidecar": sidecar}


## The crane trolleys of one side: they ride their bridge on ring zooms (the bridge's own drive) and
## run out and in with that side's lasers. A side's trolleys are turned to face out, so the zoom's
## axis is turned with them.
static func _trolleys(pattern: String, holder: String, type: int, side: float) -> Dictionary:
	return {"nodes": pattern, "part": holder, "light": {"type": type, "order": "near"},
		"drives": [
			{"channel": "translate", "axis": [0, 0, side], "source": "ring:zoom", "gain": 2.0, "clamp": true,
				"range": [0.0, -14.0], "spring": 0.6,
				"idle": {"source": "clock", "gain": 0.02, "spread": 0.5, "shape": "sin", "range": [0.0, -4.0]}},
			{"channel": "translate", "axis": [1, 0, 0], "source": "laser", "gain": 0.0028, "shape": "sin",
				"range": [-5.5, 5.0], "spring": 0.2,
				"idle": {"source": "clock", "gain": 0.03, "spread": 0.3, "shape": "sin", "range": [-2.0, 2.0]}},
		]}


## Three drop presses a side, standing on the hall floor beside the lanes. Each: a bed with an
## anvil and its glowing billet, two box columns, a crown carrying a hydraulic cylinder whose rod
## drives a crosshead down guide rails fixed to the columns, the die under the crosshead; a flywheel
## on the crown's inner face, belted to its motor.
func _foundry_presses(_half: float) -> void:
	var stroke := 7.1
	var frame := _mesh("Press", func(b: Builder) -> void:
		b.box("Iron", _at(Vector3(0, 0.75, 0)), Vector3(6.0, 1.5, 10.0), 0.8, 0.45)
		for z: float in [-4.2, 4.2]:
			b.box("Iron", _at(Vector3(0, 13.5, z)), Vector3(2.2, 24.0, 1.8), 0.95, 0.5)
			b.box("Iron", _at(Vector3(0, 2.3, z)), Vector3(3.2, 1.6, 2.6), 0.75, 0.5)
			# Guide rails fixed to the columns' inner faces, bracketed at both ends.
			var gz := z - signf(z) * 1.05
			b.box("Iron", _at(Vector3(0, 14.0, gz)), Vector3(0.7, 21.0, 0.3), 1.0, 0.7)
			for y: float in [3.6, 24.4]:
				b.box("Iron", _at(Vector3(0, y, gz - signf(z) * 0.0)), Vector3(1.4, 0.6, 0.5), 0.9, 0.7)
		b.box("Iron", _at(Vector3(0, 27.25, 0)), Vector3(6.0, 3.5, 11.4), 1.0, 0.6)
		b.box("Iron", _at(Vector3(0, 2.5, 0)), Vector3(3.4, 2.0, 4.0), 0.8, 0.5)
		b.box("Hot", _at(Vector3(0, 3.75, 0)), Vector3(1.6, 0.5, 2.4), 1.0, 0.8)
		_sleeve(b, "Iron", Vector3(0, 17.0, 0), Vector3(0, 31.6, 0), 1.1)
		# The pressure line from the cylinder's cap down the outer column to the pump at its foot.
		b.tube("Iron", Vector3(0, 31.2, 0), Vector3(2.4, 31.2, 0), 0.22, 8)
		b.tube("Iron", Vector3(2.4, 31.4, 0), Vector3(2.4, 1.5, 0), 0.22, 8)
		b.box("Iron", _at(Vector3(2.6, 2.2, 0)), Vector3(1.6, 1.4, 2.0), 0.8, 0.5)
		# The flywheel's motor on its bracket and the shaft bearing on the crown.
		b.box("Iron", _at(Vector3(-3.4, 19.0, 0)), Vector3(1.0, 0.5, 2.4), 0.8, 0.6)
		b.tube("Iron", Vector3(-3.0, 20.0, 0), Vector3(-3.8, 20.0, 0), 0.7, 12)
		b.tube("Iron", Vector3(-3.8, 20.0, 0), Vector3(-4.8, 20.0, 0), 0.9, 12)
		b.tube("Iron", Vector3(-3.0, 27.25, 0), Vector3(-4.4, 27.25, 0), 0.7, 12)
		b.box("Hot", _at(Vector3(-3.05, 23.0, 0)), Vector3(0.1, 0.25, 5.0), 1.0, 1.0)
		# The belt from the motor's pulley up to the flywheel, both runs.
		for zz: float in [-1.0, 1.0]:
			b.quad("Iron", Vector3(-4.0, 20.0, 0.92 * zz), Vector3(-4.6, 20.0, 0.92 * zz),
				Vector3(-4.6, 27.25, 3.0 * zz), Vector3(-4.0, 27.25, 3.0 * zz), Vector3(0, 0, zz)))
	var ram := _mesh("Ram", func(b: Builder) -> void:
		b.box("Iron", _at(Vector3(0, 14.6, 0)), Vector3(4.2, 2.2, 6.0), 1.0, 0.6)
		for z: float in [-3.0, 3.0]:
			b.box("Iron", _at(Vector3(0, 14.6, z * 0.98)), Vector3(1.0, 1.8, 0.2), 0.9, 0.7)
		b.box("Iron", _at(Vector3(0, 12.3, 0)), Vector3(3.2, 2.4, 3.6), 0.9, 0.5)
		_rod(b, "Iron", Vector3(0, 16.2, 0), Vector3(0, 30.8, 0), 0.55, Vector3(0, 0, 1)))
	var wheel := _mesh("Wheel", func(b: Builder) -> void:
		var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		b.torus("Iron", xf, 3.0, 0.32, 40, 6)
		for k in 6:
			var a := TAU * float(k) / 6.0
			b.strut("Iron", Vector3(0, cos(a), sin(a)) * 0.6, Vector3(0, cos(a), sin(a)) * 2.8, 0.25)
		b.tube("Iron", Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), 0.6, 12)
		for q in 4:
			var mid := PI * 0.25 + PI * 0.5 * float(q)
			b.torus("Lamp", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.35, 0, 0)), 3.0, 0.12, 8, 4, mid - 0.4, mid + 0.4))
	var zs := [-10.0, -27.0, -44.0]
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		var basis := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
		for k in zs.size():
			var x := 24.0 * side
			var press := _node(null, "Press_%s%d" % [letter, k + 1], _at(Vector3(x, GROUND, zs[k]), basis), frame)
			_node(press, "Ram_%s%d" % [letter, k + 1], Transform3D.IDENTITY, ram)
			_node(press, "Wheel_%s%d" % [letter, k + 1], _at(Vector3(-4.6, 27.25, 0)), wheel)
			# The rod's piston stays in the cylinder, and the crosshead's shoes on their rails.
			_attach("Ram_%s%d" % [letter, k + 1], Vector3(0, 30.8, 0), "Press_%s%d" % [letter, k + 1],
				AABB(Vector3(-1.1, 17.0, -1.1), Vector3(2.2, 14.6, 2.2)))
			for z: float in [-2.94, 2.94]:
				_attach("Ram_%s%d" % [letter, k + 1], Vector3(0, 14.6, z), "Press_%s%d" % [letter, k + 1],
					AABB(Vector3(-0.4, 3.5, z - 0.3), Vector3(0.8, 21.0, 0.6)))


## Two furnaces a side, set into the side walls far along the hall: each a brick housing with its
## fire behind a door that a wall-mounted cylinder lifts through a yoke on the back lights.
func _foundry_furnaces(half: float) -> void:
	var housing := _mesh("Furnace", func(b: Builder) -> void:
		b.box("Wall", _at(Vector3(1.5, 4.0, 0)), Vector3(3.0, 20.0, 8.0), 0.8, 0.45)
		b.box("Fire", _at(Vector3(-0.02, -3.0, 0)), Vector3(0.1, 5.0, 4.4), 1.0, 0.55)
		b.box("Iron", _at(Vector3(-0.3, 0.2, 0)), Vector3(0.6, 0.6, 6.0), 0.9, 0.6)
		_sleeve(b, "Iron", Vector3(-0.9, 1.7, 0), Vector3(-0.9, 10.0, 0), 0.45)
		for y: float in [3.0, 8.5]:
			b.box("Iron", _at(Vector3(-0.55, y, 0)), Vector3(0.8, 0.4, 1.2), 0.9, 0.6)
		b.extrude("Wall", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(-0.2, 14.0, 0)), PackedVector2Array([
			Vector2(-4.0, 0), Vector2(4.0, 0), Vector2(1.5, 4.0), Vector2(-1.5, 4.0)]), 1.4, 0.7, 0.5))
	var door := _mesh("Door", func(b: Builder) -> void:
		b.box("Iron", _at(Vector3(-0.5, -3.0, 0)), Vector3(0.4, 5.6, 5.0), 0.9, 0.5)
		for k in 3:
			b.box("Iron", _at(Vector3(-0.75, -5.2 + 2.0 * k, 0)), Vector3(0.15, 0.3, 5.2), 1.0, 0.7)
		b.box("Iron", _at(Vector3(-0.8, 0.0, 0)), Vector3(0.9, 0.5, 1.6), 1.0, 0.7)
		_rod(b, "Iron", Vector3(-0.9, 0.3, 0), Vector3(-0.9, 5.0, 0), 0.2, Vector3(0, 0, 1)))
	var zs := [-56.5, -65.0]
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		var basis := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
		for k in zs.size():
			var name := "%s%d" % [letter, k + 1]
			var furnace := _node(null, "Furnace_" + name, _at(Vector3((half - 3.0) * side, GROUND + 6.0, zs[k]), basis), housing)
			_node(furnace, "Door_" + name, Transform3D.IDENTITY, door)
			_attach("Door_" + name, Vector3(-0.9, 5.0, 0), "Furnace_" + name, AABB(Vector3(-1.4, 1.7, -0.5), Vector3(1.0, 8.3, 1.0)))


## Two bridge cranes on the runway girders: each bridge's end trucks ride the rails and travel the
## hall on ring zooms; on each a trolley a side runs out with the lasers, its hoist drum's ropes
## hanging a hook block, and a work lamp under it throws its light down onto the side floor.
func _foundry_cranes(half: float) -> void:
	var span := (half - 1.6) * 2.0
	var bridge := _mesh("Bridge", func(b: Builder) -> void:
		for z: float in [-1.4, 1.4]:
			b.box("Iron", _at(Vector3(0, 21.9, z)), Vector3(span - 0.6, 2.4, 0.8), 1.0, 0.6)
			b.box("Iron", _at(Vector3(0, 23.2, z)), Vector3(span - 2.0, 0.2, 0.3), 1.0, 0.8)
		for side: float in [-1.0, 1.0]:
			b.box("Iron", _at(Vector3((span * 0.5 - 0.3) * side, 21.4, 0)), Vector3(1.6, 1.8, 6.0), 0.9, 0.55)
			for z: float in [-2.2, 2.2]:
				b.tube("Iron", Vector3(span * 0.5 * side - 0.5, 20.6, z), Vector3(span * 0.5 * side + 0.5, 20.6, z), 0.4, 10)
		pass)
	var trolley := _mesh("Trolley", func(b: Builder) -> void:
		b.box("Iron", _at(Vector3(0, 24.4, 0)), Vector3(4.0, 2.0, 4.4), 1.0, 0.6)
		for x: float in [-1.5, 1.5]:
			for z: float in [-1.4, 1.4]:
				b.tube("Iron", Vector3(x, 23.5, z - 0.25), Vector3(x, 23.5, z + 0.25), 0.3, 8)
		b.tube("Iron", Vector3(-1.4, 24.6, 0), Vector3(1.4, 24.6, 0), 0.8, 12)
		for x: float in [-0.5, 0.5]:
			b.tube("Iron", Vector3(x, 23.8, 0), Vector3(x, 17.6, 0), 0.05, 4)
		b.box("Iron", _at(Vector3(0, 17.2, 0)), Vector3(1.4, 1.0, 0.7), 1.0, 0.6)
		b.tube("Iron", Vector3(0, 16.7, 0), Vector3(0, 16.2, 0), 0.2, 8)
		# The work lamp hangs from the trolley's frame on the outer side.
		b.box("Iron", _at(Vector3(1.6, 22.8, 0)), Vector3(0.3, 1.6, 0.3), 1.0, 0.7)
		b.box("Iron", _at(Vector3(1.9, 21.9, 0)), Vector3(1.1, 0.5, 1.1), 1.0, 0.6)
		b.box("Lamp", _at(Vector3(2.0, 21.6, 0)), Vector3(0.8, 0.1, 0.8), 1.0, 1.0)
		var aim := _facing(Vector3(0.2, -1.0, 0.0))
		b.beam("Ray", Transform3D(aim, Vector3(2.0, 21.5, 0)), 33.0, 2.6))
	for k in 2:
		var z := -6.0 - 20.0 * k
		_node(null, "Bridge_%d" % (k + 1), _at(Vector3(0, 0, z)), bridge)
		for side: float in [-1.0, 1.0]:
			var letter := "L" if side < 0.0 else "R"
			var basis := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
			var name := "Trolley_%s%d" % [letter, k + 1]
			_node(null, name, _at(Vector3(20.5 * side, 0, z), basis), trolley)
			# Its wheels stay on the bridge's rails, and the bridge's trucks on the runway.
			for x: float in [-1.5, 1.5]:
				_attach(name, Vector3(x, 23.2, 1.4), "Bridge_%d" % (k + 1),
					AABB(Vector3(-span * 0.5 + 1.0, 22.9, -1.8), Vector3(span - 2.0, 0.6, 3.6)))
		for truck: float in [-2.2, 2.2]:
			_attach("Bridge_%d" % (k + 1), Vector3(span * 0.5, 20.2, truck), "Hall",
				AABB(Vector3(half - 1.8, 19.9, -46.0), Vector3(0.4, 0.5, 70.0)))


## Gauge boards on the side walls by the gallery: glass tubes in brass caps whose columns rise with
## the music's bands.
func _foundry_gauges(half: float) -> void:
	var column := _mesh("Gauge", func(b: Builder) -> void:
		b.box("Lamp", _at(Vector3(0, 3.5, 0)), Vector3(0.28, 7.0, 0.28), 1.0, 0.5))
	var count := 24
	var parent := _node(null, "Fixtures", Transform3D.IDENTITY, _mesh("Fixtures", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			var x := (half - 0.9) * side
			b.box("Iron", _at(Vector3(x + 0.3 * side, -0.5, 4.0)), Vector3(0.5, 11.0, 19.0), 0.6, 0.4)
			for k in count:
				var z := 12.6 - 0.75 * k
				b.tube("Iron", Vector3(x, -4.6, z), Vector3(x, -3.9, z), 0.3, 8)
				b.tube("Iron", Vector3(x, 3.9, z), Vector3(x, 4.6, z), 0.3, 8)
				b.tube("Iron", Vector3(x - 0.24 * side, -3.9, z), Vector3(x - 0.24 * side, 3.9, z), 0.04, 4)
			b.box("Iron", _at(Vector3(x, 4.9, 4.0)), Vector3(0.9, 0.5, 19.0), 0.9, 0.6)
			b.box("Iron", _at(Vector3(x, -4.9, 4.0)), Vector3(0.9, 0.5, 19.0), 0.9, 0.6)
			# The molten channel's stone lips and its pour basin.
			var cx := 15.5 * side
			for lip: float in [-0.75, 0.75]:
				b.box("Iron", _at(Vector3(cx + lip, GROUND + 0.25, -10.0)), Vector3(0.6, 0.5, 56.4), 0.8, 0.5)
			b.box("Iron", _at(Vector3(cx, GROUND + 0.45, -39.2)), Vector3(3.6, 0.9, 2.4), 0.8, 0.5)))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in count:
			_node(parent, "Gauge_%s%02d" % [letter, k], _at(Vector3((half - 0.9) * side, -3.9, 12.6 - 0.75 * k)), column)


## The hall's engine against the back wall: a great flywheel on its bearings and a centrifugal
## governor whose balls fly out with the music.
func _foundry_engine(back: float) -> void:
	var z := back - 6.0
	_node(null, "Engine", _at(Vector3(0, -0.4, z)), _mesh("Engine", func(b: Builder) -> void:
		var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		b.torus("Iron", xf, 8.8, 0.8, 64, 8)
		for k in 8:
			var a := TAU * float(k) / 8.0 + 0.2
			b.strut("Iron", Vector3(0, cos(a), sin(a)) * 1.6, Vector3(0, cos(a), sin(a)) * 8.2, 0.55, 0.9, 0.7)
		b.tube("Iron", Vector3(1.2, 0, 0), Vector3(-1.2, 0, 0), 1.6, 16)
		for q in 8:
			var mid := TAU * float(q) / 8.0
			b.torus("Lamp", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-0.85, 0, 0)), 8.8, 0.22, 6, 4, mid - 0.18, mid + 0.18)))
	_node(null, "EngineBed", Transform3D.IDENTITY, _mesh("EngineBed", func(b: Builder) -> void:
		for x: float in [-2.4, 2.4]:
			b.box("Iron", _at(Vector3(x, GROUND + 4.5, z)), Vector3(1.6, 9.0, 3.0), 0.9, 0.45)
			b.tube("Iron", Vector3(x * 0.6, -0.4, z), Vector3(x * 1.2, -0.4, z), 1.1, 14)
		b.box("Iron", _at(Vector3(0, GROUND + 0.6, z)), Vector3(9.0, 1.2, 8.0), 0.7, 0.45)
		b.box("Iron", _at(Vector3(9.0, GROUND + 3.0, z)), Vector3(3.0, 6.0, 3.0), 0.8, 0.45)
		b.tube("Iron", Vector3(9.0, GROUND + 6.0, z), Vector3(9.0, GROUND + 7.4, z), 0.5, 10)
		b.tube("Iron", Vector3(9.0, GROUND + 13.0, z), Vector3(9.0, GROUND + 13.6, z), 0.45, 10)))
	var governor := _node(null, "Governor", _at(Vector3(9.0, GROUND + 7.4, z)), _mesh("Governor", func(b: Builder) -> void:
		b.tube("Iron", Vector3(0, 0, 0), Vector3(0, 5.8, 0), 0.18, 8)
		b.tube("Iron", Vector3(0, 5.2, 0), Vector3(0, 5.6, 0), 0.4, 10)
		_boss(b, "Iron", Vector3(0, 5.2, 0), Vector3(0, 0, 1), 0.25, 0.9)))
	var arm := _mesh("Flyball", func(b: Builder) -> void:
		_boss(b, "Iron", Vector3.ZERO, Vector3(0, 0, 1), 0.2, 0.6)
		b.tube("Iron", Vector3.ZERO, Vector3(0, -3.0, 0), 0.08, 6)
		b.ball("Iron", Transform3D(Basis.IDENTITY, Vector3(0, -3.4, 0)), 0.55, 1.0))
	for k in 2:
		_node(governor, "Flyball_%d" % (k + 1), _at(Vector3(0, 5.2, 0), Basis(Vector3.UP, PI * k)), arm)
		_attach("Flyball_%d" % (k + 1), Vector3.ZERO, "Governor", AABB(Vector3(-0.3, 4.9, -0.45), Vector3(0.6, 0.6, 0.9)))


# --- Orrery ---------------------------------------------------------------------------------------

## An observatory terrace under the open night: a great orrery turns overhead from a column behind
## the player, its planets on telescoping arms circling on the map's ring events; telescopes on
## piers either side slew with the lasers and throw their beams up into the sky; a dial of bronze
## rods round the terrace rises with the music's bands; lanterns glow at its corners. Far beyond
## the notes' spawn a graduated meridian circle stands half sunk below the horizon, its hole framing
## the whole view down the lanes.
func _orrery() -> Dictionary:
	_begin()
	var column := Vector3(0.0, GROUND, 28.0)
	var terrace := 44.0
	_node(null, "Terrace", Transform3D.IDENTITY, _mesh("Terrace", func(b: Builder) -> void:
		var flat := Basis(Vector3.RIGHT, -PI * 0.5)
		b.annulus("Stone", Transform3D(flat, Vector3(0, GROUND + 0.08, 0)), 7.0, terrace, 96, 0.0, TAU, false)
		b.thick_ring("Stone", Transform3D(flat, Vector3(0, GROUND + 0.2, 0)), terrace, terrace + 1.6, 0.5, 96)
		for r: float in [14.0, 30.0]:
			b.thick_ring("Stone", Transform3D(flat, Vector3(0, GROUND + 0.12, 0)), r, r + 0.5, 0.12, 96)
		for k in 16:
			var a := TAU * float(k) / 16.0
			b.strut("Stone", Vector3(sin(a), 0, -cos(a)) * 14.5 + Vector3(0, GROUND + 0.12, 0),
				Vector3(sin(a), 0, -cos(a)) * (terrace - 0.2) + Vector3(0, GROUND + 0.12, 0), 0.25, 0.6, 0.6)
		# The column's plinth and steps, the column and the capital its hub stands on.
		b.box("Stone", _at(column + Vector3(0, 1.0, 0)), Vector3(16.0, 2.0, 16.0), 0.75, 0.5)
		b.box("Stone", _at(column + Vector3(0, 2.6, 0)), Vector3(11.0, 1.2, 11.0), 0.85, 0.6)
		b.cylinder("Stone", Transform3D(Basis.IDENTITY, column + Vector3(0, 3.2, 0)), 2.6, 44.0, 18, 1.0, 0.55, 2.2)
		for y: float in [4.0, 47.0]:
			b.cylinder("Brass", Transform3D(Basis.IDENTITY, column + Vector3(0, y - 0.6, 0)), 3.2, 1.2, 18, 1.0, 0.7)))
	# The hub's gear housing and the sun on it.
	var hub := column + Vector3(0, 49.0, 0)
	_node(null, "Hub", _at(hub), _mesh("Hub", func(b: Builder) -> void:
		b.cylinder("Brass", Transform3D(Basis.IDENTITY, Vector3(0, -1.6, 0)), 6.0, 3.2, 24, 1.0, 0.6)
		b.gear("Brass", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -2.2, 0)), 40, 4.0, 6.6, 7.4, 0.8)
		b.cylinder("Brass", Transform3D(Basis.IDENTITY, Vector3(0, 1.6, 0)), 1.0, 3.4, 12, 1.0, 0.7)))
	_node(null, "Sun", _at(hub + Vector3(0, 10.0, 0)), _mesh("Sun", func(b: Builder) -> void:
		b.sphere("Orb", Transform3D.IDENTITY, 5.0, 24, 12)
		b.torus("Brass", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 6.2, 0.25, 48, 6)
		b.glow("Bloom", Transform3D.IDENTITY, 34.0)))
	# The arms: each turns round the column on its own bearing collar; a rod slides out of the end of
	# its tube on ring zooms, carrying a fork whose post holds the planet on its bearing.
	var arms := [[19.0, 64.0, 6.0, 50.0], [23.0, 54.0, 4.5, 110.0], [27.0, 45.0, 5.0, 160.0],
		[31.0, 36.0, 3.0, 230.0], [35.0, 28.0, 3.6, 300.0], [39.0, 21.0, 2.4, 80.0]]
	var collar := _mesh("Collar", func(b: Builder) -> void:
		b.torus("Brass", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 2.95, 0.45, 32, 6)
		b.box("Brass", _at(Vector3(3.6, 0, 0)), Vector3(1.6, 1.6, 1.6), 1.0, 0.7))
	var tube := _mesh("ArmTube", func(b: Builder) -> void:
		b.tube("Brass", Vector3(0, 0, 0), Vector3(1, 0, 0), 0.6, 10))
	var mouth := _mesh("ArmMouth", func(b: Builder) -> void:
		b.tube("Brass", Vector3(-0.3, 0, 0), Vector3(0.4, 0, 0), 0.85, 12))
	var reach := _mesh("Reach", func(b: Builder) -> void:
		b.tube("Brass", Vector3(-12.0, 0, 0), Vector3(0, 0, 0), 0.38, 10)
		b.tube("Brass", Vector3(-12.0, 0, 0), Vector3(-11.6, 0, 0), 0.55, 10)
		b.box("Brass", _at(Vector3(0.3, 0, 0)), Vector3(1.0, 1.0, 1.4), 1.0, 0.7)
		for z: float in [-0.55, 0.55]:
			b.box("Brass", _at(Vector3(0.6, 0.9, z)), Vector3(0.35, 1.6, 0.2), 1.0, 0.7)
		b.tube("Brass", Vector3(0.6, 1.4, -0.7), Vector3(0.6, 1.4, 0.7), 0.25, 8))
	var post := _mesh("Post", func(b: Builder) -> void:
		b.tube("Brass", Vector3(0, 0, 0), Vector3(0, 1, 0), 0.22, 8))
	var orb := _mesh("Planet", func(b: Builder) -> void:
		b.sphere("Orb", Transform3D.IDENTITY, 1.0, 20, 10))
	var moon_arm := _mesh("MoonArm", func(b: Builder) -> void:
		_boss(b, "Brass", Vector3.ZERO, Vector3.UP, 0.35, 0.8)
		b.tube("Brass", Vector3(0.3, 0, 0), Vector3(1.0, 0, 0), 0.12, 6)
		b.ball("Brass", Transform3D(Basis.IDENTITY, Vector3(1.0, 0, 0)), 0.2))
	for k in arms.size():
		var spec: Array = arms[k]
		var height: float = spec[0]
		var length: float = spec[1]
		var radius: float = spec[2]
		var name := "%d" % (k + 1)
		var arm := _node(null, "Arm_" + name, _at(column + Vector3(0, height - GROUND, 0), Basis(Vector3.UP, deg_to_rad(spec[3]))))
		_node(arm, "Collar_" + name, Transform3D.IDENTITY, collar)
		_node(arm, "Tube_" + name, _at(Vector3(4.4, 0, 0), Basis.from_scale(Vector3(length - 4.4, 1, 1))), tube)
		_node(arm, "Mouth_" + name, _at(Vector3(length, 0, 0)), mouth)
		var slide := _node(arm, "Reach_" + name, _at(Vector3(length + 1.0, 0, 0)), reach)
		var rise := 1.8 + radius * 0.25
		_node(slide, "Post_" + name, _at(Vector3(0.6, 1.4, 0), Basis.from_scale(Vector3(1, rise, 1))), post)
		var planet := _node(slide, "Planet_" + name, _at(Vector3(0.6, 1.4 + rise + radius, 0), Basis.from_scale(Vector3.ONE * radius)), orb)
		if k == 0 or k == 2:
			var moon := _node(slide, "Moonlet_" + name, _at(Vector3(0.6, 1.4 + rise + radius, 0)), null)
			_node(moon, "MoonArm_" + name, _at(Vector3.ZERO, Basis.from_scale(Vector3(radius + 2.6, 1, 1))), moon_arm)
			_node(moon, "Moon_" + name, _at(Vector3(radius + 2.6, 0, 0), Basis.from_scale(Vector3.ONE * radius * 0.3)), orb)
			# The moon's arm turns on the planet's own spindle, above it.
			_node(slide, "Spindle_" + name, _at(Vector3(0.6, 1.4 + rise + radius * 2.0, 0), Basis.from_scale(Vector3(1, 0.8, 1))), post)
			_attach("Moonlet_" + name, Vector3.ZERO, "Reach_" + name, AABB(Vector3(0.2, 1.4 + rise + radius - 0.1, -0.4), Vector3(0.8, 0.2, 0.8)))
		_attach("Reach_" + name, Vector3(-11.7, 0, 0), "Arm_" + name, AABB(Vector3(4.4, -0.6, -0.6), Vector3(length - 4.4, 1.2, 1.2)))
		_attach("Reach_" + name, Vector3(-0.2, 0, 0), "Arm_" + name, AABB(Vector3(length - 0.4, -0.9, -0.9), Vector3(8.0, 1.8, 1.8)))
	_orrery_telescopes()
	_orrery_dial(terrace)
	_orrery_meridian()
	var sidecar := {
		"format": 1, "name": "Orrery", "author": "Kenbu",
		"about": "An observatory terrace: planets circle overhead on ring events, telescopes sweep the sky with the lasers.",
		"scene": "scene.glb", "preview": "preview.png", "keep": ["aurora", "motes"], "focal_size": 24.0,
		"atmosphere": {"background": "#070914", "zenith": "#03040b", "haze": "#141a36", "fog": [90.0, 460.0],
			"floor_line": "#161c40", "floor_base": "#05060e", "floor_react": 0.0, "clear_cone": true},
		"materials": {
			"Stone": {"kind": "body", "tone": "#12131c", "rim_color": "#2c3670", "rim": 0.3, "spill": 0.02},
			"Brass": {"kind": "body", "tone": "#3a3022", "rim_color": "#a88a50", "rim": 0.55, "spill": 0.06},
			"Lamp": {"kind": "light", "gain": 1.6, "rest": "#0c0d18"},
			"Orb": {"kind": "body", "tone": "#1a1c2a", "rim_color": "#c8d0ff", "rim": 0.5, "spill": 0.55},
			"Ray": {"kind": "beam", "gain": 0.3, "taper": 1.1, "fog_end": 500.0},
			"Bloom": {"kind": "glow", "gain": 0.28},
		},
		"parts": [
			{"nodes": "Terrace", "part": "Decor"},
			{"nodes": "Sun", "part": "Moon", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "scale", "source": "bass", "range": [1.0, 1.12], "flash": true, "spring": 0.08}]},
			{"nodes": "Arm_*", "part": "SmallRings", "rings": true,
				"drives": [
					{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 0.45, "ratio": "index",
						"idle": {"source": "clock", "gain": 0.3, "ratio": "index"}},
					{"channel": "rotate", "axis": [0, 1, 0], "source": "ring:spin", "gain": 0.25, "max_rate": 6.0, "spring": 0.6},
				]},
			{"nodes": "Reach_*", "part": "SmallRings", "light": {"type": [6, 7]},
				"drives": [{"channel": "translate", "axis": [1, 0, 0], "source": "ring:zoom", "gain": 2.0, "clamp": true,
					"range": [0.0, 6.0], "spring": 0.7,
					"idle": {"source": "clock", "gain": 0.015, "spread": 0.17, "shape": "sin", "range": [0.0, 2.0]}}]},
			{"nodes": "Moonlet_*", "part": "SmallRings",
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 9.0,
					"idle": {"source": "clock", "gain": 4.0}}]},
			{"nodes": "Hub", "part": "SmallRings",
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 2.5,
					"idle": {"source": "clock", "gain": 1.0}}]},
			{"nodes": "Pier_*", "part": "BladesLeft|BladesRight"},
			{"nodes": "Mount_*", "part": "BladesLeft|BladesRight",
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "laser", "gain": 0.0028, "shape": "sin",
					"range": [-28.0, 28.0], "spring": 0.25, "max_rate": 45.0,
					"idle": {"source": "clock", "gain": 0.02, "spread": 0.25, "shape": "sin", "range": [-10.0, 10.0]}}]},
			{"nodes": "Scope_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3]},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "beat_phase", "shape": "sin",
					"range": [-6.0, 6.0], "spring": 0.15,
					"idle": {"source": "clock", "gain": 0.05, "shape": "sin", "range": [-4.0, 4.0]}}]},
			{"nodes": "Rod_*", "part": "Spectrum", "light": {"type": [10, 11], "ids": "group"},
				"drives": [{"channel": "translate", "axis": [0, 1, 0], "source": "band:spread", "range": [0.0, 6.0],
					"spring": 0.07, "idle": {"source": "clock", "gain": 0.1, "spread": 0.031, "shape": "sin",
						"range": [0.2, 2.0]}}]},
			{"nodes": "Bollard_*", "part": "Strips", "light": {"type": 4, "order": "near"},
				"drives": [{"channel": "light", "source": "bar_phase", "spread": 0.0417, "shape": "sin", "range": [0.45, 1.2]}]},
			{"nodes": "Lantern_*", "part": "Fans", "light": {"type": 0, "order": "near"},
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "mids", "gain": 90.0, "integrate": true,
					"ratio": "alternate", "idle": {"source": "clock", "gain": 12.0, "ratio": "alternate"}}]},
			{"nodes": "Meridian", "part": "Halo", "rings": true, "light": {"type": 1},
				"drives": [
					{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 0.08, "max_rate": 5.0, "spring": 0.5},
					{"channel": "translate", "axis": [0, 0, 1], "source": "ring:zoom", "gain": 2.0, "clamp": true,
						"range": [0.0, 30.0], "spring": 1.0},
				]},
			{"nodes": "Vernier", "part": "Halo", "rings": true, "light": {"type": 1},
				"drives": [
					{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": -0.25, "max_rate": 15.0,
						"spring": 0.4, "idle": {"source": "clock", "gain": -1.0}},
					{"channel": "translate", "axis": [0, 0, 1], "source": "ring:zoom", "gain": 2.0, "clamp": true,
						"range": [0.0, 30.0], "spring": 1.0},
				]},
			{"nodes": "Transit", "part": "Halo", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "laser:left", "gain": 0.0028, "shape": "sin",
					"range": [-40.0, 40.0], "spring": 0.3, "max_rate": 15.0,
					"idle": {"source": "clock", "gain": 0.01, "shape": "sin", "range": [-25.0, 25.0]}}]},
		],
	}
	return {"root": _root, "sidecar": sidecar}


## Two equatorial refractors on stone piers, one each side: a mount turning on its polar bearing
## with the lasers, a tube on its declination axis nodding with the beat, a counterweight shaft
## with capped weights opposite, and the tube's beam rising steeply into the sky.
func _orrery_telescopes() -> void:
	var pier := _mesh("Pier", func(b: Builder) -> void:
		b.box("Stone", _at(Vector3(0, -5.0, 0)), Vector3(4.0, 10.0, 4.0), 0.9, 0.45)
		b.box("Stone", _at(Vector3(0, -9.5, 0)), Vector3(6.0, 1.0, 6.0), 0.7, 0.45)
		b.cylinder("Brass", Transform3D(Basis.IDENTITY, Vector3(0, -0.3, 0)), 1.8, 0.4, 16, 1.0, 0.7))
	var mount := _mesh("Mount", func(b: Builder) -> void:
		b.cylinder("Brass", Transform3D.IDENTITY, 1.4, 0.6, 16, 1.0, 0.7)
		b.box("Brass", _at(Vector3(0, 1.6, 0)), Vector3(1.4, 2.8, 1.4), 1.0, 0.6)
		_boss(b, "Brass", Vector3(0, 3.0, 0), Vector3.RIGHT, 0.9, 2.4))
	var scope := _mesh("Scope", func(b: Builder) -> void:
		b.tube("Brass", Vector3(0, 0, 6.0), Vector3(0, 0, -13.0), 1.05, 16, 1.25)
		b.tube("Brass", Vector3(0, 0, -13.0), Vector3(0, 0, -15.0), 1.5, 16)
		b.tube("Brass", Vector3(0, 0, 6.0), Vector3(0, 0, 7.4), 0.5, 10)
		b.tube("Brass", Vector3(0, 0, 7.4), Vector3(0, 0.0, 7.9), 0.7, 10)
		for z: float in [-8.0, 2.0]:
			b.tube("Brass", Vector3(0, 0, z - 0.3), Vector3(0, 0, z + 0.3), 1.4, 16)
		b.box("Brass", _at(Vector3(0, -1.1, 0)), Vector3(1.6, 0.6, 3.0), 1.0, 0.7)
		# The counterweight shaft and its capped weights.
		b.tube("Brass", Vector3(0, -1.2, 0), Vector3(0, -6.0, 0), 0.22, 8)
		for y: float in [-4.2, -5.0]:
			b.tube("Brass", Vector3(0, y - 0.35, 0), Vector3(0, y + 0.35, 0), 0.9, 14)
		b.tube("Brass", Vector3(0, -6.0, 0), Vector3(0, -6.3, 0), 0.4, 10)
		b.annulus("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 0, -15.02)), 0.0, 1.35, 24, 0.0, TAU, false)
		b.glow("Bloom", Transform3D(Basis.IDENTITY, Vector3(0, 0, -15.3)), 9.0)
		b.beam("Ray", Transform3D(Basis.IDENTITY, Vector3(0, 0, -15.1)), 170.0, 3.2))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		var at := Vector3(34.0 * side, 0.0, -18.0)
		var base := _node(null, "Pier_" + letter, _at(at), pier)
		var turn := _node(base, "Mount_" + letter, _at(Vector3.ZERO, Basis(Vector3.UP, deg_to_rad(-34.0 * side))), mount)
		_node(turn, "Scope_" + letter, _at(Vector3(0, 3.0, 0), Basis(Vector3.RIGHT, deg_to_rad(48.0))), scope)
		_attach("Scope_" + letter, Vector3.ZERO, "Mount_" + letter, AABB(Vector3(-1.2, 2.6, -0.4), Vector3(2.4, 0.8, 0.8)))


## The dial: bronze rods round the terrace, each rising out of its capped sleeve with its band,
## leaving the arc ahead open; lamp bollards on the terrace's rim; lanterns at its corners.
func _orrery_dial(terrace: float) -> void:
	var rods := 64
	var first := 26.0
	var rod := _mesh("Rod", func(b: Builder) -> void:
		b.tube("Brass", Vector3(0, -6.0, 0), Vector3(0, 3.0, 0), 0.22, 8)
		b.tube("Lamp", Vector3(0, 3.0, 0), Vector3(0, 3.5, 0), 0.32, 8, 0.15))
	var bearings: Array[float] = []
	for k in rods:
		bearings.append(deg_to_rad(lerpf(first, 360.0 - first, float(k) / float(rods - 1))))
	var radius := 40.0
	_node(null, "Sleeves", Transform3D.IDENTITY, _mesh("Sleeves", func(b: Builder) -> void:
		for a in bearings:
			var p := Vector3(sin(a) * radius, GROUND, -cos(a) * radius)
			b.tube("Stone", p, p + Vector3(0, 1.8, 0), 0.55, 10)
			b.tube("Stone", p + Vector3(0, 1.8, 0), p + Vector3(0, 2.1, 0), 0.7, 10)
		for k in 24:
			var a := deg_to_rad(lerpf(32.0, 328.0, float(k) / 23.0))
			b.box("Stone", _at(Vector3(sin(a), 0, -cos(a)) * (terrace + 0.8) + Vector3(0, GROUND + 0.95, 0)),
				Vector3(0.8, 1.0, 0.8), 0.9, 0.5)
		for at in _lantern_posts():
			b.box("Stone", _at(at + Vector3(0, 0.6, 0)), Vector3(1.6, 1.2, 1.6), 0.8, 0.5)
			b.tube("Stone", at + Vector3(0, 1.2, 0), at + Vector3(0, 9.0, 0), 0.3, 10)
			b.tube("Stone", at + Vector3(0, 9.0, 0), at + Vector3(0, 9.4, 0), 0.6, 10)))
	for k in rods:
		var a := bearings[k]
		_node(null, "Rod_%02d" % k, _at(Vector3(sin(a) * radius, GROUND - 1.0, -cos(a) * radius)), rod)
		_attach("Rod_%02d" % k, Vector3(0, -6.0, 0), "Sleeves", AABB(Vector3(sin(a) * radius - 0.6, -40.0, -cos(a) * radius - 0.6),
			Vector3(1.2, 30.0 + 2.1, 1.2)))
	var bollard := _mesh("Bollard", func(b: Builder) -> void:
		b.box("Lamp", _at(Vector3(0, 1.1, 0)), Vector3(0.6, 0.2, 0.6), 1.0, 1.0))
	for k in 24:
		var a := deg_to_rad(lerpf(32.0, 328.0, float(k) / 23.0))
		_node(null, "Bollard_%02d" % k, _at(Vector3(sin(a), 0, -cos(a)) * (terrace + 0.8) + Vector3(0, GROUND + 0.45, 0)), bollard)
	var lantern := _mesh("Lantern", func(b: Builder) -> void:
		b.box("Lamp", _at(Vector3(0, 0.9, 0)), Vector3(1.0, 1.4, 1.0), 1.0, 0.7)
		for k in 4:
			var a := TAU * float(k) / 4.0 + PI * 0.25
			b.strut("Brass", Vector3(cos(a) * 0.75, 0, sin(a) * 0.75), Vector3(cos(a) * 0.75, 1.9, sin(a) * 0.75), 0.14)
			b.box("Brass", _at(Vector3(cos(a + PI * 0.25) * 0.62, 0.9, sin(a + PI * 0.25) * 0.62), Basis(Vector3.UP, -a - PI * 0.25)),
				Vector3(0.12, 1.4, 0.5), 1.0, 0.7)
		b.cylinder("Brass", Transform3D(Basis.IDENTITY, Vector3(0, 1.9, 0)), 1.0, 0.7, 8, 1.0, 0.7, 0.2)
		b.cylinder("Brass", Transform3D.IDENTITY, 0.9, 0.12, 8, 1.0, 0.7)
		b.glow("Bloom", Transform3D(Basis.IDENTITY, Vector3(0, 0.9, 0)), 8.0))
	var posts := _lantern_posts()
	for k in posts.size():
		var name := "%s%d" % ["L" if posts[k].x < 0.0 else "R", k % 3 + 1]
		_node(null, "Lantern_" + name, _at(posts[k] + Vector3(0, 9.4, 0)), lantern)


## Where the terrace's lanterns stand: three a side at its corners, beside the view.
static func _lantern_posts() -> Array[Vector3]:
	var out: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for corner: Vector3 in [Vector3(22.0, 0, 6.0), Vector3(27.0, 0, -9.0), Vector3(30.0, 0, -24.0)]:
			out.append(corner * Vector3(side, 1, 1) + Vector3(0, GROUND, 0))
	return out


## The meridian circle far beyond the spawn: a graduated scale ring and, coplanar just outside it,
## a vernier ring turning the other way, both sliding nearer on ring zooms; a transit carriage
## rides the vernier's rim on rollers with the left lasers. Its hole holds the whole view down the
## lanes, so it frames them.
func _orrery_meridian() -> void:
	var z := -229.0
	var frame := _frame_radius(z - 2.0)
	var inner := maxf(93.0, frame.y)
	var centre := Vector3(0, frame.x, z)
	_node(null, "Meridian", _at(centre), _mesh("Meridian", func(b: Builder) -> void:
		b.thick_ring("Brass", Transform3D.IDENTITY, inner, inner + 4.0, 3.0, 144)
		for k in 72:
			var a := TAU * float(k) / 72.0
			var long := k % 6 == 0
			var d := Vector3(cos(a), sin(a), 0)
			b.box("Lamp", Transform3D(Basis(Vector3.BACK, a), d * (inner + (1.4 if long else 0.9)) + Vector3(0, 0, 1.55)),
				Vector3(2.2 if long else 1.2, 0.45, 0.1), 1.0, 1.0)))
	_node(null, "Vernier", _at(centre), _mesh("Vernier", func(b: Builder) -> void:
		b.thick_ring("Brass", Transform3D.IDENTITY, inner + 6.0, inner + 9.0, 2.0, 144)
		for k in 36:
			var a := TAU * float(k) / 36.0
			b.box("Lamp", Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * (inner + 7.5) + Vector3(0, 0, 1.05)),
				Vector3(1.4, 0.3, 0.1), 1.0, 1.0)))
	var vernier := _root.get_node("Vernier") as Node3D
	_node(vernier, "Transit", Transform3D.IDENTITY, _mesh("Transit", func(b: Builder) -> void:
		var r := inner + 9.0
		b.box("Brass", _at(Vector3(0, r + 1.6, 0)), Vector3(7.0, 3.2, 3.4), 1.0, 0.6)
		for x: float in [-2.5, 2.5]:
			b.tube("Brass", Vector3(x, r + 0.5, -1.9), Vector3(x, r + 0.5, 1.9), 0.5, 12)
		b.box("Lamp", _at(Vector3(0, r + 3.3, 0)), Vector3(4.0, 0.3, 2.4), 1.0, 1.0)))
	_attach("Transit", Vector3(0, inner + 9.0, 0), "Vernier", AABB(Vector3(-inner - 10.0, -inner - 10.0, -1.2),
		Vector3(2.0 * inner + 20.0, 2.0 * inner + 20.0, 2.4)))


# --- Loom -----------------------------------------------------------------------------------------

## A weaving shed under a north-light sawtooth roof: rows of looms on the floor below the gallery
## weave on the beat (heddle frames rising and falling in turn, battens beating up, shuttles flying
## across), their aisles widening towards the far end; louvres in the roof's glazing flip with the
## sky's lights and shafts of light fall through them onto the looms with the lasers; line shafts
## along the walls turn their pulleys on ring events; creels of bobbins spin with the music's bands.
## Ahead only the dark gable with its cart door.
func _loom() -> Dictionary:
	_begin()
	var half := 30.0
	var back := 22.0
	var far := -74.0
	var valley := 24.0
	var ridge := 31.0
	var tooth := 8.0
	var valleys: Array[float] = []
	var z := back
	while z > far + 0.5:
		valleys.append(z)
		z -= tooth
	_node(null, "Shed", Transform3D.IDENTITY, _mesh("Shed", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			b.box("Brick", _at(Vector3((half + 0.6) * side, (GROUND + valley + 1.0) * 0.5, (back + far) * 0.5)),
				Vector3(1.2, valley + 1.0 - GROUND, back - far + 2.4), 0.85, 0.5)
			for y in range(-6, 24, 5):
				b.box("Wall", _at(Vector3((half - 0.02) * side, float(y), (back + far) * 0.5)), Vector3(0.1, 0.12, back - far), 0.7, 0.7)
		b.box("Brick", _at(Vector3(0, (GROUND + valley + 1.0) * 0.5, back + 0.6)), Vector3(half * 2.0 + 2.4, valley + 1.0 - GROUND, 1.2), 0.8, 0.5)
		for k in valleys.size():
			var zv := valleys[k]
			# The valley girder across the shed and its gutter.
			b.box("Iron", _at(Vector3(0, valley - 0.5, zv)), Vector3(half * 2.0, 1.0, 0.6), 1.0, 0.6)
			# The roof's solid slope from this tooth's ridge down to the next valley, seen from below.
			var next := zv - tooth
			b.quad("Wall", Vector3(-half, ridge, zv - 0.4), Vector3(half, ridge, zv - 0.4), Vector3(half, valley, next),
				Vector3(-half, valley, next), Vector3(0, -0.75, 0.66), PackedColorArray([Color(0.75, 0.75, 0.75),
					Color(0.75, 0.75, 0.75), Color(0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5)]))
			b.box("Iron", _at(Vector3(0, ridge - 0.2, zv - 0.4)), Vector3(half * 2.0, 0.4, 0.4), 1.0, 0.7)
			# Glazing bars between the louvres.
			for j in 7:
				var x := -half + half * 2.0 / 6.0 * float(j)
				b.box("Iron", _at(Vector3(x, (valley + ridge) * 0.5, zv - 0.2)), Vector3(0.3, ridge - valley, 0.3), 0.9, 0.7)
			# Cast-iron columns: an inner pair only while they stand clear of the view, an outer pair
			# farther, each with its capital under the girder.
			var columns := PackedFloat32Array([22.0])
			if _clear_x(zv - 0.4, GROUND, valley) < 12.0 - 0.4:
				columns.append(12.0)
			for cx in columns:
				if _clear_x(zv - 0.4, GROUND, valley) > cx - 0.4:
					continue
				for side: float in [-1.0, 1.0]:
					b.tube("Iron", Vector3(cx * side, GROUND, zv), Vector3(cx * side, valley - 1.0, zv), 0.3, 10)
					b.box("Iron", _at(Vector3(cx * side, valley - 1.3, zv)), Vector3(1.0, 0.6, 1.0), 1.0, 0.7)
					b.box("Iron", _at(Vector3(cx * side, GROUND + 0.3, zv)), Vector3(0.9, 0.6, 0.9), 0.8, 0.5)))
	_node(null, "FarWall", Transform3D.IDENTITY, _mesh("FarWall", func(b: Builder) -> void:
		var zf := far - 0.6
		var door := 6.0
		var spring_y := GROUND + 9.0
		var outline := PackedVector2Array([Vector2(-half - 1.2, GROUND), Vector2(-door, GROUND), Vector2(-door, spring_y)])
		for k in 9:
			var a := PI - PI * float(k) / 8.0
			outline.append(Vector2(cos(a) * door, spring_y + sin(a) * door))
		outline.append_array(PackedVector2Array([Vector2(door, GROUND), Vector2(half + 1.2, GROUND),
			Vector2(half + 1.2, ridge + 0.5), Vector2(-half - 1.2, ridge + 0.5)]))
		b.extrude("Wall", Transform3D(Basis.IDENTITY, Vector3(0, 0, zf - 0.6)), outline, 1.2, 0.7, 0.5)
		b.box("Wall", _at(Vector3(0, (GROUND + spring_y + door) * 0.5, zf - 0.4)), Vector3(door * 2.0, spring_y + door - GROUND, 0.3), 0.45, 0.3)
		for k in 6:
			b.box("Wall", _at(Vector3(-door * 0.5 + door * 0.2 * k, (GROUND + spring_y) * 0.5, zf - 0.2)), Vector3(0.15, spring_y - GROUND, 0.15), 0.5, 0.45)))
	# Louvres in each tooth's glazing, lit by the sky's colours, turning on their pivots.
	var louvre := _mesh("Louvre", func(b: Builder) -> void:
		var w := half * 2.0 / 6.0 * 0.5 - 0.25
		var h := (ridge - valley) * 0.5 - 0.15
		b.quad("Shutter", Vector3(-w, -h, 0), Vector3(w, -h, 0), Vector3(w, h, 0), Vector3(-w, h, 0), Vector3(0, 0, 1),
			PackedColorArray([Color(0.6, 0.6, 0.6), Color(0.6, 0.6, 0.6), Color(1, 1, 1), Color(1, 1, 1)]))
		_boss(b, "Iron", Vector3(-w - 0.1, 0, 0), Vector3.RIGHT, 0.12, 0.3)
		_boss(b, "Iron", Vector3(w + 0.1, 0, 0), Vector3.RIGHT, 0.12, 0.3))
	var lamp := _mesh("ValleyLamp", func(b: Builder) -> void:
		b.box("Lamp", _at(Vector3(0, -0.1, 0)), Vector3(half * 2.0 - 6.0, 0.2, 0.25), 1.0, 1.0))
	var shaft := _mesh("Shaft", func(b: Builder) -> void:
		b.beam("Ray", Transform3D.IDENTITY, 36.0, 3.4))
	for k in valleys.size():
		var zv := valleys[k]
		for j in 6:
			var x := -half + half * 2.0 / 6.0 * (float(j) + 0.5)
			_node(null, "Louvre_%02d_%d" % [k, j], _at(Vector3(x, (valley + ridge) * 0.5, zv - 0.25)), louvre)
		_node(null, "ValleyLamp_%02d" % k, _at(Vector3(0, valley - 1.0, zv)), lamp)
		if k == 0 or zv < -56.0:
			continue
		for side: float in [-1.0, 1.0]:
			var x0 := maxf(11.0, SightLine.half_width(zv - 4.0) + 2.5)
			var lean := atan2(minf(29.0 - x0, 14.0), valley + 0.5 - GROUND)
			var dir := Vector3(sin(lean) * side, -cos(lean), -0.12).normalized()
			_node(null, "Shaft_%s%02d" % ["L" if side < 0.0 else "R", k], _at(Vector3(x0 * side, valley - 0.6, zv - 1.0), _facing(dir)), shaft)
	_loom_floor(half)
	_loom_walls(half, back)
	var sidecar := {
		"format": 1, "name": "Loom", "author": "Kenbu",
		"about": "A weaving shed: looms weave on the beat, roof louvres flip with the lights, shafts of light fall with the lasers.",
		"scene": "scene.glb", "preview": "preview.png", "keep": [], "focal_size": 16.0, "far_wall": -far,
		"atmosphere": {"background": "#07080b", "zenith": "#030406", "haze": "#141a1f", "fog": [55.0, 250.0],
			"floor_line": "#1a2228", "floor_base": "#07090b", "floor_react": 0.0, "clear_cone": true},
		"materials": {
			"Wall": {"kind": "body", "tone": "#121417", "rim_color": "#222a30", "rim": 0.18, "spill": 0.0},
			"Brick": {"kind": "body", "tone": "#261c18", "rim_color": "#40302a", "rim": 0.25, "spill": 0.0},
			"Iron": {"kind": "body", "tone": "#262b2f", "rim_color": "#5a7080", "rim": 0.4, "spill": 0.04},
			"Wood": {"kind": "body", "tone": "#3a2a1c", "rim_color": "#8a6a40", "rim": 0.35, "spill": 0.05},
			"Yarn": {"kind": "body", "tone": "#6a6458", "rim_color": "#d8d0c0", "rim": 0.3, "spill": 0.12},
			"Lamp": {"kind": "light", "gain": 1.5, "rest": "#0d0f12"},
			"Fire": {"kind": "light", "gain": 1.8, "rest": "#140703"},
			"Shutter": {"kind": "panel", "tone": "#16191c", "rim_color": "#3a4a55", "rim": 0.25, "gain": 0.85, "rest": "#0a0c10"},
			"Ray": {"kind": "beam", "gain": 0.16, "taper": 0.9},
		},
		"parts": [
			{"nodes": "Shed", "part": "Shell"},
			{"nodes": "FarWall", "part": "Shell"},
			{"nodes": "Louvre_*", "part": "Aurora", "light": {"type": [10, 11]},
				"drives": [
					{"channel": "rotate", "axis": [1, 0, 0], "source": "light", "clamp": true, "range": [140.0, 0.0],
						"spring": 0.1, "max_rate": 300.0, "idle": {"source": "clock", "gain": 0.06, "spread": 0.04, "shape": "sin",
							"range": [0.0, 40.0]}},
					{"channel": "rotate", "axis": [1, 0, 0], "source": "beat_phase", "spread": 0.06, "shape": "sin",
						"range": [-10.0, 10.0], "flash": true},
				]},
			{"nodes": "ValleyLamp_*", "part": "Strips", "light": {"type": 4, "order": "near"}},
			{"nodes": "Shaft_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "laser", "gain": 0.0028, "shape": "sin",
					"range": [-5.0, 5.0], "spring": 0.2,
					"idle": {"source": "clock", "gain": 0.02, "spread": 0.13, "shape": "sin", "range": [-3.0, 3.0]}}]},
			{"nodes": "Heddle_*", "part": "ShardsLeft|ShardsRight",
				"drives": [{"channel": "translate", "axis": [0, 1, 0], "source": "beat_slam", "range": [-0.3, 0.3],
					"ratio": "alternate", "spread": 0.0,
					"idle": {"source": "clock", "gain": 0.25, "shape": "sin", "range": [-0.08, 0.08], "ratio": "alternate"}}]},
			{"nodes": "Batten_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "beat_slam", "range": [10.0, -8.0],
					"idle": {"source": "clock", "gain": 0.25, "spread": 0.05, "shape": "sin", "range": [-2.0, 2.0]}}]},
			{"nodes": "Shuttle_*", "part": "ShardsLeft|ShardsRight",
				"drives": [{"channel": "translate", "axis": [1, 0, 0], "source": "beat_phase", "gain": 0.5, "shape": "tri",
					"range": [-2.25, 2.25], "ratio": "alternate",
					"idle": {"source": "clock", "gain": 0.1, "shape": "tri", "range": [-2.25, 2.25], "ratio": "alternate"}}]},
			{"nodes": "Pulley_*", "part": "Halo", "rings": true, "light": {"type": 1, "order": "near"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "ratio": "alternate", "max_rate": 90.0,
					"spring": 0.25, "idle": {"source": "clock", "gain": 12.0}}]},
			{"nodes": "Bobbin_*", "part": "Spectrum", "light": {"type": [6, 7], "ids": "group"},
				"drives": [
					{"channel": "rotate", "axis": [0, 1, 0], "source": "band:spread", "gain": 400.0, "integrate": true,
						"idle": {"source": "clock", "gain": 30.0}},
					{"channel": "light", "source": "band:spread", "range": [0.15, 1.4], "spring": 0.05},
				]},
			{"nodes": "RopeWheel", "part": "Moon", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "clock", "gain": -16.0,
					"idle": {"source": "clock", "gain": -6.0}}]},
			{"nodes": "Glow_*", "part": "Fans", "light": {"type": 0, "order": "near"},
				"drives": [{"channel": "light", "source": "mids", "range": [0.7, 1.3], "spring": 0.2}]},
		],
	}
	return {"root": _root, "sidecar": sidecar}


## The looms on the shed floor, row after row between the columns, as near the lanes as the view
## lets them stand: beside the stand, and farther out the farther ahead. Each: a frame with its warp
## beam, cloth roller and the warp sheet between them; two heddle frames on pull rods through guide
## tubes in the top beam; a batten on its rocking shaft with a shuttle box at each end and the
## shuttle on its race board.
func _loom_floor(half: float) -> void:
	var frame := _mesh("LoomFrame", func(b: Builder) -> void:
		for x: float in [-2.6, 2.6]:
			for zz: float in [-1.3, 1.3]:
				b.box("Wood", _at(Vector3(x, 1.75, zz)), Vector3(0.28, 3.5, 0.28), 0.95, 0.5)
			b.box("Wood", _at(Vector3(x, 3.4, 0)), Vector3(0.3, 0.3, 2.9), 1.0, 0.7)
			b.box("Wood", _at(Vector3(x, 0.35, 0)), Vector3(0.3, 0.3, 2.9), 0.8, 0.6)
			b.box("Wood", _at(Vector3(x, 0.1, 0)), Vector3(0.6, 0.2, 3.2), 0.7, 0.5)
		b.box("Wood", _at(Vector3(0, 3.5, -0.2)), Vector3(5.5, 0.3, 0.35), 1.0, 0.7)
		for x: float in [-1.5, 1.5]:
			b.tube("Iron", Vector3(x, 3.2, -0.22), Vector3(x, 3.9, -0.22), 0.1, 6)
		b.tube("Wood", Vector3(-2.5, 0.9, -1.2), Vector3(2.5, 0.9, -1.2), 0.32, 12)
		for x: float in [-2.2, 2.2]:
			b.tube("Wood", Vector3(x - 0.06, 0.9, -1.2), Vector3(x + 0.06, 0.9, -1.2), 0.5, 12)
		b.tube("Wood", Vector3(-2.5, 0.9, 1.2), Vector3(2.5, 0.9, 1.2), 0.26, 10)
		b.box("Wood", _at(Vector3(0, 1.6, 1.32)), Vector3(5.0, 0.2, 0.22), 1.0, 0.7)
		b.tube("Iron", Vector3(-2.6, 0.5, 0.6), Vector3(2.6, 0.5, 0.6), 0.13, 8)
		# The warp sheet from the warp beam through the heddles to the cloth.
		for pair: Array in [[Vector3(0, 1.2, -1.2), Vector3(0, 1.9, -0.2)], [Vector3(0, 1.9, -0.2), Vector3(0, 1.62, 1.3)]]:
			var a: Vector3 = pair[0]
			var c: Vector3 = pair[1]
			b.quad("Yarn", a + Vector3(-2.1, 0, 0), a + Vector3(2.1, 0, 0), c + Vector3(2.1, 0, 0), c + Vector3(-2.1, 0, 0),
				Vector3(0, 1, 0), PackedColorArray([Color(0.7, 0.7, 0.7), Color(0.7, 0.7, 0.7), Color(1, 1, 1), Color(1, 1, 1)]))
		b.tube("Yarn", Vector3(-2.1, 0.9, 1.2), Vector3(2.1, 0.9, 1.2), 0.42, 12)
		# The motor's pulley on the outer frame.
		b.box("Iron", _at(Vector3(2.95, 1.0, 0.8)), Vector3(0.5, 0.7, 0.7), 0.9, 0.6)
		b.tube("Iron", Vector3(2.75, 1.0, 0.8), Vector3(3.35, 1.0, 0.8), 0.35, 10))
	var heddle := _mesh("Heddle", func(b: Builder) -> void:
		b.box("Iron", _at(Vector3(0, 2.5, 0)), Vector3(4.6, 0.12, 0.08), 1.0, 0.8)
		b.box("Iron", _at(Vector3(0, 1.4, 0)), Vector3(4.6, 0.12, 0.08), 0.9, 0.7)
		for x: float in [-2.3, 2.3]:
			b.box("Iron", _at(Vector3(x, 1.95, 0)), Vector3(0.12, 1.2, 0.1), 1.0, 0.7)
		for x: float in [-1.5, 1.5]:
			b.tube("Iron", Vector3(x, 2.5, 0), Vector3(x, 4.0, 0), 0.04, 5)
			b.tube("Iron", Vector3(x, 4.0, 0), Vector3(x, 4.12, 0), 0.09, 6))
	var batten := _mesh("Batten", func(b: Builder) -> void:
		for x: float in [-2.3, 2.3]:
			_boss(b, "Iron", Vector3(x, 0, 0), Vector3.RIGHT, 0.2, 0.3)
			b.box("Wood", _at(Vector3(x, 0.8, 0)), Vector3(0.18, 1.6, 0.14), 1.0, 0.6)
		b.box("Wood", _at(Vector3(0, 1.75, 0)), Vector3(5.4, 0.35, 0.2), 1.0, 0.7)
		b.box("Wood", _at(Vector3(0, 1.58, 0.2)), Vector3(5.4, 0.06, 0.4), 1.0, 0.8)
		for x: float in [-2.55, 2.55]:
			b.box("Wood", _at(Vector3(x, 1.75, 0.15)), Vector3(0.5, 0.36, 0.5), 1.0, 0.6)
			b.box("Lamp", _at(Vector3(x, 1.96, 0.15)), Vector3(0.4, 0.06, 0.4), 1.0, 1.0))
	var shuttle := _mesh("Shuttle", func(b: Builder) -> void:
		b.box("Wood", _at(Vector3(0, 0.08, 0)), Vector3(0.55, 0.12, 0.14), 1.0, 0.7)
		b.tube("Iron", Vector3(0.27, 0.08, 0), Vector3(0.42, 0.08, 0), 0.05, 6, 0.0)
		b.tube("Iron", Vector3(-0.27, 0.08, 0), Vector3(-0.42, 0.08, 0), 0.05, 6, 0.0))
	var n := 0
	for row in 10:
		var zr := 18.0 - 8.0 * row
		var inner := maxf(6.5, _clear_x(zr - 1.6, GROUND, GROUND + 4.2))
		var x := inner + 2.9
		while x + 3.4 <= half - 2.5:
			for side: float in [-1.0, 1.0]:
				var letter := "L" if side < 0.0 else "R"
				var basis := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
				var name := "%s%02d" % [letter, n]
				var base := _node(null, "LoomFrame_" + name, _at(Vector3(x * side, GROUND, zr), basis), frame)
				for k in 2:
					_node(base, "Heddle_%s%s" % [name, "ab"[k]], _at(Vector3(0, 0, -0.32 + 0.16 * k)), heddle)
					for hx: float in [-1.5, 1.5]:
						_attach("Heddle_%s%s" % [name, "ab"[k]], Vector3(hx, 3.55, 0), "LoomFrame_" + name,
							AABB(Vector3(hx - 0.15, 3.15, -0.6), Vector3(0.3, 0.8, 0.8)))
				var swing := _node(base, "Batten_" + name, _at(Vector3(0, 0.5, 0.6)), batten)
				_node(swing, "Shuttle_" + name, _at(Vector3(0, 1.61, 0.2)), shuttle)
				_attach("Batten_" + name, Vector3.ZERO, "LoomFrame_" + name, AABB(Vector3(-2.7, 0.35, 0.45), Vector3(5.4, 0.3, 0.3)))
				_attach("Shuttle_" + name, Vector3(0, 0.0, 0), "Batten_" + name, AABB(Vector3(-2.6, 1.5, 0.0), Vector3(5.2, 0.2, 0.45)))
			n += 1
			x += 6.3


## The walls: a line shaft along each side wall on brackets, its pulleys turning with belts down to
## the looms; creels of bobbins; the rope drive's wheel on the back wall with its ropes to the shaft;
## and the boiler house's glow through the low windows.
func _loom_walls(half: float, back: float) -> void:
	var sx := half - 2.2
	var sy := 7.0
	var pulley := _mesh("Pulley", func(b: Builder) -> void:
		b.tube("Iron", Vector3(0, 0, -0.45), Vector3(0, 0, 0.45), 1.3, 18)
		b.tube("Iron", Vector3(0, 0, -0.55), Vector3(0, 0, 0.55), 0.35, 10)
		for q in 4:
			var mid := PI * 0.25 + PI * 0.5 * float(q)
			b.torus("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.47)), 1.0, 0.08, 6, 4, mid - 0.35, mid + 0.35))
	var rows := 10
	_node(null, "Fixtures", Transform3D.IDENTITY, _mesh("Fixtures", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			var x := sx * side
			_rail(b, "Iron", Vector3(x, sy, back - 2.0), Vector3(x, sy, -66.0), 0.35)
			var zb := back - 2.0
			while zb >= -66.0:
				b.box("Iron", _at(Vector3((sx + 1.1) * side, sy + 0.2, zb)), Vector3(2.4, 0.35, 0.35), 1.0, 0.7)
				b.box("Iron", _at(Vector3(x, sy, zb)), Vector3(0.6, 0.8, 0.6), 1.0, 0.7)
				zb -= 8.0
			for row in rows:
				var zr := 18.0 - 8.0 * row
				# A belt from each pulley down to the outermost loom of its row.
				var foot := Vector3((half - 3.6) * side, GROUND + 1.0, zr + 0.8)
				for edge: float in [-0.2, 0.2]:
					b.quad("Yarn", Vector3(x, sy - 1.2, zr + edge), Vector3(x, sy + 1.2, zr + edge),
						foot + Vector3(0, 0.35, edge), foot + Vector3(0, -0.35, edge), Vector3(-side, 0, 0),
						PackedColorArray([Color(0.45, 0.45, 0.45)]))
			# The creel racks.
			for k in 2:
				var y := -6.0 + 5.0 * k
				b.box("Iron", _at(Vector3((half - 0.4) * side, y - 0.3, -16.0)), Vector3(0.6, 0.25, 26.0), 0.9, 0.6)
		# The rope drive: the line shaft's drum above the wheel and the ropes between them.
		b.tube("Iron", Vector3(-6.0, 16.0, back - 4.0), Vector3(6.0, 16.0, back - 4.0), 1.6, 18)
		for x: float in [-6.2, 6.2]:
			b.box("Iron", _at(Vector3(x, 16.0, back - 2.6)), Vector3(0.6, 0.8, 3.4), 1.0, 0.7)
		for k in 8:
			var x := -2.8 + 0.8 * k
			b.strut("Yarn", Vector3(x, 7.0, back - 4.0 + 0.35), Vector3(x, 16.0, back - 4.0 + 1.5), 0.12, 0.8, 0.8)
		for x: float in [-1.4, 1.4]:
			b.box("Iron", _at(Vector3(x * 1.6, GROUND + 4.0, back - 4.0)), Vector3(1.2, 8.0, 2.0), 0.9, 0.5)))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for row in rows:
			_node(null, "Pulley_%s%02d" % [letter, row], _at(Vector3(sx * side, sy, 18.0 - 8.0 * row)), pulley)
	var bobbin := _mesh("Bobbin", func(b: Builder) -> void:
		b.tube("Iron", Vector3(0, -0.2, 0), Vector3(0, 1.6, 0), 0.05, 6)
		b.cylinder("Yarn", Transform3D.IDENTITY, 0.42, 1.3, 12, 1.0, 0.7, 0.16)
		b.tube("Lamp", Vector3(0, 1.3, 0), Vector3(0, 1.45, 0), 0.17, 8))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in 2:
			for j in 14:
				_node(null, "Bobbin_%s%d%02d" % [letter, k, j], _at(Vector3((half - 0.9) * side, -6.0 + 5.0 * k - 0.2, -4.0 - 1.85 * j)), bobbin)
	_node(null, "RopeWheel", _at(Vector3(0, -1.0, back - 4.0)), _mesh("RopeWheel", func(b: Builder) -> void:
		var xf := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		for k in 8:
			b.torus("Iron", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-2.8 + 0.8 * k, 0, 0)), 7.8, 0.32, 56, 6)
		for k in 8:
			var a := TAU * float(k) / 8.0
			b.strut("Iron", Vector3(0, cos(a), sin(a)) * 1.2, Vector3(0, cos(a), sin(a)) * 7.6, 0.5, 0.9, 0.7)
		b.tube("Iron", Vector3(-3.6, 0, 0), Vector3(3.6, 0, 0), 1.0, 16)
		for q in 6:
			var mid := TAU * float(q) / 6.0
			b.torus("Lamp", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(3.2, 0, 0)), 7.8, 0.2, 6, 4, mid - 0.2, mid + 0.2)
		var _unused := xf))
	var glow := _mesh("Glow", func(b: Builder) -> void:
		b.quad("Fire", Vector3(-1.6, 0, 0), Vector3(1.6, 0, 0), Vector3(1.6, 4.5, 0), Vector3(-1.6, 4.5, 0), Vector3(0, 0, 1),
			PackedColorArray([Color(1, 1, 1), Color(1, 1, 1), Color(0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5)])))
	for k in 4:
		_node(null, "Glow_B%d" % k, _at(Vector3(-13.5 + 9.0 * k, GROUND + 3.0, back - 0.05), Basis(Vector3.UP, PI)), glow)
	for side: float in [-1.0, 1.0]:
		for k in 3:
			var basis := Basis(Vector3.UP, -PI * 0.5 * side)
			_node(null, "Glow_%s%d" % ["L" if side < 0.0 else "R", k], _at(Vector3((half - 0.05) * side, GROUND + 2.0, -42.0 - 8.0 * k), basis), glow)


# --- Berth ----------------------------------------------------------------------------------------

## A berth on an orbital station's pier: a freighter lies alongside to the left, three robot arms
## on a gantry work its hull with their welding beams on the left lasers; a solar wing reaches out
## to the right, its panels tilting with the music's bands; a docking collar far ahead frames the
## view down the lanes and turns on ring events, its clamps reaching out on zooms; the station's
## spine passes overhead and its habitat wheel turns high behind; a planet fills the sky below.
func _berth() -> Dictionary:
	_begin()
	var deck := -4.6
	_node(null, "Pier", Transform3D.IDENTITY, _mesh("Pier", func(b: Builder) -> void:
		# The deck leaves a well round the stand's column.
		b.box("Deck", _at(Vector3(0, deck - 0.6, 11.4)), Vector3(16.0, 1.2, 17.2), 0.8, 0.4)
		b.box("Deck", _at(Vector3(0, deck - 0.6, -12.2)), Vector3(16.0, 1.2, 19.8), 0.8, 0.4)
		for side: float in [-1.0, 1.0]:
			b.box("Deck", _at(Vector3(6.2 * side, deck - 0.6, 0.25)), Vector3(3.6, 1.2, 5.1), 0.8, 0.4)
			b.box("Deck", _at(Vector3(6.0 * side, deck - 2.2, -1.0)), Vector3(2.0, 2.0, 38.0), 0.5, 0.3)
		b.box("Deck", _at(Vector3(0, deck - 0.4, -22.6)), Vector3(17.0, 1.6, 1.2), 0.8, 0.5)
		for side: float in [-1.0, 1.0]:
			_rail(b, "Deck", Vector3(8.3 * side, deck + 0.85, 19.5), Vector3(8.3 * side, deck + 0.85, -21.5), 0.2)
			var zp := 19.0
			while zp > -22.0:
				b.box("Deck", _at(Vector3(8.3 * side, deck + 0.45, zp)), Vector3(0.2, 0.9, 0.2), 0.8, 0.5)
				zp -= 4.0))
	# The spine overhead from its back module, which carries the habitat wheel's mast, to its far
	# module; the gantry hung from it on the left, and the solar wing's boom on the right.
	var spine_y := 40.0
	var spine_far := -110.0
	var gantry := [Vector3(-16.0, 15.5, 8.0), Vector3(-16.0, 15.5, -36.0)]
	var boom := [Vector3(26.0, 6.0, 10.0), Vector3(52.0, 14.0, -90.0)]
	_node(null, "Station", Transform3D.IDENTITY, _mesh("Station", func(b: Builder) -> void:
		b.tube("Hull", Vector3(0, spine_y, 34.0), Vector3(0, spine_y, spine_far), 2.4, 12)
		for k in 8:
			var zr := 30.0 - 18.0 * k
			b.tube("Hull", Vector3(0, spine_y, zr - 0.6), Vector3(0, spine_y, zr + 0.6), 3.4, 12)
		b.box("Hull", _at(Vector3(0, spine_y, 40.0)), Vector3(14.0, 10.0, 12.0), 1.0, 0.6)
		b.box("Hull", _at(Vector3(0, spine_y, spine_far - 3.0)), Vector3(9.0, 8.0, 8.0), 1.0, 0.6)
		b.tube("Hull", Vector3(0, spine_y + 5.0, 40.0), Vector3(0, 66.0, 40.0), 1.6, 12)
		# The gantry: its girder, end blocks and hangers up to the spine.
		var a: Vector3 = gantry[0]
		var c: Vector3 = gantry[1]
		b.box("Hull", _at((a + c) * 0.5 + Vector3(0, 0.6, 0)), Vector3(2.4, 1.2, a.z - c.z), 1.0, 0.6)
		for end: Vector3 in [a, c]:
			b.box("Hull", _at(end + Vector3(0, 0.6, 0)), Vector3(3.4, 2.2, 1.6), 1.0, 0.6)
		for zh: float in [6.0, -14.0, -34.0]:
			b.strut("Hull", Vector3(-15.0, 16.6, zh), Vector3(-1.8, spine_y - 1.0, zh), 0.8)
			b.box("Hull", _at(Vector3(-1.8, spine_y - 1.4, zh)), Vector3(1.4, 1.4, 1.4), 1.0, 0.7)
		# The boom from its root on the spine's back module out to its tip block.
		var r: Vector3 = boom[0]
		var t: Vector3 = boom[1]
		b.tube("Hull", r, t, 0.8, 10)
		b.strut("Hull", Vector3(5.0, spine_y - 3.0, 36.0), r, 1.2)
		b.box("Hull", _at(r), Vector3(3.0, 3.0, 3.0), 1.0, 0.6)
		b.box("Hull", _at(t), Vector3(2.6, 2.6, 2.6), 1.0, 0.6)))
	_berth_freighter()
	_berth_arms(gantry)
	_berth_wing(boom)
	_berth_collar()
	_node(null, "Wheel", _at(Vector3(0, 70.0, 40.0)), _mesh("Wheel", func(b: Builder) -> void:
		var flat := Basis(Vector3.RIGHT, PI * 0.5)
		b.thick_ring("Hull", Transform3D(flat, Vector3.ZERO), 26.0, 32.0, 5.0, 64)
		b.tube("Hull", Vector3(0, -4.0, 0), Vector3(0, 3.6, 0), 4.0, 16)
		for k in 6:
			var a := TAU * float(k) / 6.0
			b.tube("Hull", Vector3(cos(a), 0, sin(a)) * 3.8, Vector3(cos(a), 0, sin(a)) * 26.2, 0.9, 8)
		for k in 48:
			var a := TAU * (float(k) + 0.5) / 48.0
			b.box("Window", Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * 26.0 + Vector3(0, -0.6, 0)),
				Vector3(0.1, 1.4, 2.0), 1.0, 1.0)
			b.box("Window", Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a), 0, sin(a)) * 26.0 + Vector3(0, 1.2, 0)),
				Vector3(0.1, 0.8, 2.0), 1.0, 1.0)))
	var sight := SightLine.EYE
	var down := Vector3(-sin(deg_to_rad(35.0)) * cos(deg_to_rad(55.0)), -sin(deg_to_rad(55.0)),
		-cos(deg_to_rad(35.0)) * cos(deg_to_rad(55.0)))
	_node(null, "Planet", _at(sight + down * 420.0), _mesh("Planet", func(b: Builder) -> void:
		b.sphere("World", Transform3D.IDENTITY, 180.0, 48, 24)))
	var deck_lamp := _mesh("DeckLamp", func(b: Builder) -> void:
		b.box("Lamp", _at(Vector3(0, 0.06, 0)), Vector3(0.3, 0.12, 2.0), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		for k in 10:
			_node(null, "DeckLamp_%s%d" % ["L" if side < 0.0 else "R", k], _at(Vector3(7.4 * side, deck, 18.0 - 4.4 * k)), deck_lamp)
	var spine_lamp := _mesh("SpineLamp", func(b: Builder) -> void:
		b.box("Lamp", _at(Vector3(0, -2.45, 0)), Vector3(1.0, 0.12, 6.0), 1.0, 1.0))
	for k in 14:
		_node(null, "SpineLamp_%02d" % k, _at(Vector3(0, spine_y, 21.0 - 9.0 * k)), spine_lamp)
	var beacon := _mesh("Beacon", func(b: Builder) -> void:
		b.ball("Lamp", Transform3D.IDENTITY, 0.7)
		b.glow("Bloom", Transform3D.IDENTITY, 6.0))
	var beacons := [boom[1] + Vector3(0, 1.9, 0), gantry[0] + Vector3(0, 2.2, 0), gantry[1] + Vector3(0, 2.2, 0),
		Vector3(0, spine_y + 4.8, 40.0), Vector3(0, spine_y + 4.6, spine_far - 3.0), Vector3(0, 74.4, 40.0)]
	for k in beacons.size():
		_node(null, "Beacon_%d" % k, _at(beacons[k]), beacon)
	var sidecar := {
		"format": 1, "name": "Berth", "author": "Kenbu",
		"about": "A station's berth in orbit: robot arms weld a freighter with the lasers, a solar wing tilts with the bands.",
		"scene": "scene.glb", "preview": "preview.png", "keep": [], "focal_size": 28.0,
		"atmosphere": {"background": "#03040a", "zenith": "#010206", "haze": "#0a0f1e", "fog": [260.0, 1400.0],
			"floor": false, "floor_react": 0.0, "clear_cone": true},
		"materials": {
			"Deck": {"kind": "body", "tone": "#0d0f14", "rim_color": "#1c2434", "rim": 0.2, "spill": 0.0},
			"Hull": {"kind": "body", "tone": "#262a33", "rim_color": "#7c8aa8", "rim": 0.45, "spill": 0.05},
			"Plate": {"kind": "body", "tone": "#1e2028", "rim_color": "#606a80", "rim": 0.35, "spill": 0.04},
			"World": {"kind": "body", "tone": "#0e2440", "rim_color": "#6fb8ff", "rim": 0.9, "spill": 0.08, "fog_end": 3000.0},
			"Lamp": {"kind": "light", "gain": 1.5, "rest": "#0b0d14"},
			"Window": {"kind": "light", "gain": 1.2, "rest": "#141008"},
			"Cell": {"kind": "panel", "tone": "#0e1428", "rim_color": "#3a5080", "rim": 0.3, "gain": 0.8, "rest": "#080a14"},
			"Ray": {"kind": "beam", "gain": 0.35, "taper": 1.2},
			"Bloom": {"kind": "glow", "gain": 0.3},
		},
		"parts": [
			{"nodes": "Pier", "part": "Shell"},
			{"nodes": "Station", "part": "Decor"},
			{"nodes": "Freighter", "part": "Decor"},
			{"nodes": "Planet", "part": "Moon",
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 0.4,
					"idle": {"source": "clock", "gain": 0.25}}]},
			{"nodes": "Wheel", "part": "Fans", "light": {"type": 0},
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 4.0,
					"idle": {"source": "clock", "gain": 2.0}}]},
			{"nodes": "DeckLamp_*", "part": "Strips", "light": {"type": 4, "order": "near"}},
			{"nodes": "SpineLamp_*", "part": "Strips", "light": {"type": 4, "order": "near"}},
			{"nodes": "Port_*", "part": "Strips", "light": {"type": [6, 7], "order": "near"}},
			{"nodes": "Beacon_*", "part": "Strips", "light": {"type": 3},
				"drives": [{"channel": "light", "source": "bar_phase", "shape": "sin", "range": [0.3, 1.2], "spread": 0.17}]},
			{"nodes": "Turret_*", "part": "BladesLeft",
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "laser:left", "gain": 0.0028, "shape": "sin",
					"range": [-25.0, 25.0], "spring": 0.25, "max_rate": 60.0,
					"idle": {"source": "clock", "gain": 0.02, "spread": 0.3, "shape": "sin", "range": [-8.0, 8.0]}}]},
			{"nodes": "Upper_*", "part": "BladesLeft",
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "beat_phase", "shape": "sin", "spread": 0.25,
					"range": [-10.0, 10.0], "spring": 0.15,
					"idle": {"source": "clock", "gain": 0.03, "spread": 0.3, "shape": "sin", "range": [-5.0, 5.0]}}]},
			{"nodes": "Fore_*", "part": "BladesLeft", "light": {"type": 2, "order": "near"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "bass", "range": [-8.0, 12.0], "spring": 0.12,
					"idle": {"source": "clock", "gain": 0.04, "spread": 0.3, "shape": "sin", "range": [0.0, 8.0]}}]},
			{"nodes": "Panel_*", "part": "Spectrum", "light": {"type": [10, 11], "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "band:spread", "range": [-4.0, 28.0],
					"spring": 0.1, "idle": {"source": "clock", "gain": 0.04, "spread": 0.04, "shape": "sin",
						"range": [0.0, 10.0]}}]},
			{"nodes": "Collar", "part": "Halo", "rings": true, "light": {"type": 1},
				"drives": [
					{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 0.08, "max_rate": 6.0, "spring": 0.5,
						"idle": {"source": "clock", "gain": 0.6}},
					{"channel": "translate", "axis": [0, 0, 1], "source": "ring:zoom", "gain": 2.0, "clamp": true,
						"range": [0.0, 30.0], "spring": 1.0},
				]},
			{"nodes": "Clamp_*", "part": "Halo", "light": {"type": 1},
				"drives": [{"channel": "translate", "axis": [0, 1, 0], "source": "ring:zoom", "gain": 0.5, "clamp": true,
					"range": [0.0, 4.0], "spring": 0.5}]},
		],
	}
	return {"root": _root, "sidecar": sidecar}


## The freighter alongside: a long hull flaring to its engine section, ribbed, a bridge tower on
## top, rows of port lights down the side facing the pier.
func _berth_freighter() -> void:
	var x := -80.0
	var y := -8.0
	_node(null, "Freighter", Transform3D.IDENTITY, _mesh("Freighter", func(b: Builder) -> void:
		var stations := [[44.0, 4.0], [30.0, 16.0], [18.0, 22.0], [-100.0, 22.0], [-124.0, 27.0], [-136.0, 27.0], [-140.0, 16.0]]
		for k in stations.size() - 1:
			var a: Array = stations[k]
			var c: Array = stations[k + 1]
			b.tube("Plate", Vector3(x, y, a[0]), Vector3(x, y, c[0]), a[1], 24, c[1])
		var zr := 14.0
		while zr > -98.0:
			b.torus("Hull", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x, y, zr)), 22.2, 0.7, 48, 6)
			zr -= 12.0
		b.box("Hull", _at(Vector3(x - 4.0, y + 26.0, -110.0)), Vector3(16.0, 10.0, 14.0), 1.0, 0.6)
		b.box("Hull", _at(Vector3(x - 4.0, y + 21.0, -110.0)), Vector3(8.0, 4.0, 8.0), 0.8, 0.6)
		for k in 4:
			var a := TAU * float(k) / 4.0 + PI * 0.25
			b.tube("Hull", Vector3(x + cos(a) * 14.0, y + sin(a) * 14.0, -140.0), Vector3(x + cos(a) * 14.0, y + sin(a) * 14.0, -150.0), 5.0, 16, 7.0)))
	var port := _mesh("Port", func(b: Builder) -> void:
		b.box("Window", _at(Vector3.ZERO), Vector3(0.2, 0.9, 1.6), 1.0, 1.0))
	var n := 0
	for row: float in [-0.35, 0.0, 0.35]:
		var zp := 12.0
		while zp > -96.0:
			var p := Vector3(x + cos(row) * 22.05, y + sin(row) * 22.05, zp)
			_node(null, "Port_%03d" % n, _at(p, Basis(Vector3.BACK, row)), port)
			n += 1
			zp -= 6.0


## Three robot arms on the gantry: each a turret slewing on its bearing under the girder, an upper
## arm on its shoulder, a forearm on its elbow, and a welding head throwing its beam at the hull.
func _berth_arms(gantry: Array) -> void:
	var turret := _mesh("Turret", func(b: Builder) -> void:
		b.cylinder("Hull", Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0)), 1.3, 0.6, 16, 1.0, 0.7)
		b.box("Hull", _at(Vector3(0, -1.4, 0)), Vector3(1.6, 1.4, 1.8), 1.0, 0.6)
		_boss(b, "Hull", Vector3(0, -2.0, 0), Vector3.BACK, 0.8, 2.2))
	var upper := _mesh("Upper", func(b: Builder) -> void:
		for z: float in [-0.6, 0.6]:
			b.strut("Hull", Vector3(0, 0, z), Vector3(-4.0, -5.0, z), 0.45, 1.0, 0.7)
		_boss(b, "Hull", Vector3(-4.0, -5.0, 0), Vector3.BACK, 0.7, 1.8))
	var fore := _mesh("Fore", func(b: Builder) -> void:
		b.strut("Hull", Vector3.ZERO, Vector3(-5.0, -1.0, 0), 0.6, 1.0, 0.7)
		b.box("Hull", _at(Vector3(-5.3, -1.06, 0)), Vector3(1.2, 1.2, 1.2), 1.0, 0.7)
		b.tube("Hull", Vector3(-5.9, -1.18, 0), Vector3(-7.0, -1.4, 0), 0.35, 10, 0.15)
		b.ball("Lamp", Transform3D(Basis.IDENTITY, Vector3(-7.05, -1.41, 0)), 0.3)
		b.glow("Bloom", Transform3D(Basis.IDENTITY, Vector3(-7.2, -1.44, 0)), 5.0)
		b.beam("Ray", Transform3D(_facing(Vector3(-1.0, -0.2, 0)), Vector3(-7.1, -1.42, 0)), 44.0, 1.6))
	var a: Vector3 = gantry[0]
	var c: Vector3 = gantry[1]
	for k in 3:
		var at := a.lerp(c, (float(k) + 0.5) / 3.0)
		var name := "%d" % (k + 1)
		var t := _node(null, "Turret_" + name, _at(at), turret)
		var u := _node(t, "Upper_" + name, _at(Vector3(0, -2.0, 0)), upper)
		_node(u, "Fore_" + name, _at(Vector3(-4.0, -5.0, 0)), fore)
		_attach("Turret_" + name, Vector3.ZERO, "Station", AABB(at + Vector3(-1.2, -0.2, -1.2), Vector3(2.4, 1.4, 2.4)))
		_attach("Upper_" + name, Vector3.ZERO, "Turret_" + name, AABB(Vector3(-0.5, -2.4, -1.2), Vector3(1.0, 0.8, 2.4)))
		_attach("Fore_" + name, Vector3.ZERO, "Upper_" + name, AABB(Vector3(-4.5, -5.5, -1.0), Vector3(1.0, 1.0, 2.0)))


## The solar wing: panels in pairs either side of the boom on hinges along it, tilting together.
func _berth_wing(boom: Array) -> void:
	var r: Vector3 = boom[0]
	var t: Vector3 = boom[1]
	var dir := (t - r).normalized()
	var xb := dir.cross(Vector3.UP).normalized()
	var zb := -dir
	var basis := Basis(xb, zb.cross(xb), zb)
	var panel := _mesh("Panel", func(b: Builder) -> void:
		_boss(b, "Hull", Vector3.ZERO, Vector3.BACK, 0.5, 6.4)
		b.strut("Hull", Vector3(0.4, 0, 0), Vector3(1.4, 0, 0), 0.3)
		for face: float in [1.0, -1.0]:
			b.quad("Cell", Vector3(1.4, 0.05 * face, 3.2), Vector3(13.0, 0.05 * face, 3.2), Vector3(13.0, 0.05 * face, -3.2),
				Vector3(1.4, 0.05 * face, -3.2), Vector3(0, face, 0), PackedColorArray([Color(1, 1, 1), Color(0.7, 0.7, 0.7),
					Color(0.7, 0.7, 0.7), Color(1, 1, 1)]))
		b.box("Hull", _at(Vector3(13.1, 0, 0)), Vector3(0.3, 0.3, 6.6), 1.0, 0.7))
	var length := (t - r).length()
	var n := 0
	var s := 6.0
	while s < length - 4.0:
		var at := r + dir * s
		for side: float in [1.0, -1.0]:
			var turn := basis if side > 0.0 else basis * Basis(Vector3.BACK, PI)
			var name := "%02d" % n
			_node(null, "Panel_" + name, Transform3D(turn, at + turn.x * 0.8), panel)
			_attach("Panel_" + name, Vector3.ZERO, "Station", AABB(at - Vector3(1.6, 1.6, 1.6), Vector3(3.2, 3.2, 3.2)))
			n += 1
		s += 7.2


## The docking collar far ahead: a ring with lamps round its face, its hole holding the whole view
## down the lanes; clamps on pistons out of sleeves round its rim reach out on zooms.
func _berth_collar() -> void:
	var z := -200.0
	var frame := _frame_radius(z - 2.0, false)
	var inner := maxf(94.0, frame.y)
	var outer := inner + 6.0
	var clamps := 8
	_node(null, "Collar", _at(Vector3(0, frame.x, z)), _mesh("Collar", func(b: Builder) -> void:
		b.thick_ring("Hull", Transform3D.IDENTITY, inner, outer, 4.0, 160)
		b.thick_ring("Plate", Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.4)), inner + 1.0, outer - 1.0, 0.8, 160)
		for k in 60:
			var a := TAU * float(k) / 60.0
			b.box("Lamp", Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * (inner + 0.6) + Vector3(0, 0, 2.9)),
				Vector3(0.8, 1.6, 0.1), 1.0, 1.0)
		for k in clamps:
			var a := TAU * (float(k) + 0.5) / float(clamps)
			var d := Vector3(cos(a), sin(a), 0)
			_sleeve(b, "Hull", d * outer, d * (outer + 6.0), 1.1)
			b.tube("Hull", d * (outer + 6.0), d * (outer + 6.4), 1.5, 14)))
	var clamp := _mesh("Clamp", func(b: Builder) -> void:
		b.tube("Plate", Vector3(0, 0.5, 0), Vector3(0, 9.5, 0), 0.6, 10)
		b.box("Hull", _at(Vector3(0, 10.2, 0)), Vector3(5.0, 1.6, 4.4), 1.0, 0.6)
		for x: float in [-2.2, 2.2]:
			b.box("Hull", _at(Vector3(x, 11.6, 0)), Vector3(0.6, 1.6, 4.0), 1.0, 0.7)
		b.box("Lamp", _at(Vector3(0, 11.05, 0)), Vector3(3.4, 0.12, 3.0), 1.0, 1.0))
	var collar := _root.get_node("Collar") as Node3D
	for k in clamps:
		var a := TAU * (float(k) + 0.5) / float(clamps)
		var d := Vector3(cos(a), sin(a), 0)
		var name := "%d" % k
		_node(collar, "Clamp_" + name, _at(d * outer, Basis(Vector3.BACK, a - PI * 0.5)), clamp)
		var lo := d * (outer - 0.2)
		var hi := d * (outer + 6.2)
		var box := AABB(lo, Vector3.ZERO).expand(hi).grow(1.0)
		_attach("Clamp_" + name, Vector3(0, 0.5, 0), "Collar", box)
