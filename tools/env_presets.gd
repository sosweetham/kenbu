## Writes Kenbu's environment presets (docs/ARCHITECTURE.md, "Environment presets"): for each, its
## glTF scene (scene.glb), its sidecar (preset.json) and a scene.glb.import that keeps Godot's editor
## from importing the scene, into res://assets/environments/<id>/ (or `--out <dir>`). Everything is
## built from parametric shapes (tools/env_builder.gd) with fixed numbers, so a run writes the same
## presets every time. Written with Godot 4.7.2; commit what it writes with it.
##   godot --headless --xr-mode off --path . --script res://tools/env_presets.gd -- [id ...] [--out <dir>]
##
## World space as the game's: metres, Y up, -Z ahead of the player, whose feet are at the origin on
## a stand above the ground (GROUND, game/world.gd GROUND_DROP). A node's origin is its pivot.
extends SceneTree

const Builder = preload("res://tools/env_builder.gd")

const IDS: PackedStringArray = ["orrery", "foundry", "shutterfield", "semaphore"]
const OUT: String = "res://assets/environments"
const GROUND: float = -10.0

var _root: Node3D = null
var _meshes: Dictionary = {}


func _initialize() -> void:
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
	for id in ids:
		if not id in IDS:
			push_error("no preset %s" % id)
			quit(2)
			return
		var made: Dictionary = call("_" + id)
		var err := write(out.path_join(id), made.root, made.sidecar)
		made.root.free()
		if err != OK:
			push_error("could not write %s: %s" % [id, error_string(err)])
			quit(1)
			return
		print("wrote ", out.path_join(id))
	quit(0)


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


static func _at(origin: Vector3, basis: Basis = Basis.IDENTITY) -> Transform3D:
	return Transform3D(basis, origin)


## A basis whose -Z looks along `forward`.
static func _facing(forward: Vector3) -> Basis:
	return Basis.looking_at(forward.normalized(), Vector3.UP if absf(forward.normalized().y) < 0.98 else Vector3.BACK)


static func _deg(x: float, y: float, z: float) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(x), deg_to_rad(y), deg_to_rad(z)))


# --- Orrery ---------------------------------------------------------------------------------------

## A great armillary sphere far ahead: gimbal hoops around a dark core with a lit equator, each
## turning about its own tilted diameter on the map's ring events; survey telescopes sweep rays
## beside the runway, planets orbit on arms, a dial of the music's bands rings the sphere, and an
## ecliptic of lamp teeth circles the stand on the ground.
func _orrery() -> Dictionary:
	_begin()
	var centre := Vector3(0.0, 58.0, -235.0)
	var core := _mesh("Core", func(b: Builder) -> void:
		b.ball("Frame", Transform3D.IDENTITY, 13.0, 0.9)
		b.torus("Lamp", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 13.4, 0.7, 64, 6)
		b.torus("Lamp", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 5.6, 0)), 12.2, 0.3, 64, 4)
		b.torus("Lamp", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, -5.6, 0)), 12.2, 0.3, 64, 4))
	var core_node := _node(null, "Core", _at(centre), core)
	_node(core_node, "CoreGlow", _at(Vector3(0, 0, -6)), _mesh("CoreGlow", func(b: Builder) -> void:
		b.glow("Bloom", Transform3D.IDENTITY, 1.0)))
	core_node.get_node("CoreGlow").scale = Vector3(150, 150, 150)
	var hoop := _mesh("Hoop", func(b: Builder) -> void:
		b.torus("Frame", Transform3D.IDENTITY, 1.0, 0.016, 96, 6)
		for q in 4:
			var mid := PI * 0.25 + PI * 0.5 * float(q)
			b.torus("Lamp", Transform3D.IDENTITY, 1.0, 0.021, 18, 6, mid - 0.5, mid + 0.5)
		for t in 24:
			var a := TAU * float(t) / 24.0
			b.box("Frame", Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0.0)),
				Vector3(0.05, 0.012, 0.06), 1.0, 0.7))
	var radii := [27.0, 35.0, 43.0, 51.0, 60.0, 69.0]
	var tilts := [[78.0, 0.0], [62.0, 38.0], [40.0, -52.0], [20.0, 71.0], [8.0, -24.0], [90.0, 90.0]]
	for k in radii.size():
		var tilt: Array = tilts[k]
		var basis := _deg(tilt[0], tilt[1], 0.0) * Basis.from_scale(Vector3.ONE * float(radii[k]))
		_node(null, "Hoop_%d" % (k + 1), _at(centre, basis), hoop)
	var spoke := _mesh("Spoke", func(b: Builder) -> void:
		b.beam("Ray", Transform3D.IDENTITY, 1.0, 1.1))
	for k in 8:
		var a := TAU * (float(k) + 0.5) / 8.0
		var outward := Vector3(cos(a), sin(a), 0.0)
		_node(null, "Spoke_%d" % (k + 1), _at(centre + outward * 14.0 + Vector3(0, 0, 2.0),
			_facing(outward) * Basis.from_scale(Vector3(3.5, 3.5, 92.0))), spoke)
	var tick := _mesh("Tick", func(b: Builder) -> void:
		b.box("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 2.5, 0)), Vector3(1.3, 5.0, 0.5), 1.0, 0.5))
	for k in 64:
		var a := TAU * float(k) / 64.0 + PI * 0.5
		_node(null, "Tick_%02d" % k, _at(centre + Vector3(cos(a), sin(a), 0.0) * 80.0 + Vector3(0, 0, -6),
			Basis(Vector3.BACK, a - PI * 0.5)), tick)
	_node(null, "Plinth", _at(Vector3(centre.x, GROUND, centre.z)), _mesh("Plinth", func(b: Builder) -> void:
		b.box("Frame", Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0)), Vector3(44, 3, 44), 0.8, 0.4)
		b.box("Frame", Transform3D(Basis.IDENTITY, Vector3(0, 3.8, 0)), Vector3(30, 1.6, 30), 0.9, 0.6)
		b.cylinder("Frame", Transform3D(Basis.IDENTITY, Vector3(0, 4.6, 0)), 3.0, centre.y - GROUND - 18.0, 12,
			0.9, 0.5, 1.4)
		b.annulus("Lamp", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 3.02, 0)), 18.0, 18.8, 64)))
	# Telescopes on tripods beside the runway.
	var tripod := _mesh("Tripod", func(b: Builder) -> void:
		for leg in 3:
			var a := TAU * float(leg) / 3.0 + 0.3
			b.strut("Frame", Vector3(cos(a) * 3.2, -6.0, sin(a) * 3.2), Vector3(0, -0.4, 0), 0.35)
		b.cylinder("Frame", Transform3D(Basis.IDENTITY, Vector3(0, -0.6, 0)), 0.8, 0.6, 10, 1.0, 0.7))
	var yoke := _mesh("Yoke", func(b: Builder) -> void:
		b.box("Frame", Transform3D(Basis.IDENTITY, Vector3(0, 0.2, 0)), Vector3(2.8, 0.4, 1.2))
		for side: float in [-1.0, 1.0]:
			b.box("Frame", Transform3D(Basis.IDENTITY, Vector3(1.3 * side, 1.2, 0)), Vector3(0.3, 2.0, 0.9)))
	var tube := _mesh("Tube", func(b: Builder) -> void:
		b.cylinder("Frame", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0, 3.0)), 0.95, 9.0, 14, 1.0, 0.55,
			1.15)
		b.torus("Frame", Transform3D(Basis.IDENTITY, Vector3(0, 0, -6.0)), 1.15, 0.12, 24, 4)
		b.annulus("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 0, -6.02)), 0.0, 1.05, 24, 0.0, TAU, false)
		b.glow("Bloom", Transform3D(Basis.IDENTITY, Vector3(0, 0, -6.3)), 7.0)
		b.beam("Ray", Transform3D(Basis.IDENTITY, Vector3(0, 0, -6.1)), 190.0, 1.6))
	var zs := [-26.0, -54.0, -82.0]
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in zs.size():
			var mount := _node(null, "Mount_%s%d" % [letter, k + 1], _at(Vector3(24.0 * side, GROUND + 6.4, zs[k])), tripod)
			var scope := _node(mount, "Scope_%s%d" % [letter, k + 1], _at(Vector3.ZERO, _deg(0.0, 12.0 * side, 0.0)), yoke)
			_node(scope, "Tube_%s%d" % [letter, k + 1], _at(Vector3(0, 1.4, 0), _deg(24.0 + 4.0 * k, 0.0, 0.0)), tube)
	# The ecliptic: lamp teeth inlaid in a groove circling the stand.
	var tooth := _mesh("Tooth", func(b: Builder) -> void:
		b.box("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 0.12, 0)), Vector3(0.5, 0.24, 1.6), 1.0, 0.6))
	for k in 96:
		var a := TAU * float(k) / 96.0
		_node(null, "Tooth_%02d" % k, _at(Vector3(sin(a) * 34.0, GROUND, -cos(a) * 34.0), Basis(Vector3.UP, -a)), tooth)
	_node(null, "Groove", _at(Vector3(0, GROUND + 0.03, 0)), _mesh("Groove", func(b: Builder) -> void:
		b.annulus("Frame", Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3.ZERO), 32.6, 35.4, 96, 0.0, TAU, false)))
	# Planets on orbiting arms, one either side.
	var planet := _mesh("Planet", func(b: Builder) -> void:
		b.strut("Frame", Vector3.ZERO, Vector3(24.0, 0, 0), 0.8)
		b.cylinder("Frame", Transform3D(Basis.IDENTITY, Vector3(0, -1.8, 0)), 2.0, 3.6, 10)
		b.ball("Frame", Transform3D(Basis.IDENTITY, Vector3(26.0, 0, 0)), 6.5, 0.9)
		b.torus("Lamp", Transform3D(_deg(70.0, 0.0, 20.0), Vector3(26.0, 0, 0)), 10.5, 0.35, 64, 4)
		b.ball("Lamp", Transform3D(Basis.IDENTITY, Vector3(-4.0, 0, 0)), 1.8))
	var column := _mesh("Column", func(b: Builder) -> void:
		b.cylinder("Frame", Transform3D.IDENTITY, 1.0, 1.0, 10, 0.8, 0.4))
	for side: float in [-1.0, 1.0]:
		var pivot := Vector3(84.0 * side, 30.0, -170.0)
		_node(null, "Orbit_%s" % ("L" if side < 0.0 else "R"), _at(pivot, Basis(Vector3.UP, PI if side > 0.0 else 0.0)),
			planet)
		_node(null, "Pillar_%s" % ("L" if side < 0.0 else "R"), _at(Vector3(pivot.x, GROUND, pivot.z),
			Basis.from_scale(Vector3(1.4, pivot.y - GROUND - 1.8, 1.4))), column)
	var sidecar := {
		"format": 1, "name": "Orrery", "author": "Kenbu",
		"about": "An armillary sphere whose hoops turn on the map's ring events; telescopes sweep rays with its lasers.",
		"scene": "scene.glb", "preview": "preview.png", "keep": ["aurora", "motes"], "focal_size": 140.0,
		"atmosphere": {"background": "#070914", "zenith": "#03040b", "haze": "#151b38", "fog": [45.0, 330.0],
			"floor_line": "#1a2048", "floor_base": "#05060e"},
		"materials": {
			"Frame": {"kind": "body", "tone": "#191c2c", "rim_color": "#3a4890", "rim": 0.55, "spill": 0.05},
			"Lamp": {"kind": "light", "gain": 1.7},
			"Ray": {"kind": "beam", "gain": 0.5},
			"Bloom": {"kind": "glow", "gain": 0.2},
		},
		"parts": [
			{"nodes": "Core", "part": "Moon", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "scale", "source": "bass", "range": [1.0, 1.1], "flash": true, "spring": 0.08}]},
			{"nodes": "Hoop_*", "part": "Halo", "rings": true, "light": {"type": 1},
				"drives": [
					{"channel": "rotate", "axis": [0, 1, 0], "source": "ring:spin", "ratio": "alternate", "max_rate": 45.0,
						"spring": 0.25, "idle": {"source": "clock", "gain": 3.0, "ratio": "alternate"}},
					{"channel": "scale", "source": "ring:zoom", "gain": 0.45, "offset": 1.0, "spring": 0.5},
				]},
			{"nodes": "Spoke_*", "part": "Fans", "light": {"type": 0},
				"drives": [{"channel": "scale", "axis": [0, 0, 1], "source": "mids", "range": [0.55, 1.25], "spring": 0.1,
					"idle": {"source": "clock", "gain": 0.05, "spread": 0.125, "shape": "sin", "range": [0.5, 0.8]}}]},
			{"nodes": "Tick_*", "part": "Spectrum", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "scale", "axis": [0, 1, 0], "source": "band:spread", "range": [0.25, 2.6],
					"spring": 0.06, "idle": {"source": "clock", "gain": 0.12, "spread": 0.03125, "shape": "sin",
						"range": [0.25, 0.7]}}]},
			{"nodes": "Mount_*", "part": "BladesLeft|BladesRight"},
			{"nodes": "Scope_*", "part": "BladesLeft|BladesRight",
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "laser", "gain": 0.002778, "shape": "sin",
					"range": [-28.0, 28.0], "mirror": "x", "spring": 0.15, "max_rate": 120.0,
					"idle": {"source": "clock", "gain": 0.04, "spread": 0.17, "shape": "sin", "range": [-14.0, 14.0]}}]},
			{"nodes": "Tube_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "pulse", "range": [0.0, 5.0], "flash": true,
					"spring": 0.12}]},
			{"nodes": "Tooth_*", "part": "Strips", "light": {"type": 4},
				"drives": [{"channel": "light", "source": "bar_phase", "spread": 0.0416667, "shape": "sin",
					"range": [0.3, 1.5]}]},
			{"nodes": "Orbit_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7]},
				"drives": [
					{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 9.0, "mirror": "x"},
					{"channel": "rotate", "axis": [0, 1, 0], "source": "mids", "gain": 40.0, "integrate": true, "mirror": "x"},
				]},
			{"nodes": "Pillar_*", "part": "ShardsLeft|ShardsRight"},
			{"nodes": "Plinth", "part": "Decor"},
			{"nodes": "Groove", "part": "Strips"},
		],
	}
	return {"root": _root, "sidecar": sidecar}


# --- Foundry --------------------------------------------------------------------------------------

## A roofless night forge yard: hydraulic presses flank the runway and slam on the beat, gantry
## cranes run lamp trolleys whose lamps swing with the lasers, a train of meshing flywheels turns on
## the ring events in front of furnace slats that rise with the music's bands, and molten channels
## run beside the runway.
func _foundry() -> Dictionary:
	_begin()
	var frame := _mesh("PressFrame", func(b: Builder) -> void:
		for x: float in [-4.2, 4.2]:
			b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(x, 8.0, 0)), Vector3(1.8, 16.0, 2.6), 0.9, 0.45)
			b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(x, 0.6, 0)), Vector3(2.8, 1.2, 3.6), 0.7, 0.4)
		b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(0, 15.4, 0)), Vector3(11.0, 2.4, 3.4), 1.0, 0.6)
		b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(0, 1.1, 0)), Vector3(7.6, 2.2, 4.0), 0.8, 0.45)
		b.box("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 2.25, 0)), Vector3(5.2, 0.12, 3.0), 1.0, 1.0)
		b.box("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 16.65, 0)), Vector3(9.0, 0.1, 0.4), 1.0, 1.0))
	var ram := _mesh("Ram", func(b: Builder) -> void:
		b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(0, 1.8, 0)), Vector3(5.0, 3.6, 3.2), 1.0, 0.5)
		b.cylinder("Iron", Transform3D(Basis.IDENTITY, Vector3(0, 3.6, 0)), 0.65, 10.0, 10, 0.9, 0.7)
		b.box("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), Vector3(5.15, 0.35, 3.35), 1.0, 1.0)
		b.box("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 0.04, 0)), Vector3(4.6, 0.08, 2.8), 0.6, 0.6))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in 6:
			var press := _node(null, "Press_%s%d" % [letter, k + 1],
				_at(Vector3(25.0 * side, GROUND, -22.0 - 18.0 * k), Basis(Vector3.UP, PI * 0.5)), frame)
			_node(press, "Ram_%s%d" % [letter, k + 1], _at(Vector3(0, 2.3, 0)), ram)
	# Flywheels on the horizon, meshing, with idler gears beneath them.
	var wheel := _mesh("Flywheel", func(b: Builder) -> void:
		b.gear("Iron", Transform3D.IDENTITY, 36, 17.5, 20.8, 23.2, 3.2)
		for k in 6:
			var a := TAU * float(k) / 6.0
			b.strut("Iron", Vector3(cos(a), sin(a), 0) * 4.0, Vector3(cos(a), sin(a), 0) * 17.8, 1.8, 0.8, 0.8)
		b.cylinder("Iron", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 2.4)), 4.2, 4.8, 16, 1.0, 0.7)
		b.annulus("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.65)), 14.6, 16.0, 64)
		b.annulus("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.45)), 1.8, 2.6, 16))
	for k in 5:
		_node(null, "Wheel_%d" % (k + 1), _at(Vector3(-88.0 + 44.0 * k, 30.0, -232.0), Basis(Vector3.BACK, 0.05 * k)), wheel)
	var idler := _mesh("Idler", func(b: Builder) -> void:
		b.gear("Iron", Transform3D.IDENTITY, 16, 5.0, 7.6, 9.6, 2.4)
		b.annulus("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.25)), 5.4, 6.2, 28))
	for k in 4:
		_node(null, "Idler_%d" % (k + 1), _at(Vector3(-66.0 + 44.0 * k, 0.5, -229.0)), idler)
	# Furnace slats behind the wheels, as tall as the music's bands.
	var slat := _mesh("Slat", func(b: Builder) -> void:
		b.box("Furnace", Transform3D(Basis.IDENTITY, Vector3(0, 0.5, 0)), Vector3(1.0, 1.0, 1.0), 1.0, 0.35))
	for k in 30:
		_node(null, "Slat_%02d" % k, _at(Vector3(-130.5 + 9.0 * k, GROUND, -262.0),
			Basis.from_scale(Vector3(7.4, 92.0, 1.5))), slat)
	_node(null, "Hearth", _at(Vector3(0, GROUND, -262.0)), _mesh("Hearth", func(b: Builder) -> void:
		b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(0, 3.0, 4.0)), Vector3(280.0, 6.0, 5.0), 0.8, 0.35)
		for k in 31:
			b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(-135.0 + 9.0 * k, 46.0, 1.5)), Vector3(1.6, 92.0, 1.6), 0.7, 0.3)))
	# Gantry cranes across the runway, each with a lamp trolley either side.
	var gantry := _mesh("Gantry", func(b: Builder) -> void:
		b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(0, 40.0, 0)), Vector3(76.0, 2.6, 3.2), 1.0, 0.6)
		b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(0, 42.0, 0)), Vector3(76.0, 1.0, 1.2), 0.9, 0.7)
		for x: float in [-37.0, 37.0]:
			b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(x, 20.0, 0)), Vector3(2.6, 40.0, 3.6), 0.9, 0.4)
			b.strut("Iron", Vector3(x, 32.0, 0), Vector3(x * 0.84, 40.0, 0), 0.9)
		b.box("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 38.65, 1.65)), Vector3(68.0, 0.18, 0.1), 0.7, 0.7))
	var trolley := _mesh("Trolley", func(b: Builder) -> void:
		b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0)), Vector3(4.4, 2.0, 4.6), 1.0, 0.55)
		b.cylinder("Iron", Transform3D(Basis.IDENTITY, Vector3(0, -1.6, 0)), 0.9, 0.6, 10))
	var lamp := _mesh("CraneLamp", func(b: Builder) -> void:
		b.strut("Iron", Vector3(0, 0, 0), Vector3(0, -9.0, 0), 0.2)
		b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(0, -9.3, 0)), Vector3(5.4, 0.7, 1.0), 1.0, 0.5)
		b.box("Hot", Transform3D(Basis.IDENTITY, Vector3(0, -9.7, 0)), Vector3(5.0, 0.12, 0.8), 1.0, 1.0)
		for x: float in [-1.8, 1.8]:
			b.beam("Ray", Transform3D(_facing(Vector3(x * 0.09, -1.0, 0.1)), Vector3(x, -9.8, 0)), 40.0, 2.0)
		b.glow("Glow", Transform3D(Basis.IDENTITY, Vector3(0, -9.9, 0)), 6.0))
	for g in 2:
		var z := -64.0 - 40.0 * g
		_node(null, "Gantry_%d" % (g + 1), _at(Vector3(0, GROUND, z)), gantry)
		for side: float in [-1.0, 1.0]:
			var letter := "L" if side < 0.0 else "R"
			var cart := _node(null, "Trolley_%s%d" % [letter, g + 1], _at(Vector3(20.0 * side, GROUND + 38.0, z)), trolley)
			_node(cart, "Lamp_%s%d" % [letter, g + 1], _at(Vector3(0, -1.8, 0)), lamp)
	# Molten channels beside the runway, in trenches.
	var channel := _mesh("Channel", func(b: Builder) -> void:
		b.box("Hot", Transform3D(Basis.IDENTITY, Vector3(0, 0.1, 0)), Vector3(1.3, 0.2, 13.2), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in 10:
			_node(null, "Channel_%s%02d" % [letter, k], _at(Vector3(7.0 * side, GROUND, -16.0 - 14.0 * k)), channel)
	_node(null, "Trenches", _at(Vector3(0, GROUND, 0)), _mesh("Trenches", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			for x: float in [5.9, 8.1]:
				b.box("Iron", Transform3D(Basis.IDENTITY, Vector3(x * side, 0.35, -84.0)), Vector3(0.7, 0.7, 144.0), 0.9, 0.5)))
	# Chimneys on the horizon with glowing mouths.
	var chimney := _mesh("Chimney", func(b: Builder) -> void:
		b.cylinder("Iron", Transform3D.IDENTITY, 6.0, 92.0, 14, 0.7, 0.3, 4.6)
		b.torus("Hot", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 92.0, 0)), 4.6, 0.6, 28, 4)
		b.glow("Glow", Transform3D(Basis.IDENTITY, Vector3(0, 95.0, 0)), 26.0))
	var tops := [[-118.0, -300.0], [-150.0, -330.0], [-182.0, -290.0], [118.0, -300.0], [150.0, -330.0], [182.0, -290.0]]
	for k in tops.size():
		_node(null, "Chimney_%d" % (k + 1), _at(Vector3(tops[k][0], GROUND, tops[k][1])), chimney)
	var sidecar := {
		"format": 1, "name": "Foundry", "author": "Kenbu",
		"about": "Presses slam on the beat, flywheels turn on ring events and furnace slats rise with the music.",
		"scene": "scene.glb", "preview": "preview.png", "keep": ["motes"], "focal_size": 160.0,
		"atmosphere": {"background": "#0c0806", "zenith": "#040203", "haze": "#2a150b", "fog": [40.0, 300.0],
			"floor_line": "#3a1c0e", "floor_base": "#0a0605"},
		"materials": {
			"Iron": {"kind": "body", "tone": "#2a211b", "rim_color": "#7a3e1a", "rim": 0.5, "spill": 0.025},
			"Hot": {"kind": "light", "gain": 1.8, "rest": "#1a0a04"},
			"Furnace": {"kind": "light", "gain": 1.35, "rest": "#140604", "fog_end": 600.0},
			"Ray": {"kind": "beam", "gain": 0.45},
			"Glow": {"kind": "glow", "gain": 0.3},
		},
		"parts": [
			{"nodes": "Press_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7], "order": "near"}},
			{"nodes": "Ram_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7], "order": "near"},
				"drives": [
					{"channel": "translate", "axis": [0, 1, 0], "source": "beat_slam", "range": [0.0, 7.0], "spread": 0.25,
						"bar_accent": 1.2,
						"idle": {"source": "clock", "gain": 0.12, "spread": 0.09, "shape": "sin", "range": [0.5, 3.5]}},
					{"channel": "light", "source": "beat_slam", "spread": 0.25, "range": [1.8, 0.55], "flash": true},
				]},
			{"nodes": "Wheel_*", "part": "Halo", "rings": true, "light": {"type": 1},
				"drives": [
					{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "ratio": "alternate", "max_rate": 40.0,
						"spring": 0.3, "idle": {"source": "clock", "gain": 4.0, "ratio": "alternate"}},
					{"channel": "translate", "axis": [0, 0, 1], "source": "ring:zoom", "gain": 30.0, "spring": 0.6},
				]},
			{"nodes": "Idler_*", "part": "SmallRings", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "ratio": -2.2, "max_rate": 90.0,
					"spring": 0.3, "idle": {"source": "clock", "gain": -8.8}}]},
			{"nodes": "Slat_*", "part": "Fans", "light": {"type": 0},
				"drives": [{"channel": "scale", "axis": [0, 1, 0], "source": "band:spread", "range": [0.22, 1.0],
					"spring": 0.07, "idle": {"source": "clock", "gain": 0.07, "spread": 0.06, "shape": "sin",
						"range": [0.2, 0.55]}}]},
			{"nodes": "Hearth", "part": "Fans"},
			{"nodes": "Gantry_*", "part": "Decor"},
			{"nodes": "Trolley_*", "part": "BladesLeft|BladesRight",
				"drives": [{"channel": "translate", "axis": [1, 0, 0], "source": "laser", "gain": 0.002778, "shape": "sin",
					"range": [-7.0, 7.0], "mirror": "x", "spring": 0.25,
					"idle": {"source": "clock", "gain": 0.05, "spread": 0.3, "shape": "sin", "range": [-4.0, 4.0]}}]},
			{"nodes": "Lamp_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "laser", "gain": 0.002778, "spread": 30.0,
					"shape": "sin", "range": [-14.0, 14.0], "spring": 0.35, "max_rate": 60.0,
					"idle": {"source": "clock", "gain": 0.11, "spread": 0.2, "shape": "sin", "range": [-6.0, 6.0]}}]},
			{"nodes": "Channel_*", "part": "Strips", "light": {"type": 4, "order": "near"},
				"drives": [{"channel": "light", "source": "bar_phase", "spread": 0.1, "shape": "sin", "range": [0.55, 1.35]}]},
			{"nodes": "Trenches", "part": "Strips"},
			{"nodes": "Chimney_*", "part": "Aurora", "light": {"type": [10, 11]},
				"drives": [{"channel": "light", "source": "treble", "range": [0.8, 1.4], "flash": true, "spring": 0.1}]},
		],
	}
	return {"root": _root, "sidecar": sidecar}


# --- Shutterfield ---------------------------------------------------------------------------------

## A field of light: two walls of louvre panels, lit on their faces and dark behind, flip in waves
## on the map's ring events and lean with the music's bands; hexagonal frames hang ahead and turn,
## a fan of rays rises from the void beyond, tiles drift above the walls and seams of light run in
## the ground.
func _shutterfield() -> Dictionary:
	_begin()
	var leaf := _mesh("Leaf", func(b: Builder) -> void:
		# A lit inset in a dark border: the vertex colour masks the panel's light.
		var dim := Color(0.06, 0.06, 0.06)
		var outer := 2.4
		var inner := 1.9
		var rings: Array = [[outer, dim], [inner, Color(0.55, 0.55, 0.55)], [0.2, Color(1, 1, 1)]]
		for r in 2:
			var a: float = rings[r][0]
			var c: float = rings[r + 1][0]
			var ca: Color = rings[r][1]
			var cc: Color = rings[r + 1][1]
			for q in 4:
				var u := Vector2(1, 1).rotated(PI * 0.5 * q)
				var v := Vector2(1, 1).rotated(PI * 0.5 * (q + 1))
				b.quad("Leaf", Vector3(u.x * a, u.y * a, 0), Vector3(v.x * a, v.y * a, 0), Vector3(v.x * c, v.y * c, 0),
					Vector3(u.x * c, u.y * c, 0), Vector3.BACK, PackedColorArray([ca, ca, cc, cc]))
		var core := 0.2
		b.quad("Leaf", Vector3(-core, -core, 0), Vector3(core, -core, 0), Vector3(core, core, 0), Vector3(-core, core, 0),
			Vector3.BACK, PackedColorArray([Color.WHITE]))
		b.box("Edge", Transform3D(Basis.IDENTITY, Vector3(0, 2.45, 0)), Vector3(4.9, 0.1, 0.12), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		var inward := Basis(Vector3.UP, -PI * 0.5 * side)
		for c in 16:
			for r in 4:
				_node(null, "Leaf_%s_c%02d_r%d" % [letter, c, r],
					_at(Vector3(46.0 * side, GROUND + 9.0 + 6.4 * r, -20.0 - 7.0 * c), inward), leaf)
		_node(null, "Frame_%s" % letter, _at(Vector3(46.0 * side, GROUND, -72.5)), _mesh("WallFrame", func(b: Builder) -> void:
			for y: float in [4.0, 34.0]:
				b.box("Rail", Transform3D(Basis.IDENTITY, Vector3(0, y, 0)), Vector3(0.7, 0.7, 114.0), 1.0, 0.6)
				b.box("Edge", Transform3D(Basis.IDENTITY, Vector3(0, y + 0.4, 0)), Vector3(0.24, 0.08, 114.0), 1.0, 1.0)
			for c in 17:
				b.box("Rail", Transform3D(Basis.IDENTITY, Vector3(0, 17.0, -56.0 + 7.0 * c)), Vector3(0.3, 34.0, 0.3), 0.9, 0.3)))
	var hex := _mesh("Hex", func(b: Builder) -> void:
		for k in 6:
			var a0 := TAU * float(k) / 6.0 + PI / 6.0
			var a1 := TAU * float(k + 1) / 6.0 + PI / 6.0
			b.strut("Edge", Vector3(cos(a0), sin(a0), 0), Vector3(cos(a1), sin(a1), 0), 0.022, 1.0, 1.0)
			b.box("Rail", Transform3D(Basis(Vector3.BACK, a0), Vector3(cos(a0), sin(a0), 0)), Vector3(0.09, 0.09, 0.09), 1.0, 0.6))
	var radii := [20.0, 26.0, 32.0, 38.0, 44.0]
	for k in radii.size():
		_node(null, "Hex_%d" % (k + 1), _at(Vector3(0, 36.0, -96.0 - 22.0 * k),
			Basis(Vector3.BACK, 0.18 * k) * Basis.from_scale(Vector3.ONE * float(radii[k]))), hex)
	var ray := _mesh("FanRay", func(b: Builder) -> void:
		b.beam("Ray", Transform3D(_facing(Vector3.UP), Vector3.ZERO), 280.0, 2.6))
	for k in 12:
		var a := (float(k) - 5.5) * 0.11
		_node(null, "Ray_%02d" % k, _at(Vector3(0, GROUND - 2.0, -250.0), Basis(Vector3.BACK, a)), ray)
	var seam := _mesh("Seam", func(b: Builder) -> void:
		b.box("Edge", Transform3D(Basis.IDENTITY, Vector3(0, 0.06, 0)), Vector3(0.28, 0.12, 12.0), 1.0, 1.0)
		b.box("Edge", Transform3D(Basis.IDENTITY, Vector3(1.6, 0.06, -5.6)), Vector3(3.2, 0.12, 0.28), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in 9:
			_node(null, "Seam_%s%d" % [letter, k], _at(Vector3(5.0 * side, GROUND, -14.0 - 14.0 * k),
				Basis(Vector3.UP, PI if side < 0.0 else 0.0)), seam)
	var tile := _mesh("Tile", func(b: Builder) -> void:
		b.box("Rail", Transform3D.IDENTITY, Vector3(3.6, 0.3, 3.6), 1.0, 0.7)
		b.box("Tile", Transform3D(Basis.IDENTITY, Vector3(0, -0.17, 0)), Vector3(3.0, 0.06, 3.0), 1.0, 1.0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in 8:
			_node(null, "Tile_%s%d" % [letter, k], _at(Vector3((48.0 + rng.randf() * 20.0) * side, 32.0 + rng.randf() * 18.0,
				-24.0 - 13.0 * k), _deg(rng.randf_range(-20, 20), rng.randf() * 90.0, rng.randf_range(-20, 20))), tile)
	var strand := _mesh("Strand", func(b: Builder) -> void:
		b.beam("Ray", Transform3D(_facing(Vector3.UP), Vector3.ZERO), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in 10:
			var a := deg_to_rad(28.0 + 5.5 * k) * side
			_node(null, "Sky_%s%02d" % [letter, k], _at(Vector3(sin(a) * 240.0, 20.0 + 6.0 * sin(k * 1.7), -cos(a) * 240.0),
				Basis.from_scale(Vector3(4.0, 110.0 + 25.0 * sin(k * 2.3), 4.0))), strand)
	var sidecar := {
		"format": 1, "name": "Shutterfield", "author": "Kenbu",
		"about": "Walls of panels flip in waves on ring events and lean with the music's bands.",
		"scene": "scene.glb", "preview": "preview.png", "keep": ["motes"], "focal_size": 62.0,
		"atmosphere": {"background": "#04060d", "zenith": "#020308", "haze": "#0e1530", "fog": [50.0, 330.0],
			"floor_line": "#152048", "floor_base": "#04050c"},
		"materials": {
			"Leaf": {"kind": "panel", "tone": "#161c30", "rim_color": "#3048a0", "rim": 0.6, "gain": 1.6},
			"Edge": {"kind": "light", "gain": 1.6},
			"Rail": {"kind": "body", "tone": "#1a2036", "rim_color": "#3a4c98", "rim": 0.5},
			"Tile": {"kind": "light", "gain": 1.3},
			"Ray": {"kind": "beam", "gain": 0.4},
			"Glow": {"kind": "glow", "gain": 0.25},
		},
		"parts": [
			{"nodes": "Leaf_*", "part": "BladesLeft|BladesRight", "rings": true, "per_ring": 4,
				"light": {"type": [2, 3], "order": "near"},
				"drives": [
					{"channel": "rotate", "axis": [0, 1, 0], "source": "ring:spin", "gain": 0.5, "mirror": "x", "spring": 0.12,
						"max_rate": 260.0,
						"idle": {"source": "bar_phase", "gain": 0.5, "spread": 0.0156, "shape": "sin", "range": [-10.0, 70.0],
							"mirror": "x"}},
					{"channel": "rotate", "axis": [0, 1, 0], "source": "band:spread", "range": [0.0, 55.0], "mirror": "x",
						"spring": 0.1, "max_rate": 200.0},
				]},
			{"nodes": "Frame_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "ids": "group"}},
			{"nodes": "Hex_*", "part": "Halo", "rings": true, "light": {"type": 1},
				"drives": [
					{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 0.333, "spring": 0.2, "max_rate": 40.0,
						"ratio": "alternate", "idle": {"source": "clock", "gain": 2.5, "ratio": "alternate"}},
					{"channel": "translate", "axis": [0, 0, -1], "source": "ring:zoom", "gain": 14.0, "ratio": "index",
						"spring": 0.5},
				]},
			{"nodes": "Ray_*", "part": "Fans", "light": {"type": 0},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "mids", "gain": 3.0, "ratio": "centered",
					"spring": 0.15, "idle": {"source": "clock", "gain": 0.06, "shape": "sin", "range": [-1.0, 1.5],
						"ratio": "centered"}}]},
			{"nodes": "Seam_*", "part": "Strips", "light": {"type": 4, "order": "near"},
				"drives": [{"channel": "light", "source": "bar_phase", "spread": 0.11, "shape": "sin", "range": [0.5, 1.4]}]},
			{"nodes": "Tile_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7]},
				"drives": [
					{"channel": "translate", "axis": [0, 1, 0], "source": "clock", "gain": 0.05, "spread": 0.13, "shape": "sin",
						"range": [-2.5, 2.5]},
					{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 6.0, "ratio": "alternate"},
				]},
			{"nodes": "Sky_*", "part": "Aurora", "light": {"type": [10, 11]},
				"drives": [{"channel": "light", "source": "treble", "range": [0.7, 1.3], "flash": true, "spring": 0.2}]},
		],
	}
	return {"root": _root, "sidecar": sidecar}


# --- Semaphore ------------------------------------------------------------------------------------

## A night signal yard: rows of masts along the runway signal with jointed arms that snap to new
## poses down the row on the map's ring events and wave their lamps with the lasers; beacon drums on
## hydraulic risers sweep the yard from a far gantry, floodlights pan the sky with the music, collars
## climb the masts with its bands and signal lamps line the runway.
func _semaphore() -> Dictionary:
	_begin()
	var mast := _mesh("Mast", func(b: Builder) -> void:
		for corner in 4:
			var c := Vector3(0.75 if corner & 1 else -0.75, 0, 0.75 if corner & 2 else -0.75)
			b.strut("Steel", c, c * 0.55 + Vector3(0, 22.0, 0), 0.32)
		for level in 7:
			var y := 1.5 + 3.0 * float(level)
			var w := lerpf(0.75, 0.41, y / 22.0)
			b.strut("Steel", Vector3(-w, y, -w), Vector3(w, y + 3.0, -w), 0.14, 0.8, 0.8)
			b.strut("Steel", Vector3(-w, y, w), Vector3(w, y + 3.0, w), 0.14, 0.8, 0.8)
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(0, 22.2, 0)), Vector3(1.4, 0.6, 1.4), 1.0, 0.7)
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(0, 0.3, 0)), Vector3(2.6, 0.6, 2.6), 0.7, 0.4)
		b.ball("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 23.0, 0)), 0.45))
	var upper := _mesh("UpperArm", func(b: Builder) -> void:
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(2.7, 0, 0)), Vector3(5.6, 0.55, 0.45), 1.0, 0.65)
		b.cylinder("Steel", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.5)), 0.5, 1.0, 10, 1.0, 0.7)
		b.box("Lamp", Transform3D(Basis.IDENTITY, Vector3(2.7, 0, 0.24)), Vector3(4.4, 0.12, 0.04), 0.6, 0.6))
	var fore := _mesh("Forearm", func(b: Builder) -> void:
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(2.2, 0, 0)), Vector3(4.6, 0.42, 0.36), 1.0, 0.6)
		b.cylinder("Steel", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 0.4)), 0.38, 0.8, 10, 1.0, 0.7)
		b.box("Lamp", Transform3D(Basis.IDENTITY, Vector3(4.7, 0, 0)), Vector3(0.9, 0.9, 0.9), 1.0, 0.8)
		b.glow("Glow", Transform3D(Basis.IDENTITY, Vector3(4.9, 0, 0)), 2.6)
		b.beam("Ray", Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(5.1, 0, 0)), 20.0, 0.7))
	var collar := _mesh("Collar", func(b: Builder) -> void:
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0)), Vector3(2.3, 1.0, 2.3), 1.0, 0.6)
		b.box("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0)), Vector3(2.38, 0.22, 2.38), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in 7:
			var at := Vector3(15.0 * side, GROUND, -16.0 - 14.0 * k)
			var post := _node(null, "Mast_%s%d" % [letter, k + 1], _at(at), mast)
			for arm in 2:
				var tag := "%s%d%s" % [letter, k + 1, "ab"[arm]]
				var out := -side if arm == 0 else side
				var shoulder := _node(post, "Shoulder_" + tag, _at(Vector3(0.0, 20.5 - 4.5 * arm, 0.95 if arm == 0 else -0.95),
					Basis(Vector3.UP, 0.0 if out > 0.0 else PI) * Basis(Vector3.BACK, deg_to_rad(15.0 - 30.0 * arm))), upper)
				_node(shoulder, "Elbow_" + tag, _at(Vector3(5.4, 0, 0), Basis(Vector3.BACK, deg_to_rad(-20.0))), fore)
			_node(null, "Collar_%s%d" % [letter, k + 1], _at(at + Vector3(0, 4.0, 0)), collar)
	# The beacon gantry far ahead.
	_node(null, "Gantry", _at(Vector3(0, GROUND, -180.0)), _mesh("BeaconGantry", func(b: Builder) -> void:
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(0, 18.0, 0)), Vector3(150.0, 2.4, 4.0), 1.0, 0.6)
		b.box("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 16.7, 2.05)), Vector3(146.0, 0.16, 0.08), 0.8, 0.8)
		for x: float in [-72.0, -36.0, 0.0, 36.0, 72.0]:
			b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(x, 8.5, 0)), Vector3(2.4, 17.0, 3.2), 0.9, 0.35)
			b.strut("Steel", Vector3(x - 1.0, 2.0, 0), Vector3(x - 9.0, 16.8, 0), 0.6)
			b.strut("Steel", Vector3(x + 1.0, 2.0, 0), Vector3(x + 9.0, 16.8, 0), 0.6)))
	var riser := _mesh("Riser", func(b: Builder) -> void:
		b.cylinder("Steel", Transform3D(Basis.IDENTITY, Vector3(0, -6.0, 0)), 0.9, 7.0, 12, 0.9, 0.6)
		b.cylinder("Steel", Transform3D(Basis.IDENTITY, Vector3(0, -1.0, 0)), 1.6, 1.0, 12, 1.0, 0.7))
	var drum := _mesh("Drum", func(b: Builder) -> void:
		b.cylinder("Steel", Transform3D.IDENTITY, 3.3, 4.4, 20, 1.0, 0.6, 3.0)
		b.cylinder("Steel", Transform3D(Basis.IDENTITY, Vector3(0, 4.4, 0)), 2.0, 1.4, 12, 1.0, 0.7, 0.6)
		for k in 2:
			var a := PI * float(k)
			var face := Basis(Vector3.UP, a)
			b.box("Lamp", Transform3D(face, face * Vector3(0, 2.2, -3.2)), Vector3(2.6, 2.6, 0.3), 1.0, 0.85)
			b.beam("Ray", Transform3D(face * Basis(Vector3.RIGHT, deg_to_rad(4.0)), face * Vector3(0, 2.2, -3.4)), 150.0, 2.2)
			b.glow("Glow", Transform3D(face, face * Vector3(0, 2.2, -3.6)), 12.0))
	for k in 5:
		var holder := _node(null, "Riser_%d" % (k + 1), _at(Vector3(-56.0 + 28.0 * k, GROUND + 20.2 + 6.0, -180.0)), riser)
		_node(holder, "Drum_%d" % (k + 1), _at(Vector3(0, 0.1, 0), Basis(Vector3.UP, 0.7 * k)), drum)
	var flood := _mesh("Flood", func(b: Builder) -> void:
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.8)), Vector3(2.6, 2.6, 2.2), 1.0, 0.6)
		b.annulus("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.32)), 0.0, 1.1, 20, 0.0, TAU, false)
		b.beam("Ray", Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.4)), 260.0, 2.4))
	var floods := [-64.0, -46.0, -20.0, 20.0, 46.0, 64.0]
	for k in floods.size():
		_node(null, "Flood_%d" % (k + 1), _at(Vector3(floods[k], GROUND + 21.0, -183.0),
			_deg(58.0, -floods[k] * 0.25, 0.0)), flood)
	var signal_post := _mesh("Signal", func(b: Builder) -> void:
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(0, 0.7, 0)), Vector3(0.16, 1.4, 0.16), 0.9, 0.5)
		b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0)), Vector3(0.6, 0.5, 0.5), 1.0, 0.7)
		b.box("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0.26)), Vector3(0.38, 0.3, 0.04), 1.0, 1.0)
		b.glow("Glow", Transform3D(Basis.IDENTITY, Vector3(0, 1.55, 0.4)), 2.4))
	for side: float in [-1.0, 1.0]:
		var letter := "L" if side < 0.0 else "R"
		for k in 12:
			_node(null, "Signal_%s%02d" % [letter, k], _at(Vector3(5.6 * side, GROUND, -12.0 - 10.0 * k)), signal_post)
	_node(null, "Rails", _at(Vector3(0, GROUND, 0)), _mesh("Rails", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			for x: float in [9.2, 10.8]:
				b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(x * side, 0.2, -110.0)), Vector3(0.22, 0.4, 200.0), 1.0, 0.6)
			for k in 50:
				b.box("Steel", Transform3D(Basis.IDENTITY, Vector3(10.0 * side, 0.05, -12.0 - 4.0 * k)), Vector3(2.8, 0.1, 0.5), 0.6, 0.4)))
	var sidecar := {
		"format": 1, "name": "Semaphore", "author": "Kenbu",
		"about": "Signal masts snap their arms down the row on ring events; beacon drums sweep the yard.",
		"scene": "scene.glb", "preview": "preview.png", "keep": ["aurora", "motes"], "focal_size": 150.0,
		"atmosphere": {"background": "#060a0c", "zenith": "#020405", "haze": "#11252e", "fog": [40.0, 290.0],
			"floor_line": "#12323c", "floor_base": "#04080a"},
		"materials": {
			"Steel": {"kind": "body", "tone": "#1c2629", "rim_color": "#3c7888", "rim": 0.55, "spill": 0.06},
			"Lamp": {"kind": "light", "gain": 1.8},
			"Ray": {"kind": "beam", "gain": 0.42},
			"Glow": {"kind": "glow", "gain": 0.3},
		},
		"parts": [
			{"nodes": "Mast_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "ids": "group"}},
			{"nodes": "Shoulder_*", "part": "BladesLeft|BladesRight", "rings": true, "per_ring": 2,
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 0.0027778, "shape": "tri",
					"range": [-5.0, 80.0], "ratio": "alternate", "spring": 0.16, "max_rate": 220.0,
					"idle": {"source": "clock", "gain": 0.0625, "spread": 0.06, "shape": "tri", "range": [-20.0, 45.0],
						"ratio": "alternate"}}]},
			{"nodes": "Elbow_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "laser", "gain": 0.002778, "spread": 9.0,
					"shape": "sin", "range": [-30.0, 45.0], "spring": 0.14, "max_rate": 240.0,
					"idle": {"source": "clock", "gain": 0.1, "spread": 0.07, "shape": "sin", "range": [-30.0, 10.0]}}]},
			{"nodes": "Collar_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7], "order": "near"},
				"drives": [{"channel": "translate", "axis": [0, 1, 0], "source": "band:spread", "range": [0.0, 13.0],
					"spring": 0.09, "idle": {"source": "clock", "gain": 0.08, "spread": 0.07, "shape": "sin",
						"range": [1.0, 6.0]}}]},
			{"nodes": "Gantry", "part": "Decor"},
			{"nodes": "Riser_*", "part": "Halo",
				"drives": [{"channel": "translate", "axis": [0, 1, 0], "source": "ring:zoom", "gain": 10.0, "spring": 0.4}]},
			{"nodes": "Drum_*", "part": "Halo", "rings": true, "light": {"type": 1},
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "ring:spin", "gain": 2.0, "max_rate": 120.0,
					"spring": 0.2, "idle": {"source": "clock", "gain": 6.0}}]},
			{"nodes": "Flood_*", "part": "Fans", "light": {"type": 0},
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "mids", "gain": 7.0, "ratio": "centered",
					"spring": 0.2, "idle": {"source": "clock", "gain": 0.05, "spread": 0.15, "shape": "sin",
						"range": [-8.0, 8.0]}}]},
			{"nodes": "Signal_*", "part": "Strips", "light": {"type": 4, "order": "near"},
				"drives": [{"channel": "light", "source": "beat_phase", "spread": 0.0833, "shape": "sin", "range": [0.35, 1.5]}]},
			{"nodes": "Rails", "part": "Decor"},
		],
	}
	return {"root": _root, "sidecar": sidecar}
