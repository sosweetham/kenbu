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
			"asset": "assets/a.prefab", "anyDirectionAsset": "assets/d.prefab", "debrisAsset": "assets/c.prefab"},
			"saber": {"type": "Both", "asset": "assets/s.prefab", "trailAsset": "assets/t.mat",
				"trailTopPos": [0.0, 0.0, 0.975], "trailDuration": 0.2}}},
		{"b": 8.0, "t": "AssignObjectPrefab", "d": {"colorNotes": {"track": "Notes", "asset": "assets/b.prefab"},
			"burstSliders": {"track": "Notes", "asset": null}, "saber": {"type": "Right", "asset": null}}},
		{"b": 2.0, "t": "SetAnimatorProperty", "d": {"id": "box", "duration": 2.0, "properties": [
			{"id": "open", "type": "Bool", "value": true}, {"id": "go", "type": "Trigger", "value": true},
			{"id": "speed", "type": "Float", "value": [[0.0, 0.0], [2.0, 1.0]]}]}},
		{"b": 0.0, "t": "Blit", "d": {"asset": "x"}},
		{"b": 0.0, "t": "SetRenderingSettings", "d": {"renderSettings": {}}},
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
	_expect_eq("destroy ids", v.events[4].ids, PackedStringArray(["box", "other"]))
	var animator: Vivify.Event = v.events[3]
	_expect_eq("animator kind", animator.kind, Vivify.Kind.ANIMATOR)
	_expect_eq("animator id", animator.ids, PackedStringArray(["box"]))
	_expect_eq("animator properties", animator.animator_properties.size(), 3)
	_expect_eq("bool constant", animator.animator_properties[0].value, true)
	_expect_eq("trigger type", animator.animator_properties[1].type, Vivify.AnimatorType.TRIGGER)
	_expect(animator.animator_properties[2].points != null, "animated float over the duration")
	var material: Vivify.Event = v.events[1]
	_expect_near("material duration in seconds", material.duration, 1.0)
	_expect_eq("texture property dropped", material.properties.size(), 2)
	_expect(material.properties[0].points != null, "animated float is a curve")
	_expect_eq("constant colour", material.properties[1].value, Color(1.0, 0.5, 0.25, 1.0))
	var global: Vivify.Event = v.events[0]
	_expect_eq("vector stays Unity's", global.properties[0].value, Vector4(1.0, 2.0, 3.0, 4.0))
	_expect_eq("keyword dropped", global.properties.size(), 1)
	# Entries: notes a, dots d, debris c, two sabers and two trails at 0; notes b and chains null at 8,
	# then the right saber null.
	_expect_eq("object prefab entries", v.object_prefabs.size(), 10)
	var notes := PackedInt32Array([0])
	var first := v.look_for(Vivify.Target.COLOR_NOTES, notes, 3.0)
	_expect(first >= 0 and v.look(first).assets == PackedStringArray(["assets/a.prefab"]), "additive note look")
	_expect(not v.look(first).hide_original, "additive keeps the game's own note")
	var second := v.look_for(Vivify.Target.COLOR_NOTES, notes, 5.0)
	_expect(v.look(second).assets == PackedStringArray(["assets/b.prefab"]) and v.look(second).hide_original,
		"Single replaces the set and hides the game's note")
	_expect_eq("note on another track", v.look_for(Vivify.Target.COLOR_NOTES, PackedInt32Array([1]), 5.0), -1)
	_expect_eq("same set, same look", v.look_for(Vivify.Target.COLOR_NOTES, PackedInt32Array([0, 1]), 5.0), second)
	var dot := v.look_for(Vivify.Target.ANY_DIRECTION, notes, 5.0)
	_expect(v.look(dot).assets == PackedStringArray(["assets/d.prefab"]), "dots keep their own assignment")
	var debris := v.look_for(Vivify.Target.NOTE_DEBRIS, notes, 1.0)
	_expect(debris >= 0 and v.look(debris).assets == PackedStringArray(["assets/c.prefab"]), "debris look")
	_expect_eq("null chain heads show the game's own", v.look_for(Vivify.Target.CHAIN_HEADS, notes, 5.0), -1)
	_expect_eq("assignment times", v.assign_times, PackedFloat64Array([0.0, 4.0]))
	var left: Array = v.hand_timeline(Vivify.Target.LEFT_SABER)
	_expect_eq("left saber changes once", left.size(), 1)
	_expect(v.look(int(left[0][1])).assets == PackedStringArray(["assets/s.prefab"]), "left saber prefab")
	var right: Array = v.hand_timeline(Vivify.Target.RIGHT_SABER)
	_expect_eq("right saber back to the game's at beat 8", right.size(), 2)
	_expect_near("at its time", float(right[1][0]), 4.0)
	_expect(not v.look(int(right[1][1])).hide_original, "a Single null shows the game's saber")
	var trail: Array = v.hand_timeline(Vivify.Target.RIGHT_TRAIL)
	var trail_entry := v.object_prefabs[v.look(int(trail[0][1])).entries[0]]
	_expect_eq("trail top", trail_entry.top, Vector3(0.0, 0.0, 0.975))
	_expect_near("trail duration", trail_entry.seconds, 0.2)
	# customEvents need not be in time order: the later assignment in time wins, not the later in the file.
	var unsorted := Vivify.read([events[5], events[4]], beatmap, "/nowhere", {}, _points) as Vivify
	var late := unsorted.look_for(Vivify.Target.COLOR_NOTES, notes, 5.0)
	_expect(unsorted.look(late).assets == PackedStringArray(["assets/b.prefab"]), "unsorted: the later in time wins")
	for key: String in ["Blit", "SetRenderingSettings", "texture properties", "keyword properties"]:
		_expect(v.skipped.has(key), "skipped lists " + key)
	_expect(not v.skipped.has("AssignObjectPrefab saber"), "sabers are played")
	_expect_eq("no bundle in the folder", v.bundle_file()[0], "")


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
	for key: String in ["Blit", "SetCameraProperty"]:
		_expect(v.skipped.has(key), "Lifelike skips " + key)
	for key: String in ["AssignObjectPrefab saber", "AssignObjectPrefab burstSliders", "AssignObjectPrefab burstSliderElements"]:
		_expect(not v.skipped.has(key), "Lifelike plays " + key)
	var link_tracks := PackedInt32Array()
	for entry in v.object_prefabs:
		if entry.target == Vivify.Target.CHAIN_LINKS:
			link_tracks = entry.tracks
	var link := v.look_for(Vivify.Target.CHAIN_LINKS, link_tracks, 1.0)
	_expect(link >= 0 and v.look(link).hide_original, "Lifelike's chain links take its prefab")
	for hand in 2:
		var saber: Array = v.hand_timeline(Vivify.Target.LEFT_SABER + hand)
		_expect(int((saber.back() as Array)[1]) >= 0, "Lifelike gives hand %d a saber" % hand)
	_expect_eq("Lifelike checksums", v.checksums.get("windows2019"), 2049252416)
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


## A global property on a uniform two of the bundle's translated shaders declare.
func _tolerance_probe() -> Vivify.Event:
	var probe := Vivify.Event.new()
	probe.kind = Vivify.Kind.GLOBAL
	probe.time = 1.0
	probe.duration = 2.0
	var property := Vivify.Property.new()
	property.name = &"_Tolerance"
	property.type = Vivify.Type.FLOAT
	property.points = Points.compile([[0.0, 0.0], [1.0, 1.0]], Points.Kind.FLOAT, 1.0, {}, [])
	probe.properties.append(property)
	return probe


func _check_turret_scene(beatmap: Beatmap, v: Vivify) -> void:
	var probe := _tolerance_probe()
	v.events.append(probe)
	var holder := Node3D.new()
	root.add_child(holder)
	var started := Time.get_ticks_usec()
	var scene := VivifyScene.start(holder, beatmap, Callable(), PackedColorArray([Color.RED, Color.BLUE])) as VivifyScene
	print("vivify_test: Turret Orchestra's scene built on the main thread in %.0f ms" % ((Time.get_ticks_usec() - started) / 1000.0))
	v.events.erase(probe)
	# Song time 0 at the start, before the probe: the bundle's own value.
	var material := _first_with(v.model, &"_Tolerance")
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
	_expect(scene.channel_count() == 1, "the global reaches the bundle's shaders")
	var look := v.look_for(Vivify.Target.COLOR_NOTES, beatmap.notes[0].tracks, 1.0)
	_expect(scene.has_look(look, 0) and scene.has_look(look, 1), "note looks for both colours")
	var note := scene.take_look(look, 1)
	_expect(note != null, "a note look is taken")
	VivifyScene.set_look_cutout(note, 0.25, 1.0)
	scene.give_look(look, 1, note)
	_check_turret_animators(scene, tempo)
	_expect(material != null, "a translated pass reads _Tolerance")
	if material != null:
		scene.advance(2.0)
		_expect_near("global halfway", float(material.get_shader_parameter(&"_Tolerance")), 0.5)
		scene.advance(5.0)
		_expect_near("global at its end", float(material.get_shader_parameter(&"_Tolerance")), 1.0)
		scene.advance(0.5)
		_expect_eq("global before its event", material.get_shader_parameter(&"_Tolerance"), original)
		scene.advance(5.0)
		scene.finish()
		_expect_eq("finish puts the bundle's value back", material.get_shader_parameter(&"_Tolerance"), original)
	else:
		scene.finish()
	holder.free()


## The elevator's Animator ("elivator open", Unity Euler curves on its two door bones) opens its
## doors 2.7 s after the elevator is placed and keeps them open; the turrets' Animators play too.
func _check_turret_animators(scene: VivifyScene, tempo: Tempo) -> void:
	_expect(scene.animator_count() > 50, "Turret's Animators play: %d" % scene.animator_count())
	var doors := scene.instance(2).find_children("*", "Skeleton3D", true, false)
	_expect(not doors.is_empty(), "the elevator has a skeleton")
	if doors.is_empty():
		return
	var skeleton := doors[0] as Skeleton3D
	scene.advance(tempo.seconds(1.0))
	var shut := _door_angles(skeleton)
	scene.advance(10.0)
	var open := _door_angles(skeleton)
	_expect(absf(open - shut) > 80.0, "the elevator's doors turn open: %.1f -> %.1f degrees" % [shut, open])
	scene.advance(tempo.seconds(1.0))
	_expect_near("seeking back shuts them", _door_angles(skeleton), shut)


func _door_angles(skeleton: Skeleton3D) -> float:
	var total := 0.0
	for bone in skeleton.get_bone_count():
		total += rad_to_deg(skeleton.get_bone_pose_rotation(bone).get_angle())
	return total


## A paused play quit or restarted (main.gd frees the game, `_finish` never runs) takes its scene
## out of the world, where it stands, and puts the kept bundle's materials back.
func _check_quit_paused(beatmap: Beatmap, v: Vivify) -> void:
	var world := Node3D.new()
	world.add_to_group(Game.WORLD_GROUP)
	root.add_child(world)
	var material := _first_with(v.model, &"_Tolerance")
	var original: Variant = material.get_shader_parameter(&"_Tolerance") if material != null else null
	var probe := _tolerance_probe()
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


func _first_with(model: RefCounted, name: StringName) -> ShaderMaterial:
	for built: Dictionary in (model as Model).materials:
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
