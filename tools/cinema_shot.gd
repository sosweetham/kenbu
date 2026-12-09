## Screenshots of a map's video on its screen (game/cinema/screen.gd) in Kenbu's world at chosen song
## times, from the player's eyes, for checks by eye: where the screen stands, its curve, its colours
## and that the frame shown is the one due. Downloads the video first (maps/video_fetch.gd) when it
## is not there yet. Prints, per moment, the frame time shown against the time due and how long the
## main thread spent taking frames. Needs a window (it renders):
##   godot --xr-mode off --audio-driver Dummy --resolution 1600x900 --path . \
##     --script res://tools/cinema_shot.gd -- <out dir> <song folder substring> <seconds,seconds,...>
## SONGS_DIR names the songs folder (default ~/projs/bs-levels). CINEMA_SHOT_LOOK="yaw,pitch" in
## degrees turns the camera (yaw to the left, pitch up); CINEMA_SHOT_FOV sets its field of view.
extends SceneTree

const World = preload("res://game/world.gd")
const Library = preload("res://maps/library.gd")
const Loader = preload("res://maps/loader.gd")
const Song = preload("res://maps/song.gd")
const Cinema = preload("res://maps/cinema.gd")
const VideoFetch = preload("res://maps/video_fetch.gd")
const Decoder = preload("res://game/cinema/decoder.gd")
const CinemaScreen = preload("res://game/cinema/screen.gd")

const EYE := Vector3(0.0, 1.65, 0.0)
## xr/rig.gd's far plane.
const FAR: float = 600.0
const RUN_UP: float = 0.5
const FETCH_SECONDS: float = 600.0

var _out: String = ""
var _world: World = null
var _time: float = 0.0


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 3:
		push_error("usage: -- <out dir> <song> <seconds,...>")
		quit(2)
		return
	_out = args[0]
	DirAccess.make_dir_recursive_absolute(_out)
	_world = World.new()
	root.add_child(_world)
	var camera := Camera3D.new()
	camera.fov = float(OS.get_environment("CINEMA_SHOT_FOV")) if OS.has_environment("CINEMA_SHOT_FOV") else 90.0
	camera.far = FAR
	camera.position = EYE
	var look := OS.get_environment("CINEMA_SHOT_LOOK").split_floats(",")
	if look.size() == 2:
		camera.rotation_degrees = Vector3(look[1], look[0], 0.0)
	root.add_child(camera)
	camera.current = true
	_run.call_deferred(args[1], args[2].split_floats(","))


func _run(query: String, moments: PackedFloat64Array) -> void:
	var songs_dir := OS.get_environment("SONGS_DIR")
	if songs_dir.is_empty():
		songs_dir = OS.get_environment("HOME").path_join("projs/bs-levels")
	var song: Song = null
	for each in Library.scan(songs_dir):
		if each.folder.get_file().findn(query) >= 0 and each.cinema != null:
			song = each
			break
	if song == null:
		push_error("no song with a video matching %s in %s" % [query, songs_dir])
		quit(1)
		return
	if song.cinema.video_path(song.folder).is_empty() and not await _fetch(song.cinema):
		quit(1)
		return
	var video := Decoder.video_option(song.cinema, song.folder)
	if video.is_empty():
		push_error("cannot play %s (is ffmpeg installed?)" % song.cinema.video_path(song.folder))
		quit(1)
		return
	print("%s: %s, %s" % [song.folder.get_file(), video["path"].get_file(), video["info"]])
	var difficulty := song.difficulties[song.difficulties.size() - 1]
	var beatmap := Loader.load_beatmap(song, difficulty)
	_time = maxf(moments[0] - RUN_UP, 0.0)
	_world.begin_song(beatmap, difficulty, func() -> float: return _time, {"video": video})
	# The world builds the screen on its next frame.
	while _world.screen() == null:
		await process_frame
	var screen := _world.screen()
	var tag := song.folder.get_file().get_slice(" ", 0)
	for moment in moments:
		_time = maxf(moment - RUN_UP, 0.0)
		await _play_to(screen, moment)
		print("  %.2f s: video %.3f due, %.3f shown, level %.2f" % [moment,
			song.cinema.frame_time(moment, screen.decoder.length), screen.decoder.shown_time, screen.level])
		await _capture("%s_%07.2fs" % [tag, moment])
	_world.end_song()
	await process_frame
	quit(0)


func _fetch(cinema: Cinema) -> bool:
	var fetch := VideoFetch.new()
	root.add_child(fetch)
	if not fetch.fetch(cinema):
		push_error("yt-dlp is not installed")
		return false
	var start := Time.get_ticks_msec()
	var last := -1
	while fetch.is_fetching(cinema) and Time.get_ticks_msec() - start < FETCH_SECONDS * 1000.0:
		await process_frame
		var status := fetch.status(cinema)
		var percent := roundi(float(status["progress"]) * 100.0)
		if percent / 10 != last / 10:
			print("  downloading %s: %d%%" % [cinema.key(), percent])
			last = percent
	var failed := fetch.status(cinema)
	if int(failed["state"]) == VideoFetch.State.FAILED or cinema.cached_path().is_empty():
		push_error("download failed: %s" % failed["message"])
		return false
	return true


## Plays up to `moment` at real speed, then holds there until the frame due is on the screen.
func _play_to(screen: CinemaScreen, moment: float) -> void:
	var last := Time.get_ticks_usec()
	while _time < moment:
		await process_frame
		var now := Time.get_ticks_usec()
		_time = minf(_time + float(now - last) * 1.0e-6, moment)
		last = now
	var due := screen.cinema.frame_time(moment, screen.decoder.length)
	var waited := 0
	while due >= 0.0 and absf(screen.decoder.shown_time - due) > 1.0 / screen.decoder.fps and waited < 300:
		await process_frame
		waited += 1
	await process_frame


func _capture(name: String) -> void:
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var path := _out.path_join(name + ".png")
	if image == null or image.save_png(path) != OK:
		push_error("could not save " + path)
	else:
		print("saved ", path)
