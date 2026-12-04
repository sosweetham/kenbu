## How far behind the player a streaming runtime's poses can be when the picture they react to is
## seen: the swing grace "Auto" gives (game/cutter.gd `grace`). OpenLoop measures it and keeps it in
## its latency file while an app streams (~/projs/openloop/openloop docs/ARCHITECTURE.md, "Time":
## `pose_lag_ms`, the display latency plus how old the newest tracking sample is). A runtime that
## renders on the machine it tracks on has none. See docs/ARCHITECTURE.md, "XR".
extends RefCounted

## OpenLoop's own path (openloop_control::latency_path) and the variable that moves it: under
## HOME on macOS, else in $XDG_STATE_HOME (default ~/.local/state).
const FILE_MACOS: String = "Library/Application Support/OpenLoop/latency.json"
const FILE_XDG: String = "openloop/latency.json"
const PATH_VAR: String = "OPENLOOP_LATENCY"
## The XrInstanceProperties.runtimeName OpenLoop reports.
const OPENLOOP: String = "OpenLoop"
## A file older than this describes another moment: OpenLoop rewrites it every second.
const FRESH_MS: float = 5000.0
## What OpenLoop's lag was measured at on a Quest 3 over USB networking at 90 Hz, for an OpenLoop
## that keeps no file: a 64 ms display latency and samples 7 ms ahead of their arrival.
const OPENLOOP_LAG: float = 0.056
const MAX_LAG: float = 0.15


## The seconds of grace for runtime `runtime` (its XrInstanceProperties.runtimeName) given the text
## of OpenLoop's latency file (empty when there is none) and the time now (Unix seconds).
static func lag(runtime: String, text: String, now_unix: float) -> float:
	if not runtime.begins_with(OPENLOOP):
		return 0.0
	var measured := parse(text, now_unix)
	return measured if measured >= 0.0 else OPENLOOP_LAG


## The file's `pose_lag_ms` in seconds, at most MAX_LAG; -1 when it is missing, malformed or stale.
static func parse(text: String, now_unix: float) -> float:
	if text.is_empty():
		return -1.0
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return -1.0
	var file := json.data as Dictionary
	if file.get("format") != "openloop-latency" or int(file.get("version", 0)) != 1:
		return -1.0
	var updated: Variant = file.get("updated_unix_ms")
	var lag_ms: Variant = file.get("pose_lag_ms")
	if not (updated is float or updated is int) or not (lag_ms is float or lag_ms is int):
		return -1.0
	if absf(now_unix * 1000.0 - float(updated)) > FRESH_MS or not is_finite(float(lag_ms)):
		return -1.0
	return clampf(float(lag_ms) / 1000.0, 0.0, MAX_LAG)


## Where OpenLoop keeps the latency file when PATH_VAR does not say.
static func default_path() -> String:
	var home := OS.get_environment("HOME")
	if OS.get_name() == "macOS":
		return home.path_join(FILE_MACOS)
	var state := OS.get_environment("XDG_STATE_HOME")
	# The XDG Base Directory spec ignores a relative or empty value, and so does OpenLoop.
	if not state.is_absolute_path():
		state = home.path_join(".local/state")
	return state.path_join(FILE_XDG)


## The latency file's text, empty when there is none.
static func read() -> String:
	var path := OS.get_environment(PATH_VAR)
	if path.is_empty():
		path = default_path()
	if not FileAccess.file_exists(path):
		return ""
	return FileAccess.get_file_as_string(path)
