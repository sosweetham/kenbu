## Vivify (maps/vivify.gd, game/vivify/): the reader on events worked by hand (kinds, times, Godot
## space, properties, what is skipped, which note prefab a note takes); Vivify counted as supported;
## the library's two Vivify maps through the loader (SONGS_DIR, default ~/projs/bs-levels): what each
## asks for, Lifelike's missing bundle, and Turret Orchestra's bundle converted (tools/bin must be
## built), checked against its info checksum, its prefabs placed, shown and removed at their times and
## moved by their tracks, a global property animated and put back, its note prefabs pooled, and a
## paused play quit taking its scene out of the world.
## Run: godot --headless --xr-mode off --path . --script res://tests/vivify_test.gd
extends SceneTree

const Beatmap = preload("res://maps/beatmap.gd")
const Vivify = preload("res://maps/vivify.gd")
const Points = preload("res://maps/points.gd")
const Tempo = preload("res://maps/tempo.gd")
const Loader = preload("res://maps/loader.gd")
const Difficulty = preload("res://maps/difficulty.gd")
const ContentLoader = preload("res://content/loader.gd")
const VivifyBundle = preload("res://game/vivify/bundle.gd")
const VivifyScene = preload("res://game/vivify/scene.gd")
const Model = preload("res://content/model.gd")
const Game = preload("res://game/game.gd")
const Song = preload("res://maps/song.gd")
const Lighting = preload("res://game/vivify/lighting.gd")

const EPSILON: float = 0.001
const CONTENT_DIR: String = "user://vivify_test_content"
const TURRET: String = "4a2b3"
const LIFELIKE: String = "43a25"
## The AudioServer lets a freed play's playback go on a later mix (tests/flow_test.gd); 250 ms left
## it leaked at exit here, 500 ms did not in four runs (4.7.2 headless).
const AUDIO_SETTLE_MS: int = 500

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
	_check_reader()
	_check_ambient()
	_check_support()
	var songs_dir := OS.get_environment("SONGS_DIR")
	if songs_dir.is_empty():
		songs_dir = OS.get_environment("HOME").path_join("projs/bs-levels")
	_check_lifelike(songs_dir)
	_check_turret(songs_dir)
	_expect(_errors.count == 0, "%d script errors while testing" % _errors.count)
	print("vivify_test: %d checks, %d failures" % [_checks, _failures])
	create_timer(AUDIO_SETTLE_MS / 1000.0).timeout.connect(quit.bind(1 if _failures > 0 else 0))
	return false


func _points(raw: Variant, kind: int, unit: float, position: bool) -> Variant:
	return Points.compile(raw, kind, unit, {}, [], position)


## 120 BPM: a beat is half a second.
func _check_reader() -> void:
	var beatmap := Beatmap.new()
	beatmap.tempo = Tempo.from_bpm_changes(120.0)
	beatmap.track_names = PackedStringArray(["Notes", "Thing"])
	var events := [
		{"b": 2.0, "t": "InstantiatePrefab", "d": {"asset": "Assets/Box.prefab", "id": "box", "track": "Thing",
			"position": [1.0, 2.0, 3.0], "localRotation": [0.0, 90.0, 0.0], "scale": [2.0, 2.0, 2.0]}},
		{"b": 4.0, "t": "DestroyObject", "d": {"id": ["box", "other"]}},
		{"b": 1.0, "t": "SetMaterialProperty", "d": {"asset": "assets/m.mat", "duration": 2.0, "easing": "easeInQuad",
			"properties": [{"id": "_Glow", "type": "Float", "value": [[0.0, 0.0], [1.0, 1.0]]},
				{"id": "_Tint", "type": "Color", "value": [1.0, 0.5, 0.25, 1.0]},
				{"id": "_Tex", "type": "Texture", "value": "x"}]}},
		{"b": 0.0, "t": "SetGlobalProperty", "d": {"properties": [{"id": "_Dir", "type": "Vector", "value": [1.0, 2.0, 3.0, 4.0]},
			{"id": "_Kw", "type": "Keyword", "value": true}]}},
		{"b": 0.0, "t": "AssignObjectPrefab", "d": {"loadMode": "Additive", "colorNotes": {"track": "Notes",
			"asset": "assets/a.prefab", "anyDirectionAsset": "assets/d.prefab"}, "saber": {"type": "Both", "asset": "s"}}},
		{"b": 8.0, "t": "AssignObjectPrefab", "d": {"colorNotes": {"track": "Notes", "asset": "assets/b.prefab"}}},
		{"b": 0.0, "t": "Blit", "d": {"asset": "x"}},
		{"b": 10.0, "t": "SetRenderingSettings", "d": {"duration": 2.0, "renderSettings": {"ambientIntensity": [[0.0, 0.0], [1.0, 1.0]],
			"ambientLight": [1.0, 0.0, 0.0, 1.0], "fog": true}, "lightmapSettings": {}}},
	]
	var v := Vivify.read(events, beatmap, "/nowhere", {"windows2019": 7}, _points) as Vivify
	_expect_eq("events read", v.events.size(), 5)
	_expect_eq("sorted: global first", v.events[0].kind, Vivify.Kind.GLOBAL)
	var make: Vivify.Event = v.events[2]
	_expect_eq("instantiate kind", make.kind, Vivify.Kind.INSTANTIATE)
	_expect_near("instantiate time", make.time, 1.0)
	_expect_eq("asset lower case", make.asset, "assets/box.prefab")
	_expect_eq("position mirrored", make.position, Vector3(1.0, 2.0, -3.0))
	_expect(make.has_local_rotation and not make.has_rotation, "local rotation only")
	_expect(make.local_rotation.is_equal_approx(Points.unity_euler(Vector3(0.0, 90.0, 0.0))), "local rotation converted")
	_expect_eq("instance track", make.tracks, PackedInt32Array([1]))
	_expect_eq("destroy ids", v.events[3].ids, PackedStringArray(["box", "other"]))
	var material: Vivify.Event = v.events[1]
	_expect_near("material duration in seconds", material.duration, 1.0)
	_expect_eq("texture property dropped", material.properties.size(), 2)
	_expect(material.properties[0].points != null, "animated float is a curve")
	_expect_eq("constant colour", material.properties[1].value, Color(1.0, 0.5, 0.25, 1.0))
	var global: Vivify.Event = v.events[0]
	_expect_eq("vector stays Unity's", global.properties[0].value, Vector4(1.0, 2.0, 3.0, 4.0))
	_expect_eq("keyword dropped", global.properties.size(), 1)
	_expect_eq("note prefabs", v.object_prefabs.size(), 2)
	_expect(v.object_prefabs[0].additive and not v.object_prefabs[1].additive, "load modes")
	_expect_eq("dot asset", v.object_prefabs[0].any_direction_asset, "assets/d.prefab")
	_expect_eq("note before the second assignment", v.prefab_for(PackedInt32Array([0]), 3.0), 0)
	_expect_eq("note after the second assignment", v.prefab_for(PackedInt32Array([0]), 5.0), 1)
	_expect_eq("note on another track", v.prefab_for(PackedInt32Array([1]), 5.0), -1)
	# customEvents need not be in time order: the later assignment in time wins, not the later in the file.
	var unsorted := Vivify.read([events[5], events[4]], beatmap, "/nowhere", {}, _points) as Vivify
	_expect_eq("unsorted: before the later assignment", unsorted.prefab_for(PackedInt32Array([0]), 3.0), 1)
	_expect_eq("unsorted: after it", unsorted.prefab_for(PackedInt32Array([0]), 5.0), 0)
	for key: String in ["Blit", "SetRenderingSettings fog", "SetRenderingSettings lightmapSettings", "AssignObjectPrefab saber",
			"texture properties", "keyword properties"]:
		_expect(v.skipped.has(key), "skipped lists " + key)
	var rendering: Vivify.Event = v.events[4]
	_expect_eq("rendering settings kind", rendering.kind, Vivify.Kind.RENDERING)
	_expect_near("rendering settings duration in seconds", rendering.duration, 1.0)
	_expect_eq("rendering settings played", rendering.properties.size(), 2)
	_expect(rendering.properties[0].points != null, "animated ambient intensity is a curve")
	_expect_eq("ambient light is a colour", rendering.properties[1].value, Color(1.0, 0.0, 0.0, 1.0))
	_expect_eq("no bundle in the folder", v.bundle_file()[0], "")


## Unity's ambient as the spherical harmonics its shaders read (UnityCG.cginc ShadeSH9): Trilight
## exact up, level and down; Skybox Unity's default sky scaled; Beat Saber's start black.
func _check_ambient() -> void:
	var tri := Lighting._ambient({&"ambientMode": Lighting.AMBIENT_TRILIGHT, &"ambientSkyColor": Color.WHITE,
		&"ambientEquatorColor": Color(0.5, 0.5, 0.5), &"ambientGroundColor": Color.BLACK})
	var grey := Color(0.5, 0.5, 0.5).srgb_to_linear().r
	_expect_near("trilight up is the sky", _sh(tri, Vector3.UP), 1.0)
	_expect_near("trilight level is the equator", _sh(tri, Vector3.RIGHT), grey)
	_expect_near("trilight level any way round", _sh(tri, Vector3.BACK), grey)
	_expect_near("trilight down is the ground", _sh(tri, Vector3.DOWN), 0.0)
	var sky := Lighting._ambient({&"ambientMode": Lighting.AMBIENT_SKYBOX, &"ambientIntensity": 2.0})
	_expect_near("skybox ambient is the default sky scaled", _sh(sky, Vector3.UP), Lighting.DEFAULT_SKY.r * 2.0)
	_expect_near("Beat Saber starts with no ambient", _sh(Lighting._ambient(Lighting.SETTINGS), Vector3.UP), 0.0)
	var flat := Lighting._ambient({&"ambientMode": Lighting.AMBIENT_FLAT, &"ambientLight": Color(0.5, 0.5, 0.5)})
	_expect_near("flat ambient everywhere", _sh(flat, Vector3.DOWN), grey)


## ShadeSH9's red for a Unity world normal.
func _sh(values: Dictionary, n: Vector3) -> float:
	var a: Vector4 = values[&"unity_SHAr"]
	var b: Vector4 = values[&"unity_SHBr"]
	var c: Vector4 = values[&"unity_SHC"]
	var quad := Vector4(n.x * n.y, n.y * n.z, n.z * n.z, n.z * n.x)
	return a.dot(Vector4(n.x, n.y, n.z, 1.0)) + b.dot(quad) + c.x * (n.x * n.x - n.y * n.y)


func _check_support() -> void:
	var d := Difficulty.new()
	d.requirements = PackedStringArray(["Vivify", "Chroma"])
	d.vivify = true
	_expect(d.unsupported_requirements().is_empty(), "Vivify counts as supported")
	_expect(d.heck(), "Vivify reads Heck's tracks")


func _load(songs_dir: String, key: String, characteristic: String, name: String) -> Beatmap:
	for folder in DirAccess.get_directories_at(songs_dir):
		if not folder.begins_with(key + " "):
			continue
		var song := Loader.load_song(songs_dir.path_join(folder))
		for difficulty in song.difficulties:
			if difficulty.characteristic == characteristic and difficulty.name == name:
				return Loader.load_beatmap(song, difficulty)
	print("vivify_test: %s %s %s is not in the songs folder, skipped" % [key, characteristic, name])
	return null


func _check_lifelike(songs_dir: String) -> void:
	var beatmap := _load(songs_dir, LIFELIKE, "Standard", "Normal")
	if beatmap == null:
		return
	var v := beatmap.vivify as Vivify
	_expect(v != null, "Lifelike reads Vivify")
	if v == null:
		return
	var counts := {}
	for event in v.events:
		counts[event.kind] = int(counts.get(event.kind, 0)) + 1
	_expect_eq("Lifelike instantiations", counts.get(Vivify.Kind.INSTANTIATE, 0), 14)
	_expect_eq("Lifelike destructions", counts.get(Vivify.Kind.DESTROY, 0), 14)
	_expect_eq("Lifelike material events", counts.get(Vivify.Kind.MATERIAL, 0), 10)
	_expect_eq("Lifelike global events", counts.get(Vivify.Kind.GLOBAL, 0), 1)
	_expect_eq("Lifelike note prefabs", v.object_prefabs.size(), 2)
	for key: String in ["Blit", "SetCameraProperty", "AssignObjectPrefab saber", "AssignObjectPrefab burstSliders"]:
		_expect(v.skipped.has(key), "Lifelike skips " + key)
	_expect_eq("Lifelike checksums", v.checksums.get("windows2019"), 2049252416)
	# The bundle is in some copies of the folder and not in others.
	if v.bundle_file()[0] == "":
		VivifyBundle.prepare(v)
		_expect(v.model == null and v.problem.contains("no bundle"), "Lifelike has no bundle: " + v.problem)
		_expect(beatmap.warnings.has("Vivify: the song folder has no bundle Kenbu reads, nothing of it is shown"),
			"Lifelike's warnings say the bundle is missing")
	for line in v.skipped_lines():
		_expect(beatmap.warnings.has(line), "warnings name " + line)


func _check_turret(songs_dir: String) -> void:
	var beatmap := _load(songs_dir, TURRET, "Standard", "ExpertPlus")
	if beatmap == null:
		return
	var v := beatmap.vivify as Vivify
	_expect(v != null, "Turret Orchestra reads Vivify")
	if v == null:
		return
	_expect_eq("Turret checksum", v.checksums.get("windows2019"), 3014206072)
	if not FileAccess.file_exists(ContentLoader.importer_path()):
		print("vivify_test: tools/bin is not built, the bundle is not checked")
		return
	ContentLoader.content_dir = CONTENT_DIR
	var wrong := Vivify.read([], beatmap, v.folder, {"windows2019": 1}, Callable()) as Vivify
	VivifyBundle.prepare(wrong)
	_expect(wrong.model == null and wrong.problem.contains("checksum"), "a wrong checksum refuses the bundle")
	var prepared := Time.get_ticks_usec()
	VivifyBundle.prepare(v)
	print("vivify_test: Turret Orchestra's bundle converted and read in %.0f ms (worker side)" % ((Time.get_ticks_usec() - prepared) / 1000.0))
	_expect(v.model != null, "Turret bundle loads: " + v.problem)
	if v.model != null:
		_check_turret_scene(beatmap, v)
		_check_quit_paused(beatmap, v)
	VivifyBundle.release()
	ContentLoader.remove_tree(CONTENT_DIR)
	ContentLoader.content_dir = "user://content"


## A material property animated on a uniform the bundle's translated shaders declare, on the
## material asset `asset` ("" makes it a global).
func _tolerance_probe(asset: String) -> Vivify.Event:
	var probe := Vivify.Event.new()
	probe.kind = Vivify.Kind.MATERIAL if not asset.is_empty() else Vivify.Kind.GLOBAL
	probe.asset = asset
	probe.time = 1.0
	probe.duration = 2.0
	var property := Vivify.Property.new()
	property.name = &"_Tolerance"
	property.type = Vivify.Type.FLOAT
	property.points = Points.compile([[0.0, 0.0], [1.0, 1.0]], Points.Kind.FLOAT, 1.0, {}, [])
	probe.properties.append(property)
	return probe


func _check_turret_scene(beatmap: Beatmap, v: Vivify) -> void:
	var asset := _asset_of(v.model, "_Tolerance")
	_expect(not asset.is_empty(), "a material of the bundle declares _Tolerance")
	var probe := _tolerance_probe(asset)
	# Unity's Shader.SetGlobal* never reaches a property a shader declares: its material's value wins.
	var global := _tolerance_probe("")
	v.events.append(probe)
	v.events.append(global)
	var holder := Node3D.new()
	root.add_child(holder)
	var started := Time.get_ticks_usec()
	var scene := VivifyScene.start(holder, beatmap, Callable(), PackedColorArray([Color.RED, Color.BLUE])) as VivifyScene
	print("vivify_test: Turret Orchestra's scene built on the main thread in %.0f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	v.events.erase(probe)
	v.events.erase(global)
	# Song time 0 at the start, before the probe: the bundle's own value.
	var material := _first_with(v.model, &"_Tolerance", asset)
	var original: Variant = material.get_shader_parameter(&"_Tolerance") if material != null else null
	_expect_eq("Turret instances", scene.instance_count(), 8)
	var tempo := beatmap.tempo
	scene.advance(tempo.seconds(1.0))
	_expect_eq("shown at beat 1", scene.shown_count(), 6)
	scene.advance(tempo.seconds(321.0))
	_expect_eq("shown at beat 321", scene.shown_count(), 3)
	scene.advance(tempo.seconds(400.0))
	_expect_eq("shown at beat 400", scene.shown_count(), 2)
	# The elevator (third instance) rides track "ell": localPosition y 6.3 once its rise has ended.
	scene.advance(tempo.seconds(10.0))
	_expect_eq("shown again after seeking back", scene.shown_count(), 6)
	_expect_near("elevator raised by its track", scene.instance(2).position.y, 6.3)
	_expect_near("elevator keeps its x", scene.instance(2).position.x, 0.2)
	_expect(scene.channel_count() == 1, "the material property reaches its material, the global nothing: %d" % scene.channel_count())
	_expect(scene.has_note(0, 0, false) and scene.has_note(0, 1, true), "note prefabs for both colours")
	var note := scene.take_note(0, 1, false)
	_expect(note != null, "a note prefab is taken")
	scene.give_note(0, 1, false, note)
	_expect(material != null, "a translated pass reads _Tolerance")
	if material != null:
		scene.advance(2.0)
		_expect_near("property halfway", float(material.get_shader_parameter(&"_Tolerance")), 0.5)
		scene.advance(5.0)
		_expect_near("property at its end", float(material.get_shader_parameter(&"_Tolerance")), 1.0)
		scene.advance(0.5)
		_expect_eq("property before its event", material.get_shader_parameter(&"_Tolerance"), original)
		scene.advance(5.0)
		scene.finish()
		_expect_eq("finish puts the bundle's value back", material.get_shader_parameter(&"_Tolerance"), original)
	else:
		scene.finish()
	holder.free()


## A paused play quit or restarted (main.gd frees the game, `_finish` never runs) takes its scene
## out of the world, where it stands, and puts the kept bundle's materials back.
func _check_quit_paused(beatmap: Beatmap, v: Vivify) -> void:
	var world := Node3D.new()
	world.add_to_group(Game.WORLD_GROUP)
	root.add_child(world)
	var asset := _asset_of(v.model, "_Tolerance")
	var material := _first_with(v.model, &"_Tolerance", asset)
	var original: Variant = material.get_shader_parameter(&"_Tolerance") if material != null else null
	var probe := _tolerance_probe(asset)
	v.events.append(probe)
	var game := Game.new()
	root.add_child(game)
	game.start(Song.new(), Difficulty.new(), beatmap, AudioStreamWAV.new(), null, {"autoplay": true})
	v.events.erase(probe)
	_expect(_scenes_in(world) == 1, "a Vivify play stands its scene in the world")
	# As the probe leaves it halfway through.
	if material != null:
		material.set_shader_parameter(&"_Tolerance", 0.5)
	game.pause()
	root.remove_child(game)
	game.free()
	_expect(_scenes_in(world) == 0, "a paused Vivify play quit leaves no scene in the world")
	if material != null:
		_expect_eq("quitting puts the bundle's value back", material.get_shader_parameter(&"_Tolerance"), original)
	world.free()


func _scenes_in(world: Node) -> int:
	var n := 0
	for child in world.get_children():
		if child.get_script() == VivifyScene:
			n += 1
	return n


## A bundle path for the first material whose shader declares `property` ("" when none does).
## Turret Orchestra's bundle lists only its prefabs by path, so the material is listed here as a
## map's SetMaterialProperty would name it.
func _asset_of(model: RefCounted, property: String) -> String:
	var sidecar := (model as Model).sidecar
	var materials: Array = sidecar.get("materials", [])
	for i in materials.size():
		var shader: Dictionary = (materials[i] as Dictionary).get("shader", {})
		for p: Dictionary in shader.get("properties", []):
			if p.get("name") == property:
				var path := "assets/kenbu test/%d.mat" % i
				(sidecar.get_or_add("by_path", {}) as Dictionary)[path] = {"material": i}
				return path
	return ""


## The first pass declaring uniform `name`, in the material of bundle path `asset` when one is given.
func _first_with(model: RefCounted, name: StringName, asset: String = "") -> ShaderMaterial:
	var built_materials: Array = (model as Model).materials
	if not asset.is_empty():
		var entry: Dictionary = ((model as Model).sidecar.get("by_path", {}) as Dictionary).get(asset, {})
		built_materials = [built_materials[int(entry.get("material", 0))]]
	for built: Dictionary in built_materials:
		var m: Material = built.get("material")
		while m != null:
			if m is ShaderMaterial and (m as ShaderMaterial).shader != null:
				for u: Dictionary in (m as ShaderMaterial).shader.get_shader_uniform_list():
					if StringName(String(u.get("name", ""))) == name:
						return m
			m = m.next_pass
	return null


func _expect_near(label: String, actual: float, expected: float) -> void:
	_expect(absf(actual - expected) <= EPSILON, "%s: %s, expected %s" % [label, actual, expected])


func _expect_eq(label: String, actual: Variant, expected: Variant) -> void:
	_expect(actual == expected, "%s: %s, expected %s" % [label, actual, expected])


func _expect(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL: " + message)
