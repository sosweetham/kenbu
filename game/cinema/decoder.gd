## Decodes a map's video for its screen (game/cinema/screen.gd): an ffmpeg process started at a video
## time writes raw planar YUV 4:2:0 frames, constant rate, into a pipe; a thread reads them into a few
## frames held ahead, each with the video time it shows. The main thread asks for a video time each
## frame (`take`) and gets the newest frame due by then, so the screen follows the song clock exactly
## (pauses, seeks, any speed); a time the frames held cannot reach restarts ffmpeg there.
##
## Why not Godot's own player: Godot 4.7 plays only Ogg Theora, decodes it on the main thread and
## seeks it slowly; ffmpeg decodes the downloaded H.264 as it is (in hardware on a Mac, through
## VideoToolbox), off the main thread, at its full quality, and seeks to the frame. The main thread
## only uploads the planes of a new frame, at the video's rate. docs/ARCHITECTURE.md, "Map videos".
extends RefCounted

const Cinema = preload("res://maps/cinema.gd")
const VideoFetch = preload("res://maps/video_fetch.gd")

## Frames decoded ahead of the one on show.
const AHEAD: int = 6
## The tallest frame decoded; a taller video is scaled down (a screen tens of metres away never shows
## more, and the screen asks for fewer still: game/cinema/screen.gd `lines_for`), and the fastest
## rate.
const MAX_LINES: int = 1080
const MAX_FPS: float = 60.0
## How far behind the newest frame decoded the asked time may run before ffmpeg is restarted there,
## rather than decoding up to it; and how far before the frames held it may go back.
const JUMP_AHEAD: float = 1.5
const JUMP_BACK: float = 0.25
## The longest start `_start_lag` counts: past it a jump restarts ffmpeg whatever its start cost.
const MAX_START_LAG: float = 5.0

## Frame size and rate as decoded.
var width: int = 0
var height: int = 0
var fps: float = 30.0
## The video's length in seconds, 0 when unknown.
var length: float = 0.0
## The frame last handed out by take(): planes Y (width x height), U and V (half each way), R8.
var plane_y: Image = null
var plane_u: Image = null
var plane_v: Image = null
## The video time of that frame; negative before the first.
var shown_time: float = -1.0

var _ffmpeg: String = ""
var _path: String = ""
var _thread: Thread = null
var _lock: Mutex = Mutex.new()
## Posted once per frame slot freed, and on every restart or stop, to wake the thread.
var _wake: Semaphore = Semaphore.new()
var _quit: bool = false
var _pid: int = -1
## Asked for by the main thread: restart at _restart_at, numbered _generation.
var _generation: int = 0
var _restart_at: float = 0.0
## Frames read and not yet taken: [generation, time, Y, U, V] each.
var _queue: Array[Array] = []
## The newest video time the thread has decoded or is decoding, for the current generation.
var _decoded_to: float = -INF
var _decoding_from: float = 0.0
## The newest video time taken from the current generation, or where it started.
var _taken_to: float = 0.0
var _ended: bool = false
## Until the current generation's first frame is taken, a time running ahead is no jump: ffmpeg may
## take longer than JUMP_AHEAD to start (a cold hardware decoder, a software fallback format, a slow
## disk), and restarting it then would restart it forever, the screen dark.
var _awaiting_first: bool = true
## How far the asked time ran on, in video seconds, before the last generation's first frame came:
## a start that slow leaves its first frames that far behind, and decoding catches them up faster
## than a restart would, so a jump must be that much longer too.
var _start_lag: float = 0.0
var _slots_free: int = AHEAD


## What game/world.gd's `begin_song` takes as its `video` option to show `cinema`'s video for the
## map in `folder`: {} when the video is not downloaded, ffmpeg is missing or the file holds no
## video. Runs ffprobe: call it on a worker.
static func video_option(cinema: Cinema, folder: String) -> Dictionary:
	if cinema == null:
		return {}
	var path := cinema.video_path(folder)
	var ffmpeg := VideoFetch.find_program("ffmpeg")
	if path.is_empty() or ffmpeg.is_empty():
		return {}
	var info := probe(ffmpeg.get_base_dir().path_join("ffprobe"), path)
	if info.is_empty():
		return {}
	return {"cinema": cinema, "path": path, "info": info, "ffmpeg": ffmpeg}


## What ffprobe says of the video at `path`: {"width", "height", "fps", "duration"}, or {} when it
## has no video stream. Blocks while ffprobe runs: call it on a worker.
static func probe(ffprobe: String, path: String) -> Dictionary:
	var output: Array = []
	var args := PackedStringArray(["-v", "error", "-select_streams", "v:0", "-show_entries",
		"stream=width,height,avg_frame_rate,r_frame_rate:format=duration", "-of", "json", path])
	if ffprobe.is_empty() or OS.execute(ffprobe, args, output) != 0 or output.is_empty():
		return {}
	var parsed: Variant = JSON.parse_string(String(output[0]))
	if not parsed is Dictionary:
		return {}
	var streams: Variant = (parsed as Dictionary).get("streams")
	if not streams is Array or (streams as Array).is_empty():
		return {}
	var stream: Dictionary = streams[0]
	var w := int(stream.get("width", 0))
	var h := int(stream.get("height", 0))
	if w <= 0 or h <= 0:
		return {}
	var rate := _rate(String(stream.get("avg_frame_rate", "")))
	if rate <= 0.0:
		rate = _rate(String(stream.get("r_frame_rate", "")))
	var format: Dictionary = (parsed as Dictionary).get("format", {})
	return {"width": w, "height": h, "fps": rate if rate > 0.0 else 30.0,
		"duration": String(format.get("duration", "0")).to_float()}


## The size a `w` x `h` video is decoded at: at most `lines` (and MAX_LINES) tall, both even (4:2:0
## halves them).
static func decoded_size(w: int, h: int, lines: int = MAX_LINES) -> Vector2i:
	var scale := minf(1.0, float(mini(lines, MAX_LINES)) / float(h))
	return Vector2i(maxi(2, roundi(w * scale / 2.0) * 2), maxi(2, roundi(h * scale / 2.0) * 2))


## "24000/1001" -> 23.976.
static func _rate(text: String) -> float:
	var parts := text.split("/")
	if parts.size() == 2 and parts[1].to_float() > 0.0:
		return parts[0].to_float() / parts[1].to_float()
	return text.to_float()


## Starts decoding `path` (described by `info`, from probe()) from video time `at`, at most `lines`
## tall.
func open(ffmpeg: String, path: String, info: Dictionary, at: float = 0.0, lines: int = MAX_LINES) -> void:
	_ffmpeg = ffmpeg
	_path = path
	var size := decoded_size(int(info.get("width", 0)), int(info.get("height", 0)), lines)
	width = size.x
	height = size.y
	fps = minf(float(info.get("fps", 30.0)), MAX_FPS)
	length = float(info.get("duration", 0.0))
	plane_y = Image.create_empty(width, height, true, Image.FORMAT_R8)
	plane_u = Image.create_empty(width / 2, height / 2, true, Image.FORMAT_R8)
	plane_v = Image.create_empty(width / 2, height / 2, true, Image.FORMAT_R8)
	_restart(maxf(at, 0.0))
	_thread = Thread.new()
	_thread.start(_run)


## Stops decoding; the thread and ffmpeg are gone when it returns.
func close() -> void:
	if _thread == null:
		return
	_lock.lock()
	_quit = true
	if _pid > 0:
		OS.kill(_pid)
		_pid = -1
	_lock.unlock()
	_wake.post()
	_thread.wait_to_finish()
	_thread = null


## Brings the planes to the newest frame due at video time `t`; true when they changed.
func take(t: float) -> bool:
	var changed := false
	_lock.lock()
	var generation := _generation
	var restart := false
	if t < _decoding_from - 0.5 / fps or t < _taken_to - JUMP_BACK \
			or (t > _decoded_to + JUMP_AHEAD + _start_lag and not _ended and not _awaiting_first):
		restart = true
	while not _queue.is_empty():
		var frame: Array = _queue[0]
		if int(frame[0]) != generation:
			_queue.pop_front()
			_slots_free += 1
			_wake.post()
			continue
		# A frame is due from half a frame before its time, so rounding never shows one late.
		if float(frame[1]) > t + 0.5 / fps:
			break
		_queue.pop_front()
		_slots_free += 1
		_wake.post()
		plane_y = frame[2]
		plane_u = frame[3]
		plane_v = frame[4]
		shown_time = float(frame[1])
		_taken_to = shown_time
		changed = true
		if _awaiting_first:
			_awaiting_first = false
			_start_lag = clampf(t - _decoding_from, 0.0, MAX_START_LAG)
	_lock.unlock()
	if restart:
		_restart(maxf(t, 0.0))
	return changed


## Whether the frames run out before `t`: the video has ended there.
func ended_before(t: float) -> bool:
	_lock.lock()
	var out := _ended and _queue.is_empty() and t > _decoded_to + 1.0 / fps
	_lock.unlock()
	return out


func _restart(at: float) -> void:
	_lock.lock()
	_generation += 1
	_restart_at = at
	_decoding_from = at
	_taken_to = at
	_decoded_to = at
	_ended = false
	_awaiting_first = true
	_lock.unlock()
	_wake.post()


## The decoding thread: (re)starts ffmpeg when asked, reads frames while there is room for them.
func _run() -> void:
	var generation := -1
	var stdio: FileAccess = null
	var index := 0
	var from := 0.0
	var y_size := width * height
	var c_size := y_size / 4
	var frame_size := y_size + c_size * 2
	while true:
		_lock.lock()
		var quit := _quit
		var wanted := _generation
		var at := _restart_at
		var room := _slots_free > 0
		_lock.unlock()
		if quit:
			break
		if wanted != generation:
			_stop_process()
			generation = wanted
			from = at
			index = 0
			stdio = _start_process(at)
			if stdio == null:
				_lock.lock()
				_ended = true
				_lock.unlock()
		if stdio == null or not room:
			_wake.wait()
			continue
		var bytes := _read(stdio, frame_size)
		if bytes.size() < frame_size:
			_stop_process()
			stdio = null
			_lock.lock()
			if _generation == generation:
				_ended = true
			_lock.unlock()
			continue
		var y := Image.create_from_data(width, height, false, Image.FORMAT_R8, bytes.slice(0, y_size))
		var u := Image.create_from_data(width / 2, height / 2, false, Image.FORMAT_R8,
			bytes.slice(y_size, y_size + c_size))
		var v := Image.create_from_data(width / 2, height / 2, false, Image.FORMAT_R8,
			bytes.slice(y_size + c_size))
		# The screen shrinks the frame in the headset however it is decoded (a far screen, a turned
		# head); without mipmaps that shimmers, and the shimmer is what streams worst.
		for plane: Image in [y, u, v]:
			plane.generate_mipmaps()
		var time := from + float(index) / fps
		index += 1
		_lock.lock()
		if _generation == generation:
			_queue.append([generation, time, y, u, v])
			_slots_free -= 1
			_decoded_to = maxf(_decoded_to, time)
		_lock.unlock()
	_stop_process()


func _start_process(at: float) -> FileAccess:
	var args := PackedStringArray(["-hide_banner", "-nostdin", "-nostats", "-loglevel", "error"])
	if OS.get_name() == "macOS":
		# Falls back to software decoding by itself when VideoToolbox cannot take the stream.
		args.append_array(["-hwaccel", "videotoolbox"])
	# Before -i, -ss seeks the input and decodes up to the exact frame.
	args.append_array(["-ss", "%.3f" % at, "-i", _path, "-an", "-sn", "-dn",
		"-vf", "scale=%d:%d:flags=bicubic:out_range=tv:out_color_matrix=bt709,format=yuv420p"
			% [width, height],
		"-fps_mode", "cfr", "-r", "%.6f" % fps, "-f", "rawvideo", "pipe:1"])
	_lock.lock()
	if _quit:
		_lock.unlock()
		return null
	# Its stderr pipe is dropped unread, which closes it: ffmpeg ignores SIGPIPE, so a log line
	# fails to write rather than blocking (157 KB of decode errors on a damaged file, every frame
	# still delivered).
	var started := OS.execute_with_pipe(_ffmpeg, args, true)
	_pid = int(started.get("pid", -1))
	_lock.unlock()
	return started.get("stdio") as FileAccess


func _stop_process() -> void:
	_lock.lock()
	if _pid > 0:
		OS.kill(_pid)
	_pid = -1
	_lock.unlock()


## Reads `size` bytes from a blocking pipe, which hands them over a buffer's worth at a time; fewer
## at the end of the stream.
static func _read(pipe: FileAccess, size: int) -> PackedByteArray:
	var bytes := pipe.get_buffer(size)
	while bytes.size() < size:
		var more := pipe.get_buffer(size - bytes.size())
		if more.is_empty():
			break
		bytes.append_array(more)
	return bytes
