## The song page's video card, for a map with a video (maps/cinema.gd): which video, whether it is
## downloaded, and Download, Cancel and Remove, with the download's progress (maps/video_fetch.gd).
## Hidden for a map without one. docs/ARCHITECTURE.md, "Map videos".
extends PanelContainer

const Song = preload("res://maps/song.gd")
const Cinema = preload("res://maps/cinema.gd")
const VideoFetch = preload("res://maps/video_fetch.gd")
const Style = preload("res://ui/style.gd")
const Icons = preload("res://ui/icons.gd")

const BUTTON_SIZE := Vector2(220, 64)

var _fetch: VideoFetch = null
var _song: Song = null
var _videos_on: bool = true
var _title: Label
var _state: Label
var _progress: ProgressBar
var _download: Button
var _cancel: Button
var _remove: Button


func _init() -> void:
	name = "VideoCard"
	visible = false
	add_theme_stylebox_override("panel", Style.box(Style.GLASS, 20, 18.0, 1, Style.GLASS_EDGE))
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	head.add_child(Icons.rect("clapperboard", 28, Style.TIDE))
	_title = Style.line("", &"Strong")
	head.add_child(_title)
	column.add_child(head)
	_state = Style.label("", &"Dim")
	_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_state)
	_progress = ProgressBar.new()
	_progress.min_value = 0.0
	_progress.max_value = 1.0
	_progress.step = 0.0
	_progress.show_percentage = false
	_progress.custom_minimum_size.y = 10
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.add_theme_stylebox_override("background", Style.box(Style.GLASS_HIGH, 5))
	_progress.add_theme_stylebox_override("fill", Style.box(Style.TIDE.darkened(0.15), 5))
	column.add_child(_progress)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	_download = _button(buttons, "download", "Download", &"PrimaryButton", "VideoDownload")
	_download.pressed.connect(download)
	_cancel = _button(buttons, "x", "Cancel", &"GlassButton", "VideoCancel")
	_cancel.pressed.connect(cancel)
	_remove = _button(buttons, "trash", "Remove", &"GlassButton", "VideoRemove")
	_remove.pressed.connect(remove)
	column.add_child(buttons)


## The downloader the card drives and follows.
func set_fetch(fetch: VideoFetch) -> void:
	_fetch = fetch
	_fetch.changed.connect(func(_key: String) -> void: refresh())


## Whether the player has map videos on (ui/settings.gd `map_videos`).
func set_videos_on(on: bool) -> void:
	_videos_on = on
	refresh()


func show_song(song: Song) -> void:
	_song = song
	refresh()


func download() -> void:
	if _cinema() != null and _fetch != null:
		_fetch.fetch(_cinema())
		refresh()


func cancel() -> void:
	if _cinema() != null and _fetch != null:
		_fetch.cancel(_cinema())


func remove() -> void:
	if _cinema() != null and _fetch != null:
		_fetch.remove(_cinema())


## What the card says now, for tests and the accessibility text.
func state_text() -> String:
	return _state.text


func refresh() -> void:
	var cinema := _cinema()
	visible = cinema != null
	if cinema == null or _fetch == null:
		return
	var by := (" · " + cinema.author) if not cinema.author.is_empty() else ""
	_title.text = (cinema.title if not cinema.title.is_empty() else "Music video") + by
	var status := _fetch.status(cinema)
	var state := int(status["state"])
	var own := cinema.cached_path()
	var path := cinema.video_path(_song.folder)
	_progress.visible = state == VideoFetch.State.FETCHING
	_download.visible = state != VideoFetch.State.FETCHING and path.is_empty()
	_cancel.visible = state == VideoFetch.State.FETCHING
	_remove.visible = state != VideoFetch.State.FETCHING and not own.is_empty()
	_state.remove_theme_color_override("font_color")
	if state == VideoFetch.State.FETCHING:
		var progress := float(status["progress"])
		_progress.value = maxf(progress, 0.0)
		_state.text = "Downloading… %s" % _amount(int(status["received"]), int(status["total"]), progress)
	elif state == VideoFetch.State.FAILED:
		_state.text = _failure(String(status["message"]))
		_state.add_theme_color_override("font_color", Style.CORE)
	elif not path.is_empty() and VideoFetch.find_program("ffmpeg").is_empty():
		_state.text = "Downloaded, but playing it needs ffmpeg, which is not installed (on a Mac: " \
			+ "brew install ffmpeg)."
	elif not path.is_empty():
		_state.text = ("Downloaded. It plays on a screen in the world, in time with the song."
			if _videos_on else "Downloaded. Map videos are off in Settings.")
	else:
		_state.text = "This map comes with a music video%s. Download it to watch it as you play." \
			% ((" (%s)" % Style.clock(cinema.duration)) if cinema.duration > 0.0 else "")
	_download.disabled = VideoFetch.program().is_empty()
	if _download.disabled and path.is_empty() and state == VideoFetch.State.IDLE:
		_state.text = "Downloading a map's video needs yt-dlp, which is not installed. Install it " \
			+ "(on a Mac: brew install yt-dlp), then come back here."


func _cinema() -> Cinema:
	return _song.cinema if _song != null else null


static func _amount(received: int, total: int, progress: float) -> String:
	var mb := float(received) / 1048576.0
	if progress < 0.0 or total <= 0:
		return "%.1f MB" % mb if received > 0 else ""
	return "%d%% · %.1f of %.1f MB" % [roundi(progress * 100.0), mb, float(total) / 1048576.0]


static func _failure(message: String) -> String:
	if message == "yt-dlp is not installed":
		return "Downloading a map's video needs yt-dlp, which is not installed. Install it " \
			+ "(on a Mac: brew install yt-dlp), then try again."
	return "The video could not be downloaded: %s." % message.trim_suffix(".")


func _button(parent: Container, icon: String, text: String, variation: StringName,
		node_name: String) -> Button:
	var button := Style.action_button(icon, text, variation, 24, 10)
	button.name = node_name
	button.custom_minimum_size = BUTTON_SIZE
	parent.add_child(button)
	return button
