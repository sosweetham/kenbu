## Screenshots of the environment presets (game/env/presets/) for visual checks: for each, the menu
## look, then moments of a synthetic show that plays every light group, flashes and fades, ring spins
## and zooms and laser speeds while the music's bands sweep, from the player's eyes and from the
## desktop's third-person camera; and the same show with reduce_flashing. `--previews` writes each
## built preset's 512x288 picture for the settings page (preview.png beside its preset.json) instead.
## Needs a window:
##   godot --xr-mode off --resolution 1600x900 --path . --script res://tools/env_shot.gd -- \
##     <out dir> [id ...] [--previews] [--quick]
## Ids as game/env/presets/catalog.gd's ("kenbu/orrery"; "kenbu/eclipse" for Eclipse); none takes
## every installed one. `--quick` takes the menu look and two show moments only.
extends SceneTree

const World = preload("res://game/world.gd")
const Beatmap = preload("res://maps/beatmap.gd")
const Difficulty = preload("res://maps/difficulty.gd")
const Tempo = preload("res://maps/tempo.gd")
const Catalog = preload("res://game/env/presets/catalog.gd")
const Spectrum = preload("res://game/env/spectrum.gd")

const EYE := Vector3(0.0, 1.65, 0.0)
const PREVIEW_SIZE := Vector2i(512, 288)
const MOMENTS: PackedFloat32Array = [1.1, 2.55, 4.4, 6.3, 8.9, 10.6]
const QUICK_MOMENTS: PackedFloat32Array = [2.55, 6.3]

var _out: String = ""
var _world: World = null
var _camera: Camera3D = null
var _time: float = 0.0
var _clock: float = 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -- <out dir> [id ...] [--previews] [--quick]")
		quit(2)
		return
	_out = args[0]
	var ids := PackedStringArray()
	var previews := false
	var quick := false
	for k in range(1, args.size()):
		match args[k]:
			"--previews":
				previews = true
			"--quick":
				quick = true
			_:
				ids.append(args[k])
	if ids.is_empty():
		ids = Catalog.installed()
	DirAccess.make_dir_recursive_absolute(_out)
	_camera = Camera3D.new()
	_camera.fov = 90.0
	_camera.far = 600.0
	_camera.position = EYE
	root.add_child(_camera)
	_camera.current = true
	process_frame.connect(_fake_music)
	_run.call_deferred(ids, previews, quick)


func _run(ids: PackedStringArray, previews: bool, quick: bool) -> void:
	for id in ids:
		await _stand(id)
		if previews:
			await _preview(id)
			continue
		var tag := id.get_file()
		_look_from_eyes()
		await _wait(2.0)
		await _capture("%s_idle" % tag)
		_look_from_behind()
		await _capture("%s_idle_spectator" % tag)
		_look_from_eyes()
		for soft in [0, 1] if not quick else [0]:
			var map := _show()
			_time = 0.0
			_world.begin_song(map, Difficulty.new(), func() -> float: return _time,
				{"reduce_flashing": soft == 1, "song_length": 12.0})
			for moment: float in QUICK_MOMENTS if quick else MOMENTS:
				await _play_to(moment)
				await _capture("%s_%s_%.2fs" % [tag, "soft" if soft == 1 else "show", moment])
				if soft == 0 and moment == 4.4:
					_look_from_behind()
					await _capture("%s_show_spectator" % tag)
					_look_from_eyes()
			_world.end_song()
			await _wait(0.6)
	quit(0)


func _stand(id: String) -> void:
	if _world != null:
		_world.queue_free()
		await process_frame
	_world = World.new()
	root.add_child(_world)
	var preset := Catalog.load_now(id)
	if id != Catalog.ECLIPSE and preset == null:
		push_error("%s: %s" % [id, Catalog.describe(id).problem])
	_world.set_preset(preset)
	_world.spectrum.set(&"_analyzer", null)
	_world.spectrum.with_bands = true


func _preview(id: String) -> void:
	var dir := Catalog.dir_of(id)
	if dir.is_empty():
		return
	_look_from_eyes()
	_camera.rotation_degrees = Vector3(9.0, 0.0, 0.0)
	await _wait(1.5)
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var wide := image.get_width()
	var tall := wide * PREVIEW_SIZE.y / PREVIEW_SIZE.x
	image = image.get_region(Rect2i(0, (image.get_height() - tall) / 2, wide, tall))
	image.resize(PREVIEW_SIZE.x, PREVIEW_SIZE.y, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := ProjectSettings.globalize_path(dir.path_join("preview.png"))
	# Read from its file at runtime (ui/settings_screen.gd), never imported.
	var keep := FileAccess.open(path + ".import", FileAccess.WRITE)
	if keep != null:
		keep.store_string("[remap]\n\nimporter=\"keep\"\n")
		keep.close()
	if image.save_png(path) != OK:
		push_error("could not save " + path)
	else:
		print("saved ", path)
	image.save_png(_out.path_join(id.get_file() + "_preview.png"))


func _look_from_eyes() -> void:
	_camera.position = EYE
	_camera.rotation = Vector3.ZERO
	_camera.fov = 90.0


## The desktop's third-person camera, behind and above the player (spectator/ "Behind").
func _look_from_behind() -> void:
	_camera.position = Vector3(0.0, 4.2, 6.5)
	_camera.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	_camera.fov = 75.0


## Music that sweeps: bass on the beat, mids slower, treble fast, the narrow bands a moving hill.
func _fake_music() -> void:
	if _world == null:
		return
	_clock += 1.0 / 60.0
	var spectrum := _world.spectrum
	var beat := fposmod(_clock * 2.0, 1.0)
	spectrum.bass = 0.85 * exp(-beat * 5.0) + 0.1
	spectrum.mids = 0.45 + 0.35 * sin(_clock * 1.3)
	spectrum.treble = 0.35 + 0.3 * sin(_clock * 4.1)
	for k in spectrum.bands.size():
		var x := float(k) / float(spectrum.bands.size())
		var hill := exp(-pow((x - fposmod(_clock * 0.15, 1.0)) * 5.0, 2.0))
		spectrum.bands[k] = clampf(0.25 + 0.6 * hill * (0.6 + 0.4 * spectrum.bass) + 0.15 * sin(x * 31.0 + _clock * 3.0), 0.0, 1.0)


## Lights in turn over every group (on in both colours, flashes, fades, transitions, a boost), with
## ring spins each second, zooms in and out and laser speeds from 0 to 8.
func _show() -> Beatmap:
	var map := Beatmap.new()
	map.tempo = Tempo.from_bpm_changes(120.0, PackedFloat64Array(), PackedFloat64Array()) as Tempo
	for type: int in [0, 1, 2, 3, 4, 6, 7, 10, 11]:
		_light(map, 0.2, type, 5 if type % 2 == 0 else 1, 1.0)
		_light(map, 2.0, type, 2 if type % 2 == 0 else 6, 1.0)
		_light(map, 3.0, type, 7 if type % 2 == 0 else 3, 1.0)
		_light(map, 4.0, type, 1, 1.0)
		_light(map, 6.0, type, 6 if type < 4 else 2, 1.0)
		_light(map, 8.0, type, 5 if type % 2 == 0 else 1, 1.2)
		_light(map, 10.0, type, 3, 1.0)
	for k in 11:
		_light(map, 0.5 + float(k), 8, 0, 1.0)
	_light(map, 4.2, 9, 0, 1.0)
	_light(map, 8.2, 9, 0, 1.0)
	_light(map, 0.0, 12, 3, 1.0)
	_light(map, 0.0, 13, 3, 1.0)
	_light(map, 5.0, 12, 8, 1.0)
	_light(map, 5.0, 13, 6, 1.0)
	_light(map, 9.0, 12, 0, 1.0)
	_light(map, 9.0, 13, 1, 1.0)
	map.lights.sort_custom(func(a: Beatmap.LightEvent, b: Beatmap.LightEvent) -> bool:
		return a.time < b.time)
	map.boosts.append(Vector2(6.0, 1.0))
	return map


func _light(map: Beatmap, time: float, type: int, value: int, brightness: float) -> void:
	var event := Beatmap.LightEvent.new()
	event.time = time
	event.type = type
	event.value = value
	event.brightness = brightness
	map.lights.append(event)


func _play_to(moment: float) -> void:
	var last := Time.get_ticks_usec()
	while _time < moment:
		await process_frame
		var now := Time.get_ticks_usec()
		_time = minf(_time + float(now - last) * 1.0e-6, moment)
		last = now


func _wait(seconds: float) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000.0)
	while Time.get_ticks_msec() < until:
		await process_frame


func _capture(capture_name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out.path_join(capture_name + ".png")
	if image == null or image.save_png(path) != OK:
		push_error("could not save " + path)
	else:
		print("saved ", path)
