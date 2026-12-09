## Environment presets (game/env/presets/): Kenbu's built ones load within their budgets and their
## kind shaders read no depth or screen; nothing of theirs enters the view down the lanes through a
## busy show and their fixings hold at every end of their travel; a preset stands in for Eclipse's
## parts by role and gives them back, leaving Eclipse as it was; a platform's hide flags reach its
## holders; its machinery follows the map's ring spins and zooms, laser speeds, light sides, the
## beat and the music's bands, slower with reduce_flashing and calm in the menus; a frame of it
## allocates nothing; a player's preset is found, has what crosses the view hidden with a note,
## is refused with a reason when broken, and is remembered by the settings.
## Run: godot --headless --xr-mode off --path . --script res://tests/env_presets_test.gd
extends SceneTree

const World = preload("res://game/world.gd")
const Catalog = preload("res://game/env/presets/catalog.gd")
const Sidecar = preload("res://game/env/presets/sidecar.gd")
const Beatmap = preload("res://maps/beatmap.gd")
const Difficulty = preload("res://maps/difficulty.gd")
const Tempo = preload("res://maps/tempo.gd")
const Settings = preload("res://ui/settings.gd")
const Signals = preload("res://game/env/signals.gd")
const Builder = preload("res://tools/env_builder.gd")
const Generator = preload("res://tools/env_presets.gd")
const GltfPreset = preload("res://game/env/presets/gltf_preset.gd")
const SightLine = preload("res://game/env/presets/sight_line.gd")
const Drives = preload("res://game/env/presets/drives.gd")

const SCRATCH: String = "user://env_presets_test"
const STEP: float = 1.0 / 90.0
const KINDS_DIR: String = "res://game/env/presets/kinds"
## Kenbu's own presets' budget on the headset.
const MOST_DRAWS: int = 30
const MOST_TRIANGLES: int = 120000
const MOST_ADDITIVE: int = 6
## The busy show the sight line is held to: how long, and how often its draws are looked at.
const SHOW_SECONDS: float = 24.0
const SHOW_LOOK: float = 0.5
const SCREEN_READS: PackedStringArray = [
	"hint_depth_texture", "hint_screen_texture", "hint_normal_roughness_texture", "DEPTH_TEXTURE",
	"SCREEN_TEXTURE",
]
const FAKE_PLATFORM: String = """extends Node3D
var hides: PackedStringArray = PackedStringArray()
func wants_bands() -> bool:
	return false
func begin_song(_events: Array, _boosts: Array[Vector2], _colors: PackedColorArray) -> void:
	pass
func end_song() -> void:
	pass
func advance(_t: float, _shown: PackedColorArray, _bands: PackedFloat32Array) -> void:
	pass
"""

var _failures: int = 0
var _checks: int = 0
var _started: bool = false
var _errors: ErrorCounter = ErrorCounter.new()


## A script error aborts the function it happens in and the run still exits 0: counted, it fails.
class ErrorCounter:
	extends Logger
	var count: int = 0

	func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String,
			_editor_notify: bool, error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		if error_type == Logger.ERROR_TYPE_SCRIPT:
			count += 1


func _initialize() -> void:
	OS.add_logger(_errors)


func _process(_delta: float) -> bool:
	if _started:
		return false
	_started = true
	_remove_tree(SCRATCH)
	Catalog.user_dir = SCRATCH.path_join("environments")
	_check_built_in()
	_check_shaders()
	_check_extents()
	_check_attachments()
	_check_openness()
	_check_sight_in_play()
	_check_portal_rules()
	_check_portal_feed()
	_check_portal_holes()
	_check_lane_turn()
	_check_swap()
	_check_platform_hides()
	_check_rings()
	_check_zoom()
	_check_lasers()
	_check_light_sides()
	_check_beat()
	_check_bands()
	_check_idle()
	_check_allocation()
	_check_user_presets()
	_remove_tree(SCRATCH)
	_expect(_errors.count == 0, "%d script errors while testing" % _errors.count)
	print("env_presets_test: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
	return false


# --- Kenbu's presets ------------------------------------------------------------------------------

func _check_built_in() -> void:
	var ids := Catalog.installed()
	_expect(ids.size() >= 1 + Catalog.BUILT_IN.size() and ids[0] == Catalog.ECLIPSE,
		"Eclipse first, then Kenbu's presets: %s" % [ids])
	for folder in Catalog.BUILT_IN:
		var id := "kenbu/" + folder
		var sidecar := Sidecar.read(Catalog.dir_of(id))
		_expect(bool(sidecar.ok) and (sidecar.warnings as Array).is_empty(),
			"%s's sidecar reads cleanly: %s %s" % [id, sidecar.problem, sidecar.warnings])
		var info := Catalog.describe(id)
		_expect(String(info.problem).is_empty() and not String(info.name).is_empty(), "%s is described" % id)
		_expect(FileAccess.file_exists(String(info.preview)),
			"%s has its preview picture" % id)
		var preset := Catalog.load_now(id)
		if preset == null:
			_fail("%s loads: %s" % [id, Catalog.describe(id).problem])
			continue
		_expect((preset.get(&"warnings") as PackedStringArray).is_empty(), "%s builds without warnings: %s"
			% [id, preset.get(&"warnings")])
		var cost: Dictionary = preset.call(&"cost")
		_expect(int(cost.draws) <= MOST_DRAWS and int(cost.triangles) <= MOST_TRIANGLES and int(cost.additive) <= MOST_ADDITIVE
			and int(cost.elements) <= 4096 and int(cost.live) > 0, "%s keeps to its budget: %s" % [id, cost])
		_expect(bool(preset.call(&"has_portal")), "%s has its portal at the lanes' end" % id)
		_expect(int(preset.call(&"rings")) > 0, "%s turns rings on ring events" % id)
		var colored := true
		for node in preset.find_children("*", "MultiMeshInstance3D", true, false):
			colored = colored and (node as MultiMeshInstance3D).multimesh.use_colors
		_expect(colored, "%s's draws carry instance colours, which keep GLES's vertex colours" % id)
		preset.free()
	_expect(FileAccess.file_exists(Catalog.dir_of(Catalog.ECLIPSE).path_join("preview.png")),
		"Eclipse has its preview picture")


func _check_shaders() -> void:
	var files := DirAccess.get_files_at(KINDS_DIR)
	_expect(files.size() >= 6, "the kind shaders are there: %s" % [files])
	for file in files:
		if not file.get_extension() in ["gdshader", "gdshaderinc"]:
			continue
		var source := FileAccess.get_file_as_string(KINDS_DIR.path_join(file))
		for read in SCREEN_READS:
			_expect(not read in source, "%s reads no %s (the headset's passes keep no such texture)" % [file, read])


## What drives.gd `extent` promises the sight-line check: bounded sources map through their range,
## an idle drive's range joins its song's, clocks and integrals run without end unless clamped.
func _check_extents() -> void:
	var drives := Drives.new()
	var slam := drives.add({"channel": "translate", "source": "beat_slam", "range": [-7.0, 0.0]}, 2)
	var swing := drives.add({"channel": "rotate", "source": "laser", "gain": 0.003, "shape": "sin", "range": [-20.0, 30.0],
		"idle": {"source": "clock", "shape": "sin", "range": [-25.0, 5.0]}}, 2)
	var spin := drives.add({"channel": "rotate", "source": "clock", "gain": 2.0}, 2)
	var zoom := drives.add({"channel": "translate", "source": "ring:zoom", "clamp": true, "range": [0.0, 12.0]}, 2)
	var turned := drives.add({"channel": "rotate", "source": "mids", "gain": 90.0, "integrate": true}, 2)
	var alternate := drives.add({"channel": "rotate", "source": "bass", "range": [0.0, 10.0], "ratio": "alternate"}, 2)
	var slam_span := drives.extent(slam, 0, 2, 1.0)
	_expect(slam_span.z == 0.0 and slam_span.x <= -7.0 and slam_span.x > -8.0 and slam_span.y >= 0.0 and slam_span.y < 1.0,
		"a slam covers its range and its bounce: %s" % slam_span)
	_expect(drives.extent(swing, 0, 2, 1.0) == Vector3(-25.0, 30.0, 0.0), "a swing covers its range and its idle's: %s"
		% drives.extent(swing, 0, 2, 1.0))
	_expect(drives.extent(spin, 0, 2, 1.0).z == 1.0, "a clock turns without end")
	_expect(drives.extent(zoom, 0, 2, 1.0) == Vector3(0.0, 12.0, 0.0), "a clamped zoom stays in its range: %s"
		% drives.extent(zoom, 0, 2, 1.0))
	_expect(drives.extent(turned, 0, 2, 1.0).z == 1.0, "an integral turns without end")
	_expect(drives.extent(alternate, 1, 2, 1.0) == Vector3(-10.0, 0.0, 0.0),
		"the second of an alternating pair turns the other way: %s" % drives.extent(alternate, 1, 2, 1.0))
	var signals := Signals.new()
	drives.force(1.0)
	_expect(is_equal_approx(drives.value(zoom, 0, 2, 1.0, 0.0, 0, signals, 0.0), 12.0), "forced to its end, a drive gives it")
	_expect(is_equal_approx(drives.value(spin, 0, 2, 1.0, 0.0, 0, signals, 0.0), 360.0),
		"an endless turn forced to its end goes all the way round")
	drives.force(-1.0)


## The fixings each preset's maker declared hold with every drive at every end of its travel.
func _check_attachments() -> void:
	for folder in Catalog.BUILT_IN:
		var prepared := GltfPreset.prepare(Catalog.dir_of("kenbu/" + folder), false, false)
		var declared := (prepared.sidecar.get("attachments", []) as Array).size()
		var problems := Generator.attachment_problems(prepared)
		_expect(declared > 0 and problems.is_empty(), "%s's %d fixings hold: %s" % [folder, declared, problems])


## Every built preset leaves the player room: nothing near, the sky open overhead and ahead
## (tools/env_presets.gd `openness`).
func _check_openness() -> void:
	for folder in Catalog.BUILT_IN:
		var prepared := GltfPreset.prepare(Catalog.dir_of("kenbu/" + folder), false, false)
		var open := Generator.openness(prepared)
		_expect((open.problems as PackedStringArray).is_empty(), "%s is open: %s %s" % [folder, open.summary, open.problems])


## Through a busy show (ring spins and zooms, lasers at speed, every light flashing, the beat and
## swelling bands) no draw of a built preset enters the view down the lanes, but for its dark shell
## and its portal far off.
func _check_sight_in_play() -> void:
	var events: Array = []
	var t := 0.1
	var k := 0
	while t < SHOW_SECONDS:
		events.append([t, 8, 0])
		if k % 6 == 0:
			events.append([t + 0.05, 9, 0])
		for type: int in [1, 2, 3, 6, 7, 10, 11]:
			events.append([t + 0.02 * type, type, [2, 6, 1, 5][(k + type) % 4]])
		t += 0.5
		k += 1
	events.append([0.0, 12, 8])
	events.append([0.0, 13, 8])
	events.append([12.0, 12, 3])
	events.append([12.0, 13, 5])
	var map := _map(events)
	for folder in Catalog.BUILT_IN:
		var id := "kenbu/" + folder
		var sidecar := Sidecar.read(Catalog.dir_of(id))
		var air: Dictionary = sidecar.atmosphere
		var regions: Array = [[SightLine.LANE_VIEW, SightLine.guard_planes(bool(air.get("floor", true)))]]
		var haze: Color = air.get("haze", Color.BLACK)
		var cap := maxf(SightLine.SHELL_HAZE_SHARE * SightLine._luminance(haze.srgb_to_linear()), SightLine.SHELL_LEAST_CAP)
		var world := _world()
		var preset := Catalog.load_now(id)
		world.set_preset(preset)
		var clock := _begin(world, map, false)
		var bands := world.spectrum.bands
		var surfaces := {}
		var seen := {}
		var found: Array = []
		var looks := 0
		var tally := {"tests": 0, "coarse": false, "portal": {"draws": 0, "triangles": 0, "nearest": INF}}
		while clock[0] < SHOW_SECONDS - 0.0001 and found.is_empty():
			var next := clock[0] + SHOW_LOOK
			while clock[0] < next - 0.0001:
				bands.fill(0.5 + 0.5 * sin(clock[0] * 7.0))
				world.spectrum.bands = bands
				clock[0] += STEP
				world._process(STEP)
			looks += 1
			for d in int(preset.call(&"draw_count")):
				var mesh: Mesh = preset.call(&"draw_mesh", d)
				if not surfaces.has(mesh):
					surfaces[mesh] = SightLine._surfaces(mesh, sidecar.materials, cap)
					# The drawn mesh's materials are the kinds' own, nameless: its portal's is known by its shader.
					for s in mesh.get_surface_count():
						var material := mesh.surface_get_material(s) as ShaderMaterial
						(surfaces[mesh][s] as Array)[2] = material != null and material.shader.resource_path.ends_with("portal.gdshader")
				var shell: bool = preset.call(&"draw_holder", d) == &"Shell"
				var portal: bool = preset.call(&"draw_holder", d) == StringName(SightLine.PORTAL_HOLDER)
				for j in int(preset.call(&"draw_size", d)):
					var place: Transform3D = preset.call(&"draw_place", d, j)
					var key := Vector2i(d, j)
					if seen.has(key) and (seen[key] as Transform3D).is_equal_approx(place):
						continue
					seen[key] = place
					var hit := SightLine._test(mesh, surfaces[mesh], place, regions, shell, portal, tally, 0)
					if not hit.is_empty():
						found.append("draw %d (%s) at %.1f s: %.0f m out, %.1f° inside" % [d,
							preset.call(&"draw_holder", d), clock[0], float(hit.depth), float(hit.degrees)])
						break
		_expect(found.is_empty() and looks >= int(SHOW_SECONDS / SHOW_LOOK) - 1 and int(tally.tests) > 0,
			"%s keeps the view down the lanes clear through %d looks at a busy show (%d triangles tested): %s"
			% [folder, looks, int(tally.tests), found])
		world.end_song()
		world.free()


## A player's portal is kept only when it is a portal-kind disc of one part row in the Portal
## holder at least SightLine.PORTAL_NEAREST deep, otherwise hidden with the warning saying why; it
## always stands still, any drives it was given left out.
func _check_portal_rules() -> void:
	var cases: Array = [
		["portal_far", {"depth": 250.0}, ""],
		["portal_near", {"depth": 120.0}, "nearer than %d m" % int(SightLine.PORTAL_NEAREST)],
		["portal_turning", {"depth": 250.0, "drive": true}, "drives are left out"],
		["portal_body", {"depth": 250.0, "kind": "body"}, "view down the lanes"],
		["portal_twice", {"depth": 250.0, "second": true}, "a second portal"],
	]
	for case: Array in cases:
		var dir := Catalog.user_dir.path_join(String(case[0]))
		_write_tiny(dir, Vector3(30.0, 2.0, -60.0), {"portal": case[1]})
		var preset := Catalog.load_now("user/" + String(case[0]))
		if preset == null:
			_fail("%s stands: %s" % [case[0], Catalog.describe("user/" + String(case[0])).problem])
			continue
		var reason := String(case[2])
		var said := ""
		for text: String in preset.get(&"warnings"):
			said += text + "; "
		if reason == "drives are left out":
			_expect(int(preset.get(&"hidden_parts")) == 0 and reason in said,
				"a turning portal stands still, its drives left out: %d hidden, %s" % [int(preset.get(&"hidden_parts")), said])
		elif reason.is_empty():
			_expect(int(preset.get(&"hidden_parts")) == 0 and bool(preset.call(&"has_portal")),
				"a still portal %d m deep is kept: %d hidden, %s" % [int(case[1].depth), int(preset.get(&"hidden_parts")), said])
		else:
			_expect(int(preset.get(&"hidden_parts")) >= 1 and reason in said,
				"%s is hidden because \"%s\": %d hidden, %s" % [case[0], reason, int(preset.get(&"hidden_parts")), said])
		preset.free()


## What the portal's feed gives its shader through a busy show stays within its limits: the level
## and breath move no faster than their rates, the flow at most one band a second and locked to
## the beat, the swirl within its most, the colours never through grey; the caps it was given are
## SightLine's, the one where notes appear lowered by dark notes, and reduce_flashing lowers the
## outer cap.
func _check_portal_feed() -> void:
	var events: Array = []
	for k in 40:
		events.append([0.25 * k, [1, 4][k % 2], [1, 5, 2, 6][k % 4]])
	for soft: bool in [false, true]:
		var world := _world()
		var preset := Catalog.load_now("kenbu/foundry")
		world.set_preset(preset)
		var clock := _begin(world, _map(events), soft)
		var state := {}
		_play(world, clock, 0.5)
		preset.call(&"portal_state", state)
		var last := state.duplicate()
		var fastest := {"level": 0.0, "breath": 0.0, "flow": 0.0, "swirl": 0.0}
		var greyest := 1.0
		var bands := world.spectrum.bands
		while clock[0] < 9.5:
			bands.fill(0.5 + 0.5 * sin(clock[0] * 11.0))
			world.spectrum.bands = bands
			_play(world, clock, clock[0] + STEP)
			preset.call(&"portal_state", state)
			fastest.level = maxf(fastest.level, absf(float(state.level) - float(last.level)) / STEP)
			fastest.breath = maxf(fastest.breath, absf(float(state.breath) - float(last.breath)) / STEP)
			fastest.flow = maxf(fastest.flow, float(state.flow_rate))
			fastest.swirl = maxf(fastest.swirl, float(state.swirl_rate))
			var core: Color = state.core
			if core.v > 0.05:
				greyest = minf(greyest, core.s)
			last = state.duplicate()
		var label := " with reduce_flashing" if soft else ""
		_expect(fastest.level <= GltfPreset.PORTAL_LEVEL_RATE + 0.001 and fastest.breath <= GltfPreset.PORTAL_BREATH_RATE + 0.001,
			"the portal's level and breath ease%s: %.3f and %.3f a second" % [label, fastest.level, fastest.breath])
		_expect(fastest.flow > 0.0 and fastest.flow <= GltfPreset.PORTAL_MOST_FLOW + 0.1,
			"its flow runs at most a band a second%s: %.2f" % [label, fastest.flow])
		_expect(fastest.swirl <= (GltfPreset.PORTAL_SOFT_SWIRL if soft else Sidecar.PORTAL_MOST_SWIRL) + 0.001,
			"its swirl keeps within its most%s: %.2f°/s" % [label, fastest.swirl])
		_expect(greyest > 0.2, "its colour passes round the wheel, not through grey%s: least saturation %.2f" % [label, greyest])
		var material := _portal_material(preset)
		_expect(material != null, "the portal's material is found")
		if material != null:
			var cap_s := float(material.get_shader_parameter(&"cap_s"))
			_expect(cap_s > 0.0 and cap_s <= SightLine.CAP_S + 0.0001
				and is_equal_approx(float(material.get_shader_parameter(&"cap_s_rest")), SightLine.CAP_S)
				and is_equal_approx(float(material.get_shader_parameter(&"cap_n")), SightLine.CAP_N)
				and is_equal_approx(float(material.get_shader_parameter(&"cap_g")), SightLine.CAP_G)
				and is_equal_approx(float(material.get_shader_parameter(&"rate")), SightLine.RATE)
				and is_equal_approx(float(material.get_shader_parameter(&"speed")), SightLine.SPEED)
				and is_equal_approx(float(material.get_shader_parameter(&"wavelength")), SightLine.WAVELENGTH)
				and is_equal_approx(float(material.get_shader_parameter(&"streak_clear")), SightLine.STREAK_CLEAR),
				"the portal holds SightLine's caps: where notes appear %.3f" % cap_s)
			_expect(is_equal_approx(float(material.get_shader_parameter(&"cap_out")),
				SightLine.CAP_OUT_SOFT if soft else SightLine.CAP_OUT), "its outer cap is %s%s" % [
				material.get_shader_parameter(&"cap_out"), label])
		world.end_song()
		world.free()


## Each built-in portal's hole, as its shader draws it (sight_line.gd `aperture_radius` with the
## shape and size gltf_preset.gd gives it), holds the guard's whole cross-section with room to
## spare, and the four have four different outlines.
func _check_portal_holes() -> void:
	var shapes := {}
	for folder in Catalog.BUILT_IN:
		var preset := Catalog.load_now("kenbu/" + folder)
		var material := _portal_material(preset)
		var shape := int(material.get_shader_parameter(&"shape"))
		var size: Vector4 = material.get_shader_parameter(&"aperture")
		var centre: Vector3 = material.get_shader_parameter(&"centre")
		var depth := SightLine.APEX.z - centre.z
		var w := SightLine.SIDE * depth
		var top := SightLine.top(centre.z) - centre.y
		var bottom := centre.y - SightLine.bottom(centre.z)
		var least := INF
		for k in 64:
			var t := float(k) / 64.0
			for p: Vector2 in [Vector2(lerpf(-w, w, t), top), Vector2(w, lerpf(top, -bottom, t)),
					Vector2(lerpf(w, -w, t), -bottom), Vector2(-w, lerpf(-bottom, top, t))]:
				least = minf(least, SightLine.aperture_radius(shape, atan2(p.y, p.x), size) - p.length())
		var across := rad_to_deg(atan(size.x / (SightLine.EYE.z - centre.z)))
		_expect(least > 1.0 and across < 26.0, "%s's %s hole holds the view down the lanes, %.1f m to spare, %.1f° to either side" % [
			folder, SightLine.SHAPES[shape], least, across])
		shapes[shape] = true
		preset.free()
	_expect(shapes.size() == Catalog.BUILT_IN.size(), "every built-in portal has its own outline: %s" % [shapes.keys()])


## While a map turns the lanes, the world hands the turn to every material of the preset, which then
## fades what stands in the turned view (kinds/kind.gdshaderinc); with the song over, it stops.
func _check_lane_turn() -> void:
	var world := _world()
	var preset := Catalog.load_now("kenbu/foundry")
	world.set_preset(preset)
	var turn: Array[float] = [0.0]
	var clock: Array[float] = [0.0]
	world.begin_song(_map([]), Difficulty.new(), func() -> float: return clock[0],
		{"reduce_flashing": false, "song_length": 10.0, "lane_yaw": func() -> float: return turn[0]})
	_play(world, clock, 0.5)
	var straight := _lane_uniforms(preset)
	turn[0] = 0.6
	_play(world, clock, 1.0)
	var turned := _lane_uniforms(preset)
	world.end_song()
	_play(world, clock, 1.2)
	var after := _lane_uniforms(preset)
	_expect(straight == Vector3(0.0, 0.0, 0.0), "lanes that never turn leave the preset as built: %s" % straight)
	_expect(is_equal_approx(turned.x, 0.6) and turned.y == 1.0 and turned.z == 0.0,
		"turned lanes turn every material's clear view with them: %s" % turned)
	_expect(after == Vector3(0.0, 0.0, 0.0), "and after the song it is straight again: %s" % after)
	world.free()


## The least lane turn, the least lane mask and how many materials disagree with the first.
func _lane_uniforms(preset: Node3D) -> Vector3:
	var first := Vector2(INF, INF)
	var odd := 0
	for k in int(preset.call(&"draw_count")):
		var mesh := preset.call(&"draw_mesh", k) as Mesh
		for s in mesh.get_surface_count():
			var material := mesh.surface_get_material(s) as ShaderMaterial
			var turn: Variant = material.get_shader_parameter(&"lane_turn")
			var mask: Variant = material.get_shader_parameter(&"lane_mask")
			var here := Vector2(float(turn) if turn != null else 0.0, float(mask) if mask != null else 0.0)
			if first.x == INF:
				first = here
			elif not here.is_equal_approx(first) and not material.shader.resource_path.ends_with("portal.gdshader"):
				odd += 1
			elif material.shader.resource_path.ends_with("portal.gdshader") and not is_equal_approx(here.x, first.x):
				odd += 1
	return Vector3(first.x, first.y, float(odd))


func _portal_material(preset: Node3D) -> ShaderMaterial:
	var holder := preset.call(&"holder", &"Portal") as Node3D
	if holder == null:
		return null
	for node in holder.find_children("*", "MultiMeshInstance3D", true, false):
		var mesh := (node as MultiMeshInstance3D).multimesh.mesh
		for s in mesh.get_surface_count():
			var material := mesh.surface_get_material(s) as ShaderMaterial
			if material != null and material.get_shader_parameter(&"cap_n") != null:
				return material
	return null


# --- Standing in the world ------------------------------------------------------------------------

func _check_swap() -> void:
	var world := _world()
	var background := (world.part(&"Environment") as WorldEnvironment).environment.background_color
	var eclipse := _eclipse_look(world)
	_expect(eclipse == [1.0, 0.0, 0.0, true], "Eclipse's floor ripples and its sky and motes keep no clear cone: %s"
		% [eclipse])
	world.set_preset(Catalog.load_now("kenbu/nave"))
	_expect(_eclipse_look(world) == [0.0, 1.0, 1.0, false], "a preset in space sets its own floor and clear cone: %s"
		% [_eclipse_look(world)])
	var preset := Catalog.load_now("kenbu/orrery")
	world.set_preset(preset)
	_expect(world.preset_id() == "kenbu/orrery", "the world names the preset standing")
	_expect(world.part(&"Fans") == preset.call(&"holder", &"Fans") and world.part(&"Fans") != world.get_node(^"Fans"),
		"the preset's holder plays the Fans role")
	_expect(not (world.get_node(^"Fans") as Node3D).visible and not (world.get_node(^"Moon") as Node3D).visible,
		"Eclipse's fans and moon are hidden behind it")
	_expect((world.get_node(^"Motes") as Node3D).visible, "the motes it keeps stay")
	_expect(world.scenery_parts().has(&"SmallRings") and world.scenery_parts().has(&"Spectrum"),
		"its own roles join the parts a map may hide")
	_expect((world.part(&"Environment") as WorldEnvironment).environment.background_color != background,
		"its air takes over")
	world.set_preset(null)
	_expect(world.preset_id() == Catalog.ECLIPSE and world.part(&"Fans") == world.get_node(^"Fans"),
		"Eclipse is back in its roles")
	_expect((world.get_node(^"Fans") as Node3D).visible and (world.get_node(^"Moon") as Node3D).visible,
		"and its parts show again")
	_expect((world.part(&"Environment") as WorldEnvironment).environment.background_color == background,
		"with its own air")
	_expect(_eclipse_look(world) == eclipse, "and Eclipse's floor, sky and motes are as they were: %s against %s"
		% [_eclipse_look(world), eclipse])
	world.free()


## The floor's ripple, the sky's and the motes' clear cone (none while the sky wears Eclipse's own
## shader), and whether the floor shows.
func _eclipse_look(world: World) -> Array:
	var sky := world.get(&"_sky") as ShaderMaterial
	return [_uniform(world.get(&"_floor"), &"react"), 0.0 if sky.shader == World.SKY_SHADER else _uniform(sky, &"clear_cone"),
		_uniform(world.get(&"_motes"), &"clear_cone"), (world.get(&"_floor_part") as Node3D).visible]


## A float uniform's value on `material`, or while it has never been set the default its shader
## source gives it (the headless renderer keeps no shader defaults to ask).
func _uniform(material: ShaderMaterial, uniform: StringName) -> float:
	var value: Variant = material.get_shader_parameter(uniform)
	if value != null:
		return float(value)
	var found := RegEx.create_from_string("uniform float %s\\s*=\\s*([-0-9.]+)" % uniform).search(material.shader.code)
	return float(found.get_string(1)) if found != null else NAN


func _check_platform_hides() -> void:
	var world := _world()
	world.set_preset(Catalog.load_now("kenbu/foundry"))
	var script := GDScript.new()
	script.source_code = FAKE_PLATFORM
	script.reload()
	var platform := Node3D.new()
	platform.set_script(script)
	platform.set(&"hides", PackedStringArray(["hideSmallRings", "hideBigRings", "hideRotatingLasers"]))
	world.set_platform(platform)
	for part_name: StringName in [&"SmallRings", &"Halo", &"BladesLeft", &"BladesRight"]:
		var part := world.part(part_name) as Node3D
		_expect(part != null and part != world.get_node_or_null(NodePath(part_name)) and not part.visible,
			"a platform's flags hide the preset's %s" % part_name)
	_expect((world.part(&"Strips") as Node3D).visible, "and leave what they do not name")
	_expect((world.part(&"Portal") as Node3D).visible,
		"big rings hidden leave the portal and its lip lit, so the lanes never end in the dark")
	world.set_platform(null)
	for part_name: StringName in [&"SmallRings", &"Halo", &"BladesLeft"]:
		_expect((world.part(part_name) as Node3D).visible, "the preset's %s is back without the platform" % part_name)
	world.free()


# --- Following the song ---------------------------------------------------------------------------

func _check_rings() -> void:
	var spins: Array = []
	for k in 4:
		spins.append([0.5 + 0.5 * k, 8, 0])
	var turned := _turn("kenbu/foundry", "Gear_*", _map(spins), 2.5, false)
	# A ring event long after keeps the map's own motion rather than Kenbu's automatic one.
	var still := _turn("kenbu/foundry", "Gear_*", _map([[100.0, 8, 0]]), 2.5, false)
	var soft := _turn("kenbu/foundry", "Gear_*", _map(spins), 2.5, true)
	_expect(turned > still + 20.0, "ring spins turn the rings: %.1f° against %.1f° without" % [turned, still])
	_expect(soft < turned * 0.8 and soft > still, "reduce_flashing turns them slower: %.1f° against %.1f°" % [soft, turned])


func _check_zoom() -> void:
	var zoomed := _turn("kenbu/orrery", "RingIII", _map([[0.5, 9, 0]]), 2.5, false)
	var still := _turn("kenbu/orrery", "RingIII", _map([[100.0, 9, 0]]), 2.5, false)
	_expect(zoomed > still + 1.0, "a ring zoom tips the Aperture's outer ring on its trunnions: %.1f° against %.1f°"
		% [zoomed, still])


func _check_lasers() -> void:
	var fast := _turn("kenbu/orrery", "Laser_*", _map([[0.0, 12, 8], [0.0, 13, 8]]), 1.5, false, 0.3)
	var slow := _turn("kenbu/orrery", "Laser_*", _map([[0.0, 12, 0], [0.0, 13, 0]]), 1.5, false, 0.3)
	_expect(fast > slow + 5.0, "laser speed sweeps the masts' lasers: %.1f° at speed 8, %.1f° at 0" % [fast, slow])


func _check_light_sides() -> void:
	var dir := Catalog.dir_of("kenbu/orrery")
	var world := _world()
	var preset := Catalog.load_now("kenbu/orrery")
	world.set_preset(preset)
	var clock := _begin(world, _map([[0.1, 2, 1]]), false)
	_play(world, clock, 1.5)
	var left := 0.0
	var right := 0.0
	for e in _elements(preset, dir, "Laser_*"):
		var glow: Color = preset.call(&"element_light", e)
		var amount := glow.r + glow.g + glow.b
		if int(preset.call(&"element_light_type", e)) == 2:
			left = maxf(left, amount)
		else:
			right = maxf(right, amount)
	_expect(left > 0.2 and right < 0.02, "the left lasers light the left masts' only: %.2f, %.2f" % [left, right])
	world.end_song()
	world.free()


func _check_beat() -> void:
	var dir := Catalog.dir_of("kenbu/foundry")
	var world := _world()
	var preset := Catalog.load_now("kenbu/foundry")
	world.set_preset(preset)
	var frames := _elements(preset, dir, "Tunnel_*")
	var clock := _begin(world, _map([[0.05, 1, 1]]), false)
	_play(world, clock, 2.0 - STEP * 10.0)
	# Over one beat at 120 BPM, when each frame of the gate's tunnel is brightest.
	var peaks := PackedFloat32Array()
	var brightest := PackedFloat32Array()
	var dimmest := PackedFloat32Array()
	for e in frames:
		peaks.append(0.0)
		brightest.append(-INF)
		dimmest.append(INF)
	for k in 46:
		_play(world, clock, 2.0 - STEP * 10.0 + STEP * float(k + 1))
		for j in frames.size():
			var glow: Color = preset.call(&"element_light", frames[j])
			var amount := glow.r + glow.g + glow.b
			if amount > brightest[j]:
				brightest[j] = amount
				peaks[j] = clock[0]
			dimmest[j] = minf(dimmest[j], amount)
	var last := frames.size() - 1
	_expect(absf(peaks[0] - 2.0) < 0.03 and dimmest[0] < brightest[0] * 0.6,
		"the gate's innermost frame lights on the beat: brightest at %.3f s (the beat at 2.000), %.2f to %.2f" % [peaks[0], dimmest[0], brightest[0]])
	_expect(peaks[last] - peaks[0] > 0.2 and peaks[last] - peaks[0] < 0.4,
		"the light runs out of the gate towards the player: its outermost frame %.3f s after the innermost" % (peaks[last] - peaks[0]))
	world.end_song()
	world.free()


func _check_bands() -> void:
	var loud := _band_glow(1.0)
	var quiet := _band_glow(0.05)
	_expect(loud.x > quiet.x * 2.0 and quiet.x > 0.0, "loud bands brighten the hoop's columns: %.3f against %.3f" % [loud.x, quiet.x])
	_expect(loud.y < 0.01 and quiet.y < 0.01, "and the columns stand still: they move %.4f m and %.4f m" % [loud.y, quiet.y])


## How bright, on average, the orrery's band columns glow after three seconds of every band at
## `level`, and how far the farthest of them moved from its rest.
func _band_glow(level: float) -> Vector2:
	var dir := Catalog.dir_of("kenbu/orrery")
	var world := _world()
	var preset := Catalog.load_now("kenbu/orrery")
	world.set_preset(preset)
	var columns := _elements(preset, dir, "Bar_*")
	var rest: Array[Vector3] = []
	for e in columns:
		rest.append((preset.call(&"element_pose", e) as Transform3D).origin)
	var clock := _begin(world, _map([[0.0, 10, 1], [0.0, 11, 1]]), false)
	var bands := world.spectrum.bands
	for k in 180:
		bands.fill(level)
		world.spectrum.bands = bands
		clock[0] += STEP
		world._process(STEP)
	var glow := 0.0
	var moved := 0.0
	for k in columns.size():
		var light := preset.call(&"element_light", columns[k]) as Color
		glow += light.r + light.g + light.b
		moved = maxf(moved, (preset.call(&"element_pose", columns[k]) as Transform3D).origin.distance_to(rest[k]))
	world.end_song()
	world.free()
	return Vector2(glow / float(columns.size()), moved)


## The menus' look: every preset moves, slowly.
func _check_idle() -> void:
	for folder in Catalog.BUILT_IN:
		var world := _world()
		var preset := Catalog.load_now("kenbu/" + folder)
		world.set_preset(preset)
		for k in 30:
			world._process(STEP)
		var count := int(preset.call(&"element_count"))
		var last: Array[Transform3D] = []
		for e in count:
			last.append(preset.call(&"element_pose", e))
		var fastest := 0.0
		var moved := 0.0
		for k in 180:
			world._process(STEP)
			for e in count:
				var pose: Transform3D = preset.call(&"element_pose", e)
				var turn := rad_to_deg((last[e].basis.orthonormalized().inverse() * pose.basis.orthonormalized()).get_rotation_quaternion().get_angle())
				fastest = maxf(fastest, turn / STEP)
				moved += turn + last[e].origin.distance_to(pose.origin)
				last[e] = pose
		_expect(moved > 1.0 and fastest < 100.0, "%s idles calmly: moves %.1f, at most %.0f°/s" % [folder, moved, fastest])
		world.free()


func _check_allocation() -> void:
	var world := _world()
	world.set_preset(Catalog.load_now("kenbu/transit"))
	var events: Array = []
	for k in 20:
		events.append([0.25 * k, 8, 0])
		events.append([0.25 * k + 0.1, k % 8, 1 + k % 3])
	events.append([0.0, 12, 4])
	events.append([0.0, 13, 6])
	var clock := _begin(world, _map(events), false)
	_play(world, clock, 1.0)
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	_play(world, clock, 1.0 + 600.0 * STEP)
	var grown := Performance.get_monitor(Performance.MEMORY_STATIC) - memory
	_expect(Performance.get_monitor(Performance.OBJECT_COUNT) == objects and grown <= 0.0,
		"600 frames of a preset in play allocate nothing (objects %+d, static memory %+d bytes)"
		% [int(Performance.get_monitor(Performance.OBJECT_COUNT) - objects), int(grown)])
	world.end_song()
	world.free()


# --- A player's own -------------------------------------------------------------------------------

func _check_user_presets() -> void:
	var good := Catalog.user_dir.path_join("tiny")
	_expect(_write_tiny(good, Vector3(30.0, 2.0, -60.0), {}) == OK, "a small preset is written")
	_expect(Catalog.installed().has("user/tiny"), "a player's preset is found: %s" % [Catalog.installed()])
	var preset := Catalog.load_now("user/tiny")
	_expect(preset != null and String(Catalog.describe("user/tiny").problem).is_empty(), "and stands")
	if preset != null:
		_expect(int(preset.get(&"hidden_parts")) == 0 and String(Catalog.describe("user/tiny").note).is_empty(),
			"with nothing hidden from it")
		preset.free()

	var crossing := Catalog.user_dir.path_join("crossing")
	_write_tiny(crossing, Vector3(0.0, 2.0, -30.0), {"frame": true, "ray": true})
	preset = Catalog.load_now("user/crossing")
	_expect(preset != null, "one with scenery across the view still stands: %s" % Catalog.describe("user/crossing").problem)
	if preset != null:
		var drawn := 0
		for k in int(preset.call(&"draw_count")):
			drawn += int(preset.call(&"draw_size", k))
		_expect(int(preset.get(&"hidden_parts")) == 2 and drawn == 8,
			"its block and the ray across the lanes are hidden, its lamps and the ring framing them kept: "
			+ "%d hidden, %d drawn" % [int(preset.get(&"hidden_parts")), drawn])
		_expect("hidden" in String(Catalog.describe("user/crossing").note),
			"the settings are told why: %s" % Catalog.describe("user/crossing").note)
		var warned := false
		for text: String in preset.get(&"warnings"):
			warned = warned or ("Block" in text and "view down the lanes" in text)
		_expect(warned, "and the warning names the part: %s" % [preset.get(&"warnings")])
		preset.free()
	var blocked := Catalog.user_dir.path_join("blocked")
	_write_tiny(blocked, Vector3(0.0, 2.0, -30.0), {"lamps_at": Vector3(-3.0, 4.0, -60.0)})
	_expect(Catalog.load_now("user/blocked") == null and "view" in String(Catalog.describe("user/blocked").problem),
		"one whose every part stands in the view is refused: %s" % Catalog.describe("user/blocked").problem)

	var future := Catalog.user_dir.path_join("future")
	_write_tiny(future, Vector3(30.0, 2.0, -60.0), {"format": 2})
	_expect(Catalog.load_now("user/future") == null and "format" in String(Catalog.describe("user/future").problem),
		"a format Kenbu does not read is refused: %s" % Catalog.describe("user/future").problem)

	var unlit := Catalog.user_dir.path_join("unlit")
	_write_tiny(unlit, Vector3(30.0, 2.0, -60.0), {"drop_type": 4})
	_expect(Catalog.load_now("user/unlit") == null and not String(Catalog.describe("user/unlit").problem).is_empty(),
		"one that shows no ground lights is refused: %s" % Catalog.describe("user/unlit").problem)

	var garbled := Catalog.user_dir.path_join("garbled")
	_write_tiny(garbled, Vector3(30.0, 2.0, -60.0), {})
	_write_text(garbled.path_join(Sidecar.FILE), "{\"format\": 1, \"parts\": [")
	_expect(Catalog.load_now("user/garbled") == null and "JSON" in String(Catalog.describe("user/garbled").problem),
		"one whose sidecar is not JSON is refused: %s" % Catalog.describe("user/garbled").problem)

	var sceneless := Catalog.user_dir.path_join("sceneless")
	_write_tiny(sceneless, Vector3(30.0, 2.0, -60.0), {})
	DirAccess.remove_absolute(ProjectSettings.globalize_path(sceneless.path_join("scene.glb")))
	_expect(Catalog.load_now("user/sceneless") == null and "missing" in String(Catalog.describe("user/sceneless").problem),
		"one whose scene is gone is refused: %s" % Catalog.describe("user/sceneless").problem)

	var heavy := Catalog.user_dir.path_join("heavy")
	_write_tiny(heavy, Vector3(30.0, 2.0, -60.0), {})
	var padding := FileAccess.open(heavy.path_join("padding.bin"), FileAccess.WRITE)
	var block := PackedByteArray()
	block.resize(1024 * 1024)
	for k in Sidecar.MOST_BYTES / block.size() + 1:
		padding.store_buffer(block)
	padding.close()
	_expect(Catalog.load_now("user/heavy") == null and "MiB" in String(Catalog.describe("user/heavy").problem),
		"one whose folder is too big is refused: %s" % Catalog.describe("user/heavy").problem)
	_remove_tree(heavy)

	# Links: one back up to its own folder (a loop) is not followed, one standing in for its scene
	# may lead anywhere and is refused.
	var looped := Catalog.user_dir.path_join("looped")
	_write_tiny(looped, Vector3(30.0, 2.0, -60.0), {})
	var linked := OS.execute("ln", ["-s", "..", ProjectSettings.globalize_path(looped.path_join("up"))]) == 0
	var started := Time.get_ticks_msec()
	preset = Catalog.load_now("user/looped")
	_expect(linked and preset != null and Time.get_ticks_msec() - started < 5000,
		"a link back up its own folder is not followed: %s in %d ms" % [Catalog.describe("user/looped").problem, Time.get_ticks_msec() - started])
	if preset != null:
		preset.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(looped.path_join("up")))
	var outward := Catalog.user_dir.path_join("outward")
	_write_tiny(outward, Vector3(30.0, 2.0, -60.0), {})
	var scene := ProjectSettings.globalize_path(outward.path_join("scene.glb"))
	var elsewhere := ProjectSettings.globalize_path(SCRATCH.path_join("elsewhere.glb"))
	DirAccess.rename_absolute(scene, elsewhere)
	OS.execute("ln", ["-s", elsewhere, scene])
	_expect(Catalog.load_now("user/outward") == null and "link" in String(Catalog.describe("user/outward").problem),
		"one whose scene is a link out of its folder is refused: %s" % Catalog.describe("user/outward").problem)
	DirAccess.remove_absolute(scene)
	DirAccess.remove_absolute(elsewhere)

	# Values of the wrong kind are left out or read as their defaults with a warning, never an error.
	var mistyped := Catalog.user_dir.path_join("mistyped")
	_write_tiny(mistyped, Vector3(30.0, 2.0, -60.0), {})
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(mistyped.path_join(Sidecar.FILE)))
	raw.focal_size = [3]
	raw.atmosphere = {"fog": [{}, 3], "floor_react": "loud"}
	raw.portal = {"style": {}, "twist": [1], "shape": 7, "corner": "sharp"}
	raw.materials.Lamp.gain = [1]
	var parts: Array = raw.parts
	parts[1].drives = [{"channel": "rotate", "axis": [0, "up", 0], "source": "ring:spin", "gain": [2], "range": {},
		"spring": "soft", "flash": 1, "shape": 4, "idle": {"source": "clock", "max_rate": []}}]
	parts[2].per_ring = "two"
	parts[2].rings = [true]
	_write_text(mistyped.path_join(Sidecar.FILE), JSON.stringify(raw))
	preset = Catalog.load_now("user/mistyped")
	var notes: PackedStringArray = preset.get(&"warnings") if preset != null else PackedStringArray()
	_expect(preset != null and notes.size() >= 10,
		"one with values of the wrong kind stands, each noted: %s" % [notes])
	if preset != null:
		preset.free()
	raw.format = [1]
	_write_text(mistyped.path_join(Sidecar.FILE), JSON.stringify(raw))
	_expect(Catalog.load_now("user/mistyped") == null and "format" in String(Catalog.describe("user/mistyped").problem),
		"and one whose format is not a number is refused: %s" % Catalog.describe("user/mistyped").problem)

	_check_user_limits()

	var settings := Settings.new()
	settings.path = SCRATCH.path_join("settings.cfg")
	settings.environment = "user/tiny"
	settings.save()
	var read := Settings.new()
	read.path = settings.path
	read.load()
	_expect(read.environment == "user/tiny", "the settings remember the choice: %s" % read.environment)
	var file := ConfigFile.new()
	file.load(settings.path)
	file.set_value("world", "environment", "user/gone")
	file.save(settings.path)
	read.load()
	_expect(read.environment == Catalog.ECLIPSE, "one no longer installed reads as Eclipse: %s" % read.environment)


## A player's preset is held to the documented costs and to its own folder: draws, triangles, a
## .gltf's buffers and images, and its preview picture.
func _check_user_limits() -> void:
	var many := Catalog.user_dir.path_join("many")
	_write_tiny(many, Vector3(30.0, 2.0, -60.0), {"many": GltfPreset.MOST_DRAWS + 4})
	_expect(Catalog.load_now("user/many") == null and "draws" in String(Catalog.describe("user/many").problem),
		"one drawn in more than %d draws is refused: %s" % [GltfPreset.MOST_DRAWS, Catalog.describe("user/many").problem])
	var dense := Catalog.user_dir.path_join("dense")
	_write_tiny(dense, Vector3(30.0, 2.0, -60.0), {"dense": true})
	_expect(Catalog.load_now("user/dense") == null and "triangles" in String(Catalog.describe("user/dense").problem),
		"one of more than %d triangles is refused: %s" % [GltfPreset.MOST_TRIANGLES, Catalog.describe("user/dense").problem])
	_remove_tree(dense)

	# A .gltf whose buffer lies outside its folder: GLTFDocument would follow it.
	var reaching := Catalog.user_dir.path_join("reaching")
	_write_tiny(reaching, Vector3(30.0, 2.0, -60.0), {})
	_write_text(Catalog.user_dir.path_join("outside.bin"), "kenb")
	_write_text(reaching.path_join("scene.gltf"), JSON.stringify({"asset": {"version": "2.0"},
		"buffers": [{"uri": "../outside.bin", "byteLength": 4}]}))
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(reaching.path_join(Sidecar.FILE)))
	raw.scene = "scene.gltf"
	_write_text(reaching.path_join(Sidecar.FILE), JSON.stringify(raw))
	_expect(Catalog.load_now("user/reaching") == null and "not a file inside" in String(Catalog.describe("user/reaching").problem),
		"one whose .gltf reads a buffer outside its folder is refused: %s" % Catalog.describe("user/reaching").problem)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Catalog.user_dir.path_join("outside.bin")))

	# Previews: one too big to decode, one that is a link out of the folder; both left out.
	var pictured := Catalog.user_dir.path_join("pictured")
	_write_tiny(pictured, Vector3(30.0, 2.0, -60.0), {})
	var wide := Image.create(Sidecar.PREVIEW_MOST_SIDE + 1, 8, false, Image.FORMAT_RGB8)
	wide.save_png(pictured.path_join("preview.png"))
	_expect(String(Catalog.describe("user/pictured").preview).is_empty(),
		"a preview wider than %d pixels is never decoded: %s" % [Sidecar.PREVIEW_MOST_SIDE, Catalog.describe("user/pictured").preview])
	var small := Image.create(64, 36, false, Image.FORMAT_RGB8)
	var elsewhere := ProjectSettings.globalize_path(SCRATCH.path_join("elsewhere.png"))
	small.save_png(elsewhere)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pictured.path_join("preview.png")))
	OS.execute("ln", ["-s", elsewhere, ProjectSettings.globalize_path(pictured.path_join("preview.png"))])
	# The settings read a sidecar again only once it changes.
	var raw_pictured := FileAccess.get_file_as_string(pictured.path_join(Sidecar.FILE))
	_write_text(pictured.path_join(Sidecar.FILE), raw_pictured + " ")
	_expect(String(Catalog.describe("user/pictured").preview).is_empty(),
		"a preview that is a link out of its folder is not read: %s" % Catalog.describe("user/pictured").preview)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(pictured.path_join("preview.png")))
	small.save_png(pictured.path_join("preview.png"))
	_write_text(pictured.path_join(Sidecar.FILE), raw_pictured)
	_expect(String(Catalog.describe("user/pictured").preview).ends_with("preview.png"),
		"and a small one in its folder is shown: %s" % Catalog.describe("user/pictured").preview)
	DirAccess.remove_absolute(elsewhere)


## A preset of one lamp per required light type, off to the right (or along `lamps_at`), and a
## block at `block`; `change` alters it: "format", "drop_type" to leave a type out, "frame" adds a
## ring far ahead whose hole holds the view, "ray" a beam across the lanes, "portal" a disc at
## the lanes' end ({depth, and "drive" to turn it, "kind" for its material's, "second" for two}),
## "many" that many meshes of their own, "dense" 60 copies of a mesh of 4200 triangles.
func _write_tiny(dir: String, block: Vector3, change: Dictionary) -> Error:
	var root := Node3D.new()
	root.name = "Root"
	var builder := Builder.new()
	builder.box("Lamp", Transform3D.IDENTITY, Vector3(2.0, 2.0, 2.0), 1.0, 1.0)
	var lamp := builder.commit("TinyLamp")
	var parts: Array = []
	var placed := 0
	for type: int in [0, 1, 2, 3, 4, 6, 7]:
		if int(change.get("drop_type", -1)) == type:
			continue
		var node := MeshInstance3D.new()
		node.name = "Lamp_%d" % type
		node.mesh = lamp
		node.position = change.get("lamps_at", Vector3(40.0, 6.0, -40.0)) + Vector3(0.0, 0.0, -4.0 * placed)
		root.add_child(node)
		node.owner = root
		parts.append({"nodes": node.name, "part": "Decor", "light": {"type": type},
			"drives": [{"channel": "rotate", "axis": [0, 1, 0], "source": "ring:spin"}] if type == 1 else []})
		placed += 1
	var blockade := MeshInstance3D.new()
	blockade.name = "Block"
	blockade.mesh = lamp
	blockade.position = block
	root.add_child(blockade)
	blockade.owner = root
	parts.append({"nodes": "Block", "part": "Decor"})
	if change.has("frame"):
		var ring := Builder.new()
		ring.thick_ring("Lamp", Transform3D.IDENTITY, 80.0, 84.0, 2.0, 96)
		var frame := MeshInstance3D.new()
		frame.name = "Frame"
		frame.mesh = ring.commit("Frame")
		frame.position = Vector3(0.0, 10.0, -150.0)
		root.add_child(frame)
		frame.owner = root
		parts.append({"nodes": "Frame", "part": "Halo"})
	if change.has("ray"):
		var beam := Builder.new()
		beam.beam("Lamp", Transform3D.IDENTITY, 40.0, 1.0)
		var ray := MeshInstance3D.new()
		ray.name = "Ray"
		ray.mesh = beam.commit("Ray")
		ray.transform = Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(20.0, 8.0, -40.0))
		root.add_child(ray)
		ray.owner = root
		parts.append({"nodes": "Ray", "part": "BladesLeft"})
	# Too costly to draw: "many" distinct meshes, each its own draw, or one "dense" mesh.
	for k in int(change.get("many", 0)):
		var piece := Builder.new()
		piece.box("Lamp", Transform3D.IDENTITY, Vector3(1.0 + 0.01 * k, 1.0, 1.0), 1.0, 1.0)
		var node := MeshInstance3D.new()
		node.name = "Piece_%d" % k
		node.mesh = piece.commit("Piece%d" % k)
		node.position = Vector3(60.0 + 3.0 * k, 6.0, 20.0)
		root.add_child(node)
		node.owner = root
	if change.has("many"):
		parts.append({"nodes": "Piece_*", "part": "Decor"})
	if change.has("dense"):
		var ball := Builder.new()
		ball.sphere("Lamp", Transform3D.IDENTITY, 1.0, 50, 42)
		var mesh := ball.commit("Dense")
		for k in 60:
			var node := MeshInstance3D.new()
			node.name = "Dense_%d" % k
			node.mesh = mesh
			node.position = Vector3(60.0 + 3.0 * k, 10.0, 20.0)
			root.add_child(node)
			node.owner = root
		parts.append({"nodes": "Dense_*", "part": "Decor"})
	var materials := {"Lamp": {"kind": "light"}}
	if change.has("portal"):
		var spec: Dictionary = change.portal
		var depth := float(spec.depth)
		var frame := Generator._portal_frame(depth)
		var disc := Builder.new()
		disc.disc("Glow", Transform3D.IDENTITY, depth * 0.45, 64, 6)
		var mesh := disc.commit("Throat")
		materials["Glow"] = {"kind": String(spec.get("kind", "portal"))}
		for k in (2 if spec.has("second") else 1):
			var throat := MeshInstance3D.new()
			throat.name = "Throat%d" % k
			throat.mesh = mesh
			throat.position = (frame.centre as Vector3) + Vector3(0.0, 0.0, -10.0 * k)
			root.add_child(throat)
			throat.owner = root
			parts.append({"nodes": throat.name, "part": "Portal",
				"drives": [{"channel": "rotate", "axis": [0, 0, 1], "source": "clock", "gain": 5.0}] if spec.has("drive") else []})
	var sidecar := {"format": int(change.get("format", 1)), "name": dir.get_file().capitalize(), "author": "Test",
		"scene": "scene.glb", "materials": materials, "parts": parts}
	var err := Generator.write(dir, root, sidecar)
	root.free()
	return err


# --- Helpers --------------------------------------------------------------------------------------

func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _world() -> World:
	var world := World.new()
	root.add_child(world)
	world.spectrum.set(&"_analyzer", null)
	return world


## A map at 120 beats a minute of [seconds, type, value] light events, with enough back and ground
## lights that it plays its own show rather than Kenbu's automatic one (game/env/lights.gd
## `has_lights`).
func _map(events: Array) -> Beatmap:
	var map := Beatmap.new()
	map.tempo = Tempo.from_bpm_changes(120.0, PackedFloat64Array(), PackedFloat64Array()) as Tempo
	var all := events.duplicate()
	for k in 14:
		all.append([0.05 + 0.4 * k, 0, 1])
		all.append([0.05 + 0.4 * k, 4, 5])
	for item: Array in all:
		var event := Beatmap.LightEvent.new()
		event.time = float(item[0])
		event.type = int(item[1])
		event.value = int(item[2])
		event.brightness = 1.0
		map.lights.append(event)
	map.lights.sort_custom(func(a: Beatmap.LightEvent, b: Beatmap.LightEvent) -> bool: return a.time < b.time)
	return map


## Starts `map` in `world`; the returned clock is the song time.
func _begin(world: World, map: Beatmap, soft: bool) -> Array[float]:
	var clock: Array[float] = [0.0]
	world.begin_song(map, Difficulty.new(), func() -> float: return clock[0],
		{"reduce_flashing": soft, "song_length": 10.0})
	return clock


func _play(world: World, clock: Array[float], until: float) -> void:
	while clock[0] < until - 0.0001:
		clock[0] = minf(clock[0] + STEP, until)
		world._process(STEP)


## Degrees the elements of `pattern`'s row turn, at most, between `from` and `seconds` of `map`.
func _turn(id: String, pattern: String, map: Beatmap, seconds: float, soft: bool, from: float = 0.2) -> float:
	var world := _world()
	var preset := Catalog.load_now(id)
	world.set_preset(preset)
	var elements := _elements(preset, Catalog.dir_of(id), pattern)
	var clock := _begin(world, map, soft)
	_play(world, clock, from)
	var start: Array[Basis] = []
	for e in elements:
		start.append((preset.call(&"element_pose", e) as Transform3D).basis.orthonormalized())
	var most := 0.0
	var last: Array[Basis] = start.duplicate()
	var travelled: PackedFloat32Array = PackedFloat32Array()
	travelled.resize(elements.size())
	while clock[0] < seconds - 0.0001:
		_play(world, clock, minf(clock[0] + STEP, seconds))
		for j in elements.size():
			var now := (preset.call(&"element_pose", elements[j]) as Transform3D).basis.orthonormalized()
			travelled[j] += rad_to_deg((last[j].inverse() * now).get_rotation_quaternion().get_angle())
			last[j] = now
	for value in travelled:
		most = maxf(most, value)
	world.end_song()
	world.free()
	return most


## The elements of the part row whose nodes are `pattern`.
func _elements(preset: Node3D, dir: String, pattern: String) -> PackedInt32Array:
	var rows: Array = Sidecar.read(dir).parts
	var row := -1
	for r in rows.size():
		if String((rows[r] as Dictionary).nodes) == pattern:
			row = r
	var out := PackedInt32Array()
	for e in int(preset.call(&"element_count")):
		if (preset.call(&"element_place", e) as PackedInt32Array)[0] == row:
			out.append(e)
	_expect(not out.is_empty(), "%s has elements in %s" % [pattern, dir])
	return out


func _remove_tree(path: String) -> void:
	var absolute := ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(absolute):
		return
	for folder in DirAccess.get_directories_at(absolute):
		_remove_tree(path.path_join(folder))
	for file in DirAccess.get_files_at(absolute):
		DirAccess.remove_absolute(absolute.path_join(file))
	DirAccess.remove_absolute(absolute)


func _expect(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_fail(label)


func _fail(label: String) -> void:
	_failures += 1
	print("FAIL ", label)
