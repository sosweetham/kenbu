## BeatMods platforms standing in Kenbu's world (content/platforms/, game/world.gd): five from the
## local BeatMods mirror, picked for what they carry: Timbaland V2 (track rings, spectrograms, bar
## TubeLights, keeps the player's stand), SynthWave (418 mesh TubeLights), Helix (147
## SongEventHandlers), Backstreet Graffiti (RotationEventEffects) and LiveStar Alpha
## (CameraVisibility). Each is converted, loaded and built, and checked against what CustomPlatforms
## does with the same data:
## - the descriptor's name, author and hide flags, and the parts of Kenbu's world they hide (shown
##   again when the platform goes);
## - the prefab at Kenbu's origin turned to face the player's way, on the platform layer;
## - TubeLights: mesh or bar as the mod draws them, each in the colour of its light group;
## - ring copies turning and spreading on their events, spectrogram columns as tall as their bands;
## - handlers turning renderers on and off on their event, and the start state back after the song;
## - rotators turning on their speed event and back at rest on 0;
## - headset-only renderers on the headset-only layer.
## Also Kenbu's own raised stand (its top the player's feet, the ground GROUND_DROP below) and the
## saved choice.
## Skipped (exit 0) without MODELSABER_DIR (default ~/projs/modelsaber) or the importer.
## Conversions go to PLATFORMS_WORK (default: the system's temp folder), one at a time.
## Run: godot --headless --xr-mode off --path . --script res://tests/platforms_test.gd
extends SceneTree

const Loader = preload("res://content/loader.gd")
const Translated = preload("res://content/translated/translated.gd")
const Model = preload("res://content/model.gd")
const Platform = preload("res://content/platforms/platform.gd")
const Events = preload("res://content/avatars/events.gd")
const Space = preload("res://content/space.gd")
const ShaderPorts = preload("res://content/sabers/shader_ports.gd")
const World = preload("res://game/world.gd")
const Layers = preload("res://game/layers.gd")
const Lights = preload("res://game/env/lights.gd")
const Beatmap = preload("res://maps/beatmap.gd")
const Settings = preload("res://ui/settings.gd")

const TIMBALAND: String = "4001/Timbaland V2.plat"
const SYNTHWAVE: String = "4124/SynthWave.plat"
const HELIX: String = "4444/Helix.plat"
const GRAFFITI: String = "6172/Backstreet Graffiti.plat"
const LIVESTAR: String = "6032/LiveStar_Alpha_V1.01.plat"

var _failures: int = 0
var _checks: int = 0
var _started: bool = false
var _work: String = ""
var _mirror: String = ""
var _world: World = null


func _process(_delta: float) -> bool:
	if not _started:
		_started = true
		_run.call_deferred()
	return false


func _run() -> void:
	_check_settings()
	_world = World.new()
	root.add_child(_world)
	await process_frame
	_check_own_stand()
	_mirror = OS.get_environment("MODELSABER_DIR")
	if _mirror.is_empty():
		_mirror = OS.get_environment("HOME").path_join("projs/modelsaber")
	_mirror = _mirror.path_join("platform")
	if not DirAccess.dir_exists_absolute(_mirror) or not FileAccess.file_exists(Loader.importer_path()):
		print("SKIP platforms: no BeatMods mirror at %s or no kenbu-import" % _mirror)
		_finish()
		return
	_work = OS.get_environment("PLATFORMS_WORK")
	if _work.is_empty():
		_work = OS.get_temp_dir().path_join("kenbu-platforms-test")
	ShaderPorts.register()
	await _with(TIMBALAND, _check_timbaland)
	await _with(SYNTHWAVE, _check_synthwave)
	await _with(HELIX, _check_helix)
	await _with(GRAFFITI, _check_graffiti)
	await _with(LIVESTAR, _check_livestar)
	_world.set_platform(null)
	_expect(_world.part(&"Stand").visible and _world.part(&"Fans").visible and _world.part(&"BladesLeft").visible,
		"Kenbu's stand and lasers are back once the platform goes")
	Loader.remove_tree(_work)
	_finish()


func _finish() -> void:
	print("platforms: %d checks, %d failed" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL ", what)


## Converts, loads and builds `file` (under the mirror's platform folder), stands it in the world and
## runs `check` on it.
func _with(file: String, check: Callable) -> void:
	var bundle := _mirror.path_join(file)
	if not FileAccess.file_exists(bundle):
		_expect(false, "%s is in the mirror" % file)
		return
	Loader.remove_tree(_work)
	var imported := Loader.import_bundle(bundle, _work)
	_expect(bool(imported.get("ok", false)), "%s converts: %s" % [file, imported])
	Translated.translate(bundle, _work)
	var model := Loader.load_model(_work)
	if model == null:
		_expect(false, "%s loads" % file)
		return
	Loader.finish(model)
	var platform := Platform.build(model) as Platform
	_expect(platform != null, "%s holds a CustomPlatform" % file)
	if platform == null:
		model.release()
		return
	_world.set_platform(platform)
	_expect(platform.position == Vector3.ZERO and (platform.get_node("Turned") as Node3D).basis == Space.TURN
		and platform.get_parent() == _world, "%s stands at the origin facing the player's way" % file)
	_expect(_on_layer(platform, Layers.PLATFORM | Layers.HEADSET_ONLY | Layers.THIRD_PERSON_ONLY),
		"%s draws on the platform layer" % file)
	await process_frame
	await check.call(platform)


func _on_layer(node: Node, allowed: int) -> bool:
	if node is VisualInstance3D and ((node as VisualInstance3D).layers & ~allowed) != 0:
		print("  %s on layers %d" % [node.get_path(), (node as VisualInstance3D).layers])
		return false
	for child in node.get_children():
		if not _on_layer(child, allowed):
			return false
	return true


func _check_settings() -> void:
	var path := "user://platforms_test_settings.cfg"
	var settings := Settings.new(path)
	settings.platform_model = "0123456789ABCDEF0123456789abcdef"
	settings.save()
	_expect(Settings.new(path).platform_model == "0123456789abcdef0123456789abcdef", "the platform choice is saved")
	settings.platform_model = "Kenbu"
	settings.save()
	_expect(Settings.new(path).platform_model.is_empty(), "a choice that is no model's key reads as Kenbu's stand")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## The player's stand: its top at y = 0 under the player's feet, reaching down to the ground.
func _check_own_stand() -> void:
	var stand := _world.part(&"Stand") as MeshInstance3D
	var floor := _world.part(&"Floor") as Node3D
	_expect(stand != null and floor != null, "the world has a stand and a floor")
	if stand == null or floor == null:
		return
	var box := stand.get_aabb()
	var top := stand.position.y + box.end.y
	var bottom := stand.position.y + box.position.y
	_expect(is_zero_approx(top) and is_equal_approx(bottom, -World.GROUND_DROP)
		and is_equal_approx(floor.position.y, -World.GROUND_DROP),
		"the stand's top is the player's feet and the ground is %.1f m below: top %.3f, bottom %.3f, floor %.3f"
		% [World.GROUND_DROP, top, bottom, floor.position.y])
	_expect(box.has_point(Vector3(0.0, -0.1, -stand.position.z)) and stand.layers == Layers.PLATFORM
		and stand.is_in_group(World.PLATFORM_GROUP), "the player stands on the stand, on the platform layer")


func _check_timbaland(platform: Platform) -> void:
	_expect(platform.title == "Timbaland V2" and platform.author == "Rayman9515", "Timbaland's name: %s by %s" % [platform.title, platform.author])
	_expect(not platform.hides.has("hideDefaultPlatform") and platform.hides.has("hideTowers")
		and platform.hides.has("hideHighway"), "Timbaland's flags: %s" % [platform.hides])
	_expect(_world.part(&"Stand").visible and not _world.part(&"Fans").visible
		and not _world.part(&"ShardsLeft").visible and _world.part(&"BladesLeft").visible,
		"Timbaland keeps the stand and the standing blades and hides the fans and shards")
	_expect(platform.light_nodes.size() == 34 and platform.light_kinds.count(Platform.LightKind.BAR) == 34,
		"Timbaland's 34 bar lights: %d, %d bars" % [platform.light_nodes.size(), platform.light_kinds.count(Platform.LightKind.BAR)])
	_expect(platform._rings.size() == 1 and platform._spectrograms.size() == 2 and platform.wants_bands()
		and _world.spectrum.with_bands, "Timbaland has a set of rings and two spectrograms, and the world hears its bands")
	if platform._rings.is_empty() or platform._spectrograms.is_empty():
		return
	var rings: Platform.Rings = platform._rings[0]
	var rest: Array[Transform3D] = []
	for ring in rings.rings:
		rest.append(ring.transform)
	var spin := Beatmap.LightEvent.new()
	spin.type = 8
	spin.time = 0.1
	var zoom := Beatmap.LightEvent.new()
	zoom.type = 9
	zoom.time = 0.1
	var no_boosts: Array[Vector2] = []
	platform.begin_song([spin, zoom], no_boosts, PackedColorArray([Color.RED, Color.BLUE, Color.WHITE]))
	var bands := PackedFloat32Array()
	bands.resize(Platform.COLUMNS)
	bands.fill(1.0)
	var shown := PackedColorArray()
	shown.resize(Lights.Group.COUNT)
	platform.advance(3.0, shown, bands)
	var turned := 0
	for i in rings.rings.size():
		if not rings.rings[i].transform.is_equal_approx(rest[i]):
			turned += 1
	_expect(rings.use_rotation and rings.use_step and turned == rings.rings.size(),
		"every ring turned and moved on the spin and zoom events: %d of %d" % [turned, rings.rings.size()])
	var columns: Array[Node3D] = platform._spectrograms[0][0]
	var tallest: float = platform._spectrograms[0][4]
	_expect(columns.size() == Platform.COLUMNS * 2 and is_equal_approx(columns[0].scale.y, tallest)
		and is_equal_approx(columns[Platform.COLUMNS].scale.y, tallest), "full bands stand the columns at their tallest")
	platform.end_song()
	var back := 0
	for i in rings.rings.size():
		if rings.rings[i].transform.is_equal_approx(rest[i]):
			back += 1
	_expect(back == rings.rings.size(), "the rings are back at rest after the song: %d of %d" % [back, rings.rings.size()])


func _check_synthwave(platform: Platform) -> void:
	_expect(platform.hides.size() == Platform.HIDE_FLAGS.size(), "SynthWave hides everything: %s" % [platform.hides])
	_expect(not _world.part(&"Stand").visible and not _world.part(&"BladesLeft").visible
		and not _world.part(&"Strips").visible and not _world.part(&"Halo").visible,
		"SynthWave hides the stand, the blades, the strips and the halo")
	_expect(platform.light_nodes.size() == 418 and platform.light_kinds.count(Platform.LightKind.MESH) == 418,
		"SynthWave's 418 mesh lights: %d" % platform.light_nodes.size())
	_expect(platform.unsupported.get("Animator", 0) == 3, "SynthWave's animators are counted: %s" % [platform.unsupported])
	var shown := PackedColorArray()
	for g in Lights.Group.COUNT:
		shown.append(Color.from_hsv(float(g) / float(Lights.Group.COUNT), 1.0, 1.0))
	platform.advance(0.0, shown, PackedFloat32Array())
	var wrong := 0
	var grouped := 0
	for i in platform.light_nodes.size():
		var type := platform.light_types[i]
		var group := Lights.GROUP_OF_TYPE[type] if type >= 0 and type < Lights.GROUP_OF_TYPE.size() else -1
		if group < 0:
			continue
		grouped += 1
		var want := shown[group]
		want.a *= Platform.MESH_LIGHT_GAIN
		var got: Variant = platform.light_nodes[i].get_instance_shader_parameter(&"light")
		if not (got is Color and (got as Color).is_equal_approx(want)):
			wrong += 1
	_expect(grouped > 0 and wrong == 0, "each light shows its group's colour: %d of %d wrong" % [wrong, grouped])


func _check_helix(platform: Platform) -> void:
	_expect(platform._handlers.size() == 147, "Helix's 147 handlers: %d" % platform._handlers.size())
	# The first handler that turns a renderer the other way on one event, and what every handler that event
	# reaches leaves each renderer as.
	var picked: Array = []
	for handler: Array in platform._handlers:
		var first: Array = (handler[3] as Array)[0]
		if not bool(handler[2]) and int(handler[0]) < Platform.TYPE_BOOST and int(first[0]) == Events.Kind.RENDERER_ENABLED \
				and bool(platform.model.renderers[int(first[1])].enabled) != bool(first[2]):
			picked = handler
			break
	_expect(not picked.is_empty(), "Helix has a handler turning a renderer on or off")
	if picked.is_empty():
		return
	var event := Beatmap.LightEvent.new()
	event.type = int(picked[0])
	event.value = int(picked[1])
	event.time = 0.5
	var expected: Dictionary = {}
	for handler: Array in platform._handlers:
		if bool(handler[2]) or (int(handler[0]) == event.type and int(handler[1]) == event.value):
			for call: Array in handler[3]:
				if int(call[0]) == Events.Kind.RENDERER_ENABLED:
					expected[int(call[1])] = bool(call[2])
	var before := _drawn(platform.model)
	var no_boosts: Array[Vector2] = []
	platform.begin_song([event], no_boosts, PackedColorArray([Color.RED, Color.BLUE, Color.WHITE]))
	var shown := PackedColorArray()
	shown.resize(Lights.Group.COUNT)
	platform.advance(0.4, shown, PackedFloat32Array())
	var early := _drawn(platform.model) != before
	platform.advance(0.6, shown, PackedFloat32Array())
	var wrong := 0
	for r: int in expected:
		if bool(platform.model.renderers[r].enabled) != bool(expected[r]):
			wrong += 1
	_expect(not early and wrong == 0 and _drawn(platform.model) != before,
		"the event turns %d renderers as its handlers say, not before: early %s, %d wrong" % [expected.size(), early, wrong])
	platform.end_song()
	_expect(_drawn(platform.model) == before, "every renderer is as the platform holds it after the song")


## Which of the model's renderers are on.
func _drawn(model: Model) -> PackedByteArray:
	var on := PackedByteArray()
	for r in model.renderers.size():
		on.append(1 if bool(model.renderers[r].enabled) else 0)
	return on


func _check_graffiti(platform: Platform) -> void:
	_expect(platform._rotators.size() == 8, "Backstreet Graffiti's 8 rotators: %d" % platform._rotators.size())
	if platform._rotators.is_empty():
		return
	var rotator: Platform.Rotator = platform._rotators[0]
	var go := Beatmap.LightEvent.new()
	go.type = rotator.type
	go.value = 3
	go.time = 0.0
	var stop := Beatmap.LightEvent.new()
	stop.type = rotator.type
	stop.value = 0
	stop.time = 2.0
	var no_boosts: Array[Vector2] = []
	platform.begin_song([go, stop], no_boosts, PackedColorArray([Color.RED, Color.BLUE, Color.WHITE]))
	var shown := PackedColorArray()
	shown.resize(Lights.Group.COUNT)
	platform.advance(0.5, shown, PackedFloat32Array())
	var at_half := rotator.node.basis
	platform.advance(1.0, shown, PackedFloat32Array())
	var turned := rad_to_deg((at_half.inverse() * rotator.node.basis).get_rotation_quaternion().get_angle())
	_expect(absf(turned - 3.0 * Platform.ROTATION_DEGREES * 0.5) < 0.05,
		"speed 3 turns it 30 degrees in half a second: %.2f" % turned)
	platform.advance(2.5, shown, PackedFloat32Array())
	_expect(rotator.node.basis.is_equal_approx(rotator.rest), "speed 0 puts it back at rest")
	platform.end_song()


func _check_livestar(platform: Platform) -> void:
	var headset := 0
	for r in platform.model.renderers.size():
		var instance: MeshInstance3D = platform.model.renderers[r].instance
		if instance != null and instance.layers == Layers.HEADSET_ONLY:
			headset += 1
	_expect(headset > 0, "LiveStar's CameraVisibility puts renderers on the headset-only layer")
