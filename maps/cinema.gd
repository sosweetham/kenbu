## A map's video: the Cinema mod's `cinema-video.json` beside the info file, read as the mod reads
## it (github.com/Kevga/BeatSaberCinema, VideoConfig.cs, Placement.cs, CurvedSurface.cs and
## PlaybackController.cs; its README lists the keys and their ranges), already in Godot's frame and
## in seconds. Where the video is kept, how its time follows the song's and how bright the screen is
## at a moment live here too, so the menu, the loader and the screen share one answer.
## docs/ARCHITECTURE.md, "Map videos".
extends RefCounted

const Points = preload("res://maps/points.gd")

const FILE_NAME: String = "cinema-video.json"
## Downloaded videos live here, one file per video named by its id (`key()`), so nothing is written
## into a songs folder. A folder the mod downloaded into is read first (`video_path`).
static var cache_dir: String = "user://cinema"
## Endings of a file yt-dlp is still writing.
const PARTIAL_SUFFIXES: PackedStringArray = [".part", ".ytdl", ".temp"]
const VIDEO_EXTENSIONS: PackedStringArray = ["mp4", "webm", "mkv", "mov", "m4v"]

## The screen's place in a solo play when the config gives none (Placement.cs
## SoloGameplayPlacement), converted from Unity: (0, 12.4, 67.8), tilted -7 degrees about x, 25 m
## tall. The README's table says -8; the code it describes uses -7.
const DEFAULT_POSITION := Vector3(0.0, 12.4, -67.8)
const DEFAULT_ROTATION := Vector3(-7.0, 0.0, 0.0)
const DEFAULT_HEIGHT: float = 25.0
## CurvedSurface.cs: 32 strips by default, 1 to 512; a curvature is clamped to 0.0001..360 degrees.
const DEFAULT_SUBSURFACES: int = 32
const MAX_SUBSURFACES: int = 512
const MIN_CURVATURE: float = 0.0001
## The screen fades in over this many seconds once its first frame shows (CustomVideoPlayer.cs
## FadeIn), and out over the last second before the video's end or `endVideoAt`
## (PlaybackController.cs FrameReady).
const FADE_IN: float = 0.4
const FADE_OUT: float = 1.0
## Vignette softness by default (ScreenController.cs SetVignette): just enough to smooth the edges.
const DEFAULT_SOFTNESS: float = 0.005

## YouTube id (`videoID`) or another site's address (`videoUrl`); one of them names the video.
var video_id: String = ""
var video_url: String = ""
var title: String = ""
var author: String = ""
## The file's name in the map's folder, where the mod keeps its download; only a bare name counts.
var video_file: String = ""
## Seconds, as the mapper wrote it (informational, the mod shows it); 0 when unknown.
var duration: float = 0.0
## Seconds added to the song time to get the video time (the config's `offset` is milliseconds).
var offset: float = 0.0
## Video seconds per song second (`playbackSpeed`).
var speed: float = 1.0
var loop: bool = false
## Video time at which the video ends early (`endVideoAt`); negative when it plays to its end.
var end_at: float = -1.0
var position: Vector3 = DEFAULT_POSITION
## Rotation of the screen (Unity Euler degrees, converted).
var rotation: Quaternion = Points.unity_euler(DEFAULT_ROTATION)
var height: float = DEFAULT_HEIGHT
## Degrees of arc the screen bends through; negative is automatic (an arc centred on the player).
var curvature: float = -1.0
## Bends along the height instead of the width (`curveYAxis`).
var curve_y: bool = false
var subsurfaces: int = DEFAULT_SUBSURFACES
## Lights behind the screen shine through its dark parts; false puts a black body behind it. The
## mod's default is the player's setting, which is on.
var transparency: bool = true
## The screen blends over what is behind it (soft additive); false draws it opaque.
var color_blending: bool = true
## How much bright parts of the video glow (`bloom`), 1 by default.
var bloom: float = 1.0
var brightness: float = 1.0
var contrast: float = 1.0
var saturation: float = 1.0
## Degrees.
var hue: float = 0.0
var exposure: float = 1.0
var gamma: float = 1.0
var vignette_elliptical: bool = false
var vignette_radius: float = 1.0
var vignette_softness: float = DEFAULT_SOFTNESS
## Whether the world clears what would show through the screen (game/world.gd SCREEN_HIDES), as the
## mod moves the game's own objects out of its way unless `disableDefaultModifications` says not to.
var default_modifications: bool = true
## Copies of the screen showing the same video: {"position": Vector3, "rotation": Quaternion,
## "scale": Vector3}, from `additionalScreens`.
var extra_screens: Array[Dictionary] = []
## Keys read but not acted on, and why, one line each (the menu shows them).
var warnings: PackedStringArray = PackedStringArray()


## The config in `folder`, or null when it has none or names no video.
static func read(folder: String) -> RefCounted:
	var name := ""
	for file: String in DirAccess.get_files_at(folder):
		if file.to_lower() == FILE_NAME:
			name = file
			break
	if name.is_empty():
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(folder.path_join(name))) != OK or not json.data is Dictionary:
		return null
	return from_dict(json.data)


## Reads a parsed config; null when it names no video.
static func from_dict(data: Dictionary) -> RefCounted:
	var c: RefCounted = new()
	c.call(&"_read", data)
	if c.get(&"video_id") == "" and c.get(&"video_url") == "":
		return null
	return c


func _read(data: Dictionary) -> void:
	video_id = _id(data.get("videoID"))
	video_url = _text(data.get("videoUrl"))
	if not (video_url.begins_with("https://") or video_url.begins_with("http://")):
		video_url = ""
	title = _text(data.get("title"))
	author = _text(data.get("author"))
	var file := _text(data.get("videoFile"))
	video_file = file if file == file.get_file() and not file.begins_with(".") else ""
	duration = maxf(_number(data.get("duration"), 0.0), 0.0)
	offset = _number(data.get("offset"), 0.0) / 1000.0
	speed = _number(data.get("playbackSpeed"), 1.0)
	if speed <= 0.0:
		speed = 1.0
	loop = data.get("loop") == true
	end_at = _number(data.get("endVideoAt"), -1.0)
	position = _unity_position(data.get("screenPosition"), DEFAULT_POSITION)
	rotation = Points.unity_euler(_vector(data.get("screenRotation"), DEFAULT_ROTATION))
	height = _number(data.get("screenHeight"), DEFAULT_HEIGHT)
	if height <= 0.0:
		height = DEFAULT_HEIGHT
	if data.get("screenCurvature") is float or data.get("screenCurvature") is int:
		curvature = clampf(float(data["screenCurvature"]), MIN_CURVATURE, 360.0)
	curve_y = data.get("curveYAxis") == true
	subsurfaces = clampi(int(_number(data.get("screenSubsurfaces"), DEFAULT_SUBSURFACES)), 1, MAX_SUBSURFACES)
	transparency = data.get("transparency") != false
	color_blending = data.get("colorBlending") != false
	bloom = maxf(_number(data.get("bloom"), 1.0), 0.0)
	var cc: Variant = data.get("colorCorrection")
	if cc is Dictionary:
		brightness = clampf(_number(cc.get("brightness"), 1.0), 0.0, 2.0)
		contrast = clampf(_number(cc.get("contrast"), 1.0), 0.0, 5.0)
		saturation = clampf(_number(cc.get("saturation"), 1.0), 0.0, 5.0)
		hue = clampf(_number(cc.get("hue"), 0.0), -360.0, 360.0)
		exposure = clampf(_number(cc.get("exposure"), 1.0), 0.0, 5.0)
		gamma = clampf(_number(cc.get("gamma"), 1.0), 0.0, 5.0)
	var v: Variant = data.get("vignette")
	if v is Dictionary:
		var kind := _text(v.get("type"))
		vignette_elliptical = kind in ["elliptical", "oval", "ellipse"]
		vignette_radius = clampf(_number(v.get("radius"), 1.0), 0.0, 1.0)
		vignette_softness = clampf(_number(v.get("softness"), DEFAULT_SOFTNESS), 0.0, 1.0)
	var extras: Variant = data.get("additionalScreens")
	if extras is Array:
		for entry: Variant in extras:
			if entry is Dictionary:
				extra_screens.append({
					"position": _unity_position(entry.get("position"), position),
					"rotation": Points.unity_euler(_vector(entry.get("rotation"), Vector3.ZERO)),
					"scale": _vector(entry.get("scale"), Vector3.ONE),
				})
	default_modifications = data.get("disableDefaultModifications") != true
	_note_unplayed(data)


## Kenbu's world is its own, so what the config does to the game's environment has nothing to act on.
func _note_unplayed(data: Dictionary) -> void:
	var environment: Variant = data.get("environment")
	if environment is Array and not (environment as Array).is_empty():
		warnings.append("%d changes to the game's environment ignored: Kenbu's world is its own"
			% (environment as Array).size())
	if data.get("environmentName") is String:
		warnings.append("environment \"%s\" ignored: Kenbu has one world" % data["environmentName"])
	for key: String in ["allowCustomPlatform", "mergePropGroups", "forceEnvironmentModifications"]:
		if data.has(key):
			warnings.append("%s ignored: it is about the game's environment" % key)


## The video's name in the cache: the YouTube id, else a hash of its address.
func key() -> String:
	return video_id if not video_id.is_empty() else "url-" + video_url.md5_text().left(16)


## What yt-dlp is given to fetch.
func source() -> String:
	return "https://www.youtube.com/watch?v=" + video_id if not video_id.is_empty() else video_url


## The video file to play for the map in `folder`: the mod's own download beside the map, else
## Kenbu's in the cache; "" when neither is there. An absolute path.
func video_path(folder: String) -> String:
	if not video_file.is_empty():
		var wanted := video_file.to_lower()
		for file: String in DirAccess.get_files_at(folder):
			if file.to_lower() == wanted:
				return folder.path_join(file)
	return cached_path()


## Kenbu's own download of this video, or "".
func cached_path() -> String:
	var dir := ProjectSettings.globalize_path(cache_dir)
	if not DirAccess.dir_exists_absolute(dir):
		return ""
	var stem := key() + "."
	for file: String in DirAccess.get_files_at(dir):
		if file.begins_with(stem) and VIDEO_EXTENSIONS.has(file.get_extension().to_lower()):
			return dir.path_join(file)
	return ""


## Video seconds at `song_time` (PlaybackController.cs GetReferenceTime: song time times the
## playback speed plus the offset), before any loop or end.
func video_time(song_time: float) -> float:
	return song_time * speed + offset


## The video time to show at `song_time` for a video `length` seconds long (0 when unknown), or a
## negative number while the screen shows nothing: before the song starts, before the video's own
## start (a negative offset delays it) and after it has ended, at its end or at `endVideoAt`. A
## looping video wraps at its end and plays on past `endVideoAt`.
func frame_time(song_time: float, length: float) -> float:
	if song_time < 0.0:
		return -1.0
	var v := video_time(song_time)
	if v < 0.0:
		return -1.0
	if end_at > 0.0 and v >= end_at and not loop:
		return -1.0
	if loop and length > 0.0:
		return fposmod(v, length)
	if length > 0.0 and v >= length:
		return -1.0
	return v


## How bright the screen is at `song_time`, 0..1: faded in as the video starts and out over its last
## second (to `endVideoAt` when set), never faded out while it loops.
func level(song_time: float, length: float) -> float:
	if frame_time(song_time, length) < 0.0:
		return 0.0
	var started := maxf(0.0, -offset / speed)
	var shown := clampf((song_time - started) / FADE_IN, 0.0, 1.0)
	var end := end_at if end_at > 0.0 else length
	if not loop and end > 0.0:
		shown = minf(shown, clampf(end - video_time(song_time), 0.0, FADE_OUT) / FADE_OUT)
	return shown


## The screen's width for a video of `aspect` (width over height).
func width(aspect: float) -> float:
	return height * (aspect if aspect > 0.0 else 16.0 / 9.0)


## Degrees of arc for a screen `length` metres along its bend: the config's, or, automatic, the arc of
## a circle through the screen centred on the player (CurvedSurface.cs UpdateRadius).
func arc_degrees(length: float) -> float:
	if curvature >= 0.0:
		return curvature
	var radius := position.length()
	return rad_to_deg(length / radius) if radius > 0.0 else MIN_CURVATURE


static func _id(value: Variant) -> String:
	var text := _text(value)
	for c in text:
		if not (c in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"):
			return ""
	return text


static func _text(value: Variant) -> String:
	return String(value).strip_edges() if value is String else ""


static func _number(value: Variant, fallback: float) -> float:
	if (value is float or value is int) and is_finite(float(value)):
		return float(value)
	return fallback


static func _vector(value: Variant, fallback: Vector3) -> Vector3:
	if not value is Dictionary:
		return fallback
	var d: Dictionary = value
	return Vector3(_number(d.get("x"), fallback.x), _number(d.get("y"), fallback.y),
		_number(d.get("z"), fallback.z))


static func _unity_position(value: Variant, fallback: Vector3) -> Vector3:
	if not value is Dictionary:
		return fallback
	var unity := _vector(value, Vector3(fallback.x, fallback.y, -fallback.z))
	return Vector3(unity.x, unity.y, -unity.z)
