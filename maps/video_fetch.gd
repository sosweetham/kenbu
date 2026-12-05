## Downloads map videos (maps/cinema.gd) with yt-dlp, as the Cinema mod does, into
## `Cinema.cache_dir`, one background process per video with its progress, and cancels them. Nothing
## here waits on the process on the main thread: a thread per download polls it and reports back
## deferred. docs/ARCHITECTURE.md, "Map videos".
extends Node

const Cinema = preload("res://maps/cinema.gd")

## A download's progress or outcome changed: read it with `status(key)`.
signal changed(key: String)

enum State { IDLE, FETCHING, FAILED }

## Where a program may be when Kenbu was started from the Finder, whose PATH is only the system's.
const PROGRAM_DIRS: PackedStringArray = ["/opt/homebrew/bin", "/usr/local/bin", "~/.local/bin",
	"/usr/bin", "/bin", "/snap/bin"]
## The best H.264 up to 1080 lines, video only: the song's own audio plays, H.264 decodes in
## hardware on every Mac and in software anywhere, and a video only stream needs no merging (so no
## ffmpeg for yt-dlp). Without H.264, the best video up to 1080 lines, then anything.
const FORMAT: String = "bv*[height<=1080][vcodec^=avc1]/bv*[height<=1080]/b[height<=1080]/bv*/b"
const POLL_MS: int = 100
const PROGRESS_MARK: String = "KENBU "
const FILE_MARK: String = "KENBUFILE "

## A program to run in place of yt-dlp (tests); "" looks it up.
static var program_override: String = ""

## key -> {"state": State, "progress": 0..1 or -1 unknown, "received": bytes, "total": bytes,
## "message": String}. Shared with the download threads under _lock.
var _status: Dictionary = {}
## key -> Thread.
var _threads: Dictionary = {}
var _cancelled: Dictionary = {}
var _lock: Mutex = Mutex.new()


## yt-dlp's path, or "" when it is not installed.
static func program() -> String:
	if not program_override.is_empty():
		return program_override
	return find_program("yt-dlp")


## An executable named `name` on PATH or in PROGRAM_DIRS, or "".
static func find_program(name: String) -> String:
	var dirs := OS.get_environment("PATH").split(":", false)
	dirs.append_array(PROGRAM_DIRS)
	for dir in dirs:
		var path := dir.replace("~", OS.get_environment("HOME")).path_join(name)
		if FileAccess.file_exists(path):
			return path
	return ""


## The download of `cinema`'s video: a copy of the status entry (`_status`), IDLE when none runs.
func status(cinema: Cinema) -> Dictionary:
	_lock.lock()
	var out: Dictionary = _status.get(cinema.key(), {}).duplicate()
	_lock.unlock()
	if out.is_empty():
		out = {"state": State.IDLE, "progress": 0.0, "received": 0, "total": 0, "message": ""}
	return out


func is_fetching(cinema: Cinema) -> bool:
	return int(status(cinema)["state"]) == State.FETCHING


## Starts downloading `cinema`'s video unless it is downloading already; false when yt-dlp is missing.
func fetch(cinema: Cinema) -> bool:
	var key := cinema.key()
	if _threads.has(key):
		return true
	var tool := program()
	if tool.is_empty():
		_put(key, {"state": State.FAILED, "progress": 0.0, "received": 0, "total": 0,
			"message": "yt-dlp is not installed"})
		return false
	var dir := ProjectSettings.globalize_path(Cinema.cache_dir)
	DirAccess.make_dir_recursive_absolute(dir)
	_lock.lock()
	_cancelled.erase(key)
	_lock.unlock()
	_put(key, {"state": State.FETCHING, "progress": -1.0, "received": 0, "total": 0, "message": ""})
	var thread := Thread.new()
	_threads[key] = thread
	thread.start(_download.bind(key, cinema.source(), dir, tool))
	return true


## Stops `cinema`'s download and removes what it had written.
func cancel(cinema: Cinema) -> void:
	_lock.lock()
	_cancelled[cinema.key()] = true
	_lock.unlock()


## Removes Kenbu's own download of `cinema`'s video (never a file in a songs folder).
func remove(cinema: Cinema) -> void:
	var path := cinema.cached_path()
	if not path.is_empty():
		DirAccess.remove_absolute(path)
	_lock.lock()
	_status.erase(cinema.key())
	_lock.unlock()
	changed.emit(cinema.key())


func _exit_tree() -> void:
	_lock.lock()
	for key: String in _threads:
		_cancelled[key] = true
	_lock.unlock()
	for key: String in _threads:
		(_threads[key] as Thread).wait_to_finish()
	_threads.clear()


func _put(key: String, entry: Dictionary) -> void:
	_lock.lock()
	_status[key] = entry
	_lock.unlock()
	changed.emit(key)


func _finished(key: String) -> void:
	var thread: Thread = _threads.get(key)
	_threads.erase(key)
	if thread != null:
		thread.wait_to_finish()
	changed.emit(key)


## On the download's thread: runs yt-dlp, reading its progress lines as they come.
func _download(key: String, url: String, dir: String, tool: String) -> void:
	var args := PackedStringArray([url, "--ignore-config", "--no-playlist", "--no-mtime",
		"--newline", "--quiet", "--progress", "--no-warnings", "--socket-timeout", "10",
		"-f", FORMAT, "-o", dir.path_join(key + ".%(ext)s"),
		"--progress-template", "download:" + PROGRESS_MARK
			+ "%(progress.downloaded_bytes)s %(progress.total_bytes,progress.total_bytes_estimate)s",
		"--print", "after_move:" + FILE_MARK + "%(filepath)s", "--no-simulate"])
	var started := OS.execute_with_pipe(tool, args, false)
	if started.is_empty():
		_end(key, dir, false, "yt-dlp could not be started")
		return
	var pid := int(started["pid"])
	var stdio: FileAccess = started["stdio"]
	var stderr: FileAccess = started["stderr"]
	var out := ""
	var err := ""
	var file := ""
	var stopped := false
	while true:
		var running := OS.is_process_running(pid)
		out += _drain(stdio)
		err += _drain(stderr)
		var cut := out.rfind("\n")
		if cut >= 0:
			for line in out.left(cut).split("\n", false):
				if line.begins_with(FILE_MARK):
					file = line.substr(FILE_MARK.length()).strip_edges()
				elif line.begins_with(PROGRESS_MARK):
					_progress(key, line.substr(PROGRESS_MARK.length()))
			out = out.substr(cut + 1)
		if not running:
			break
		_lock.lock()
		stopped = _cancelled.has(key)
		_lock.unlock()
		if stopped:
			# OS.kill also reaps the process.
			OS.kill(pid)
			break
		OS.delay_msec(POLL_MS)
	if stopped:
		_end(key, dir, false, "")
		return
	var ok := OS.get_process_exit_code(pid) == 0 and not file.is_empty() and FileAccess.file_exists(file)
	_end(key, dir, ok, "" if ok else _failure(err))


func _progress(key: String, text: String) -> void:
	var parts := text.split(" ", false)
	if parts.size() < 2:
		return
	var received := int(parts[0]) if parts[0].is_valid_int() else 0
	var total := int(float(parts[1])) if parts[1].is_valid_float() else 0
	_lock.lock()
	var entry: Dictionary = _status.get(key, {})
	entry["received"] = received
	entry["total"] = total
	entry["progress"] = clampf(float(received) / float(total), 0.0, 1.0) if total > 0 else -1.0
	_lock.unlock()
	changed.emit.call_deferred(key)


func _end(key: String, dir: String, ok: bool, message: String) -> void:
	if not ok:
		_remove_partial(key, dir)
	_lock.lock()
	if ok or message.is_empty():
		_status.erase(key)
	else:
		_status[key] = {"state": State.FAILED, "progress": 0.0, "received": 0, "total": 0,
			"message": message}
	_cancelled.erase(key)
	_lock.unlock()
	_finished.call_deferred(key)


## What yt-dlp said went wrong, without its prefixes: "ERROR: [youtube] id: Video unavailable".
static func _failure(err: String) -> String:
	var line := ""
	for each in err.split("\n", false):
		if each.begins_with("ERROR:"):
			line = each
	if line.is_empty():
		return "the download failed"
	line = line.trim_prefix("ERROR:").strip_edges()
	if line.begins_with("["):
		line = line.substr(line.find("]") + 1).strip_edges()
		var colon := line.find(": ")
		if colon >= 0 and colon < 24:
			line = line.substr(colon + 2)
	return line


## What a download left behind when it did not finish: yt-dlp's partial files, and a video it had
## not finished moving into place.
static func _remove_partial(key: String, dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for file: String in DirAccess.get_files_at(dir):
		if not file.begins_with(key + "."):
			continue
		var partial := false
		for suffix in Cinema.PARTIAL_SUFFIXES:
			partial = partial or file.ends_with(suffix) or file.contains(suffix + ".")
		if partial:
			DirAccess.remove_absolute(dir.path_join(file))


## What a pipe opened without blocking holds right now, as text.
static func _drain(pipe: FileAccess) -> String:
	var out := PackedByteArray()
	var chunk := pipe.get_buffer(4096)
	while not chunk.is_empty():
		out.append_array(chunk)
		chunk = pipe.get_buffer(4096)
	return out.get_string_from_utf8()
