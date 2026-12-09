## Checks of map videos (docs/ARCHITECTURE.md, "Map videos"): reading `cinema-video.json`
## (maps/cinema.gd) with its defaults, ranges and conversions, the library's maps that carry one, the
## sync between song and video time (offset, speed, loop, end, fades), the screen's curve and the
## lines it decodes (game/cinema/screen.gd), the moon and halo it clears, where a video is found, the downloader against stand-in yt-dlp programs
## (progress, failure, cancel, a missing program; maps/video_fetch.gd), and, where ffmpeg is
## installed, the decoder (game/cinema/decoder.gd) on a video whose every frame says its number:
## the frame due at a time, mipmapped, pauses, seeks either way and the end.
## Run: godot --headless --xr-mode off --path . --script res://tests/cinema_test.gd
## SONGS_DIR names the songs folder (default ~/projs/bs-levels).
extends SceneTree

const Cinema = preload("res://maps/cinema.gd")
const Points = preload("res://maps/points.gd")
const Library = preload("res://maps/library.gd")
const Difficulty = preload("res://maps/difficulty.gd")
const VideoFetch = preload("res://maps/video_fetch.gd")
const Decoder = preload("res://game/cinema/decoder.gd")
const CinemaScreen = preload("res://game/cinema/screen.gd")
const Settings = preload("res://ui/settings.gd")
const World = preload("res://game/world.gd")

const SCRATCH: String = "user://cinema_test"
const FETCH_TIMEOUT_MS: int = 20000
const DECODE_TIMEOUT_MS: int = 8000
## The test video: TEST_FPS frames a second, frame n's luma 16 + 4n (limited range), so its number
## reads back from any pixel; a step of 4 outlasts the odd level the encoders round by.
const TEST_FPS: float = 25.0
const TEST_SECONDS: float = 2.0

var _checks: int = 0
var _failures: PackedStringArray = PackedStringArray()


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame
	_wipe(SCRATCH)
	DirAccess.make_dir_recursive_absolute(SCRATCH)
	Cinema.cache_dir = SCRATCH.path_join("cache")
	_check_defaults()
	_check_full_config()
	_check_bad_values()
	_check_library()
	_check_sync()
	_check_curve()
	_check_clearing()
	_check_paths()
	_check_settings()
	await _check_fetch()
	await _check_decoder()
	_wipe(SCRATCH)
	print("cinema_test: %d checks, %d failed" % [_checks, _failures.size()])
	for failure in _failures:
		print("  FAIL ", failure)
	quit(1 if not _failures.is_empty() else 0)


func _check_defaults() -> void:
	var c := Cinema.from_dict({"videoID": "abc_DEF-123", "offset": -1940}) as Cinema
	_expect(c != null, "a config with only an id reads")
	if c == null:
		return
	_expect_eq("default offset in seconds", c.offset, -1.94)
	_expect_eq("default position (Unity z 67.8 is Godot -67.8)", c.position, Vector3(0.0, 12.4, -67.8))
	_expect(c.rotation.is_equal_approx(Points.unity_euler(Vector3(-7.0, 0.0, 0.0))), "default tilt -7")
	var top := Basis(c.rotation) * Vector3.UP
	_expect(top.z > 0.0, "the default tilt leans the screen's top towards the player: %s" % top)
	_expect_eq("default height", c.height, 25.0)
	_expect_eq("default curvature is automatic", c.curvature, -1.0)
	_expect_eq("default strips", c.subsurfaces, 32)
	_expect(c.transparency and c.color_blending and not c.loop and c.end_at < 0.0 and c.speed == 1.0,
		"default flags")
	_expect_eq("default bloom", c.bloom, 1.0)
	_expect_eq("key is the YouTube id", c.key(), "abc_DEF-123")
	_expect_eq("source", c.source(), "https://www.youtube.com/watch?v=abc_DEF-123")
	_expect(c.warnings.is_empty(), "no warnings for a plain config: %s" % [c.warnings])
	_expect(Cinema.from_dict({"title": "no video"}) == null, "a config naming no video is none")
	_expect(Cinema.from_dict({"videoID": "../../x"}) == null, "an id that is not one is none")
	var by_url := Cinema.from_dict({"videoUrl": "https://vimeo.com/1234"}) as Cinema
	_expect(by_url != null and by_url.key().begins_with("url-") and by_url.source() == "https://vimeo.com/1234",
		"a config naming an address keys on its hash")
	_expect(Cinema.from_dict({"videoUrl": "file:///etc/passwd"}) == null, "only web addresses are fetched")


func _check_full_config() -> void:
	var c := Cinema.from_dict({
		"videoID": "pfxRekU2s5U", "title": "T", "author": "A", "videoFile": "clip.mp4",
		"duration": 226, "offset": 1500, "playbackSpeed": 1.25, "loop": true, "endVideoAt": 200.5,
		"screenPosition": {"x": 1.0, "y": 2.0, "z": 30.0}, "screenRotation": {"x": 0.0, "y": 90.0, "z": 0.0},
		"screenHeight": 10.0, "screenCurvature": 45.0, "curveYAxis": true, "screenSubsurfaces": 64,
		"transparency": false, "colorBlending": false, "bloom": 2.5,
		"colorCorrection": {"brightness": 3.0, "contrast": 1.5, "saturation": -1.0, "hue": 400.0,
			"exposure": 1.15, "gamma": 0.9},
		"vignette": {"type": "elliptical", "radius": 0.5, "softness": 0.1},
		"additionalScreens": [{"position": {"x": -50.0, "y": 12.4, "z": 0.0}, "rotation": {"x": 0.0, "y": 270.0, "z": 0.0}},
			{"scale": {"x": 2.0, "y": 2.0, "z": 1.0}}],
		"environment": [{"name": "Floor", "active": false}], "environmentName": "BTSEnvironment",
		"disableDefaultModifications": true}) as Cinema
	if c == null:
		_expect(false, "the full config reads")
		return
	_expect_eq("title", c.title, "T")
	_expect_eq("video file", c.video_file, "clip.mp4")
	_expect_eq("offset", c.offset, 1.5)
	_expect_eq("speed", c.speed, 1.25)
	_expect(c.loop and c.end_at == 200.5, "loop and end")
	_expect_eq("position", c.position, Vector3(1.0, 2.0, -30.0))
	var facing := Basis(c.rotation) * Vector3.BACK
	_expect(facing.is_equal_approx(Vector3(-1.0, 0.0, 0.0)),
		"Unity y 90 turns the screen to face Godot -x (it stands to the right): %s" % facing)
	_expect_eq("height", c.height, 10.0)
	_expect_eq("curvature", c.curvature, 45.0)
	_expect(c.curve_y and c.subsurfaces == 64, "curve along the height, 64 strips")
	_expect(not c.transparency and not c.color_blending and c.bloom == 2.5, "transparency, blending, bloom")
	_expect_eq("brightness clamped to 2", c.brightness, 2.0)
	_expect_eq("contrast", c.contrast, 1.5)
	_expect_eq("saturation clamped to 0", c.saturation, 0.0)
	_expect_eq("hue clamped to 360", c.hue, 360.0)
	_expect(is_equal_approx(c.exposure, 1.15) and is_equal_approx(c.gamma, 0.9), "exposure and gamma")
	_expect(c.vignette_elliptical and c.vignette_radius == 0.5 and c.vignette_softness == 0.1, "vignette")
	_expect_eq("extra screens", c.extra_screens.size(), 2)
	if c.extra_screens.size() == 2:
		_expect_eq("extra screen position", c.extra_screens[0]["position"], Vector3(-50.0, 12.4, 0.0))
		_expect_eq("extra screen without a position takes the screen's", c.extra_screens[1]["position"],
			c.position)
		_expect_eq("extra screen scale", c.extra_screens[1]["scale"], Vector3(2.0, 2.0, 1.0))
	_expect_eq("environment keys are reported, not played", c.warnings.size(), 2)
	_expect(not c.default_modifications, "disableDefaultModifications keeps the world as it is")
	_expect((Cinema.from_dict({"videoID": "x"}) as Cinema).default_modifications,
		"by default the world clears what shows through the screen")


func _check_bad_values() -> void:
	var c := Cinema.from_dict({"videoID": "x", "videoFile": "../../secret.mp4", "offset": "100",
		"playbackSpeed": 0, "screenHeight": -3, "screenCurvature": -10, "screenSubsurfaces": 9000,
		"screenPosition": {"x": "a", "y": 5}, "colorCorrection": "bright"}) as Cinema
	if c == null:
		_expect(false, "a config with bad values still reads")
		return
	_expect_eq("a video file outside the folder is dropped", c.video_file, "")
	_expect_eq("an offset written as text is 0", c.offset, 0.0)
	_expect_eq("a speed of 0 is 1", c.speed, 1.0)
	_expect_eq("a negative height is the default", c.height, Cinema.DEFAULT_HEIGHT)
	_expect_eq("a negative curvature is flat", c.curvature, Cinema.MIN_CURVATURE)
	_expect_eq("strips capped", c.subsurfaces, Cinema.MAX_SUBSURFACES)
	_expect_eq("a position's bad axis keeps the default", c.position, Vector3(0.0, 5.0, -67.8))
	_expect_eq("hidden file names are dropped",
		(Cinema.from_dict({"videoID": "x", "videoFile": ".hidden.mp4"}) as Cinema).video_file, "")


## The library's maps with a video read, and Cinema no longer counts as unsupported.
func _check_library() -> void:
	var probe := Difficulty.new()
	probe.requirements = PackedStringArray(["Cinema"])
	_expect(probe.unsupported_requirements().is_empty(), "Cinema is supported")
	var songs_dir := OS.get_environment("SONGS_DIR")
	if songs_dir.is_empty():
		songs_dir = OS.get_environment("HOME").path_join("projs/bs-levels")
	if not DirAccess.dir_exists_absolute(songs_dir):
		print("cinema_test: no songs folder at %s; library checks skipped" % songs_dir)
		return
	var with_file := 0
	var with_video := 0
	for song in Library.scan(songs_dir):
		var has_file := false
		for file: String in DirAccess.get_files_at(song.folder):
			has_file = has_file or file.to_lower() == Cinema.FILE_NAME
		if not has_file:
			_expect(song.cinema == null, "%s has no video config yet reads one" % song.id())
			continue
		with_file += 1
		if song.cinema == null:
			_expect(false, "%s: its %s did not read" % [song.id(), Cinema.FILE_NAME])
			continue
		with_video += 1
		var c := song.cinema
		_expect(not c.video_id.is_empty() and c.offset < 0.0 and c.offset > -5.0,
			"%s: id %s, offset %.3f" % [song.id(), c.video_id, c.offset])
		if song.key == "31b6c":
			_expect_eq("Mephisto's screen", c.position, Vector3(0.0, 12.4, -82.0))
		if song.key == "4b2fe":
			_expect(c.transparency and c.warnings.size() == 1, "PPPP: transparency on, 8 environment changes reported")
	_expect(with_file == with_video, "every video config in the library reads (%d of %d)" % [with_video, with_file])
	print("cinema_test: %d maps in the library carry a video" % with_video)


func _check_sync() -> void:
	var c := Cinema.from_dict({"videoID": "x", "offset": -2000}) as Cinema
	_expect_eq("video time with a negative offset", c.video_time(10.0), 8.0)
	_expect_eq("nothing before the song", c.frame_time(-0.5, 100.0), -1.0)
	_expect_eq("nothing before the video's own start", c.frame_time(1.5, 100.0), -1.0)
	_expect_eq("frame at the video's start", c.frame_time(2.0, 100.0), 0.0)
	_expect_eq("frame mid-way", c.frame_time(50.25, 100.0), 48.25)
	_expect_eq("nothing after the video", c.frame_time(102.0, 100.0), -1.0)
	_expect_eq("no length plays on", c.frame_time(500.0, 0.0), 498.0)
	_expect_eq("dark before the start", c.level(1.0, 100.0), 0.0)
	_expect_near("fading in", c.level(2.2, 100.0), 0.5)
	_expect_eq("full in the middle", c.level(50.0, 100.0), 1.0)
	_expect_near("fading out over the last second", c.level(101.5, 100.0), 0.5)
	var ahead := Cinema.from_dict({"videoID": "x", "offset": 3000}) as Cinema
	_expect_eq("a positive offset starts the video part-way", ahead.frame_time(0.0, 100.0), 3.0)
	_expect_near("and fades it in from the song's start", ahead.level(0.1, 100.0), 0.25)
	var fast := Cinema.from_dict({"videoID": "x", "offset": -1000, "playbackSpeed": 2.0}) as Cinema
	_expect_eq("speed scales song time, then the offset applies", fast.video_time(10.0), 19.0)
	_expect_eq("a fast video starts where its time crosses 0", fast.frame_time(0.4, 100.0), -1.0)
	_expect_near("its fade starts there too", fast.level(0.7, 100.0), 0.5)
	var looped := Cinema.from_dict({"videoID": "x", "loop": true}) as Cinema
	_expect_near("a loop wraps", looped.frame_time(25.0, 10.0), 5.0)
	_expect_eq("a loop never fades out", looped.level(9.9, 10.0), 1.0)
	var cut := Cinema.from_dict({"videoID": "x", "endVideoAt": 60.0}) as Cinema
	_expect_eq("before endVideoAt", cut.frame_time(59.0, 100.0), 59.0)
	_expect_eq("after endVideoAt", cut.frame_time(60.0, 100.0), -1.0)
	_expect_near("fading to endVideoAt", cut.level(59.25, 100.0), 0.75)
	_expect_eq("width from the video's shape", c.width(2.0), 50.0)
	_expect_near("automatic curve: an arc about the player", c.arc_degrees(10.0), rad_to_deg(10.0 / c.position.length()))
	var fixed := Cinema.from_dict({"videoID": "x", "screenCurvature": 30}) as Cinema
	_expect_eq("fixed curve", fixed.arc_degrees(10.0), 30.0)


func _check_curve() -> void:
	var c := Cinema.from_dict({"videoID": "x", "screenCurvature": 60}) as Cinema
	var mesh := CinemaScreen.curved_mesh(20.0, 10.0, c, 4)
	var arrays := mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	_expect_eq("two points per strip edge", points.size(), 10)
	if points.size() != 10:
		return
	var radius := 20.0 / deg_to_rad(60.0)
	_expect(points[4].is_equal_approx(Vector3(0.0, 5.0, 0.0)), "the middle stays at the origin: %s" % points[4])
	_expect(points[0].z > 0.1 and is_equal_approx(points[0].z, points[8].z),
		"both edges come towards the viewer alike: %s %s" % [points[0], points[8]])
	_expect_near("the edge's reach", points[8].x, radius * sin(deg_to_rad(30.0)))
	_expect(uvs[0] == Vector2(0.0, 0.0) and uvs[9] == Vector2(1.0, 1.0), "UVs from top left to bottom right")
	_expect(points[0].x < 0.0 and points[0].y > 0.0, "UV (0, 0) is the top left as the viewer sees it")
	var flat := Cinema.from_dict({"videoID": "x", "screenCurvature": 0}) as Cinema
	var flat_points: PackedVector3Array = CinemaScreen.curved_mesh(20.0, 10.0, flat, 2).surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	_expect(absf(flat_points[0].z) < 1e-3 and is_equal_approx(flat_points[4].x, 10.0),
		"curvature 0 is flat and full width: %s" % flat_points)


## A screen standing hides the moon and its halo, which shine through it, and shows them again when
## it goes; a config that disables the default modifications keeps them.
func _check_clearing() -> void:
	var world := World.new()
	root.add_child(world)
	var moon := world.part(&"Moon") as Node3D
	for keep: bool in [false, true]:
		var screen := CinemaScreen.new()
		screen.cinema = Cinema.from_dict({"videoID": "x", "disableDefaultModifications": keep}) as Cinema
		world._screen = screen
		world._apply_platform_hides()
		_expect(moon.visible == keep, "a screen with disableDefaultModifications %s: moon shown %s" % [keep, moon.visible])
		world._end_screen()
		_expect(moon.visible, "the moon is back once the screen goes")
	world.free()


func _check_paths() -> void:
	var folder := ProjectSettings.globalize_path(SCRATCH.path_join("song"))
	DirAccess.make_dir_recursive_absolute(folder)
	var c := Cinema.from_dict({"videoID": "vid00000001", "videoFile": "Clip.MP4"}) as Cinema
	_expect_eq("no video yet", c.video_path(folder), "")
	_touch(ProjectSettings.globalize_path(Cinema.cache_dir).path_join("vid00000001.mp4.part"))
	_expect_eq("a partial download is no video", c.video_path(folder), "")
	_touch(ProjectSettings.globalize_path(Cinema.cache_dir).path_join("vid00000001.webm"))
	_expect(c.video_path(folder).ends_with("cache/vid00000001.webm"), "the cache's video: %s" % c.video_path(folder))
	_touch(folder.path_join("clip.mp4"))
	_expect_eq("the mod's download beside the map comes first, any case", c.video_path(folder),
		folder.path_join("clip.mp4"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Cinema.cache_dir).path_join("vid00000001.webm"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Cinema.cache_dir).path_join("vid00000001.mp4.part"))


func _check_settings() -> void:
	var settings := Settings.new()
	_expect(settings.map_videos, "map videos are on by default")


func _check_fetch() -> void:
	var fetch := VideoFetch.new()
	root.add_child(fetch)
	var bin := ProjectSettings.globalize_path(SCRATCH.path_join("bin"))
	DirAccess.make_dir_recursive_absolute(bin)
	var out_arg := 'out=""; while [ $# -gt 0 ]; do [ "$1" = "-o" ] && out="$2"; shift; done; base="${out%%.%%(ext)s}"\n'
	VideoFetch.program_override = _script(bin.path_join("ok"), out_arg
		+ 'echo "KENBU 100 1000"; sleep 0.3; echo "KENBU 500 1000"; sleep 0.3\n'
		+ 'printf video > "$base.mp4"; echo "KENBU 1000 1000"; echo "KENBUFILE $base.mp4"\n')
	var c := Cinema.from_dict({"videoID": "fetch000001"}) as Cinema
	var seen := PackedFloat64Array()
	fetch.changed.connect(func(_key: String) -> void: seen.append(float(fetch.status(c)["progress"])))
	_expect(fetch.fetch(c), "a download starts")
	_expect(fetch.is_fetching(c), "and is under way at once")
	await _until(func() -> bool: return not fetch.is_fetching(c))
	_expect(not c.cached_path().is_empty(), "the downloaded video is in the cache")
	_expect(seen.has(0.5), "progress was reported on the way: %s" % seen)
	_expect_eq("a finished download leaves nothing to say", int(fetch.status(c)["state"]), VideoFetch.State.IDLE)
	fetch.remove(c)
	_expect(c.cached_path().is_empty(), "remove takes it out of the cache")

	VideoFetch.program_override = _script(bin.path_join("fail"),
		'echo "WARNING: something" >&2; echo "ERROR: [youtube] fetch000002: Video unavailable. This video is private" >&2; exit 1\n')
	var gone := Cinema.from_dict({"videoID": "fetch000002"}) as Cinema
	fetch.fetch(gone)
	await _until(func() -> bool: return not fetch.is_fetching(gone))
	var failed := fetch.status(gone)
	_expect_eq("an unavailable video fails", int(failed["state"]), VideoFetch.State.FAILED)
	_expect_eq("with yt-dlp's reason", String(failed["message"]), "Video unavailable. This video is private")

	VideoFetch.program_override = _script(bin.path_join("slow"), out_arg
		+ 'printf part > "$base.mp4.part"; echo "KENBU 10 1000"; sleep 30\n')
	var slow := Cinema.from_dict({"videoID": "fetch000003"}) as Cinema
	fetch.fetch(slow)
	await _until(func() -> bool: return int(fetch.status(slow)["received"]) > 0)
	var started := Time.get_ticks_msec()
	fetch.cancel(slow)
	await _until(func() -> bool: return not fetch.is_fetching(slow))
	_expect(Time.get_ticks_msec() - started < 2000, "cancel stops the download at once")
	_expect_eq("a cancelled download says nothing", int(fetch.status(slow)["state"]), VideoFetch.State.IDLE)
	var left := DirAccess.get_files_at(ProjectSettings.globalize_path(Cinema.cache_dir))
	_expect(not ",".join(left).contains("fetch000003"), "a cancelled download leaves no file: %s" % [left])

	VideoFetch.program_override = bin.path_join("missing")
	var unstarted := Cinema.from_dict({"videoID": "fetch000004"}) as Cinema
	fetch.fetch(unstarted)
	await _until(func() -> bool: return not fetch.is_fetching(unstarted))
	_expect_eq("a program that cannot start fails", int(fetch.status(unstarted)["state"]),
		VideoFetch.State.FAILED)
	VideoFetch.program_override = ""
	var none := Cinema.from_dict({"videoID": "fetch000005"}) as Cinema
	var real := VideoFetch.find_program("yt-dlp")
	if real.is_empty():
		_expect(not fetch.fetch(none) and String(fetch.status(none)["message"]) == "yt-dlp is not installed",
			"without yt-dlp a download says so")
	_expect(VideoFetch.find_program("kenbu-no-such-program").is_empty(), "a missing program is not found")
	_expect(not VideoFetch.find_program("sh").is_empty(), "sh is found")
	fetch.queue_free()
	await process_frame


func _check_decoder() -> void:
	var ffmpeg := VideoFetch.find_program("ffmpeg")
	if ffmpeg.is_empty():
		print("cinema_test: no ffmpeg; decoder checks skipped")
		return
	var path := ProjectSettings.globalize_path(SCRATCH.path_join("count.mkv"))
	var made := OS.execute(ffmpeg, ["-v", "error", "-y", "-f", "lavfi", "-i",
		"nullsrc=s=64x36:r=%d:d=%d,format=yuv420p,geq=lum='16+4*N':cb=128:cr=128" % [TEST_FPS, TEST_SECONDS],
		"-c:v", "ffv1", path])
	_expect(made == 0, "the counting video was made")
	if made != 0:
		return
	var info := Decoder.probe(ffmpeg.get_base_dir().path_join("ffprobe"), path)
	_expect(int(info.get("width", 0)) == 64 and is_equal_approx(float(info.get("fps", 0.0)), TEST_FPS)
		and absf(float(info.get("duration", 0.0)) - TEST_SECONDS) < 0.1, "probe: %s" % info)
	_expect_eq("a tall video decodes at 1080 lines", Decoder.decoded_size(3840, 2160), Vector2i(1920, 1080))
	_expect_eq("odd sizes decode even", Decoder.decoded_size(853, 479), Vector2i(854, 480))
	var far := Cinema.from_dict({"videoID": "x"}) as Cinema
	var lines := CinemaScreen.lines_for(far)
	_expect(lines >= 480 and lines <= 520, "the default screen, 21 degrees tall, decodes about 500 lines: %d" % lines)
	_expect_eq("a 1080p video for it", Decoder.decoded_size(1920, 1080, lines).y, lines)
	var near := Cinema.from_dict({"videoID": "x", "screenPosition": {"x": 0, "y": 2, "z": 5}}) as Cinema
	_expect_eq("a screen filling the view decodes the most lines", CinemaScreen.lines_for(near), Decoder.MAX_LINES)
	var tiny := Cinema.from_dict({"videoID": "x", "screenHeight": 1}) as Cinema
	_expect_eq("a tiny screen decodes the fewest", CinemaScreen.lines_for(tiny), CinemaScreen.MIN_LINES)
	var copies := Cinema.from_dict({"videoID": "x", "additionalScreens": [
		{"position": {"x": 0, "y": 2, "z": 5}}]}) as Cinema
	_expect_eq("the nearest copy decides", CinemaScreen.lines_for(copies), Decoder.MAX_LINES)
	var decoder := Decoder.new()
	decoder.open(ffmpeg, path, info, 1.0)
	await _expect_frame(decoder, 1.0, "the first frame is the one at the start time")
	_expect(decoder.plane_y.has_mipmaps() and decoder.plane_u.has_mipmaps(),
		"frames come mipmapped, as the screen shrinks them")
	await _expect_frame(decoder, 1.21, "moving on, half a frame early at most")
	await _expect_frame(decoder, 1.21, "held while paused")
	await _expect_frame(decoder, 0.2, "a seek back restarts there")
	await _expect_frame(decoder, 1.8, "a seek forward restarts there")
	await _expect_frame(decoder, 1.96, "the last frame")
	var deadline := Time.get_ticks_msec() + DECODE_TIMEOUT_MS
	while not decoder.ended_before(2.5) and Time.get_ticks_msec() < deadline:
		decoder.take(2.5)
		await process_frame
	_expect(decoder.ended_before(2.5), "past the end the video has ended")
	decoder.close()
	await _check_slow_start(ffmpeg, path, info)


## An ffmpeg that takes longer than JUMP_AHEAD to give its first frame, while the song runs on, is
## waited for rather than restarted over and over.
func _check_slow_start(ffmpeg: String, path: String, info: Dictionary) -> void:
	var slow := _script(ProjectSettings.globalize_path(SCRATCH.path_join("slow-ffmpeg")),
		"sleep %.1f\nexec '%s' \"$@\"\n" % [Decoder.JUMP_AHEAD + 1.0, ffmpeg])
	var decoder := Decoder.new()
	decoder.open(slow, path, info, 0.0)
	var started := Time.get_ticks_msec()
	var deadline := started + DECODE_TIMEOUT_MS
	while decoder.shown_time < 0.0 and Time.get_ticks_msec() < deadline:
		decoder.take(minf((Time.get_ticks_msec() - started) / 1000.0, TEST_SECONDS - 0.1))
		await process_frame
	_expect(decoder.shown_time >= 0.0, "a slow start still shows a frame")
	_expect_eq("a slow start is not restarted", decoder._generation, 1)
	decoder.close()


## Asks `decoder` for video time `t` until a frame comes (or the time is up) and checks it is the
## frame due then.
func _expect_frame(decoder: Decoder, t: float, what: String) -> void:
	var want := floori(t * TEST_FPS + 0.5)
	var deadline := Time.get_ticks_msec() + DECODE_TIMEOUT_MS
	var got := -1
	while Time.get_ticks_msec() < deadline:
		decoder.take(t)
		got = _frame_number(decoder)
		if decoder.shown_time >= 0.0 and absf(decoder.shown_time - t) <= 0.5 / TEST_FPS + 1e-4:
			break
		await process_frame
	_expect(got == want, "%s: at %.2f s frame %d, want %d (shown %.3f)" % [what, t, got, want, decoder.shown_time])


func _frame_number(decoder: Decoder) -> int:
	var luma := decoder.plane_y.get_pixel(32, 18).r * 255.0
	return roundi((luma - 16.0) / 4.0)


func _until(done: Callable) -> void:
	var deadline := Time.get_ticks_msec() + FETCH_TIMEOUT_MS
	while not bool(done.call()) and Time.get_ticks_msec() < deadline:
		await process_frame


func _script(path: String, body: String) -> String:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("#!/bin/sh\n" + body)
	file.close()
	OS.execute("chmod", ["+x", path])
	return path


func _touch(path: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("x")
	file.close()


func _wipe(dir: String) -> void:
	var absolute := ProjectSettings.globalize_path(dir)
	if DirAccess.dir_exists_absolute(absolute):
		OS.execute("/bin/rm", ["-rf", absolute])


func _expect(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(what)


func _expect_eq(what: String, got: Variant, want: Variant) -> void:
	var same: bool = got == want
	if not same and (got is float or got is int) and (want is float or want is int):
		same = is_equal_approx(float(got), float(want))
	elif not same and got is Vector3 and want is Vector3:
		same = (got as Vector3).is_equal_approx(want)
	_expect(same, "%s: got %s, want %s" % [what, got, want])


func _expect_near(what: String, got: float, want: float) -> void:
	_expect(absf(got - want) < 1e-4, "%s: got %f, want %f" % [what, got, want])
