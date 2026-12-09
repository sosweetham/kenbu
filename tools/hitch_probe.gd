## Frame times across Kenbu's screen changes: the longest frame and the count of long ones while it
## starts, opens each menu page and loads songs, since in the headset any long frame freezes the
## picture. It renders (a shader compiled on first use shows only then), so it is a tool, not a test:
##   godot --xr-mode off --resolution 1280x720 --path . --script res://tools/hitch_probe.gd -- \
##     [settings file to copy] [song,song,...] [difficulty]
## The settings file given (the player's own, say, to wear their models) is copied, never changed.
## KENBU_SHOWROOM=1 is set so the avatar beside the menu loads as in the headset.
extends SceneTree

const Main = preload("res://main.gd")
const Song = preload("res://maps/song.gd")
const Difficulty = preload("res://maps/difficulty.gd")

const SETTINGS: String = "user://hitch_probe_settings.cfg"
const SCAN_TIMEOUT_MS: int = 60000
const LOAD_TIMEOUT_MS: int = 60000
## A frame this long or longer is a hitch.
const HITCH_MS: float = 33.0

var _main: Main = null
var _queries: PackedStringArray = ["Kaikai Kitan"]
var _difficulty: String = "Expert"
var _phase: String = "boot"
var _last_us: int = 0
var _pre_draw_us: int = 0
var _post_draw_us: int = 0
var _frames: Dictionary = {}
var _order: PackedStringArray = []


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	if args.size() > 0 and not args[0].is_empty():
		DirAccess.copy_absolute(args[0], ProjectSettings.globalize_path(SETTINGS))
	if args.size() > 1:
		_queries = args[1].split(",")
	if args.size() > 2:
		_difficulty = args[2]
	OS.set_environment("KENBU_SHOWROOM", "1")
	_begin("boot")
	process_frame.connect(_on_frame)
	RenderingServer.frame_pre_draw.connect(func() -> void: _pre_draw_us = Time.get_ticks_usec())
	RenderingServer.frame_post_draw.connect(func() -> void: _post_draw_us = Time.get_ticks_usec())
	_main = (load("res://main.tscn") as PackedScene).instantiate() as Main
	_main.settings_path = SETTINGS
	root.add_child(_main)
	_run.call_deferred()


func _on_frame() -> void:
	var now := Time.get_ticks_usec()
	if _last_us > 0:
		var times: PackedFloat32Array = _frames[_phase]
		times.append((now - _last_us) / 1000.0)
		if OS.get_environment("HITCH_TRACE") == "1" and times[times.size() - 1] >= HITCH_MS:
			print("  -- hitch %.0f ms in %s (process %.0f, draw %.0f)" % [times[times.size() - 1], _phase,
				(_pre_draw_us - _last_us) / 1000.0, (_post_draw_us - _pre_draw_us) / 1000.0])
		_frames[_phase] = times
	_last_us = now


func _begin(phase: String) -> void:
	_phase = phase
	if OS.get_environment("HITCH_TRACE") == "1":
		print("== ", phase)
	if not _frames.has(phase):
		_frames[phase] = PackedFloat32Array()
		_order.append(phase)


func _run() -> void:
	var start := Time.get_ticks_msec()
	while _main.is_scanning() or _main.songs.is_empty():
		if Time.get_ticks_msec() - start > SCAN_TIMEOUT_MS:
			push_error("library scan timed out")
			quit(1)
			return
		await process_frame
	await _wait_ms(3000)
	_begin("idle")
	await _wait_ms(2000)
	_begin("select songs")
	for i in mini(6, _main.songs.size()):
		_main.menu.select_song(_main.songs[i * 7 % _main.songs.size()])
		await _wait_ms(700)
	for page: String in ["settings", "songs", "models", "songs", "beatsaver", "songs"]:
		_begin("page " + page)
		_main.menu.show_page(page)
		await _wait_ms(4000)
	for query in _queries:
		for round in 2:
			var song := _find(query)
			var difficulty := _pick(song)
			_begin("load %s #%d" % [query, round + 1])
			_main.menu.select_song(song)
			_main.play(song, difficulty)
			var started := Time.get_ticks_msec()
			while _main.state != Main.State.PLAYING:
				if Time.get_ticks_msec() - started > LOAD_TIMEOUT_MS:
					push_error("load timed out: " + query)
					break
				await process_frame
			print("  %s loaded in %d ms" % [query, Time.get_ticks_msec() - started])
			_begin("play %s #%d" % [query, round + 1])
			await _wait_ms(3000)
			_begin("quit to menu")
			if _main.state == Main.State.PLAYING:
				_main.call(&"_pause_game", true)
				_main.call(&"_on_quit")
			await _wait_ms(2500)
	_report()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))
	_main.music.halt()
	quit(0)


func _report() -> void:
	print("phase                               frames  median_ms  max_ms  hitches(>=%d ms)" % int(HITCH_MS))
	for phase in _order:
		var times: PackedFloat32Array = _frames[phase]
		if times.is_empty():
			continue
		var sorted := times.duplicate()
		sorted.sort()
		var hitches := 0
		var long := PackedStringArray()
		for t in times:
			if t >= HITCH_MS:
				hitches += 1
				long.append("%d" % roundi(t))
		print("%-36s %6d  %9.1f  %6.0f  %d  [%s]" % [phase, times.size(), sorted[sorted.size() / 2],
			sorted[sorted.size() - 1], hitches, ", ".join(long.slice(0, 12))])


func _find(query: String) -> Song:
	for song in _main.songs:
		if song.folder.findn(query) >= 0:
			return song
	return _main.songs[0]


func _pick(song: Song) -> Difficulty:
	for d in song.difficulties:
		if d.name == _difficulty:
			return d
	return song.difficulties[song.difficulties.size() - 1]


func _wait_ms(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		await process_frame
