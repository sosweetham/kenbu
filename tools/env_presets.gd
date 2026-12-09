## Writes Kenbu's environment presets (docs/ARCHITECTURE.md, "Environment presets"): for each, its
## glTF scene (scene.glb), its sidecar (preset.json) and a scene.glb.import that keeps Godot's editor
## from importing the scene, into res://assets/environments/<id>/ (or `--out <dir>`). Everything is
## built from parametric shapes (tools/env_builder.gd) with fixed numbers, so a run writes the same
## presets every time. Written with Godot 4.7.2; commit what it writes with it.
##   godot --headless --xr-mode off --path . --script res://tools/env_presets.gd -- [id ...] [--out <dir>]
##
## Before a preset is written it is read back as the game reads it and checked: no part may reach,
## anywhere in its motion, into the view down the lanes or the spaces kept clear, but for the
## portal's still disc far off (game/env/presets/sight_line.gd); every moving part must stay fixed to
## what drives it at both ends of its travel (`_attach`: a rod in its sleeve, a trolley on its rail);
## the space must be open (`openness`: nothing near, the sky open above, the view reaching far); and
## everything must lie within REACH of the player, inside the world's sky. A preset that fails is
## not written and the run exits 1.
##
## World space as the game's: metres, Y up, -Z ahead of the player, whose feet are at the origin on
## a stand above the ground (GROUND, game/world.gd GROUND_DROP). A node's origin is its pivot.
## Everything is laid out from the guard's edges (`_clear_x`, `_clear_y`, `_frame_radius`,
## `_flare_x`) rather than by eye, so the machinery stands beside and above the lanes by
## construction. D' below is a depth along the lanes from the guard's apex: z = 1 - D'.
##
## Every preset is vast: decks 10 m under the player's feet open into a chasm down the lanes, rows of
## towers, masts or walls stand 40 m and more off and recede to a portal 300 m ahead, a lit throat
## the notes seem to come out of (game/env/presets/kinds/portal.gdshader), each hole its own shape
## (`_fit_aperture`) with a tunnel of lit frames receding into it (`_tunnel`; the Foundry's closes in
## behind its mouth to the disc, `_receding_tunnel`); walls stand 150 m off
## and roofs 140 m up or more.
extends SceneTree

const Builder = preload("res://tools/env_builder.gd")
const SightLine = preload("res://game/env/presets/sight_line.gd")
const GltfPreset = preload("res://game/env/presets/gltf_preset.gd")
const Signals = preload("res://game/env/signals.gd")
const Drives = preload("res://game/env/presets/drives.gd")

const IDS: PackedStringArray = ["foundry", "orrery", "nave", "transit"]
const OUT: String = "res://assets/environments"
const CHECK_DIR: String = "user://env_presets_check"
const GROUND: float = -10.0
## Metres every part keeps outside the guard beyond what the guard already allows.
const MARGIN: float = 0.8
## Where the drives are held when attachments are checked (drives.gd `force`).
const ATTACH_SAMPLES: PackedFloat32Array = [0.0, 0.25, 0.5, 0.75, 1.0]
## The decks' top, a little under the stand's foot so it stays out of the space kept clear around it.
const DECK: float = -10.6
## The farthest any drawn surface may lie from the player: inside the world's sky dome
## (game/world.gd DOME_RADIUS), which hides what is past it.
const REACH: float = 450.0
## The openness check (`openness`): rays from the eye every OPEN_STEP degrees, yaw all round and
## pitch OPEN_PITCH_LOW to OPEN_PITCH_HIGH.
const OPEN_STEP: float = 5.0
const OPEN_PITCH_LOW: float = -10.0
const OPEN_PITCH_HIGH: float = 85.0
## Nothing but the stand and the runway stands between NEAR_TOP and NEAR_CEILING within NEAR_RADIUS metres of the
## player (across the ground).
const NEAR_RADIUS: float = 25.0
const NEAR_TOP: float = -6.0
## Up to NEAR_CEILING: what wheels high overhead is not near (the openness check keeps it far).
const NEAR_CEILING: float = 60.0
## Where the decks open into the chasm down the lanes (D').
const APRON: float = 24.0
## The Foundry's gate: its throat's mouth (D', where the decks end 12 m short of it) and how deep the
## throat reaches, where the portal's disc stands inside the sky (REACH).
const FOUNDRY_MOUTH: float = 260.0
const FOUNDRY_THROAT: float = 395.0
## The side decks' lips run along |x| = CHASM_SLOPE·D', wider than the portal's lip seen from the
## eye, so they never hide it.
const CHASM_SLOPE: float = 0.6
## How far ahead of the player the pier's tip reaches.
const APRON_EDGE: float = 11.0
## Orrery: its gate's depth; the Ecliptic hoop's radius and height (centred 60 m behind the
## player, as the Axis is); the masts' height; the Axis's crown and the sun on it; the arms [height, length, planet
## radius, ringed]; the band bars; the astrolabes' place and radius; the gate's trunnions' |x|.
const ORRERY_GATE: float = 340.0
const HOOP_RADIUS: float = 340.0
const HOOP_Y: float = -150.0
const MAST_HEIGHT: float = 200.0
const AXIS_TOP: float = 300.0
const SUN_Y: float = 245.0
const ORRERY_ARMS: Array = [[66.0, 150.0, 14.0, true], [98.0, 200.0, 20.0, false], [128.0, 245.0, 26.0, true],
	[160.0, 270.0, 30.0, false], [195.0, 280.0, 20.0, false]]
const AXIS_Z: float = 70.0
const ORRERY_BARS: int = 32
const ASTROLABE_X: float = 200.0
const ASTROLABE_Y: float = 40.0
const ASTROLABE_Z: float = -90.0
const ASTROLABE_R: float = 42.0
const TRUNNION_X: float = 234.0
const KEEL_Y: float = -186.0
## Nave: its gate's depth; the walls' |x|; the vault's springing and rise; the bays; the still
## water; the chancel arch's half span, springing and rise; the organ's case; the west
## rose's height; the coronas' height and their chains' reach.
const NAVE_GATE: float = 300.0
const NAVE_LIP: float = 6.0
const NAVE_WALL: float = 220.0
const VAULT_SPRING: float = 140.0
const VAULT_RISE: float = 190.0
const NAVE_BAY: float = 50.0
const WATER: float = -200.0
const CHANCEL_HALF: float = 200.0
const CHANCEL_SPRING: float = 90.0
const CHANCEL_RISE: float = 210.0
const ORGAN_FOOT: float = 20.0
const ORGAN_FROM: float = 60.0
const ORGAN_TO: float = -60.0
const ORGAN_PIPES: int = 20
const ROSE_Y: float = 110.0
const CORONA_Y: float = 200.0
const CORONA_CHAIN: float = 60.0
## Transit: its gate's depth; the city below; the viaducts' |x|, height and back end; the gantries'
## depths, |x| and height; the towers.
const TRANSIT_GATE: float = 320.0
const CITY: float = -200.0
const VIADUCT_X: float = 120.0
const VIADUCT_Y: float = -30.0
const VIADUCT_BACK: float = 120.0
const GANTRIES: Array = [100.0, 200.0]
const GANTRY_X: float = 170.0
const GANTRY_Y: float = 130.0
const TOWERS: int = 16
const TOWER_X: float = 220.0
const TOWER_TALL: float = 170.0
## The Foundry's river of iron, far down in the abyss under the pier.
const RIVER: float = -260.0
## The Foundry's chasm lips (`_deck_v` k), its furnace stacks' depths and crown, its gear wheels'
## depths, height, radius and their pinions' ratio.
const FOUNDRY_LIP: float = 6.0
const FOUNDRY_STACKS: PackedFloat32Array = [60.0, 140.0, 220.0]
const FOUNDRY_STACK_TOP: float = 150.0
const FOUNDRY_GEARS: PackedFloat32Array = [100.0, 180.0, 260.0]
const FOUNDRY_GEAR_Y: float = 80.0
const FOUNDRY_GEAR_R: float = 30.0
const FOUNDRY_GEAR_RATIO: float = 2.4
## The lit frames of every portal's tunnel (`_tunnel`): each peaks on the beat, the nearer a fifth
## of a beat later (the Foundry's seven a tenth), so light runs out of the portal towards the player.
const TUNNEL_CHASE: Dictionary = {"channel": "light", "source": "beat_phase", "offset": 0.5, "shape": "tri",
	"range": [0.35, 1.0], "spread": 0.2, "flash": true, "idle": {"source": "clock", "gain": 0.5, "offset": 0.5,
		"shape": "tri", "spread": 0.2, "range": [0.45, 0.8]}}
## Foundry: its flues a wall, where its trolleys park and how far they run in.
const FLUES: int = 24
const TROLLEY_OUT: float = 200.0
const TROLLEY_TRAVEL: float = 70.0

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
	problems.append_array(reach_problems(prepared))
	var open := openness(prepared)
	problems.append_array(open.problems)
	print("%s: openness %s" % [id, open.summary])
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


## Every drawn surface lies within REACH of the eye, and none but beams and glows stands above
## NEAR_TOP within NEAR_RADIUS of it, with every drive at each end of its range.
static func reach_problems(prepared: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	var nodes: Array[Dictionary] = prepared.nodes
	var layout: Dictionary = prepared.layout
	var materials: Dictionary = prepared.sidecar.materials
	var drives: Drives = layout.drives
	var signals := Signals.new()
	for t: float in [0.0, 1.0]:
		drives.force(t)
		for n in nodes.size():
			var mesh: Mesh = nodes[n].mesh
			if mesh == null:
				continue
			var xf := placed(n, nodes, layout, signals)
			for s in mesh.get_surface_count():
				var material := mesh.surface_get_material(s)
				var kind := String((materials.get(String(material.resource_name) if material != null else "", {}) as Dictionary).get("kind", "body"))
				if kind in ["beam", "glow"]:
					continue
				var verts: PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
				var far := 0.0
				var near := false
				for v in verts:
					var p := xf * v
					far = maxf(far, p.distance_to(SightLine.EYE))
					near = near or (Vector2(p.x, p.z).length() < NEAR_RADIUS and p.y > NEAR_TOP and p.y < NEAR_CEILING)
				if far > REACH:
					problems.append("%s reaches %.0f m off, past the sky at %.0f m" % [nodes[n].path, far, REACH])
				if near:
					problems.append("%s stands between %.0f and %.0f m up within %.0f m of the player" % [nodes[n].path, NEAR_TOP, NEAR_CEILING, NEAR_RADIUS])
				if far > REACH or near:
					break
	drives.force(-1.0)
	return problems


## Whether the space reads open from the eye, the machinery at rest: rays every OPEN_STEP degrees
## against every drawn surface but beams, glows and the portal. {problems, summary}:
## O1 nothing nearer than 25 m from pitch -10° to 60° within 150° either side of ahead; O2 nothing
## nearer than 60 m at pitch 30° and up, and half those rays meeting nothing within 150 m; O3 the
## rays within 20° of level meeting things 120 m off or farther on the median; O4 a quarter of the
## rays ahead (90° either side) meeting nothing within 300 m.
static func openness(prepared: Dictionary) -> Dictionary:
	var nodes: Array[Dictionary] = prepared.nodes
	var layout: Dictionary = prepared.layout
	var materials: Dictionary = prepared.sidecar.materials
	var yaws := int(360.0 / OPEN_STEP)
	var pitches := int((OPEN_PITCH_HIGH - OPEN_PITCH_LOW) / OPEN_STEP) + 1
	# Each triangle filed under every ray its angular bounds hold.
	var cells: Array[Array] = []
	cells.resize(yaws * pitches)
	for k in cells.size():
		cells[k] = []
	var signals := Signals.new()
	(layout.drives as Drives).force(0.0)
	for n in nodes.size():
		var mesh: Mesh = nodes[n].mesh
		var e: int = layout.node_element[n]
		if mesh == null or (e >= 0 and String((layout.holder_of as PackedStringArray)[e]) == SightLine.PORTAL_HOLDER):
			continue
		var xf := placed(n, nodes, layout, signals)
		for s in mesh.get_surface_count():
			var material := mesh.surface_get_material(s)
			var kind := String((materials.get(String(material.resource_name) if material != null else "", {}) as Dictionary).get("kind", "body"))
			if kind in ["beam", "glow", "portal"]:
				continue
			var arrays := mesh.surface_get_arrays(s)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX] if arrays[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var count := index.size() if not index.is_empty() else verts.size()
			for k in range(0, count - 2, 3):
				var a := xf * verts[index[k] if not index.is_empty() else k]
				var b := xf * verts[index[k + 1] if not index.is_empty() else k + 1]
				var c := xf * verts[index[k + 2] if not index.is_empty() else k + 2]
				_file_triangle(cells, yaws, pitches, a, b, c)
	(layout.drives as Drives).force(-1.0)
	var o1 := INF
	var o2_near := INF
	var o2_open := 0
	var o2_all := 0
	var level: Array[float] = []
	var ahead_open := 0
	var ahead_all := 0
	for j in pitches:
		var pitch := OPEN_PITCH_LOW + OPEN_STEP * float(j)
		for i in yaws:
			var yaw := -180.0 + OPEN_STEP * float(i)
			var dir := Vector3(sin(deg_to_rad(yaw)) * cos(deg_to_rad(pitch)), sin(deg_to_rad(pitch)),
				-cos(deg_to_rad(yaw)) * cos(deg_to_rad(pitch)))
			var hit := INF
			var tris: Array = cells[j * yaws + i]
			for k in range(0, tris.size(), 3):
				var p: Variant = Geometry3D.ray_intersects_triangle(SightLine.EYE, dir, tris[k], tris[k + 1], tris[k + 2])
				if p != null:
					hit = minf(hit, ((p as Vector3) - SightLine.EYE).length())
			if pitch <= 60.0 and absf(yaw) <= 150.0:
				o1 = minf(o1, hit)
			if pitch >= 30.0:
				o2_near = minf(o2_near, hit)
				o2_all += 1
				o2_open += 1 if hit > 150.0 else 0
			if absf(pitch) <= 20.0:
				level.append(hit)
			if absf(yaw) <= 90.0:
				ahead_all += 1
				ahead_open += 1 if hit > 300.0 else 0
	level.sort()
	var median: float = level[level.size() / 2] if not level.is_empty() else INF
	var problems := PackedStringArray()
	if o1 < 25.0:
		problems.append("openness O1: something stands %.0f m from the eye" % o1)
	if o2_near < 60.0:
		problems.append("openness O2: something overhead stands %.0f m from the eye" % o2_near)
	if o2_open * 2 < o2_all:
		problems.append("openness O2: only %d of %d rays overhead meet nothing within 150 m" % [o2_open, o2_all])
	if median < 120.0:
		problems.append("openness O3: the view around meets things %.0f m off on the median" % median)
	if ahead_open * 4 < ahead_all:
		problems.append("openness O4: only %d of %d rays ahead meet nothing within 300 m" % [ahead_open, ahead_all])
	return {"problems": problems, "summary": "nearest %.0f m, overhead %.0f m (%d/%d open), median %.0f m, ahead %d/%d open"
		% [o1, o2_near, o2_open, o2_all, median, ahead_open, ahead_all]}


## Files triangle a b c under each ray of the openness grid its angular bounds from the eye hold.
static func _file_triangle(cells: Array[Array], yaws: int, pitches: int, a: Vector3, b: Vector3,
		c: Vector3) -> void:
	var yaw_lo := INF
	var yaw_hi := -INF
	var pitch_lo := INF
	var pitch_hi := -INF
	var round_yaw := false
	var yaw_of: Array[float] = []
	for p: Vector3 in [a, b, c]:
		yaw_of.append(rad_to_deg(atan2(p.x - SightLine.EYE.x, SightLine.EYE.z - p.z)))
	# An edge seen from the eye bows towards it, so its pitch is taken along it, not at its ends.
	for edge: Array in [[a, b], [b, c], [c, a]]:
		for k in 9:
			var d: Vector3 = (edge[0] as Vector3).lerp(edge[1], float(k) / 8.0) - SightLine.EYE
			var flat := Vector2(d.x, d.z).length()
			var pitch := rad_to_deg(atan2(d.y, flat))
			pitch_lo = minf(pitch_lo, pitch)
			pitch_hi = maxf(pitch_hi, pitch)
			if flat < 0.001:
				round_yaw = true
	for y in yaw_of:
		yaw_lo = minf(yaw_lo, y)
		yaw_hi = maxf(yaw_hi, y)
	# A triangle across the ray straight behind spans the short way round; one around the eye's
	# vertical spans every yaw.
	var wrap := yaw_hi - yaw_lo > 180.0
	if wrap:
		var lo := INF
		var hi := -INF
		for y in yaw_of:
			var shifted := y + 360.0 if y < 0.0 else y
			lo = minf(lo, shifted)
			hi = maxf(hi, shifted)
		yaw_lo = lo
		yaw_hi = hi
		round_yaw = round_yaw or hi - lo > 180.0
	var normal := (b - a).cross(c - a)
	# The eye's vertical crosses the triangle: it wraps the eye whatever the yaws say.
	if absf(normal.y) > 0.0001:
		var t := normal.dot(a - SightLine.EYE) / normal.y
		var on := SightLine.EYE + Vector3.UP * t
		if Geometry3D.ray_intersects_triangle(on - Vector3.UP, Vector3.UP, a, b, c) != null or \
				Geometry3D.ray_intersects_triangle(on + Vector3.UP, Vector3.DOWN, a, b, c) != null:
			round_yaw = true
			if t > 0.0:
				pitch_hi = 90.0
			else:
				pitch_lo = -90.0
	var j0 := maxi(ceili((pitch_lo - 0.5 - OPEN_PITCH_LOW) / OPEN_STEP), 0)
	var j1 := mini(floori((pitch_hi + 0.5 - OPEN_PITCH_LOW) / OPEN_STEP), pitches - 1)
	if j0 > j1:
		return
	var i_list := PackedInt32Array()
	if round_yaw:
		for i in yaws:
			i_list.append(i)
	else:
		var i0 := ceili((yaw_lo - 0.5 + 180.0) / OPEN_STEP)
		var i1 := floori((yaw_hi + 0.5 + 180.0) / OPEN_STEP)
		for i in range(i0, i1 + 1):
			i_list.append(posmod(i, yaws))
	for j in range(j0, j1 + 1):
		for i in i_list:
			var cell: Array = cells[j * yaws + i]
			cell.append(a)
			cell.append(b)
			cell.append(c)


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




# --- Grand spaces ---------------------------------------------------------------------------------

## The z of depth D' (from the guard's apex along the lanes).
static func _z(depth: float) -> float:
	return SightLine.APEX.z - depth


## |x| `k` metres outside the guard's side at depth D': rows laid on it recede with the guard's
## edge and meet at the portal.
static func _flare_x(depth: float, k: float) -> float:
	return SightLine.SIDE * depth + k


## The portal's place at depth D': {z, depth, centre, least (the least radius its lip may have, so
## its hole holds the guard's whole cross-section with no floor)}.
static func _portal_frame(depth: float) -> Dictionary:
	var z := _z(depth)
	var frame := _frame_radius(z - 1.0, false)
	return {"z": z, "depth": depth, "centre": Vector3(0.0, frame.x, z), "least": frame.y}


## The decks: one slab from `back` (z) to depth `end` and `outer` either side, its top at DECK and
## its foot at `bottom`, open down the lanes in a V from depth APRON whose lips run along |x| =
## `slope`·D' + `k`; the V's walls drop sheer. The apron's edge lies 28° under the eye's level,
## below the portal's lowest edge, and the lips running along the guard's sides keep the side decks
## below the rest of it, so the portal shows whole over the chasm.
static func _deck_v(b: Builder, material: String, k: float, outer: float, back: float, end: float,
		bottom: float, slope: float = SightLine.SIDE) -> void:
	var near := _z(APRON)
	var far := _z(end)
	var lip_near := slope * APRON + k
	var lip_far := minf(slope * end + k, outer - 1.0)
	b.slab(material, PackedVector2Array([Vector2(-outer, back), Vector2(outer, back), Vector2(outer, far),
		Vector2(lip_far, far), Vector2(lip_near, near), Vector2(-lip_near, near),
		Vector2(-lip_far, far), Vector2(-outer, far)]), bottom, DECK)


## The neon lines on the V's lips (`_deck_v`), from depth `end` towards the player to depth APRON,
## in `strip`s whose dashes run one `bay` a beat; and a second line `drop` metres down each chasm
## wall.
static func _lip_lines(b: Builder, material: String, k: float, end: float, bay: float, drop: float,
		slope: float = SightLine.SIDE) -> void:
	for side: float in [-1.0, 1.0]:
		var far := Vector3((slope * end + k) * side, DECK + 0.25, _z(end))
		var near := Vector3((slope * APRON + k) * side, DECK + 0.25, _z(APRON))
		b.strip(material, far, near, 0.9, 0.5, bay)
		b.strip(material, far + Vector3(-0.3 * side, -drop, 0.0), near + Vector3(-0.3 * side, -drop, 0.0), 0.6, 1.2, bay)


## The pier the player stands on: a deck `wide` metres either side from `back` (z) to just past the
## player, narrowing to the guard's apron edge APRON_EDGE metres ahead, on a column to `floor`. Its
## edge lies 40° under the eye's level, so the whole portal shows past it.
static func _pier_deck(b: Builder, material: String, wide: float, back: float, floor: float) -> void:
	var tip := CHASM_SLOPE * APRON_EDGE
	b.slab(material, PackedVector2Array([Vector2(-wide, back), Vector2(wide, back), Vector2(wide, 12.0),
		Vector2(tip, -APRON_EDGE), Vector2(-tip, -APRON_EDGE), Vector2(-wide, 12.0)]), DECK - 6.0, DECK)
	b.box(material, _at(Vector3(0, (floor + DECK - 6.0) * 0.5, 30.0)), Vector3(30.0, DECK - 6.0 - floor, 40.0), 0.8, 0.3)


# --- Portals --------------------------------------------------------------------------------------

## A portal's hole at `gate` (`_portal_frame`) of `shape` (sight_line.gd SHAPES, `aperture_radius`)
## fitted round the guard there: its size (half width, height above and below its middle, corner)
## grown evenly from `aspect` (the half width, heights above and below against the guard's) until
## every edge of the guard's cross-section lies `margin` metres inside it.
static func _fit_aperture(gate: Dictionary, shape: int, aspect: Vector3, corner: float, margin: float) -> Vector4:
	var depth: float = float(gate.depth) + 2.0
	var w := SightLine.SIDE * depth
	var h := (SightLine.UP + SightLine.DOWN) * 0.5 * depth
	var edge := PackedVector2Array()
	for k in 16:
		var t := float(k) / 16.0
		edge.append_array([Vector2(lerpf(-w, w, t), h), Vector2(w, lerpf(h, -h, t)), Vector2(lerpf(w, -w, t), -h),
			Vector2(-w, lerpf(-h, h, t))])
	var lo := 1.0
	var hi := 4.0
	for step in 40:
		var k := (lo + hi) * 0.5
		var size := Vector4(w * aspect.x * k, h * aspect.y * k, h * aspect.z * k, corner)
		var holds := true
		for p in edge:
			if p.length() + margin > SightLine.aperture_radius(shape, atan2(p.y, p.x), size):
				holds = false
				break
		if holds:
			hi = k
		else:
			lo = k
	return Vector4(w * aspect.x * hi, h * aspect.y * hi, h * aspect.z * hi, corner)


## The outline of a hole of `shape` and `size` grown `grow` metres all round (its corner kept), in
## `steps` points counter-clockwise from +X.
static func _outline(shape: int, size: Vector4, grow: float, steps: int) -> PackedVector2Array:
	var out := PackedVector2Array()
	var grown := Vector4(size.x + grow, size.y + grow, size.z + grow, size.w)
	for k in steps:
		var a := TAU * float(k) / float(steps)
		out.append(Vector2(cos(a), sin(a)) * SightLine.aperture_radius(shape, a, grown))
	return out


## The portal's disc at `gate` filling a hole of `shape` and `size`, in the Portal holder's row.
func _portal_disc(gate: Dictionary, shape: int, size: Vector4) -> void:
	_node(null, "Throat", _at(gate.centre), _mesh("Throat", func(b: Builder) -> void:
		b.fill("PortalGlow", Transform3D.IDENTITY, _outline(shape, size, 0.0, 128), 12)))


## The throat's tunnel: `count` frames of the hole's outline standing before it, the first at the
## hole and each next `step` metres nearer and `widen` of its size wider, so they recede to the lip
## as a tunnel; each a dark band `width` metres wide with a lit edge (`edge` material) round its hole.
## Named `<prefix>_1`.. from the hole out, for their lights to run out towards the player. Returns
## each frame's [z, grown size].
func _tunnel(gate: Dictionary, prefix: String, shape: int, size: Vector4, count: int, step: float,
		widen: float, width: float, body: String, edge: String) -> Array:
	var out: Array = []
	var centre: Vector3 = gate.centre
	var frame := _mesh(prefix, func(b: Builder) -> void:
		b.band(edge, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.6)), _outline(shape, size, 0.0, 128), _outline(shape, size, 1.6, 128), 1.2, 1.0, 1.0)
		b.band(body, Transform3D.IDENTITY, _outline(shape, size, 1.6, 128), _outline(shape, size, width, 128), 3.0, 1.0, 0.6))
	for k in count:
		var z := float(gate.z) + step * float(k)
		var scale := 1.0 + widen * float(k)
		_node(null, "%s_%d" % [prefix, k + 1], Transform3D(Basis.from_scale(Vector3(scale, scale, 1.0)), Vector3(centre.x, centre.y, z)), frame)
		out.append([z, Vector4(size.x * scale, size.y * scale, size.z * scale, size.w)])
	return out


## A tunnel receding from a mouth at `mouth` (`_portal_frame`) to the portal's disc at `back`, both
## holes of `shape` and `size`, the same size all along, so seen from the eye they close in towards
## the disc as a tunnel does while every frame stays outside the guard (the hole is fitted round it at
## `back`, where it is widest). `count` frames stand evenly from the back to just short of the mouth,
## each centred on the guard's middle at its depth: a lit edge (`edge`) round its hole on a narrow dark
## band (`body`) `width` metres wide. Named `<prefix>_1` (the deepest) on, for their lights to run out
## towards the player. Returns each frame's centre.
func _receding_tunnel(mouth: Dictionary, back: Dictionary, prefix: String, shape: int, size: Vector4, count: int,
		width: float, body: String, edge: String) -> PackedVector3Array:
	var out := PackedVector3Array()
	var frame := _mesh(prefix, func(b: Builder) -> void:
		b.band(edge, Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.6)), _outline(shape, size, 0.0, 128), _outline(shape, size, 1.0, 128), 1.2, 1.0, 1.0)
		b.band(body, Transform3D.IDENTITY, _outline(shape, size, 1.0, 128), _outline(shape, size, width, 128), 2.4, 1.0, 0.6))
	var near := float(mouth.depth) + 12.0
	for k in count:
		var depth := lerpf(float(back.depth) - 2.0, near, float(k) / float(count - 1))
		var centre := Vector3(0.0, _portal_frame(depth).centre.y, _z(depth))
		_node(null, "%s_%d" % [prefix, k + 1], _at(centre), frame)
		out.append(centre)
	return out


## A soft corona of the portal's light in the haze around its machine, from `inner` to `outer`
## metres round, `back` metres behind the hole.
func _portal_corona(gate: Dictionary, inner: float, outer: float, back: float) -> void:
	_node(null, "Corona", _at(gate.centre + Vector3(0, 0, -back)), _mesh("Corona", func(b: Builder) -> void:
		b.corona("Haze", Transform3D.IDENTITY, inner, outer, 96, 8)))


# --- Foundry --------------------------------------------------------------------------------------

## The Crucible: a forge hall 500 m wide and 490 m long whose roof is open down its middle. The
## player stands at the head of a pour chasm with a molten river 260 m down; dark steel decks flare
## away from it on both sides to terraced walls 250 m off, the decks' lit lips running down to the
## Crucible Gate 320 m ahead: an octagonal throat of slow heat whose lit frames recede into it, its
## light running out of it on the beat, a machined ring turning slowly behind. Furnace stacks stand
## in the walls with their mouths glowing and lasers on their crowns; great gear wheels turn on the
## walls with the ring spins; gantry bridges cross 200 m overhead with ladles that pour on the back
## lights; flues of embers rise with the music's bands on the walls' first terrace; an engine's
## flywheel turns behind.
func _foundry() -> Dictionary:
	_begin()
	var gate := _portal_frame(FOUNDRY_MOUTH)
	var back := _portal_frame(FOUNDRY_THROAT)
	var shape := SightLine.SHAPES.find("octagon")
	var hole := _fit_aperture(back, shape, Vector3(1.0, 1.0, 1.0), 0.4, 4.0)
	var wall := 250.0
	var outer := 275.0
	var floor := -200.0
	var hall_end := _z(285.0)
	_node(null, "Hall", Transform3D.IDENTITY, _mesh("Hall", func(b: Builder) -> void:
		_deck_v(b, "Deck", FOUNDRY_LIP, wall, 200.0, FOUNDRY_MOUTH - 12.0, floor, CHASM_SLOPE)
		for side: float in [-1.0, 1.0]:
			# The walls rise in terraces from the hall's floor, each with its gallery's lip.
			for tier: Array in [[wall, floor, 50.0], [wall + 8.0, 50.0, 120.0], [wall + 16.0, 120.0, 190.0]]:
				var x0: float = tier[0]
				var lo: float = tier[1]
				var hi: float = tier[2]
				b.box("Plate", _at(Vector3((x0 + outer) * 0.5 * side, (lo + hi) * 0.5, (200.0 + hall_end) * 0.5)),
					Vector3(outer - x0, hi - lo, 200.0 - hall_end), 0.9, 0.45)
				b.box("Trim", _at(Vector3((x0 + 1.0) * side, hi - 0.8, (200.0 + hall_end) * 0.5)), Vector3(2.4, 1.6, 200.0 - hall_end), 1.0, 0.7)
			var z := 180.0
			while z >= hall_end + 10.0:
				# Pilasters up the terraces and the roof's cantilevered trusses above them.
				b.box("Trim", _at(Vector3((wall - 3.0) * side, (floor + 50.0) * 0.5, z)), Vector3(6.0, 50.0 - floor, 8.0), 0.9, 0.4)
				b.box("Trim", _at(Vector3((wall + 6.0) * side, 85.0, z)), Vector3(4.0, 70.0, 5.0), 0.9, 0.5)
				b.box("Trim", _at(Vector3((wall + 14.0) * side, 155.0, z)), Vector3(4.0, 70.0, 5.0), 0.9, 0.5)
				var root := Vector3(outer * side, 190.0, z)
				var top := Vector3(outer * side, 206.0, z)
				var tip := Vector3(140.0 * side, 206.0, z)
				b.strut("Trim", top, tip, 3.0)
				b.strut("Trim", root, Vector3(170.0 * side, 200.0, z), 2.4)
				for k in 5:
					b.strut("Trim", root.lerp(Vector3(170.0 * side, 200.0, z), float(k) / 5.0),
						top.lerp(tip, float(k + 1) / 5.0 * 0.8), 1.4)
				z -= 40.0
			b.box("Trim", _at(Vector3(140.0 * side, 206.0, (200.0 + hall_end) * 0.5)), Vector3(4.0, 4.0, 200.0 - hall_end), 1.0, 0.7)
			_rail(b, "Trim", Vector3((wall + 18.0) * side, 191.0, 190.0), Vector3((wall + 18.0) * side, 191.0, hall_end + 6.0), 2.0)
			# The hall's end: a pylon at each wall's end, where the gate's struts take hold.
			b.box("Plate", _at(Vector3((wall + 12.0) * side, 0.0, hall_end - 6.0)), Vector3(26.0, 360.0, 12.0), 0.95, 0.4)
			b.box("Trim", _at(Vector3((wall + 12.0) * side, 181.5, hall_end - 6.0)), Vector3(28.0, 3.0, 14.0), 1.0, 0.7)
			# The flues' collars on the first terrace, at both ends of their glowing tubes.
			for k in FLUES:
				var fz := lerpf(170.0, hall_end + 20.0, float(k) / float(FLUES - 1))
				var foot := Vector3((wall + 4.0) * side, 50.0, fz)
				b.tube("Trim", foot, foot + Vector3(0, 1.5, 0), 3.2, 10)
				b.tube("Trim", foot + Vector3(0, 29.0, 0), foot + Vector3(0, 30.5, 0), 3.2, 10, 1.0)
			# Furnace stacks standing out of the wall, and the gear wheels' bearings and motors.
			for depth: float in FOUNDRY_STACKS:
				_foundry_stack(b, _z(depth), side, wall, floor)
			for depth: float in FOUNDRY_GEARS:
				var gz := _z(depth)
				var py := FOUNDRY_GEAR_Y + FOUNDRY_GEAR_R + 13.0
				b.tube("Trim", Vector3((wall - 8.0) * side, FOUNDRY_GEAR_Y, gz), Vector3((wall + 9.0) * side, FOUNDRY_GEAR_Y, gz), 3.0, 12)
				b.box("Trim", _at(Vector3((wall + 7.0) * side, FOUNDRY_GEAR_Y, gz)), Vector3(4.0, 12.0, 12.0), 1.0, 0.6)
				b.box("Plate", _at(Vector3((wall + 10.0) * side, py, gz)), Vector3(18.0, 14.0, 14.0), 1.0, 0.6)
				b.tube("Trim", Vector3((wall - 8.0) * side, py, gz), Vector3(wall * side, py, gz), 1.6, 10)
		b.box("Plate", _at(Vector3(0.0, (floor + 190.0) * 0.5, 206.0)), Vector3(outer * 2.0, 190.0 - floor, 12.0), 0.85, 0.45)
		# The flywheel's bearing pedestals and the governor's column behind the player.
		for x: float in [-7.0, 7.0]:
			b.box("Plate", _at(Vector3(x, (DECK + 40.0) * 0.5, 150.0)), Vector3(3.0, 40.0 - DECK, 10.0), 0.9, 0.5)
			b.tube("Trim", Vector3(x * 0.8, 40.0, 150.0), Vector3(x * 1.25, 40.0, 150.0), 3.0, 14)
		b.tube("Plate", Vector3(36.0, DECK, 140.0), Vector3(36.0, 22.0, 140.0), 1.2, 10)))
	_node(null, "Lines", Transform3D.IDENTITY, _mesh("Lines", func(b: Builder) -> void:
		_lip_lines(b, "Neon", FOUNDRY_LIP, FOUNDRY_MOUTH - 12.0, 40.0, 30.0, CHASM_SLOPE)
		# Seams in the decks flaring out beside the lips, flush with them.
		for side: float in [-1.0, 1.0]:
			for k: float in [40.0, 90.0]:
				var far := Vector3(minf(CHASM_SLOPE * (FOUNDRY_MOUTH - 12.0) + FOUNDRY_LIP + k, wall - 4.0) * side, DECK + 0.05, _z(FOUNDRY_MOUTH - 12.0))
				var near := Vector3((CHASM_SLOPE * APRON + FOUNDRY_LIP + k) * side, DECK + 0.05, _z(APRON))
				b.strip("Neon", far, near, 0.6, 0.1, 40.0)
			for edge: Vector2 in [Vector2(wall - 0.4, 50.4), Vector2(wall + 7.6, 120.4), Vector2(wall + 15.6, 190.4)]:
				b.strip("Neon", Vector3(edge.x * side, edge.y, hall_end), Vector3(edge.x * side, edge.y, 190.0), 0.9, 0.7, 40.0)
			b.strip("Neon", Vector3(140.0 * side, 203.6, hall_end), Vector3(140.0 * side, 203.6, 190.0), 1.6, 0.8, 40.0)))
	_node(null, "Furnaces", Transform3D.IDENTITY, _mesh("Furnaces", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			for depth: float in FOUNDRY_STACKS:
				# Each stack's furnace mouths, glowing towards the lanes.
				var z := _z(depth)
				for y: float in [8.0, 62.0, 116.0]:
					b.box("Lamp", _at(Vector3((wall - 20.2) * side, y, z)), Vector3(0.6, 16.0, 10.0), 1.0, 0.6)
			var z := 176.0
			while z >= hall_end + 8.0:
				b.box("Lamp", _at(Vector3((wall + 7.7) * side, 85.0, z)), Vector3(0.6, 40.0, 3.0), 1.0, 0.6)
				b.box("Lamp", _at(Vector3((wall + 15.7) * side, 155.0, z + 10.0)), Vector3(0.6, 40.0, 3.0), 1.0, 0.6)
				z -= 20.0))
	_node(null, "River", Transform3D.IDENTITY, _mesh("River", func(b: Builder) -> void:
		b.strip("Molten", Vector3(0.0, RIVER, _z(FOUNDRY_MOUTH - 12.0)), Vector3(0.0, RIVER, 190.0), 30.0, 0.4, 60.0)))
	var gear := _mesh("Gear", func(b: Builder) -> void:
		var axis := Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO)
		var r := FOUNDRY_GEAR_R
		b.gear("Trim", axis, 96, r - 3.0, r - 0.6, r + 1.4, 3.0)
		b.thick_ring("Trim", axis, r * 0.32, r * 0.4, 2.4, 64)
		for k in 8:
			var a := TAU * float(k) / 8.0
			b.strut("Trim", Vector3(0, cos(a), sin(a)) * 3.0, Vector3(0, cos(a), sin(a)) * (r - 2.6), 1.6)
		b.tube("Trim", Vector3(-1.6, 0, 0), Vector3(1.6, 0, 0), 3.0, 12)
		# Its lamps: a lit ring on its face towards the lanes, and beads between the spokes.
		b.thick_ring("Lamp", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.7, 0, 0)), r - 5.2, r - 3.6, 0.4, 96)
		b.thick_ring("Lamp", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(-1.4, 0, 0)), r * 0.4, r * 0.43, 0.4, 48))
	var pinion := _mesh("Pinion", func(b: Builder) -> void:
		b.gear("Trim", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), 32, 1.2, 11.4, 13.4, 3.0)
		b.tube("Trim", Vector3(-1.6, 0, 0), Vector3(1.6, 0, 0), 1.6, 10))
	var flue := _mesh("Flue", func(b: Builder) -> void:
		b.tube("Lamp", Vector3(0, 1.5, 0), Vector3(0, 29.0, 0), 2.2, 10))
	var laser := _mesh("Laser", func(b: Builder) -> void:
		b.beam("Ray", Transform3D.IDENTITY, 200.0, 2.0))
	for side: float in [-1.0, 1.0]:
		var turn := Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)
		for depth: float in FOUNDRY_GEARS:
			var name := "%s%d" % ["L" if side < 0.0 else "R", int(depth)]
			var gz := _z(depth)
			var gx := (wall - 10.0) * side
			_node(null, "Gear_" + name, _at(Vector3(gx, FOUNDRY_GEAR_Y, gz), turn), gear)
			_attach("Gear_" + name, Vector3.ZERO, "Hall", AABB(Vector3(gx - 3.0, FOUNDRY_GEAR_Y - 3.0, gz - 3.0), Vector3(6.0, 6.0, 6.0)))
			_node(null, "Pinion_" + name, _at(Vector3(gx, FOUNDRY_GEAR_Y + FOUNDRY_GEAR_R + 13.0, gz), turn), pinion)
		for depth: float in FOUNDRY_STACKS:
			var name := "%s%d" % ["L" if side < 0.0 else "R", int(depth)]
			var crown := Vector3((wall - 10.0) * side, FOUNDRY_STACK_TOP + 2.0, _z(depth))
			_node(null, "Laser_%sa" % name, _at(crown + Vector3(0, 0, -6.0), _facing(Vector3(0.55 * side, 1.0, -0.35))), laser)
			_node(null, "Laser_%sb" % name, _at(crown + Vector3(0, 0, 6.0), _facing(Vector3(0.75 * side, 1.0, 0.25))), laser)
		for k in FLUES:
			var fz := lerpf(170.0, hall_end + 20.0, float(k) / float(FLUES - 1))
			var name := "Flue_%s%02d" % ["L" if side < 0.0 else "R", k]
			var fx := (wall + 4.0) * side
			_node(null, name, _at(Vector3(fx, 50.0, fz)), flue)
			_attach(name, Vector3(0, 1.0, 0), "Hall", AABB(Vector3(fx - 2.5, 24.0, fz - 2.5), Vector3(5.0, 56.0, 5.0)))
	_foundry_bridges(wall + 18.0, hall_end)
	_foundry_engine()
	_foundry_gate(gate, back, shape, hole, wall, hall_end)
	var sidecar := {
		"format": 1, "name": "Foundry", "author": "Kenbu",
		"about": "A forge megastructure: steel decks flare along a chasm of molten iron to the Crucible Gate, its heat running out to you on the beat.",
		"scene": "scene.glb", "preview": "preview.png", "keep": ["aurora"], "focal_size": 90.0,
		"atmosphere": {"background": "#0e0b0c", "zenith": "#030305", "haze": "#1e1414", "fog": [80.0, 650.0],
			"floor": false, "clear_cone": true},
		"portal": {"style": 0, "shape": "octagon", "corner": hole.w, "light": {"core": 4, "rim": 1}, "flow": "bar", "swirl": 1.0},
		"materials": {
			"Deck": {"kind": "body", "tone": "#0b0c10", "rim_color": "#3a3038", "rim": 0.12, "spill": 0.02, "portal_glow": 0.7},
			"Plate": {"kind": "body", "tone": "#13151b", "rim_color": "#6a5048", "rim": 0.3, "spill": 0.05, "portal_glow": 0.4},
			"Trim": {"kind": "body", "tone": "#22252d", "rim_color": "#c08458", "rim": 0.5, "spill": 0.16, "portal_glow": 0.5},
			"Gate": {"kind": "body", "tone": "#1b1d24", "rim_color": "#e09a60", "rim": 0.55, "spill": 0.2, "portal_glow": 1.0},
			"Glass": {"kind": "body", "tone": "#141218", "rim_color": "#e09060", "rim": 0.7, "spill": 0.3},
			"Neon": {"kind": "light", "gain": 2.4, "rest": "#120a08", "fog_end": 700.0, "flow": 0.75, "flow_duty": 0.4},
			"Molten": {"kind": "light", "gain": 0.7, "rest": "#2a0e04", "fog_end": 900.0, "flow": 0.3, "flow_duty": 0.6},
			"Lamp": {"kind": "light", "gain": 1.6, "rest": "#120906", "fog_end": 650.0},
			"Refractory": {"kind": "light", "gain": 1.5, "rest": "#3a1606", "fog_end": 900.0, "portal_glow": 1.0},
			"Edge": {"kind": "light", "gain": 1.3, "rest": "#2a1006", "fog_end": 900.0, "portal_glow": 1.0},
			"Ray": {"kind": "beam", "gain": 0.35, "taper": 1.2, "fog_end": 600.0},
			"Haze": {"kind": "glow", "gain": 0.2, "billboard": 0.0, "fog_end": 900.0},
			"PortalGlow": {"kind": "portal"},
		},
		"parts": [
			{"nodes": "Hall", "part": "Shell"},
			{"nodes": "Throat", "part": "Portal"},
			{"nodes": "GateFrame", "part": "Decor"},
			{"nodes": "Lines", "part": "Strips", "light": {"type": 4, "ids": "group"}},
			{"nodes": "Furnaces", "part": "Fans", "light": {"type": 0, "ids": "group"}},
			{"nodes": "River", "part": "Strips", "light": {"type": 4, "ids": "group"},
				"drives": [{"channel": "light", "source": "bass", "range": [0.85, 1.0], "flash": true}]},
			{"nodes": "Bridge_*", "part": "Strips", "light": {"type": 4, "order": "near"}},
			{"nodes": "Gear_*", "part": "ShardsLeft|ShardsRight", "rings": true, "light": {"type": [6, 7], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "ring:spin", "gain": 0.35, "ratio": "alternate",
					"max_rate": 18.0, "spring": 0.6, "idle": {"source": "clock", "gain": 2.5, "ratio": "alternate"}}]},
			{"nodes": "Pinion_*", "part": "SmallRings", "rings": true,
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "ring:spin", "gain": -0.35 * FOUNDRY_GEAR_RATIO, "ratio": "alternate",
					"max_rate": 18.0 * FOUNDRY_GEAR_RATIO, "spring": 0.6, "idle": {"source": "clock", "gain": -2.5 * FOUNDRY_GEAR_RATIO, "ratio": "alternate"}}]},
			{"nodes": "Laser_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "laser", "gain": 0.0028, "shape": "sin",
					"range": [-20.0, 20.0], "spring": 0.25, "max_rate": 45.0,
					"idle": {"source": "clock", "gain": 0.03, "spread": 0.21, "shape": "sin", "range": [-12.0, 12.0]}}]},
			{"nodes": "Flue_*", "part": "Spectrum", "light": {"type": [10, 11], "ids": "group"},
				"drives": [{"channel": "light", "source": "band:spread", "range": [0.12, 1.0],
					"spring": 0.07, "idle": {"source": "clock", "gain": 0.08, "spread": 0.031, "shape": "sin",
						"range": [0.2, 0.45]}}]},
			{"nodes": "Flywheel", "part": "Moon", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "clock", "gain": 4.0,
					"idle": {"source": "clock", "gain": 2.0}},
					{"channel": "rotate", "axis": [1, 0, 0], "source": "mids", "gain": 8.0, "integrate": true, "max_rate": 12.0}]},
			{"nodes": "Governor", "part": "SmallRings",
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 40.0,
					"idle": {"source": "clock", "gain": 20.0}}]},
			{"nodes": "Lip", "part": "Portal", "light": {"type": 1, "ids": "group"}},
			{"nodes": "Tunnel_*", "part": "Portal", "light": {"type": 1, "ids": "group"},
				"drives": [TUNNEL_CHASE.merged({"spread": 0.1}, true)]},
			{"nodes": "Iris", "part": "Halo", "rings": true, "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 0.08, "max_rate": 3.0,
					"spring": 1.0, "idle": {"source": "clock", "gain": 0.8}}]},
			{"nodes": "Corona", "part": "Portal", "light": {"type": 1, "ids": "group"}},
		],
	}
	for k in 2:
		(sidecar.parts as Array).append({"nodes": "Trolley%d_*" % (k + 1), "part": "Fans", "light": {"type": 0, "order": "near"},
			"drives": [{"channel": "translate", "axis": [-1, 0, 0], "mirror": "x", "source": "laser", "gain": 0.0007,
				"shape": "sin", "range": [0.0, TROLLEY_TRAVEL], "spring": 0.6, "max_rate": 20.0,
				"idle": {"source": "clock", "gain": 0.01, "spread": 0.3, "shape": "sin", "range": [0.0, 20.0]}}]})
	return {"root": _root, "sidecar": sidecar}


## A furnace stack standing out of the wall at |x| `wall` on `side` at `z` (into the hall's mesh):
## its riveted square shaft from the hall's floor to its crown platform, banded, the frames of its
## three furnace mouths facing the lanes, and its chimney capped above the crown.
static func _foundry_stack(b: Builder, z: float, side: float, wall: float, floor: float) -> void:
	var x := wall * side
	var top := FOUNDRY_STACK_TOP
	b.box("Plate", _at(Vector3(x, (floor + top) * 0.5, z)), Vector3(40.0, top - floor, 20.0), 0.95, 0.4)
	for y: float in [-120.0, -60.0, 0.0, 35.0, 89.0, 143.0]:
		b.box("Trim", _at(Vector3(x, y, z)), Vector3(41.0, 1.6, 21.0), 1.0, 0.7)
	for y: float in [8.0, 62.0, 116.0]:
		b.box("Trim", _at(Vector3((wall - 20.4) * side, y + 9.0, z)), Vector3(1.2, 2.0, 13.0), 1.0, 0.7)
		b.box("Trim", _at(Vector3((wall - 20.4) * side, y - 9.0, z)), Vector3(1.2, 2.0, 13.0), 1.0, 0.7)
		for dz: float in [-6.0, 6.0]:
			b.box("Trim", _at(Vector3((wall - 20.4) * side, y, z + dz)), Vector3(1.2, 20.0, 1.6), 1.0, 0.7)
	b.box("Trim", _at(Vector3(x, top + 1.5, z)), Vector3(44.0, 3.0, 26.0), 1.0, 0.7)
	b.tube("Plate", Vector3(x + 6.0 * side, top + 3.0, z), Vector3(x + 6.0 * side, top + 34.0, z), 5.0, 14)
	b.tube("Trim", Vector3(x + 6.0 * side, top + 34.0, z), Vector3(x + 6.0 * side, top + 36.0, z), 6.4, 14, 1.0)


## Two gantry bridges across the hall's top on the cornices' rails at |x| `rail`, their lamps under
## them; on each two trolleys (one a side) run with the lasers, each hoisting a pour ladle on four
## cables, whose stream of iron falls to the deck while the back lights burn.
func _foundry_bridges(rail: float, hall_end: float) -> void:
	var bridge := _mesh("Bridge", func(b: Builder) -> void:
		b.box("Plate", _at(Vector3(0, 200.0, 0)), Vector3(rail * 2.0 + 6.0, 12.0, 8.0), 1.0, 0.6)
		b.box("Lamp", _at(Vector3(0, 193.8, 0)), Vector3(rail * 2.0 - 10.0, 0.5, 2.0), 1.0, 1.0)
		for x: float in [-rail, rail]:
			b.box("Plate", _at(Vector3(x, 193.0, 0)), Vector3(5.0, 4.0, 14.0), 0.9, 0.6))
	var trolley := _mesh("Trolley", func(b: Builder) -> void:
		b.box("Plate", _at(Vector3(0, 209.0, 0)), Vector3(14.0, 6.0, 12.0), 1.0, 0.6)
		b.tube("Plate", Vector3(0, 213.0, -7.0), Vector3(0, 213.0, 7.0), 2.0, 12)
		for c: Vector2 in [Vector2(-5.0, -5.0), Vector2(5.0, -5.0), Vector2(-5.0, 5.0), Vector2(5.0, 5.0)]:
			b.strut("Plate", Vector3(c.x * 0.4, 194.0, c.y * 0.4), Vector3(c.x * 1.6, 146.0, c.y * 1.2), 0.35)
		b.cylinder("Plate", Transform3D(Basis.IDENTITY, Vector3(0, 132.0, 0)), 6.5, 14.0, 16, 1.0, 0.6, 9.0)
		for x: float in [-9.6, 9.6]:
			b.tube("Plate", Vector3(x, 142.0, 0), Vector3(x * 1.05, 142.0, 0), 1.2, 8)
		b.beam("Ray", Transform3D(_facing(Vector3.DOWN), Vector3(0, 132.0, 0)), 142.0, 2.0))
	for k in 2:
		var depth := 110.0 + 110.0 * k
		var z := _z(depth)
		_node(null, "Bridge_%d" % (k + 1), _at(Vector3(0, 0, z)), bridge)
		_attach("Bridge_%d" % (k + 1), Vector3(rail, 191.0, 0), "Hall", AABB(Vector3(rail - 3.0, 189.0, hall_end), Vector3(6.0, 4.0, 190.0 - hall_end)))
		for side: float in [-1.0, 1.0]:
			var name := "Trolley%d_%s" % [k + 1, "L" if side < 0.0 else "R"]
			_node(null, name, _at(Vector3(TROLLEY_OUT * side, 0, z)), trolley)
			_attach(name, Vector3(0, 206.0, 0), "Bridge_%d" % (k + 1), AABB(Vector3(-rail, 205.0, -5.0), Vector3(rail * 2.0, 2.0, 10.0)))


## Behind the player: the engine's flywheel on its pedestals, its rim lamps carrying the ring
## lights, and its governor's flyballs spinning on their column.
func _foundry_engine() -> void:
	_node(null, "Flywheel", _at(Vector3(0, 40.0, 150.0)), _mesh("Flywheel", func(b: Builder) -> void:
		var axis := Basis(Vector3.UP, PI * 0.5)
		b.torus("Plate", Transform3D(axis, Vector3.ZERO), 44.0, 2.6, 96, 8)
		b.thick_ring("Plate", Transform3D(axis, Vector3.ZERO), 40.0, 43.0, 3.0, 96)
		for k in 8:
			var a := TAU * float(k) / 8.0
			b.strut("Plate", Vector3(0, cos(a), sin(a)) * 3.0, Vector3(0, cos(a), sin(a)) * 40.5, 1.8)
		b.tube("Plate", Vector3(-5.4, 0, 0), Vector3(5.4, 0, 0), 3.4, 16)
		for q in 8:
			var mid := TAU * float(q) / 8.0
			b.torus("Lamp", Transform3D(axis, Vector3(1.7, 0, 0)), 44.0, 0.6, 8, 4, mid - 0.22, mid + 0.22)))
	_node(null, "Governor", _at(Vector3(36.0, 22.0, 140.0)), _mesh("Governor", func(b: Builder) -> void:
		b.tube("Trim", Vector3(0, 0, 0), Vector3(0, 12.0, 0), 0.5, 8)
		b.tube("Trim", Vector3(0, 12.0, 0), Vector3(0, 12.6, 0), 0.9, 8)
		for s: float in [-1.0, 1.0]:
			_boss(b, "Trim", Vector3(0.6 * s, 11.0, 0), Vector3.BACK, 0.4, 0.8)
			b.strut("Trim", Vector3(0.6 * s, 11.0, 0), Vector3(5.0 * s, 5.0, 0), 0.4)
			b.ball("Trim", Transform3D(Basis.IDENTITY, Vector3(5.4 * s, 4.6, 0)), 1.4)))
	_attach("Governor", Vector3.ZERO, "Hall", AABB(Vector3(35.0, 21.0, 139.0), Vector3(2.0, 2.0, 2.0)))


## The Crucible Gate: an octagonal throat `hole` wide receding from its mouth at `gate` to the heat
## at `back`, 160 m deep, its frames' lit edges closing in towards the heat and their light running
## out of it on the beat, eight rails along its corners holding them. At the mouth a lip of glowing
## refractory on eight spokes to an open truss ring, whose struts reach the hall's end pylons and
## whose piers stand down in the chasm; behind the ring a machined ring turns slowly on rollers at the
## spokes' ends; and round the mouth the heat's corona in the haze.
func _foundry_gate(gate: Dictionary, back: Dictionary, shape: int, hole: Vector4, wall: float, hall_end: float) -> void:
	var centre: Vector3 = gate.centre
	_portal_disc(back, shape, hole)
	_node(null, "Lip", _at(centre + Vector3(0, 0, 1.0)), _mesh("Lip", func(b: Builder) -> void:
		b.band("Refractory", Transform3D.IDENTITY, _outline(shape, hole, -0.5, 128), _outline(shape, hole, 3.5, 128), 2.0, 1.0, 1.0)))
	var frames := _receding_tunnel(gate, back, "Tunnel", shape, hole, 7, 5.0, "Gate", "Edge")
	var deepest := frames[0] - centre
	# The rails' corners, the truss ring's (where the spokes meet it) and its outer radius.
	var corners: Array[Vector3] = []
	var ring_corners: Array[Vector3] = []
	for k in 8:
		var a := TAU * (float(k) + 0.5) / 8.0
		var d := Vector3(cos(a), sin(a), 0.0)
		corners.append(d * SightLine.aperture_radius(shape, a, Vector4(hole.x + 4.5, hole.y + 4.5, hole.z + 4.5, hole.w)))
		ring_corners.append(d * SightLine.aperture_radius(shape, a, Vector4(hole.x + 30.0, hole.y + 30.0, hole.z + 30.0, hole.w)))
	var ring := Vector2(ring_corners[0].x, ring_corners[0].y).length() + 10.0
	_node(null, "GateFrame", _at(centre), _mesh("GateFrame", func(b: Builder) -> void:
		# The lip's backing band and the truss ring: two thin bands joined by braces.
		b.band("Gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, -1.5)), _outline(shape, hole, 3.0, 128), _outline(shape, hole, 8.0, 128), 3.0, 1.0, 0.6)
		for z: float in [0.0, -10.0]:
			b.band("Gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, z)), _outline(shape, hole, 28.0, 64), _outline(shape, hole, 32.0, 64), 2.0, 1.0, 0.5)
		for k in 8:
			var c := corners[k]
			var r := ring_corners[k]
			# A rail along the throat's corner from the mouth to the deepest frame, and the spoke from
			# the lip's band to the truss ring, braced to its back band.
			b.strut("Gate", c + Vector3(0, 0, -1.0), c + deepest, 1.6)
			b.box("Gate", _at(c + deepest, Basis(Vector3.BACK, TAU * (float(k) + 0.5) / 8.0)), Vector3(5.0, 5.0, 4.0), 1.0, 0.6)
			b.strut("Gate", c + Vector3(0, 0, -1.5), r, 2.2)
			b.strut("Gate", c + Vector3(0, 0, -3.0), r + Vector3(0, 0, -10.0), 1.4)
			b.box("Gate", _at(r + Vector3(0, 0, -5.0), Basis(Vector3.BACK, TAU * (float(k) + 0.5) / 8.0)), Vector3(6.0, 6.0, 14.0), 1.0, 0.6)
			var d := Vector3(r.x, r.y, 0.0).normalized()
			# The machined ring's roller on the spoke's end.
			b.strut("Gate", r + Vector3(0, 0, -10.0), d * (ring - 3.0) + Vector3(0, 0, -16.0), 1.6)
			b.tube("Gate", d * (ring - 3.0) + Vector3(0, 0, -20.0), d * (ring - 3.0) + Vector3(0, 0, -12.0), 2.6, 12)
		# Struts from the ring's side corners to the hall's end pylons, piers from the low ones down
		# into the chasm.
		for s: float in [-1.0, 1.0]:
			var high := ring_corners[0] if s > 0.0 else ring_corners[3]
			var low := ring_corners[7] if s > 0.0 else ring_corners[4]
			b.strut("Gate", high + Vector3(0, 0, -5.0), Vector3((wall + 12.0) * s, 150.0 - centre.y, hall_end - 8.0 - centre.z), 4.0)
			b.strut("Gate", low + Vector3(0, 0, -5.0), Vector3((wall + 12.0) * s, 20.0 - centre.y, hall_end - 8.0 - centre.z), 4.0)
			b.box("Gate", _at(Vector3(low.x, (low.y - 160.0 - centre.y) * 0.5, -5.0)), Vector3(8.0, low.y + 160.0 + centre.y, 8.0), 0.9, 0.4)
			b.box("Gate", _at(Vector3(low.x, -156.0 - centre.y, -5.0)), Vector3(14.0, 8.0, 14.0), 0.7, 0.3)))
	_node(null, "Iris", _at(centre + Vector3(0, 0, -16.0)), _mesh("Iris", func(b: Builder) -> void:
		b.thick_ring("Gate", Transform3D.IDENTITY, ring, ring + 6.0, 4.0, 192)
		b.thick_ring("Edge", Transform3D(Basis.IDENTITY, Vector3(0, 0, 2.1)), ring + 2.4, ring + 3.6, 0.3, 192)
		for k in 24:
			var a := TAU * float(k) / 24.0
			b.box("Edge", _at(Vector3(cos(a), sin(a), 0) * (ring + 3.0) + Vector3(0, 0, 2.4), Basis(Vector3.BACK, a)), Vector3(3.0, 5.0, 0.6), 1.0, 1.0)))
	_attach("Iris", Vector3.ZERO, "GateFrame", AABB(Vector3(-1.0, -1.0, -18.0), Vector3(2.0, 2.0, 4.0)))
	_portal_corona(gate, maxf(hole.x, hole.y) + 40.0, 340.0, 30.0)


# --- Orrery ---------------------------------------------------------------------------------------

## A celestial orrery in deep space. The player stands on a brass pier at the hub of the Ecliptic, a
## hoop 680 m across lying 110 m below, ringed by ten observation masts whose lanterns, rings and
## lasers keep time; overhead five planets ride lattice arms 160 to 340 m long round the Axis behind
## the player, where the sun burns in its armillary cage; two astrolabe wheels turn to either side;
## ahead, the Armillary Aperture: three graduated rings hung in gimbals around a nebula's slow spiral.
func _orrery() -> Dictionary:
	_begin()
	var gate := _portal_frame(ORRERY_GATE)
	var round := Vector3(1.0, SightLine.SIDE * 2.0 / (SightLine.UP + SightLine.DOWN), SightLine.SIDE * 2.0 / (SightLine.UP + SightLine.DOWN))
	var hole := _fit_aperture(gate, 0, round, 0.0, 4.0)
	var centre: Vector3 = gate.centre
	var hub := Vector3(0.0, HOOP_Y, AXIS_Z)
	var masts := _orrery_masts()
	_node(null, "Hall", Transform3D.IDENTITY, _mesh("Hall", func(b: Builder) -> void:
		_pier_deck(b, "Deck", 18.0, 70.0, HOOP_Y + 6.0)
		# The pier's keel truss down to the hub.
		for x: float in [-8.0, 8.0]:
			b.strut("Brass", Vector3(x, DECK - 6.0, 66.0), Vector3(x * 0.3, HOOP_Y + 8.0, hub.z + 6.0), 1.4)
			b.strut("Brass", Vector3(x * 0.5, DECK - 6.0, -6.0), Vector3(x * 0.3, HOOP_Y + 8.0, hub.z - 6.0), 1.2)
		# The Ecliptic hoop, its hub and the girders joining them.
		b.torus("Deck", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub), HOOP_RADIUS, 6.0, 192, 10)
		b.torus("Brass", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub + Vector3(0, 6.5, 0)), HOOP_RADIUS, 1.2, 192, 6)
		b.cylinder("Deck", Transform3D(Basis.IDENTITY, hub + Vector3(0, -8.0, 0)), 22.0, 16.0, 32, 1.0, 0.5)
		for k in 8:
			var a := TAU * (float(k) + 0.5) / 8.0
			var d := Vector3(sin(a), 0, -cos(a))
			b.strut("Deck", hub + d * 20.0, hub + d * (HOOP_RADIUS - 5.0), 4.0, 0.8, 0.5)
		# The Axis from the hub to its crown, a gear collar at each arm's height.
		b.tube("Brass", hub, Vector3(hub.x, AXIS_TOP, hub.z), 3.5, 16)
		b.tube("Brass", Vector3(hub.x, AXIS_TOP, hub.z), Vector3(hub.x, AXIS_TOP + 4.0, hub.z), 7.0, 16)
		for arm: Array in ORRERY_ARMS:
			b.gear("Brass", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(hub.x, float(arm[0]) - 3.0, hub.z)), 32, 3.6, 8.0, 9.5, 2.5)
		# The masts on the hoop, each with its gallery under its lantern.
		for m: Array in masts:
			var foot: Vector3 = m[0]
			b.cylinder("Brass", Transform3D(Basis.IDENTITY, foot + Vector3(0, -1.0, 0)), 7.0, 8.0, 12, 1.0, 0.6)
			b.tube("Deck", foot, foot + Vector3(0, MAST_HEIGHT, 0), 3.0, 10, 2.0)
			for y: float in [40.0, 90.0, 140.0]:
				b.tube("Brass", foot + Vector3(0, y, 0), foot + Vector3(0, y + 1.5, 0), 4.0, 10)
			b.cylinder("Brass", Transform3D(Basis.IDENTITY, foot + Vector3(0, MAST_HEIGHT, 0)), 9.0, 2.0, 16, 1.0, 0.7)
			b.tube("Brass", foot + Vector3(0, MAST_HEIGHT + 2.0, 0), foot + Vector3(0, MAST_HEIGHT + 12.0, 0), 1.2, 8)
		# The Aperture's keel: a cross girder under the gate struck from the hoop, the trunnion piers.
		var keel_z := centre.z + 16.0
		b.strut("Deck", Vector3(-TRUNNION_X, KEEL_Y, keel_z), Vector3(TRUNNION_X, KEEL_Y, keel_z), 6.0, 0.8, 0.5)
		for s: float in [-1.0, 1.0]:
			var on_hoop := Vector3(TRUNNION_X * s, HOOP_Y, hub.z - sqrt(HOOP_RADIUS * HOOP_RADIUS - TRUNNION_X * TRUNNION_X))
			b.strut("Deck", Vector3(TRUNNION_X * s, KEEL_Y, keel_z), on_hoop, 5.0, 0.8, 0.5)
			b.box("Brass", _at(Vector3(TRUNNION_X * s, KEEL_Y, keel_z)), Vector3(8.0, 8.0, 8.0), 1.0, 0.6)
			b.tube("Deck", Vector3(TRUNNION_X * s, KEEL_Y, keel_z), Vector3(TRUNNION_X * s, centre.y - 8.0, keel_z), 5.0, 12)
			b.box("Brass", _at(Vector3(TRUNNION_X * s, centre.y - 4.0, keel_z)), Vector3(10.0, 8.0, 10.0), 1.0, 0.6)
		# The astrolabes' posts.
		for s: float in [-1.0, 1.0]:
			var at := Vector3(ASTROLABE_X * s, ASTROLABE_Y, ASTROLABE_Z)
			b.tube("Deck", at + Vector3(0, -ASTROLABE_R - 4.0, 0), Vector3(at.x, HOOP_Y, at.z), 3.0, 10)
			b.box("Brass", _at(at + Vector3(0, -ASTROLABE_R - 4.0, 0)), Vector3(10.0, 6.0, 10.0), 1.0, 0.6)
			var turn := _astrolabe_basis(s)
			b.tube("Brass", at + turn.z * -6.0, at + turn.z * 6.0, 4.0, 12)
			b.strut("Deck", at + turn.z * -5.0, at + Vector3(0, -ASTROLABE_R - 2.0, 0), 2.5)
			var pinion := at + turn * Vector3(0, -(ASTROLABE_R + 15.0), 0)
			b.strut("Deck", pinion + turn.z * -5.0, at + Vector3(0, -ASTROLABE_R - 3.0, 0), 2.0)
		# The band columns' brass collars on the hoop, at both ends of their glowing tubes.
		for k in ORRERY_BARS:
			var foot := _orrery_bar(k)
			b.tube("Brass", foot + Vector3(0, -1.0, 0), foot + Vector3(0, 1.5, 0), 3.0, 10)
			b.tube("Brass", foot + Vector3(0, 28.5, 0), foot + Vector3(0, 31.0, 0), 3.0, 10, 1.0)))
	_node(null, "HoopLamps", Transform3D.IDENTITY, _mesh("HoopLamps", func(b: Builder) -> void:
		b.torus("Lamp", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub + Vector3(0, 7.6, 0)), HOOP_RADIUS, 0.6, 192, 4)
		b.torus("Lamp", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), hub + Vector3(0, 0, 0)), HOOP_RADIUS - 6.2, 0.5, 192, 4)))
	var bar := _mesh("Bar", func(b: Builder) -> void:
		b.tube("Lamp", Vector3(0, 1.5, 0), Vector3(0, 28.5, 0), 1.8, 10))
	for k in ORRERY_BARS:
		var foot := _orrery_bar(k)
		var name := "Bar_%02d" % k
		_node(null, name, _at(foot), bar)
		_attach(name, Vector3(0, 1.0, 0), "Hall", AABB(foot + Vector3(-2.2, -26.0, -2.2), Vector3(4.4, 56.0, 4.4)))
	# The masts' lanterns, rings and lasers.
	var lantern := _mesh("Lantern", func(b: Builder) -> void:
		b.cylinder("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 2.0, 0)), 3.0, 6.0, 12, 1.0, 1.0))
	var mast_ring := _mesh("MastRing", func(b: Builder) -> void:
		b.thick_ring("Brass", Transform3D.IDENTITY, 8.0, 10.0, 1.6, 48)
		for k in 24:
			var a := TAU * float(k) / 24.0
			b.box("Brass", _at(Vector3(cos(a), sin(a), 0) * 10.6, Basis(Vector3.BACK, a)), Vector3(1.4, 0.8, 1.2), 1.0, 0.8)
		b.tube("Brass", Vector3(0, -10.0, 0), Vector3(0, -8.0, 0), 0.8, 8))
	var laser := _mesh("Laser", func(b: Builder) -> void:
		b.beam("Ray", Transform3D.IDENTITY, 240.0, 2.0))
	for k in masts.size():
		var foot: Vector3 = masts[k][0]
		var side: float = masts[k][1]
		var name := "%s%d" % ["L" if side < 0.0 else "R", k / 2]
		var top := foot + Vector3(0, MAST_HEIGHT, 0)
		_node(null, "Lantern_" + name, _at(top + Vector3(0, 2.0, 0)), lantern)
		var facing := _facing(Vector3(-top.x, 0, -top.z))
		_node(null, "MastRing_" + name, _at(top + Vector3(0, 23.0, 0), facing), mast_ring)
		_node(null, "Laser_%sa" % name, _at(top + Vector3(0, 12.0, 0), _facing(Vector3(0.5 * side, 1.0, -0.4))), laser)
		_node(null, "Laser_%sb" % name, _at(top + Vector3(0, 12.0, 0), _facing(Vector3(0.8 * side, 1.0, 0.3))), laser)
	_orrery_sky(hub)
	_orrery_astrolabes()
	_orrery_gate(gate, hole)
	var sidecar := {
		"format": 1, "name": "Orrery", "author": "Kenbu",
		"about": "A celestial orrery in deep space: planets wheel overhead on brass arms, and a nebula turns in the Armillary Aperture.",
		"scene": "scene.glb", "preview": "preview.png", "keep": ["aurora", "motes"], "focal_size": 120.0,
		"atmosphere": {"background": "#0a0716", "zenith": "#020108", "haze": "#1a1430", "fog": [90.0, 680.0],
			"floor": false, "clear_cone": true},
		"portal": {"style": 1, "shape": "round", "light": {"core": 6, "rim": 7}, "flow": "bar", "swirl": 1.5},
		"materials": {
			"Deck": {"kind": "body", "tone": "#0c0b12", "rim_color": "#2c2440", "rim": 0.1, "spill": 0.02, "portal_glow": 0.5},
			"Brass": {"kind": "body", "tone": "#2a2214", "rim_color": "#d8b060", "rim": 0.55, "spill": 0.18, "portal_glow": 0.7},
			"Gate": {"kind": "body", "tone": "#221c14", "rim_color": "#e8c070", "rim": 0.6, "spill": 0.2, "portal_glow": 1.0},
			"Truss": {"kind": "body", "tone": "#1e1a16", "rim_color": "#b89050", "rim": 0.5, "spill": 0.1},
			"Glass": {"kind": "body", "tone": "#100e18", "rim_color": "#a0a0e0", "rim": 0.7, "spill": 0.3},
			"Planet": {"kind": "light", "gain": 0.9, "rest": "#120e1c", "fog_end": 800.0, "shade": 0.9,
				"sun": [0.0, SUN_Y, AXIS_Z]},
			"Neon": {"kind": "light", "gain": 2.2, "rest": "#0a0812", "fog_end": 700.0, "flow": 0.75, "flow_duty": 0.4},
			"Lamp": {"kind": "light", "gain": 1.6, "rest": "#0c0a14", "fog_end": 800.0},
			"Tick": {"kind": "light", "gain": 1.8, "rest": "#1a1408", "fog_end": 900.0, "portal_glow": 1.0},
			"Edge": {"kind": "light", "gain": 1.4, "rest": "#140e08", "fog_end": 900.0, "portal_glow": 1.0},
			"Star": {"kind": "light", "gain": 2.6, "rest": "#402008", "fog_end": 900.0},
			"Ray": {"kind": "beam", "gain": 0.35, "taper": 1.2, "fog_end": 700.0},
			"Haze": {"kind": "glow", "gain": 0.2, "billboard": 0.0, "fog_end": 900.0},
			"Flare": {"kind": "glow", "gain": 0.6, "billboard": 1.0, "fog_end": 900.0},
			"PortalGlow": {"kind": "portal"},
		},
		"parts": [
			{"nodes": "Hall", "part": "Shell"},
			{"nodes": "Throat", "part": "Portal"},
			{"nodes": "GateFrame", "part": "Decor"},
			{"nodes": "HoopLamps", "part": "Strips", "light": {"type": 4, "ids": "group"}},
			{"nodes": "Bar_*", "part": "Spectrum", "light": {"type": [10, 11], "ids": "group"},
				"drives": [{"channel": "light", "source": "band:spread", "range": [0.12, 1.0],
					"spring": 0.07, "idle": {"source": "clock", "gain": 0.08, "spread": 0.031, "shape": "sin",
						"range": [0.2, 0.45]}}]},
			{"nodes": "Lantern_*", "part": "Fans", "light": {"type": 0, "order": "near"}},
			{"nodes": "MastRing_*", "part": "SmallRings", "rings": true,
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 1.0, "ratio": "alternate",
					"max_rate": 40.0, "spring": 0.4, "spread": 0.05, "idle": {"source": "clock", "gain": 6.0, "ratio": "alternate"}}]},
			{"nodes": "Laser_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "laser", "gain": 0.0028, "shape": "sin",
					"range": [-24.0, 24.0], "spring": 0.25, "max_rate": 45.0,
					"idle": {"source": "clock", "gain": 0.03, "spread": 0.21, "shape": "sin", "range": [-12.0, 12.0]}}]},
			{"nodes": "Sun", "part": "Moon", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "scale", "source": "bass", "range": [1.0, 1.12], "spring": 0.1, "flash": true}]},
			{"nodes": "Cage_*", "part": "Decor",
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": 3.0, "ratio": "alternate",
					"idle": {"source": "clock", "gain": 1.5, "ratio": "alternate"}}]},
			{"nodes": "Orbit_*", "part": "Decor", "rings": true,
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "clock", "gain": -0.8, "ratio": "index", "max_rate": 4.0,
					"idle": {"source": "clock", "gain": -0.25, "ratio": "index"}}]},
			{"nodes": "Arm_*", "part": "Decor"},
			{"nodes": "Planet_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7], "order": "name"}},
			{"nodes": "Astrolabe_*", "part": "Halo", "rings": true, "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 0.4, "ratio": "alternate",
					"max_rate": 15.0, "spring": 0.6, "idle": {"source": "clock", "gain": 1.5, "ratio": "alternate"}}]},
			{"nodes": "Pinion_*", "part": "Halo", "rings": true,
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": -1.0, "ratio": "alternate",
					"max_rate": 37.5, "spring": 0.6, "idle": {"source": "clock", "gain": -3.75, "ratio": "alternate"}}]},
			{"nodes": "RingI", "part": "Halo", "rings": true, "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 0.3, "range": [-20.0, 20.0],
					"shape": "sin", "spring": 0.8, "max_rate": 4.0, "idle": {"source": "clock", "gain": 0.02, "shape": "sin", "range": [-6.0, 6.0]}}]},
			{"nodes": "RingIII", "part": "Halo", "rings": true, "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "ring:zoom", "gain": 4.0, "clamp": true,
					"range": [-6.0, 6.0], "spring": 1.0, "idle": {"source": "clock", "gain": 0.015, "shape": "sin", "range": [-3.0, 3.0]}}]},
			{"nodes": "RingII", "part": "Halo", "rings": true, "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "ring:zoom", "gain": 4.0, "clamp": true,
					"range": [-6.0, 6.0], "spring": 1.2, "idle": {"source": "clock", "gain": 0.02, "shape": "sin", "range": [-3.0, 3.0]}}]},
			{"nodes": "Corona", "part": "Portal", "light": {"type": 1, "ids": "group"}},
		],
	}
	return {"root": _root, "sidecar": sidecar}


## The masts on the hoop: [foot, side], five a side from 30° off ahead round to 110°.
static func _orrery_masts() -> Array:
	var out: Array = []
	for phi: float in [32.0, 52.0, 72.0, 92.0, 112.0]:
		for side: float in [-1.0, 1.0]:
			var a := deg_to_rad(phi)
			out.append([Vector3(HOOP_RADIUS * sin(a) * side, HOOP_Y + 6.0, AXIS_Z - HOOP_RADIUS * cos(a)), side])
	return out


## Where band bar `k` stands on the hoop, between the masts.
static func _orrery_bar(k: int) -> Vector3:
	var per_side := ORRERY_BARS / 2
	var side := -1.0 if k < per_side else 1.0
	var a := deg_to_rad(36.0 + 72.0 * float(k % per_side) / float(per_side - 1))
	return Vector3(HOOP_RADIUS * sin(a) * side, HOOP_Y + 7.0, AXIS_Z - HOOP_RADIUS * cos(a))


## An astrolabe wheel's turn on side `side`: its face turned 30° from across the lanes towards the
## player.
static func _astrolabe_basis(side: float) -> Basis:
	return Basis(Vector3.UP, deg_to_rad(90.0 - 30.0) * -side)


## The sky's clockwork behind and over the player: the sun in its armillary cage on the Axis, and
## five planets on lattice arms turning round it, each with its counterweight.
func _orrery_sky(hub: Vector3) -> void:
	var sun_at := Vector3(hub.x, SUN_Y, hub.z)
	_node(null, "Sun", _at(sun_at), _mesh("Sun", func(b: Builder) -> void:
		b.sphere("Star", Transform3D.IDENTITY, 26.0, 32, 16)
		b.glow("Flare", Transform3D.IDENTITY, 150.0)))
	var cage := _mesh("Cage", func(b: Builder) -> void:
		b.torus("Brass", Transform3D.IDENTITY, 40.0, 1.0, 96, 6)
		for k in 36:
			var a := TAU * float(k) / 36.0
			b.box("Brass", _at(Vector3(cos(a), sin(a), 0) * 41.2, Basis(Vector3.BACK, a)), Vector3(1.6, 0.6, 0.8), 1.0, 0.8))
	for k in 3:
		var tilt := Basis(Vector3.UP, TAU * float(k) / 3.0) * Basis(Vector3.RIGHT, deg_to_rad(35.0 + 25.0 * float(k)))
		_node(null, "Cage_%d" % (k + 1), _at(sun_at, tilt), cage)
	var truss := _mesh("ArmTruss", func(b: Builder) -> void:
		# A lattice arm one unit long along -Z from its collar (0) to the planet's fork (1), and its
		# counterweight's arm behind; each arm is this scaled to its length.
		var r0 := 0.022
		var r1 := 0.011
		var corners: Array[Vector2] = [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]
		for c: Vector2 in corners:
			b.strut("Truss", Vector3(c.x * r0, c.y * r0, 0.0), Vector3(c.x * r1, c.y * r1, -1.0), 0.004)
		for k in 14:
			var z0 := -float(k) / 14.0
			var z1 := -float(k + 1) / 14.0
			var w0 := lerpf(r0, r1, -z0)
			var w1 := lerpf(r0, r1, -z1)
			for j in 4:
				var p: Vector2 = corners[j]
				var q: Vector2 = corners[(j + 1) % 4]
				b.strut("Truss", Vector3(p.x * w0, p.y * w0, z0), Vector3(q.x * w1, q.y * w1, z1), 0.0025)
		b.strut("Truss", Vector3(0, 0, 0.0), Vector3(0, 0, 0.2), 0.016)
		b.box("Truss", _at(Vector3(0, 0, 0.22)), Vector3(0.05, 0.05, 0.04), 1.0, 0.6)
		b.tube("Truss", Vector3(0, -0.03, 0), Vector3(0, 0.03, 0), 0.03, 16)
		b.box("Truss", _at(Vector3(0, 0, -1.0)), Vector3(0.016, 0.03, 0.016), 1.0, 0.6))
	var planet := _mesh("Planet", func(b: Builder) -> void:
		b.sphere("Planet", Transform3D.IDENTITY, 1.0, 64, 32))
	var ring := _mesh("PlanetRing", func(b: Builder) -> void:
		b.annulus("Brass", Transform3D(Basis(Vector3.RIGHT, deg_to_rad(70.0)), Vector3.ZERO), 1.4, 2.1, 64))
	for k in ORRERY_ARMS.size():
		var arm: Array = ORRERY_ARMS[k]
		var height: float = arm[0]
		var length: float = arm[1]
		var radius: float = arm[2]
		var pivot := _node(null, "Orbit_%d" % (k + 1), _at(Vector3(hub.x, height, hub.z), Basis(Vector3.UP, deg_to_rad(40.0 + 77.0 * k))))
		_node(pivot, "Arm_%d" % (k + 1), Transform3D(Basis.from_scale(Vector3.ONE * length), Vector3.ZERO), truss)
		var tip := Vector3(0, 0, -length - radius * 0.9)
		var name := "Planet_%d" % (k + 1)
		_node(pivot, name, Transform3D(Basis.from_scale(Vector3.ONE * radius), tip), planet)
		if bool(arm[3]):
			_node(pivot, "PlanetRing_%d" % (k + 1), Transform3D(Basis.from_scale(Vector3.ONE * radius), tip), ring)


## The two astrolabe wheels to either side: hollow toothed rims on spoked hubs turning on ring
## spins, each driven by its pinion below, their rims' lamps carrying the ring lights.
func _orrery_astrolabes() -> void:
	var wheel := _mesh("Astrolabe", func(b: Builder) -> void:
		b.gear("Brass", Transform3D.IDENTITY, 96, ASTROLABE_R - 6.0, ASTROLABE_R, ASTROLABE_R + 2.5, 3.0)
		b.thick_ring("Brass", Transform3D.IDENTITY, ASTROLABE_R * 0.55, ASTROLABE_R * 0.6, 2.0, 64)
		for k in 12:
			var a := TAU * float(k) / 12.0
			b.strut("Truss", Vector3(cos(a), sin(a), 0) * 4.0, Vector3(cos(a), sin(a), 0) * (ASTROLABE_R - 5.5), 1.2)
		b.tube("Brass", Vector3(0, 0, -2.0), Vector3(0, 0, 2.0), 5.0, 16)
		b.torus("Lamp", Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.8)), ASTROLABE_R - 3.0, 0.7, 96, 4))
	var pinion := _mesh("AstroPinion", func(b: Builder) -> void:
		b.gear("Brass", Transform3D.IDENTITY, 36, 3.0, 12.5, 15.0, 3.0)
		b.tube("Brass", Vector3(0, 0, -2.0), Vector3(0, 0, 2.0), 3.0, 12))
	for s: float in [-1.0, 1.0]:
		var at := Vector3(ASTROLABE_X * s, ASTROLABE_Y, ASTROLABE_Z)
		var turn := _astrolabe_basis(s)
		var tag := "L" if s < 0.0 else "R"
		_node(null, "Astrolabe_" + tag, _at(at, turn), wheel)
		_node(null, "Pinion_" + tag, _at(at + turn * Vector3(0, -(ASTROLABE_R + 15.0), 0), turn), pinion)


## The Armillary Aperture around the throat (`lip` metres round): ring I of graduations with its
## lamps, rolling on ring spins; ring II tilting on its gimbal pins inside ring III, which pivots on
## its trunnions on the keel's piers with ring zooms; behind, the nebula's corona in the haze.
func _orrery_gate(gate: Dictionary, hole: Vector4) -> void:
	var centre: Vector3 = gate.centre
	var lip := hole.x
	_portal_disc(gate, 0, hole)
	var r2 := lip + 18.0
	var r3 := lip + 36.0
	_node(null, "GateFrame", _at(centre), _mesh("GateFrame", func(b: Builder) -> void:
		# Ring I's bearing ring, with spokes out to ring III's trunnions.
		b.thick_ring("Gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, -3.0)), lip + 9.0, lip + 14.0, 4.0, 192)
		for k in 8:
			var a := TAU * (float(k) + 0.5) / 8.0
			var d := Vector3(cos(a), sin(a), 0)
			b.strut("Gate", d * (lip + 12.0) + Vector3(0, 0, -4.0), d * (r3 + 30.0) + Vector3(0, 0, -6.0), 2.0)
			b.box("Gate", _at(d * (r3 + 30.0) + Vector3(0, 0, -6.0)), Vector3(6.0, 6.0, 6.0), 1.0, 0.6)
		b.torus("Gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, -6.0)), r3 + 30.0, 1.6, 192, 6)
		for s: float in [-1.0, 1.0]:
			b.strut("Gate", Vector3((r3 + 30.0) * s, 0, -6.0), Vector3(TRUNNION_X * s, -4.0, 16.0), 3.0)))
	var ring1 := _node(null, "RingI", _at(centre), _mesh("RingI", func(b: Builder) -> void:
		b.thick_ring("Gate", Transform3D.IDENTITY, lip + 1.5, lip + 9.0, 3.0, 192)
		for k in 120:
			var a := TAU * float(k) / 120.0
			var d := Vector3(cos(a), sin(a), 0)
			var long := k % 10 == 0
			b.box("Tick", Transform3D(Basis(Vector3.BACK, a), d * (lip + (4.5 if long else 3.2)) + Vector3(0, 0, 1.7)),
				Vector3(6.0 if long else 3.2, 0.7, 0.5), 1.0, 1.0)
		b.thick_ring("Tick", Transform3D.IDENTITY, lip - 0.5, lip + 1.5, 3.4, 192)))
	var ring3 := _node(null, "RingIII", _at(centre + Vector3(0, 0, 16.0)), _mesh("RingIII", func(b: Builder) -> void:
		b.thick_ring("Gate", Transform3D.IDENTITY, r3, r3 + 12.0, 6.0, 192)
		b.thick_ring("Edge", Transform3D.IDENTITY, r3 - 0.6, r3 + 0.4, 6.4, 192)
		for k in 72:
			var a := TAU * float(k) / 72.0
			b.box("Gate", Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * (r3 + 9.0) + Vector3(0, 0, 3.2)),
				Vector3(4.0 if k % 6 == 0 else 2.0, 0.6, 0.4), 1.0, 0.8)
		# Its trunnions out to the piers, and the gimbal pins holding ring II at top and bottom.
		for s: float in [-1.0, 1.0]:
			b.tube("Gate", Vector3((r3 + 11.0) * s, 0, 0), Vector3(TRUNNION_X * s, 0, 0), 3.0, 12)
			b.tube("Gate", Vector3(0, (r3 + 1.0) * s, 0), Vector3(0, (r2 + 9.0) * s, -8.0), 2.0, 10)))
	var _r2_node := _node(ring3, "RingII", _at(Vector3(0, 0, -8.0)), _mesh("RingII", func(b: Builder) -> void:
		b.thick_ring("Gate", Transform3D.IDENTITY, r2, r2 + 10.0, 5.0, 192)
		b.thick_ring("Edge", Transform3D.IDENTITY, r2 - 0.5, r2 + 0.5, 5.4, 192)
		for k in 48:
			var a := TAU * float(k) / 48.0
			b.box("Gate", Transform3D(Basis(Vector3.BACK, a), Vector3(cos(a), sin(a), 0) * (r2 + 6.0) + Vector3(0, 0, 2.7)),
				Vector3(2.5, 0.6, 0.4), 1.0, 0.8)))
	_attach("RingII", Vector3(0, r2 + 9.0, 0), "RingIII", AABB(Vector3(-3.0, r2 + 5.0, -12.0), Vector3(6.0, 8.0, 8.0)))
	_portal_corona(gate, lip + 14.0, 310.0, 8.0)


# --- Nave -----------------------------------------------------------------------------------------

## A pointed arch's right half from its springing (`half` metres out, `spring` up) to its crown
## `rise` above it, in `steps` points: two arcs struck from inside the span, meeting at the crown.
static func _pointed(half: float, spring: float, rise: float, steps: int) -> PackedVector2Array:
	var a := (half * half - rise * rise) / (2.0 * half)
	var r := half - a
	var top := acos(clampf(-a / r, -1.0, 1.0))
	var out := PackedVector2Array()
	for k in steps + 1:
		var t := lerpf(0.0, top, float(k) / float(steps))
		out.append(Vector2(a + r * cos(t), spring + r * sin(t)))
	return out


## A cyber cathedral: the player stands on the choir step at the head of a nave 440 m wide whose
## rib vault springs 140 m up to a ridge 330 m overhead, over still water far below. Clustered
## piers march down both sides with searchlights crossing the vault; an organ's pipes rise with the
## music's bands on either wall; great tracery wheels turn on ring
## spins and four coronas hang on chains turning high over the lanes; the west rose glows behind.
## Ahead, through the chancel arch, the Rose Iris: a veil of light in tracery, its 24 glass petals
## flipping in waves.
func _nave() -> Dictionary:
	_begin()
	var gate := _portal_frame(NAVE_GATE)
	var shape := SightLine.SHAPES.find("lancet")
	var hole := _fit_aperture(gate, shape, Vector3(1.0, 1.9, 1.0), 1.3, 4.0)
	var east := _z(NAVE_GATE - 40.0)
	var west := 140.0
	var bays := _nave_bays(east, west)
	_node(null, "Hall", Transform3D.IDENTITY, _mesh("Hall", func(b: Builder) -> void:
		_deck_v(b, "Deck", NAVE_LIP, NAVE_WALL - 16.0, 60.0, NAVE_GATE - 42.0, WATER, CHASM_SLOPE)
		b.slab("Water", PackedVector2Array([Vector2(-NAVE_WALL, west), Vector2(NAVE_WALL, west), Vector2(NAVE_WALL, east - 60.0),
			Vector2(-NAVE_WALL, east - 60.0)]), WATER - 4.0, WATER, 1.0, 0.5)
		for side: float in [-1.0, 1.0]:
			# The walls: an arcade into the water, the triforium's gallery, the clerestory's sills.
			var x := NAVE_WALL * side
			var mid := (west + east) * 0.5
			b.box("Stone", _at(Vector3((NAVE_WALL + 12.0) * side, (WATER + VAULT_SPRING) * 0.5, mid)), Vector3(24.0, VAULT_SPRING - WATER, west - east), 0.9, 0.35)
			b.box("Trim", _at(Vector3(x - 1.5 * side, 60.0, mid)), Vector3(5.0, 3.0, west - east), 1.0, 0.7)
			b.box("Trim", _at(Vector3(x - 1.5 * side, 92.0, mid)), Vector3(5.0, 3.0, west - east), 1.0, 0.7)
			for z in bays:
				# Clustered piers: four shafts and their capital, from the water to the vault's springing.
				for o: Vector2 in [Vector2(-3.0, -3.0), Vector2(3.0, -3.0), Vector2(-3.0, 3.0), Vector2(3.0, 3.0)]:
					b.tube("Stone", Vector3(x - (6.0 + o.x) * side, WATER, z + o.y), Vector3(x - (6.0 + o.x) * side, VAULT_SPRING, z + o.y), 2.4, 8)
				b.box("Trim", _at(Vector3(x - 6.0 * side, VAULT_SPRING + 2.0, z)), Vector3(14.0, 4.0, 14.0), 1.0, 0.6)
				b.box("Trim", _at(Vector3(x - 6.0 * side, 20.0, z)), Vector3(12.0, 3.0, 12.0), 1.0, 0.6)
			# The organ's gallery and its pipes' feet and caps.
			b.box("Stone", _at(Vector3((NAVE_WALL - 10.0) * side, ORGAN_FOOT - 4.0, (ORGAN_FROM + ORGAN_TO) * 0.5)),
				Vector3(20.0, 8.0, ORGAN_FROM - ORGAN_TO + 10.0), 1.0, 0.5)
			for k in ORGAN_PIPES:
				var foot := _organ_pipe(k, side)
				var tall := _organ_height(k)
				b.tube("Glass", foot, foot + Vector3(0, tall, 0), _organ_radius(k), 10)
				b.tube("Trim", foot, foot + Vector3(0, 2.0, 0), _organ_radius(k) * 1.25, 10)
				b.tube("Trim", foot + Vector3(0, tall - 1.0, 0), foot + Vector3(0, tall + 1.0, 0), _organ_radius(k) * 1.25, 10, _organ_radius(k) * 0.9)
		# The vault: transverse ribs every bay, the ridge rib, and the webs between them.
		var profile := _pointed(NAVE_WALL, VAULT_SPRING, VAULT_RISE, 16)
		for z in bays:
			for side: float in [-1.0, 1.0]:
				for k in profile.size() - 1:
					var p0 := profile[k]
					var p1 := profile[k + 1]
					b.strut("Trim", Vector3(p0.x * side, p0.y, z), Vector3(p1.x * side, p1.y, z), 3.0)
		b.box("Trim", _at(Vector3(0, VAULT_SPRING + VAULT_RISE + 2.0, (west + east) * 0.5)), Vector3(4.0, 4.0, west - east), 1.0, 0.7)
		for k in bays.size() - 1:
			var z0: float = bays[k]
			var z1: float = bays[k + 1]
			for side: float in [-1.0, 1.0]:
				for j in profile.size() - 1:
					var p0 := profile[j]
					var p1 := profile[j + 1]
					b.quad("Stone", Vector3(p0.x * side, p0.y + 3.0, z0), Vector3(p1.x * side, p1.y + 3.0, z0),
						Vector3(p1.x * side, p1.y + 3.0, z1), Vector3(p0.x * side, p0.y + 3.0, z1), Vector3(-p0.x * side, -1.0, 0),
						PackedColorArray([Color(0.6, 0.6, 0.6)]))
		# The chancel arch over the void, on its piers, framing the Rose Iris.
		var arch := _pointed(CHANCEL_HALF, CHANCEL_SPRING, CHANCEL_RISE, 20)
		for side: float in [-1.0, 1.0]:
			b.box("Stone", _at(Vector3((CHANCEL_HALF + 10.0) * side, (WATER + CHANCEL_SPRING) * 0.5, east)), Vector3(20.0, CHANCEL_SPRING - WATER, 20.0), 0.9, 0.35)
			for k in arch.size() - 1:
				var p0 := arch[k]
				var p1 := arch[k + 1]
				b.strut("Stone", Vector3((p0.x + 8.0) * side, p0.y + 6.0, east), Vector3((p1.x + 8.0) * side, p1.y + 6.0, east), 16.0, 0.9, 0.6)
				b.strut("Trim", Vector3(p0.x * side, p0.y, east + 9.0), Vector3(p1.x * side, p1.y, east + 9.0), 2.0)
			b.box("Stone", _at(Vector3((NAVE_WALL + CHANCEL_HALF) * 0.5 * side + 0.0, (CHANCEL_SPRING + VAULT_SPRING) * 0.5, east + 4.0)), Vector3(absf(CHANCEL_HALF - NAVE_WALL) + 30.0, 20.0, 10.0), 0.9, 0.5)
		# The west end behind the player, the rose's tracery ring.
		b.box("Stone", _at(Vector3(0, (WATER + VAULT_SPRING) * 0.5, west + 6.0)), Vector3(NAVE_WALL * 2.0 + 48.0, VAULT_SPRING - WATER, 12.0), 0.9, 0.4)
		b.thick_ring("Trim", Transform3D(Basis.IDENTITY, Vector3(0, ROSE_Y, west - 1.0)), 42.0, 48.0, 4.0, 64)
		for k in 16:
			var a := TAU * float(k) / 16.0
			b.strut("Trim", Vector3(0, ROSE_Y, west - 1.5) + Vector3(cos(a), sin(a), 0) * 6.0, Vector3(0, ROSE_Y, west - 1.5) + Vector3(cos(a), sin(a), 0) * 42.0, 1.2)))
	_node(null, "Lines", Transform3D.IDENTITY, _mesh("Lines", func(b: Builder) -> void:
		_lip_lines(b, "Neon", NAVE_LIP, NAVE_GATE - 42.0, 40.0, 40.0, CHASM_SLOPE)
		b.strip("Neon", Vector3(0, VAULT_SPRING + VAULT_RISE - 0.4, east), Vector3(0, VAULT_SPRING + VAULT_RISE - 0.4, west), 1.6, 0.8, 40.0)
		for side: float in [-1.0, 1.0]:
			b.strip("Neon", Vector3((NAVE_WALL - 4.0) * side, 58.2, east), Vector3((NAVE_WALL - 4.0) * side, 58.2, west), 0.8, 0.6, 40.0)
			b.strip("Neon", Vector3((NAVE_WALL - 4.0) * side, 90.2, east), Vector3((NAVE_WALL - 4.0) * side, 90.2, west), 0.8, 0.6, 40.0)))
	_node(null, "Ribs", Transform3D.IDENTITY, _mesh("Ribs", func(b: Builder) -> void:
		# The ribs' lamps flow with the lines.
		var profile := _pointed(NAVE_WALL, VAULT_SPRING, VAULT_RISE, 16)
		for z in bays:
			for side: float in [-1.0, 1.0]:
				for k in profile.size() - 1:
					var p0 := profile[k]
					var p1 := profile[k + 1]
					b.strip("Neon", Vector3(p0.x * side, p0.y - 1.8, z), Vector3(p1.x * side, p1.y - 1.8, z), 0.8, 0.5, 40.0)))
	_node(null, "Windows", Transform3D.IDENTITY, _mesh("Windows", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			for k in bays.size() - 1:
				var z0: float = bays[k]
				var z1: float = bays[k + 1]
				for j in 3:
					var a := lerpf(z0, z1, (float(j) + 0.25) / 3.0)
					var c := lerpf(z0, z1, (float(j) + 0.75) / 3.0)
					var x := (NAVE_WALL - 0.5) * side
					b.quad("Stained", Vector3(x, 98.0, a), Vector3(x, 98.0, c), Vector3(x, 132.0, c), Vector3(x, 132.0, a),
						Vector3(-side, 0, 0), PackedColorArray([Color(0.5, 0.5, 0.5), Color(0.5, 0.5, 0.5), Color(1, 1, 1), Color(1, 1, 1)]))))
	_node(null, "WestRose", _at(Vector3(0, ROSE_Y, west - 2.0)), _mesh("WestRose", func(b: Builder) -> void:
		b.disc("Rose", Transform3D(Basis(Vector3.UP, PI), Vector3.ZERO), 42.0, 48, 3)))
	var pipe_light := _mesh("PipeLight", func(b: Builder) -> void:
		b.tube("Lamp", Vector3(0, 0, 0), Vector3(0, 1.0, 0), 1.0, 8))
	for side: float in [-1.0, 1.0]:
		for k in ORGAN_PIPES:
			var foot := _organ_pipe(k, side)
			var tall := _organ_height(k)
			var r := _organ_radius(k) * 0.7
			var name := "Pipe_%s%02d" % ["L" if side < 0.0 else "R", k]
			_node(null, name, Transform3D(Basis.from_scale(Vector3(r, tall * 0.6, r)), foot + Vector3(0, 2.0, 0)), pipe_light)
			_attach(name, Vector3(0, 0.0, 0), "Hall", AABB(foot + Vector3(-r - 1.0, -tall * 0.5, -r - 1.0), Vector3(2.0 * r + 2.0, tall + 2.0, 2.0 * r + 2.0)))
	var votive := _mesh("Votive", func(b: Builder) -> void:
		for tier in 4:
			for k in 6:
				b.box("Lamp", _at(Vector3(-3.0 - tier * 2.0, 1.0 + tier * 2.2, -6.0 + k * 2.4)), Vector3(0.8, 1.2, 0.8), 1.0, 1.0))
	var search := _mesh("Search", func(b: Builder) -> void:
		b.cylinder("Trim", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 1.5)), 2.0, 3.0, 12, 1.0, 0.6)
		b.beam("Ray", Transform3D.IDENTITY, 280.0, 2.0))
	for side: float in [-1.0, 1.0]:
		for k in bays.size():
			var z: float = bays[k]
			var tag := "%s%d" % ["L" if side < 0.0 else "R", k]
			var x := (NAVE_WALL - 6.0) * side
			_node(null, "Votive_" + tag, _at(Vector3(x - 6.0 * side, 21.5, z), Basis.IDENTITY if side > 0.0 else Basis(Vector3.UP, PI)), votive)
			if k % 2 == 1:
				_node(null, "Search_%sa" % tag, _at(Vector3(x, VAULT_SPRING + 6.0, z - 5.0), _facing(Vector3(-0.6 * side, 1.0, -0.3))), search)
				_node(null, "Search_%sb" % tag, _at(Vector3(x, VAULT_SPRING + 6.0, z + 5.0), _facing(Vector3(-0.4 * side, 1.0, 0.4))), search)
	_nave_wheels()
	_nave_coronas()
	_nave_gate(gate, shape, hole, east)
	var sidecar := {
		"format": 1, "name": "Nave", "author": "Kenbu",
		"about": "A cyber cathedral: an organ breathes with the music under a vault of light, and the Rose Iris opens past the chancel.",
		"scene": "scene.glb", "preview": "preview.png", "keep": [], "focal_size": 100.0,
		"atmosphere": {"background": "#07090f", "zenith": "#020306", "haze": "#141a26", "fog": [80.0, 660.0],
			"floor": false, "clear_cone": true},
		"portal": {"style": 2, "shape": "lancet", "corner": hole.w, "light": {"core": 4, "rim": 1}, "flow": "bar", "swirl": 1.0},
		"materials": {
			"Deck": {"kind": "body", "tone": "#0b0c10", "rim_color": "#283040", "rim": 0.1, "spill": 0.02, "portal_glow": 0.5},
			"Water": {"kind": "body", "tone": "#05070b", "rim_color": "#1a2a40", "rim": 0.25, "spill": 0.0, "portal_glow": 0.6},
			"Stone": {"kind": "body", "tone": "#15171d", "rim_color": "#40506a", "rim": 0.35, "spill": 0.06, "portal_glow": 0.4},
			"Trim": {"kind": "body", "tone": "#22252e", "rim_color": "#80a0d0", "rim": 0.5, "spill": 0.14, "portal_glow": 0.6},
			"Gate": {"kind": "body", "tone": "#1e2028", "rim_color": "#a0c0f0", "rim": 0.55, "spill": 0.2, "portal_glow": 1.0},
			"Glass": {"kind": "body", "tone": "#101218", "rim_color": "#a0c8ff", "rim": 0.7, "spill": 0.3},
			"Stained": {"kind": "panel", "tone": "#0c0d12", "rim_color": "#40506a", "rim": 0.3, "gain": 0.9, "rest": "#0c1018"},
			"Petal": {"kind": "panel", "tone": "#14161c", "rim_color": "#90b0e0", "rim": 0.5, "gain": 1.1, "rest": "#101420"},
			"Neon": {"kind": "light", "gain": 2.2, "rest": "#080a10", "fog_end": 700.0, "flow": 0.75, "flow_duty": 0.4},
			"Lamp": {"kind": "light", "gain": 1.5, "rest": "#0a0c12", "fog_end": 800.0},
			"Edge": {"kind": "light", "gain": 1.5, "rest": "#10141c", "fog_end": 900.0, "portal_glow": 1.0},
			"Rose": {"kind": "light", "gain": 1.2, "rest": "#100c18", "fog_end": 900.0},
			"Ray": {"kind": "beam", "gain": 0.3, "taper": 1.0, "fog_end": 700.0},
			"Haze": {"kind": "glow", "gain": 0.2, "billboard": 0.0, "fog_end": 900.0},
			"PortalGlow": {"kind": "portal"},
		},
		"parts": [
			{"nodes": "Hall", "part": "Shell"},
			{"nodes": "Throat", "part": "Portal"},
			{"nodes": "GateFrame", "part": "Decor"},
			{"nodes": "Lines", "part": "Strips", "light": {"type": 4, "ids": "group"}},
			{"nodes": "Ribs", "part": "Strips", "light": {"type": 4, "ids": "group"}},
			{"nodes": "Windows", "part": "Aurora", "light": {"type": [10, 11], "ids": "group"}},
			{"nodes": "WestRose", "part": "Moon", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "light", "source": "bass", "range": [0.8, 1.0], "flash": true}]},
			{"nodes": "Pipe_*", "part": "Spectrum", "light": {"type": [10, 11], "ids": "group"},
				"drives": [{"channel": "scale", "axis": [0, 1, 0], "source": "band:spread", "range": [0.3, 1.6],
					"spring": 0.07, "idle": {"source": "clock", "gain": 0.08, "spread": 0.031, "shape": "sin", "range": [0.5, 0.9]}}]},
			{"nodes": "Votive_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7], "order": "near"},
				"drives": [{"channel": "light", "source": "treble", "range": [0.85, 1.1], "flash": true}]},
			{"nodes": "Search_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "laser", "gain": 0.0028, "shape": "sin",
					"range": [-25.0, 25.0], "spring": 0.25, "max_rate": 45.0,
					"idle": {"source": "clock", "gain": 0.03, "spread": 0.21, "shape": "sin", "range": [-12.0, 12.0]}}]},
			{"nodes": "Wheel_*", "part": "Halo", "rings": true, "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 0.4, "ratio": "alternate",
					"max_rate": 15.0, "spring": 0.6, "idle": {"source": "clock", "gain": 2.0, "ratio": "alternate"}}]},
			{"nodes": "Gearlet_*", "part": "Halo", "rings": true,
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": -0.667, "ratio": "alternate",
					"max_rate": 25.0, "spring": 0.6, "idle": {"source": "clock", "gain": -3.333, "ratio": "alternate"}}]},
			{"nodes": "Corona_*", "part": "SmallRings", "rings": true, "light": {"type": 0, "order": "near"},
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "ring:spin", "gain": 0.4, "ratio": "alternate",
					"max_rate": 6.0, "spring": 0.6, "idle": {"source": "clock", "gain": 1.0, "ratio": "alternate"}}]},
			{"nodes": "Tracery", "part": "Portal", "light": {"type": 1, "ids": "group"}},
			{"nodes": "Tunnel_*", "part": "Portal", "light": {"type": 1, "ids": "group"}, "drives": [TUNNEL_CHASE]},
			{"nodes": "Petal_*", "part": "Halo", "light": {"type": [10, 11], "order": "name"},
				"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "ring:spin", "gain": 6.0, "spread": 0.04, "shape": "sin",
					"range": [-70.0, 70.0], "spring": 0.5, "max_rate": 90.0,
					"idle": {"source": "clock", "gain": 0.05, "spread": 0.0417, "shape": "sin", "range": [-30.0, 30.0]}}]},
			{"nodes": "Corona", "part": "Portal", "light": {"type": 1, "ids": "group"}},
		],
	}
	return {"root": _root, "sidecar": sidecar}


## The z of each bay's piers and transverse rib, from the chancel to the west end.
static func _nave_bays(east: float, west: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var z := east + 20.0
	while z < west - 10.0:
		out.append(z)
		z += NAVE_BAY
	return out


static func _organ_pipe(k: int, side: float) -> Vector3:
	return Vector3((NAVE_WALL - 6.0 - float(k % 2) * 7.0) * side, ORGAN_FOOT, lerpf(ORGAN_FROM, ORGAN_TO, float(k) / float(ORGAN_PIPES - 1)))


## Pipes stand tallest in the middle of the case.
static func _organ_height(k: int) -> float:
	var t := float(k) / float(ORGAN_PIPES - 1)
	return 40.0 + 70.0 * sin(PI * t)


static func _organ_radius(k: int) -> float:
	return 1.6 + 1.2 * sin(PI * float(k) / float(ORGAN_PIPES - 1))


## The great tracery wheels on the walls, each turned by its gearlet below it.
func _nave_wheels() -> void:
	var wheel := _mesh("Wheel", func(b: Builder) -> void:
		b.gear("Trim", Transform3D.IDENTITY, 72, 26.0, 30.0, 32.5, 2.5)
		b.thick_ring("Trim", Transform3D.IDENTITY, 13.0, 15.0, 2.0, 48)
		for k in 12:
			var a := TAU * float(k) / 12.0
			var d := Vector3(cos(a), sin(a), 0)
			b.strut("Trim", d * 3.0, d * 26.5, 1.0)
			b.strut("Trim", d * 14.0, Vector3(cos(a + TAU / 24.0), sin(a + TAU / 24.0), 0) * 26.5, 0.6)
		b.tube("Trim", Vector3(0, 0, -2.0), Vector3(0, 0, 2.0), 3.5, 12)
		b.torus("Edge", Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.4)), 28.0, 0.6, 96, 4))
	var gearlet := _mesh("Gearlet", func(b: Builder) -> void:
		b.gear("Trim", Transform3D.IDENTITY, 30, 3.0, 11.5, 14.0, 2.5)
		b.tube("Trim", Vector3(0, 0, -2.0), Vector3(0, 0, 2.0), 2.4, 10))
	for side: float in [-1.0, 1.0]:
		for depth: float in [80.0, 200.0]:
			var tag := "%s%d" % ["L" if side < 0.0 else "R", int(depth)]
			var turn := Basis(Vector3.UP, -PI * 0.5 * side)
			var at := Vector3((NAVE_WALL - 3.0) * side, 135.0 - 60.0, _z(depth))
			_node(null, "Wheel_" + tag, _at(at, turn), wheel)
			_node(null, "Gearlet_" + tag, _at(at + Vector3(0, -(32.5 + 13.0) + 1.5, 0), turn), gearlet)


## Four coronas hung high over the lanes on three chains each from bosses in the vault, turning.
func _nave_coronas() -> void:
	var corona := _mesh("CoronaRing", func(b: Builder) -> void:
		b.torus("Trim", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO), 30.0, 1.4, 96, 6)
		b.torus("Trim", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 6.0, 0)), 26.0, 0.8, 96, 6)
		for k in 24:
			var a := TAU * float(k) / 24.0
			var d := Vector3(cos(a), 0, sin(a))
			b.strut("Trim", d * 30.0, d * 26.0 + Vector3(0, 6.0, 0), 0.6)
			b.box("Lamp", _at(d * 30.0 + Vector3(0, 2.0, 0)), Vector3(1.2, 2.4, 1.2), 1.0, 1.0)
		for k in 3:
			var a := TAU * float(k) / 3.0
			b.strut("Trim", Vector3(cos(a), 0, sin(a)) * 30.0, Vector3(0, CORONA_CHAIN, 0), 0.4)
		b.tube("Trim", Vector3(0, CORONA_CHAIN, 0), Vector3(0, CORONA_CHAIN + 2.0, 0), 1.6, 10))
	for k in 4:
		var z := -40.0 - 60.0 * float(k)
		_node(null, "Corona_%d" % (k + 1), _at(Vector3(0, CORONA_Y, z)), corona)


## The Rose Iris round the throat (`hole`, a lancet): a lit tracery frame at the lip, three lancet
## frames receding into it with lit edges whose light runs out of it on the beat, a ring of 24
## glass petals on pivots round them that flip in waves, the outer tracery and a frame holding them,
## braced by buttresses to the chancel's piers and down into the water; behind, its light's corona.
func _nave_gate(gate: Dictionary, shape: int, hole: Vector4, east: float) -> void:
	var centre: Vector3 = gate.centre
	_portal_disc(gate, shape, hole)
	var frames := _tunnel(gate, "Tunnel", shape, hole, 3, 14.0, 0.035, 5.0, "Gate", "Edge")
	var last: Vector4 = frames[frames.size() - 1][1]
	var petal_in := 14.0
	var petal_long := 40.0
	var outer := petal_in + petal_long + 6.0
	_node(null, "Tracery", _at(centre + Vector3(0, 0, 1.0)), _mesh("Tracery", func(b: Builder) -> void:
		b.band("Edge", Transform3D.IDENTITY, _outline(shape, hole, -0.5, 128), _outline(shape, hole, 1.5, 128), 4.4, 1.0, 1.0)
		b.band("Gate", Transform3D.IDENTITY, _outline(shape, hole, 1.5, 128), _outline(shape, hole, 10.0, 128), 4.0, 1.0, 0.7)
		var inner := _outline(shape, hole, 9.0, 48)
		var cusp := _outline(shape, hole, 15.0, 96)
		for k in 48:
			b.strut("Gate", Vector3(inner[k].x, inner[k].y, 0.0), Vector3(cusp[k * 2 + 1].x, cusp[k * 2 + 1].y, 0.0), 0.8)
		# The outer tracery round the petals, beaded, its inner edge lit.
		var back := Transform3D(Basis.IDENTITY, Vector3(0, 0, 1.0))
		b.band("Gate", back, _outline(shape, hole, outer + 2.0, 128), _outline(shape, hole, outer + 12.0, 128), 5.0, 1.0, 0.7)
		var beads := _outline(shape, hole, outer + 7.0, 36)
		for k in 36:
			b.ball("Gate", Transform3D(Basis.IDENTITY, Vector3(beads[k].x, beads[k].y, 3.6)), 2.0)
		b.band("Edge", back, _outline(shape, hole, outer + 1.5, 128), _outline(shape, hole, outer + 2.5, 128), 5.4, 1.0, 1.0)))
	_node(null, "GateFrame", _at(centre), _mesh("GateFrame", func(b: Builder) -> void:
		b.band("Gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, -4.0)), _outline(shape, last, 6.0, 128), _outline(shape, hole, petal_in - 1.0, 128), 4.0, 1.0, 0.6)
		b.band("Gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, -4.0)), _outline(shape, hole, outer - 2.0, 128), _outline(shape, hole, outer + 2.0, 128), 4.0, 1.0, 0.6)
		var a_in := _outline(shape, hole, petal_in - 2.0, 24)
		var a_out := _outline(shape, hole, outer - 1.0, 24)
		var turned := _outline(shape, hole, outer - 1.0, 48)
		for k in 24:
			b.strut("Gate", Vector3(a_in[k].x, a_in[k].y, -5.0), Vector3(turned[(k * 2 + 1) % 48].x, turned[(k * 2 + 1) % 48].y, -5.0), 1.4)
			b.strut("Gate", Vector3(a_in[k].x, a_in[k].y, -5.0), Vector3(a_out[k].x, a_out[k].y, -5.0), 1.0)
		# Buttresses from the outer frame across to the chancel's piers and down into the water.
		var rim := _outline(shape, hole, outer + 1.0, 24)
		for s: float in [-1.0, 1.0]:
			var pier := Vector3((CHANCEL_HALF + 10.0) * s, 0.0, east - centre.z)
			for k: int in ([1, 0, 23] if s > 0.0 else [11, 12, 13]):
				var p := Vector3(rim[k].x, rim[k].y, -4.0)
				b.strut("Gate", p, pier + Vector3(0, p.y, 0), 4.0)
			var low := Vector3(rim[19 if s > 0.0 else 17].x, rim[19 if s > 0.0 else 17].y, -4.0)
			b.strut("Gate", low, Vector3(low.x * 1.1, WATER - centre.y, low.z - 10.0), 5.0)
			b.box("Gate", _at(Vector3(low.x * 1.1, WATER - centre.y + 3.0, low.z - 10.0)), Vector3(12.0, 6.0, 12.0), 1.0, 0.6)))
	var petal := _mesh("Petal", func(b: Builder) -> void:
		# A lancet: its pivot along Y from the petal ring's inner edge out, both faces glazed.
		var outline := PackedVector2Array()
		for k in 9:
			var t := float(k) / 8.0
			outline.append(Vector2(5.5 * sin(PI * minf(t * 1.15, 1.0)) * (1.0 - t * 0.5), petal_long * t))
		for k in range(7, 0, -1):
			var t := float(k) / 8.0
			outline.append(Vector2(-5.5 * sin(PI * minf(t * 1.15, 1.0)) * (1.0 - t * 0.5), petal_long * t))
		b.extrude("Petal", Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.4)), outline, 0.8, 1.0, 0.8)
		b.tube("Petal", Vector3(0, -2.0, 0), Vector3(0, petal_long + 2.0, 0), 0.7, 8))
	var seats := _outline(shape, hole, petal_in, 24)
	for k in 24:
		var a := TAU * float(k) / 24.0
		var name := "Petal_%02d" % k
		var seat := Vector3(seats[k].x, seats[k].y, 0.0)
		_node(null, name, _at(centre + seat + Vector3(0, 0, -1.0), Basis(Vector3.BACK, a - PI * 0.5)), petal)
		_attach(name, Vector3(0, -1.5, 0), "GateFrame", AABB(seat + Vector3(cos(a), sin(a), 0) * -1.5 + Vector3(-3.0, -3.0, -8.0), Vector3(6.0, 6.0, 8.0)))
	_portal_corona(gate, maxf(hole.x, hole.y) + 30.0, 300.0, 8.0)


# --- Transit --------------------------------------------------------------------------------------

## A skyport over a night city. The player stands on a platform's end between two maglev viaducts
## that run out on pylons to the Launch Ring, shuttles riding them to and fro; signal gantries span
## high overhead with their lamps, rings and lasers; the city's grid glows 240 m below and its
## towers rise and fall with the music's bands to either side. Ahead, the Launch Ring: coils of
## light round a throat where light streams past.
func _transit() -> Dictionary:
	_begin()
	var gate := _portal_frame(TRANSIT_GATE)
	var shape := SightLine.SHAPES.find("squircle")
	var round := Vector3(1.0, SightLine.SIDE * 2.0 / (SightLine.UP + SightLine.DOWN), SightLine.SIDE * 2.0 / (SightLine.UP + SightLine.DOWN))
	var hole := _fit_aperture(gate, shape, round, 2.2, 4.0)
	var centre: Vector3 = gate.centre
	var end := _z(TRANSIT_GATE - 20.0)
	_node(null, "Hall", Transform3D.IDENTITY, _mesh("Hall", func(b: Builder) -> void:
		_pier_deck(b, "Deck", 24.0, 60.0, CITY)
		for side: float in [-1.0, 1.0]:
			var x := VIADUCT_X * side
			# The viaduct's deck and its guide rail, from behind the player to the Ring.
			b.box("Deck", _at(Vector3(x, VIADUCT_Y - 3.0, (VIADUCT_BACK + end) * 0.5)), Vector3(18.0, 6.0, VIADUCT_BACK - end), 0.9, 0.5)
			b.box("Plate", _at(Vector3(x, VIADUCT_Y + 1.0, (VIADUCT_BACK + end) * 0.5)), Vector3(4.0, 2.0, VIADUCT_BACK - end), 1.0, 0.7)
			b.box("Plate", _at(Vector3(x, VIADUCT_Y - 3.0, VIADUCT_BACK + 6.0)), Vector3(24.0, 10.0, 12.0), 1.0, 0.6)
			# Its pylons down to the city, splayed.
			var z := VIADUCT_BACK - 20.0
			while z > end + 10.0:
				b.strut("Plate", Vector3(x - 6.0, VIADUCT_Y - 6.0, z), Vector3(x - 14.0 * side - 6.0, CITY, z), 3.0, 0.8, 0.5)
				b.strut("Plate", Vector3(x + 6.0, VIADUCT_Y - 6.0, z), Vector3(x + 14.0 * side + 6.0, CITY, z), 3.0, 0.8, 0.5)
				b.box("Plate", _at(Vector3(x, VIADUCT_Y - 8.0, z)), Vector3(22.0, 4.0, 6.0), 1.0, 0.6)
				z -= 70.0
			# The gantries' legs.
			for depth: float in GANTRIES:
				b.tube("Plate", Vector3(GANTRY_X * side, CITY, _z(depth)), Vector3(GANTRY_X * side, GANTRY_Y, _z(depth)), 4.0, 12)
				b.box("Plate", _at(Vector3(GANTRY_X * side, GANTRY_Y + 2.0, _z(depth))), Vector3(12.0, 8.0, 12.0), 1.0, 0.6)
				b.strut("Plate", Vector3(GANTRY_X * side, VIADUCT_Y - 6.0, _z(depth)), Vector3(x + 9.0 * side, VIADUCT_Y - 6.0, _z(depth)), 2.0)
			# The towers' housings.
			for k in TOWERS:
				var foot := _transit_tower(k, side)
				# An open frame round the lit core: corner posts, a floor band every 40 m, the cap.
				for c: Vector2 in [Vector2(-7.0, -7.0), Vector2(7.0, -7.0), Vector2(-7.0, 7.0), Vector2(7.0, 7.0)]:
					b.tube("Glass", foot + Vector3(c.x, 0, c.y), foot + Vector3(c.x, TOWER_TALL, c.y), 1.2, 6)
				var y := 40.0
				while y < TOWER_TALL:
					b.box("Glass", _at(foot + Vector3(0, y, 0)), Vector3(15.0, 1.2, 15.0), 1.0, 0.7)
					y += 40.0
				b.box("Plate", _at(foot + Vector3(0, TOWER_TALL + 1.5, 0)), Vector3(16.0, 3.0, 16.0), 1.0, 0.7)
		for depth: float in GANTRIES:
			b.box("Plate", _at(Vector3(0, GANTRY_Y + 4.0, _z(depth))), Vector3(GANTRY_X * 2.0 + 8.0, 8.0, 8.0), 1.0, 0.6)
			b.box("Plate", _at(Vector3(0, GANTRY_Y + 10.0, _z(depth))), Vector3(GANTRY_X * 2.0 + 8.0, 2.0, 4.0), 1.0, 0.7)))
	_node(null, "Lines", Transform3D.IDENTITY, _mesh("Lines", func(b: Builder) -> void:
		for side: float in [-1.0, 1.0]:
			for o: float in [-8.6, 8.6]:
				b.strip("Neon", Vector3(VIADUCT_X * side + o, VIADUCT_Y + 0.2, VIADUCT_BACK), Vector3(VIADUCT_X * side + o, VIADUCT_Y + 0.2, end), 0.6, 0.4, 40.0)))
	_node(null, "City", Transform3D.IDENTITY, _mesh("City", func(b: Builder) -> void:
		# The streets' grid far below, out to the sky's edge.
		var reach := sqrt(440.0 * 440.0 - CITY * CITY)
		var x := -360.0
		while x <= 360.0:
			var half := sqrt(maxf(reach * reach - x * x, 0.0))
			b.strip("Street", Vector3(x, CITY, minf(half, 150.0)), Vector3(x, CITY, -half), 1.6, 0.2, 40.0)
			x += 40.0
		var z := 150.0
		while z >= -reach + 10.0:
			var half := sqrt(maxf(reach * reach - z * z, 0.0))
			b.strip("Street", Vector3(-half, CITY, z), Vector3(half, CITY, z), 1.6, 0.2, 40.0)
			z -= 50.0))
	var bar := _mesh("Tower", func(b: Builder) -> void:
		b.box("Lamp", _at(Vector3(0, 0.5, 0)), Vector3(10.0, 1.0, 10.0), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		for k in TOWERS:
			var foot := _transit_tower(k, side)
			var name := "Tower_%s%02d" % ["L" if side < 0.0 else "R", k]
			_node(null, name, Transform3D(Basis.from_scale(Vector3(1.0, TOWER_TALL - 4.0, 1.0)), foot + Vector3(0, 2.0, 0)), bar)
			_attach(name, Vector3.ZERO, "Hall", AABB(foot + Vector3(-7.0, -1.0, -7.0), Vector3(14.0, TOWER_TALL + 2.0, 14.0)))
	var shuttle := _mesh("Shuttle", func(b: Builder) -> void:
		b.box("Plate", _at(Vector3(0, 5.0, 0)), Vector3(12.0, 7.0, 40.0), 1.0, 0.6)
		b.box("Plate", _at(Vector3(0, 1.0, 0)), Vector3(6.0, 2.0, 34.0), 1.0, 0.7)
		b.box("Lamp", _at(Vector3(0, 5.5, -20.2)), Vector3(9.0, 2.0, 0.6), 1.0, 1.0)
		b.box("Lamp", _at(Vector3(0, 5.5, 20.2)), Vector3(9.0, 2.0, 0.6), 1.0, 1.0)
		for side: float in [-1.0, 1.0]:
			b.box("Lamp", _at(Vector3(6.2 * side, 6.5, 0)), Vector3(0.4, 1.2, 34.0), 1.0, 1.0))
	for side: float in [-1.0, 1.0]:
		for k in 2:
			var name := "Shuttle_%s%d" % ["L" if side < 0.0 else "R", k]
			var at := Vector3(VIADUCT_X * side, VIADUCT_Y + 1.0, lerpf(VIADUCT_BACK - 40.0, end + 40.0, 0.3 + 0.4 * float(k)))
			_node(null, name, _at(at), shuttle)
			_attach(name, Vector3.ZERO, "Hall", AABB(Vector3(VIADUCT_X * side - 3.0, VIADUCT_Y - 1.0, end + 18.0),
				Vector3(6.0, 4.0, VIADUCT_BACK - end - 36.0)))
	var lamp := _mesh("Signal", func(b: Builder) -> void:
		b.box("Plate", _at(Vector3(0, -4.0, 0)), Vector3(6.0, 8.0, 4.0), 1.0, 0.6)
		b.box("Lamp", _at(Vector3(0, -4.0, -2.2)), Vector3(4.0, 5.0, 0.4), 1.0, 1.0))
	var ring := _mesh("SignalRing", func(b: Builder) -> void:
		b.thick_ring("Plate", Transform3D.IDENTITY, 7.0, 9.0, 1.4, 48)
		for k in 8:
			var a := TAU * float(k) / 8.0
			b.box("Plate", _at(Vector3(cos(a), sin(a), 0) * 9.6, Basis(Vector3.BACK, a)), Vector3(1.6, 1.2, 1.0), 1.0, 0.8)
		b.tube("Plate", Vector3(0, 9.0, 0), Vector3(0, 12.0, 0), 0.8, 8))
	var laser := _mesh("Laser", func(b: Builder) -> void:
		b.cylinder("Plate", Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0, 1.5)), 1.6, 3.0, 12, 1.0, 0.6)
		b.beam("Ray", Transform3D.IDENTITY, 260.0, 1.6))
	for g in GANTRIES.size():
		var z := _z(GANTRIES[g])
		for k in 6:
			var x := lerpf(-GANTRY_X + 30.0, GANTRY_X - 30.0, float(k) / 5.0)
			var tag := "%d%d" % [g, k]
			_node(null, "Signal_" + tag, _at(Vector3(x, GANTRY_Y, z)), lamp)
			_node(null, "SignalRing_" + tag, _at(Vector3(x, GANTRY_Y + 23.0, z)), ring)
		for side: float in [-1.0, 1.0]:
			var tag := "%s%d" % ["L" if side < 0.0 else "R", g]
			_node(null, "Laser_%sa" % tag, _at(Vector3(GANTRY_X * side, GANTRY_Y + 9.0, z + 5.0), _facing(Vector3(-0.5 * side, 1.0, 0.3))), laser)
			_node(null, "Laser_%sb" % tag, _at(Vector3(GANTRY_X * side, GANTRY_Y + 9.0, z - 5.0), _facing(Vector3(-0.3 * side, 1.0, -0.5))), laser)
	_node(null, "Beacon", _at(Vector3(0, 160.0, 260.0)), _mesh("Beacon", func(b: Builder) -> void:
		b.sphere("Moonlit", Transform3D.IDENTITY, 30.0, 32, 16)))
	_transit_gate(gate, shape, hole, end)
	var sidecar := {
		"format": 1, "name": "Transit", "author": "Kenbu",
		"about": "A skyport over a night city: shuttles race the viaducts and the towers rise with the music, out to the Launch Ring.",
		"scene": "scene.glb", "preview": "preview.png", "keep": ["aurora"], "focal_size": 110.0,
		"atmosphere": {"background": "#0a0c18", "zenith": "#020308", "haze": "#18203a", "fog": [90.0, 700.0],
			"floor": false, "clear_cone": true},
		"portal": {"style": 3, "shape": "squircle", "corner": hole.w, "light": {"core": 4, "rim": 1}, "flow": "beat", "swirl": 1.0},
		"materials": {
			"Deck": {"kind": "body", "tone": "#0b0c12", "rim_color": "#283048", "rim": 0.12, "spill": 0.02, "portal_glow": 0.5},
			"Plate": {"kind": "body", "tone": "#1a1d26", "rim_color": "#90a8d8", "rim": 0.45, "spill": 0.12, "portal_glow": 0.6},
			"Glass": {"kind": "body", "tone": "#0e1018", "rim_color": "#8090c0", "rim": 0.6, "spill": 0.25},
			"Gate": {"kind": "body", "tone": "#1c1f28", "rim_color": "#b0c8f8", "rim": 0.55, "spill": 0.2, "portal_glow": 1.0},
			"Neon": {"kind": "light", "gain": 2.2, "rest": "#080a12", "fog_end": 700.0, "flow": 0.75, "flow_duty": 0.4},
			"Street": {"kind": "light", "gain": 0.7, "rest": "#1a1408", "fog_end": 900.0},
			"Lamp": {"kind": "light", "gain": 1.5, "rest": "#0a0c14", "fog_end": 800.0},
			"Coil": {"kind": "light", "gain": 1.8, "rest": "#0c1020", "fog_end": 900.0, "portal_glow": 1.0},
			"Edge": {"kind": "light", "gain": 1.5, "rest": "#10141c", "fog_end": 900.0, "portal_glow": 1.0},
			"Moonlit": {"kind": "light", "gain": 0.8, "rest": "#141828", "fog_end": 900.0},
			"Ray": {"kind": "beam", "gain": 0.3, "taper": 1.0, "fog_end": 700.0},
			"Haze": {"kind": "glow", "gain": 0.2, "billboard": 0.0, "fog_end": 900.0},
			"PortalGlow": {"kind": "portal"},
		},
		"parts": [
			{"nodes": "Hall", "part": "Shell"},
			{"nodes": "Throat", "part": "Portal"},
			{"nodes": "GateFrame", "part": "Decor"},
			{"nodes": "Lines", "part": "Strips", "light": {"type": 4, "ids": "group"}},
			{"nodes": "City", "part": "Strips", "light": {"type": 4, "ids": "group"}},
			{"nodes": "Beacon", "part": "Moon", "light": {"type": 1, "ids": "group"},
				"drives": [{"channel": "light", "source": "bass", "range": [0.8, 1.0], "flash": true}]},
			{"nodes": "Tower_*", "part": "Spectrum", "light": {"type": [10, 11], "ids": "group"},
				"drives": [{"channel": "scale", "axis": [0, 1, 0], "source": "band:spread", "range": [0.15, 1.0],
					"spring": 0.07, "idle": {"source": "clock", "gain": 0.08, "spread": 0.031, "shape": "sin", "range": [0.3, 0.6]}}]},
			{"nodes": "Shuttle_*", "part": "ShardsLeft|ShardsRight", "light": {"type": [6, 7], "order": "name"},
				"drives": [{"channel": "translate", "axis": [0, 0, 1], "source": "clock", "gain": 0.05, "shape": "tri", "spread": 0.5,
					"range": [-60.0, 60.0], "idle": {"source": "clock", "gain": 0.02, "shape": "tri", "spread": 0.5, "range": [-60.0, 60.0]}}]},
			{"nodes": "Signal_*", "part": "Fans", "light": {"type": 0, "order": "near"}},
			{"nodes": "SignalRing_*", "part": "SmallRings", "rings": true,
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "ring:spin", "gain": 1.0, "ratio": "alternate",
					"max_rate": 40.0, "spring": 0.4, "spread": 0.05, "idle": {"source": "clock", "gain": 6.0, "ratio": "alternate"}}]},
			{"nodes": "Laser_*", "part": "BladesLeft|BladesRight", "light": {"type": [2, 3], "order": "near"},
				"drives": [{"channel": "rotate", "axis": [1, 0, 0], "source": "laser", "gain": 0.0028, "shape": "sin",
					"range": [-25.0, 25.0], "spring": 0.25, "max_rate": 45.0,
					"idle": {"source": "clock", "gain": 0.03, "spread": 0.21, "shape": "sin", "range": [-12.0, 12.0]}}]},
			{"nodes": "CoilRing", "part": "Portal", "light": {"type": 1, "ids": "group"}},
			{"nodes": "Tunnel_*", "part": "Portal", "light": {"type": 1, "ids": "group"}, "drives": [TUNNEL_CHASE]},
			{"nodes": "Prongs", "part": "Fans", "light": {"type": 0, "ids": "group"}},
			{"nodes": "Corona", "part": "Portal", "light": {"type": 1, "ids": "group"}},
		],
	}
	return {"root": _root, "sidecar": sidecar}


static func _transit_tower(k: int, side: float) -> Vector3:
	var row := k % 2
	return Vector3((TOWER_X + 40.0 * float(row)) * side, CITY, lerpf(60.0, -250.0, float(k) / float(TOWERS - 1)))


## The Slip Gate round the throat (`hole`, a squircle): a coil of lamps round its lip, five squircle
## frames receding into it with lit edges whose light runs out of it on each beat, a frame round them
## on two legs down to the city with the viaducts' ends on them and a mast on top, and eight emitter
## prongs from an outer band inwards to lens tips; behind, its light's corona.
func _transit_gate(gate: Dictionary, shape: int, hole: Vector4, end: float) -> void:
	var centre: Vector3 = gate.centre
	_portal_disc(gate, shape, hole)
	var frames := _tunnel(gate, "Tunnel", shape, hole, 5, 10.0, 0.025, 4.0, "Gate", "Edge")
	var last: Vector4 = frames[frames.size() - 1][1]
	var last_z: float = float(frames[frames.size() - 1][0]) - centre.z
	var outer := 48.0
	_node(null, "CoilRing", _at(centre + Vector3(0, 0, 1.0)), _mesh("CoilRing", func(b: Builder) -> void:
		b.band("Edge", Transform3D.IDENTITY, _outline(shape, hole, -0.5, 128), _outline(shape, hole, 1.0, 128), 4.4, 1.0, 1.0)
		b.band("Gate", Transform3D.IDENTITY, _outline(shape, hole, 1.0, 128), _outline(shape, hole, 9.0, 128), 4.0, 1.0, 0.7)
		var coils := _outline(shape, hole, 5.0, 40)
		for k in 40:
			var a := TAU * float(k) / 40.0
			b.box("Coil", _at(Vector3(coils[k].x, coils[k].y, 2.2), Basis(Vector3.BACK, a)), Vector3(6.0, 2.6, 0.6), 1.0, 1.0)))
	_node(null, "GateFrame", _at(centre), _mesh("GateFrame", func(b: Builder) -> void:
		b.band("Gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, last_z * 0.5)), _outline(shape, last, 4.0, 128), _outline(shape, last, 16.0, 128), absf(last_z) + 6.0, 1.0, 0.5)
		b.band("Gate", Transform3D(Basis.IDENTITY, Vector3(0, 0, -5.0)), _outline(shape, hole, outer, 128), _outline(shape, hole, outer + 8.0, 128), 6.0, 1.0, 0.6)
		var rim := _outline(shape, hole, outer + 6.0, 8)
		var inner := _outline(shape, last, 15.0, 8)
		for k in 8:
			# The prongs' sleeves, from the outer band inwards, and the struts holding the tunnel's frame.
			var o := Vector3(rim[k].x, rim[k].y, -5.0)
			var i := Vector3(inner[k].x, inner[k].y, last_z * 0.5)
			b.strut("Gate", o, i, 3.0)
			var d := Vector3(cos(TAU * float(k) / 8.0), sin(TAU * float(k) / 8.0), 0.0)
			b.box("Gate", _at(o - d * 4.0, Basis(Vector3.BACK, TAU * float(k) / 8.0)), Vector3(12.0, 9.0, 10.0), 1.0, 0.6)
		for s: float in [-1.0, 1.0]:
			var hip := Vector3((hole.x + outer + 12.0) * s, 0, -5.0)
			for dz: float in [-12.0, 10.0]:
				b.strut("Gate", hip, Vector3((hole.x + outer + 16.0) * s, CITY - centre.y, dz - 5.0), 5.0)
			b.box("Gate", _at(hip), Vector3(12.0, 16.0, 12.0), 1.0, 0.6)
			b.strut("Gate", hip - Vector3(4.0 * s, 0, 0), Vector3((hole.x + outer + 4.0) * s, 0, -5.0), 4.0)
			# The viaduct's end on the leg.
			b.strut("Gate", Vector3(VIADUCT_X * s, VIADUCT_Y - 3.0 - centre.y, end - centre.z), Vector3((hole.x + outer + 14.0) * s, VIADUCT_Y - 3.0 - centre.y, -5.0), 5.0, 0.8, 0.5)
		b.strut("Gate", Vector3(0, hole.y + outer + 7.0, -5.0), Vector3(0, hole.y + outer + 38.0, -5.0), 3.0)
		b.box("Gate", _at(Vector3(0, hole.y + outer + 40.0, -5.0)), Vector3(14.0, 4.0, 8.0), 1.0, 0.6)))
	var rim := _outline(shape, hole, outer - 2.0, 8)
	var tips := _outline(shape, last, 17.0, 8)
	_node(null, "Prongs", _at(centre), _mesh("Prongs", func(b: Builder) -> void:
		for k in 8:
			var from := Vector3(rim[k].x, rim[k].y, -5.0)
			var to := Vector3(tips[k].x, tips[k].y, last_z * 0.5)
			b.tube("Gate", from, to, 2.6, 10, 1.4)
			b.ball("Coil", Transform3D(Basis.IDENTITY, to + (to - from).normalized() * 1.5), 3.0)))
	_portal_corona(gate, maxf(hole.x, hole.y) + 30.0, 300.0, 8.0)
