## Screenshots of a BeatMods platform (content/platforms/platform.gd) standing in Kenbu's world, from
## the player's eyes and from behind and above the stand, in the menus' idle look and at chosen song
## times of a map (its lights, rings and events playing; no notes fly), for checks by eye. With no
## platform it shows Kenbu's own stand. Needs a window (it renders):
##   godot --xr-mode off --audio-driver Dummy --resolution 1600x900 --path . \
##     --script res://tools/platforms_shot.gd -- <out dir> <.plat file, converted folder or "none"> \
##     [<song folder substring> <difficulty> <seconds,seconds,...>]
## A .plat is converted (kenbu-import and kenbu-shader) into a scratch folder in the system's temp
## folder, which the tool deletes again. SONGS_DIR names the songs folder (default ~/projs/bs-levels).
## PLATFORM_SHOT_VIEWS lists the views ("eyes,behind,down,left"; default all). The output shows
## third-party work and stays outside the repository.
## SHOT_ENVIRONMENT names the environment preset to stand (game/env/presets/catalog.gd ids).
extends SceneTree

const World = preload("res://game/world.gd")
const EnvCatalog = preload("res://game/env/presets/catalog.gd")
const Library = preload("res://maps/library.gd")
const MapLoader = preload("res://maps/loader.gd")
const Song = preload("res://maps/song.gd")
const Difficulty = preload("res://maps/difficulty.gd")
const Loader = preload("res://content/loader.gd")
const Translated = preload("res://content/translated/translated.gd")
const Platform = preload("res://content/platforms/platform.gd")
const ShaderPorts = preload("res://content/sabers/shader_ports.gd")

const FAR: float = 600.0
const RUN_UP: float = 1.2
## Each view: camera position and Euler degrees (pitch, yaw).
const VIEWS: Dictionary = {
	"eyes": [Vector3(0.0, 1.65, 0.0), Vector3(-8.0, 0.0, 0.0)],
	"behind": [Vector3(0.0, 4.5, 7.5), Vector3(-20.0, 0.0, 0.0)],
	"down": [Vector3(0.0, 1.65, 0.0), Vector3(-50.0, 0.0, 0.0)],
	"left": [Vector3(-9.0, 3.5, -3.0), Vector3(-14.0, -70.0, 0.0)],
}

var _out: String = ""
var _world: World = null
var _camera: Camera3D = null
var _time: float = 0.0
var _scratch: String = ""


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 and args.size() != 5:
		push_error("usage: -- <out dir> <.plat | folder | none> [<song> <difficulty> <seconds,...>]")
		quit(2)
		return
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_world = World.new()
	root.add_child(_world)
	var environment := OS.get_environment("SHOT_ENVIRONMENT")
	if not environment.is_empty():
		_world.set_preset(EnvCatalog.load_now(environment))
	_camera = Camera3D.new()
	_camera.fov = 90.0
	_camera.far = FAR
	root.add_child(_camera)
	_camera.current = true
	_run.call_deferred(args)


func _run(args: PackedStringArray) -> void:
	var tag := "kenbu"
	if args[1] != "none":
		var dir := _converted(args[1])
		ShaderPorts.register()
		var model := Loader.load_model(dir) if not dir.is_empty() else null
		if model == null:
			push_error("cannot load " + args[1])
			quit(1)
			return
		Loader.finish(model)
		var platform := Platform.build(model) as Platform
		if platform == null:
			push_error("%s holds no CustomPlatform" % args[1])
			quit(1)
			return
		_world.set_platform(platform)
		tag = platform.title.to_lower().replace(" ", "_")
		print("%s by %s: hides %s; %d lights (%d bars), %d rings, %d spectrograms, %d handlers, %d rotators; left out %s" % [
			platform.title, platform.author, ",".join(platform.hides), platform.light_nodes.size(),
			platform.light_kinds.count(Platform.LightKind.BAR), platform._rings.size(),
			platform._spectrograms.size(), platform._handlers.size(), platform._rotators.size(),
			platform.unsupported])
	for i in 30:
		await process_frame
	await _views("%s_menu" % tag)
	if args.size() == 5:
		var songs_dir := OS.get_environment("SONGS_DIR")
		if songs_dir.is_empty():
			songs_dir = OS.get_environment("HOME").path_join("projs/bs-levels")
		var song := _find_song(Library.scan(songs_dir), args[2])
		var difficulty := _find_difficulty(song, args[3]) if song != null else null
		if difficulty == null:
			push_error("no %s %s in %s" % [args[2], args[3], songs_dir])
		else:
			var beatmap := MapLoader.load_beatmap(song, difficulty)
			_world.begin_song(beatmap, difficulty, func() -> float: return _time, {})
			for moment in args[4].split_floats(","):
				_time = maxf(moment - RUN_UP, 0.0)
				await _play_to(moment)
				await _views("%s_%s_%07.2fs" % [tag, song.folder.get_file().get_slice(" ", 0), moment])
			_world.end_song()
	if not _scratch.is_empty():
		Loader.remove_tree(_scratch)
	quit(0)


## The converted folder for `source`: itself, or a fresh conversion of a .plat into a scratch folder.
func _converted(source: String) -> String:
	if DirAccess.dir_exists_absolute(source):
		return source
	_scratch = OS.get_temp_dir().path_join("kenbu-platforms-shot-%d" % Time.get_ticks_usec())
	var imported := Loader.import_bundle(source, _scratch)
	if not bool(imported.get("ok", false)):
		push_error("kenbu-import: %s" % imported)
		return ""
	var translated := Translated.translate(source, _scratch)
	if not bool(translated.get("ok", false)):
		push_warning("kenbu-shader: %s" % translated)
	return _scratch


func _views(name: String) -> void:
	var wanted := OS.get_environment("PLATFORM_SHOT_VIEWS")
	for view: String in VIEWS:
		if not wanted.is_empty() and not wanted.split(",").has(view):
			continue
		var pose: Array = VIEWS[view]
		_camera.position = pose[0]
		_camera.rotation_degrees = pose[1]
		await process_frame
		await process_frame
		await _capture("%s_%s" % [name, view])


func _find_song(songs: Array[Song], query: String) -> Song:
	for song in songs:
		if song.folder.get_file().findn(query) >= 0:
			return song
	return null


func _find_difficulty(song: Song, query: String) -> Difficulty:
	var characteristic := query.get_slice("/", 0) if query.contains("/") else "Standard"
	var name := query.get_slice("/", 1) if query.contains("/") else query
	for difficulty in song.difficulties:
		if difficulty.characteristic == characteristic and difficulty.name == name:
			return difficulty
	return null


func _play_to(moment: float) -> void:
	var last := Time.get_ticks_usec()
	while _time < moment:
		await process_frame
		var now := Time.get_ticks_usec()
		_time = minf(_time + float(now - last) * 1.0e-6, moment)
		last = now
	await process_frame


func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	if image == null or image.save_png(path) != OK:
		push_error("could not save " + path)
	else:
		print("saved ", path)
