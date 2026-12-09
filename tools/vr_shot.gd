## Plays a song on the desktop while a second viewport renders the world the way the headset does:
## multiview, through tools/stereo_xr.gd (a stand-in headset: no headset or OpenXR runtime is
## touched), at the MSAA asked for. Saves both eyes at the moments given and plays to the end, to
## catch renderer faults only seen in VR. Godot compiles multiview shaders only with XR shaders on,
## and `--xr-mode off` turns them off, so OpenXR is turned off in override.cfg instead
## ("[xr] openxr/enabled=false, shaders/enabled=true"). Metal's validation makes faults fatal:
##   MTL_DEBUG_LAYER=1 SONGS_DIR=~/projs/bs-levels godot --resolution 1280x720 --path . \
##     --script res://tools/vr_shot.gd -- <out dir> [song folder substring] [seconds,seconds,...] \
##     [msaa: 0 1 2 3] [views: 1 2]
## Views 1 renders one view (a plain camera), for comparison. VR_SHOT_UNGUARDED=1 leaves
## xr/depth_msaa_guard.gd off the viewport; VR_SHOT_HIDE=<node name> hides those nodes at each shot.
## SHOT_ENVIRONMENT names the environment preset to play in (game/env/presets/catalog.gd ids).
extends SceneTree

const Main = preload("res://main.gd")
const DepthMsaaGuard = preload("res://xr/depth_msaa_guard.gd")
const StereoXR = preload("res://tools/stereo_xr.gd")

const SCAN_TIMEOUT_MS: int = 60000
const SETTINGS: String = "user://vr_shot_settings.cfg"
const EYE_SIZE: Vector2i = Vector2i(960, 1000)
const EYE_HEIGHT: float = StereoXR.EYE_HEIGHT

var _out: String = ""
var _query: String = "Lifelike"
var _moments: PackedFloat64Array = PackedFloat64Array([5.0, 30.0, 60.0, 80.0])
var _msaa: int = Viewport.MSAA_4X
var _views: int = 2
var _main: Main = null
var _viewport: SubViewport = null
var _origin: XROrigin3D = null
var _camera: Camera3D = null
var _xr: XRInterfaceExtension = null


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -- <out dir> [song] [seconds,...] [msaa] [views]")
		quit(2)
		return
	_out = args[0]
	if args.size() > 1:
		_query = args[1]
	if args.size() > 2:
		_moments = PackedFloat64Array()
		for part in args[2].split(","):
			_moments.append(part.to_float())
	if args.size() > 3:
		_msaa = args[3].to_int()
	if args.size() > 4:
		_views = args[4].to_int()
	DirAccess.make_dir_recursive_absolute(_out)
	_main = (load("res://main.tscn") as PackedScene).instantiate() as Main
	_main.settings_path = SETTINGS
	var environment := OS.get_environment("SHOT_ENVIRONMENT")
	if not environment.is_empty():
		var chosen := ConfigFile.new()
		chosen.load(SETTINGS)
		chosen.set_value("world", "environment", environment)
		chosen.save(SETTINGS)
	root.add_child(_main)
	_run.call_deferred()


func _make_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.name = "VrShot"
	_viewport.size = EYE_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.msaa_3d = _msaa as Viewport.MSAA
	_viewport.world_3d = root.world_3d
	_viewport.audio_listener_enable_3d = false
	if _views == 2:
		var xr := StereoXR.new()
		_xr = xr
		xr.size = EYE_SIZE
		XRServer.add_interface(xr)
		if not xr.initialize():
			push_error("the stand-in headset does not start")
			quit(1)
			return
		XRServer.primary_interface = xr
		_viewport.use_xr = true
		# As xr/rig.gd does for the headset's viewport; VR_SHOT_UNGUARDED=1 leaves it out.
		if OS.get_environment("VR_SHOT_UNGUARDED") != "1":
			DepthMsaaGuard.watch(_viewport)
		_origin = XROrigin3D.new()
		_viewport.add_child(_origin)
		_origin.current = true
		var xr_camera := XRCamera3D.new()
		_origin.add_child(xr_camera)
		_camera = xr_camera
	else:
		_camera = Camera3D.new()
		_camera.fov = 90.0
		_viewport.add_child(_camera)
	_camera.near = 0.05
	_camera.far = 5000.0
	_camera.current = true
	root.add_child(_viewport)
	print("vr_shot: msaa ", _msaa, " views ", _views, " driver ", RenderingServer.get_current_rendering_driver_name())


func _follow_head() -> void:
	var head := _main.rig.head()
	if head == null:
		return
	var pose := head.global_transform
	if _origin != null:
		_origin.global_transform = Transform3D(pose.basis, pose.origin - pose.basis * Vector3(0.0, EYE_HEIGHT, 0.0))
	else:
		_camera.global_transform = pose


func _run() -> void:
	var start := Time.get_ticks_msec()
	while _main.is_scanning() or _main.songs.is_empty():
		if Time.get_ticks_msec() - start > SCAN_TIMEOUT_MS:
			push_error("library scan timed out")
			quit(1)
			return
		await process_frame
	var song: Variant = null
	for s: Variant in _main.songs:
		if String(s.folder).findn(_query) >= 0:
			song = s
			break
	if song == null:
		push_error("no song matches " + _query)
		quit(1)
		return
	_make_viewport()
	_main.play(song, song.difficulties[song.difficulties.size() - 1])
	start = Time.get_ticks_msec()
	while _main.state != Main.State.PLAYING:
		_follow_head()
		if Time.get_ticks_msec() - start > SCAN_TIMEOUT_MS:
			push_error("the song never started")
			quit(1)
			return
		await process_frame
	print("vr_shot: playing ", song.folder)
	var began := Time.get_ticks_msec()
	var next := 0
	var frames := 0
	while _main.state == Main.State.PLAYING or _main.state == Main.State.PAUSED:
		_follow_head()
		if next < _moments.size() and Time.get_ticks_msec() >= began + int(_moments[next] * 1000.0):
			await _capture("vr_%02d_%ss" % [next, str(_moments[next])])
			next += 1
		frames += 1
		await process_frame
	print("vr_shot: msaa at the end ", _viewport.msaa_3d, ", depth texture read ", DepthMsaaGuard.is_depth_read())
	print("vr_shot: song over after %d frames, %.1f s" % [frames, (Time.get_ticks_msec() - began) / 1000.0])
	_release()
	await process_frame
	await process_frame
	quit(0)


## Godot crashes on quitting while a script's XR interface is still registered.
func _release() -> void:
	if _xr == null:
		return
	_viewport.use_xr = false
	XRServer.primary_interface = null
	_xr.uninitialize()
	XRServer.remove_interface(_xr)
	_xr = null


## Saves each view of the viewport's picture.
func _capture(name: String) -> void:
	var hide := OS.get_environment("VR_SHOT_HIDE")
	if not hide.is_empty():
		for n in root.find_children(hide, "Node3D", true, false):
			print("hiding ", n.get_path())
			(n as Node3D).visible = false
		await process_frame
		await process_frame
	await RenderingServer.frame_post_draw
	var rd := RenderingServer.get_rendering_device()
	var texture := RenderingServer.texture_get_rd_texture(_viewport.get_texture().get_rid())
	if not texture.is_valid():
		push_error("no picture")
		return
	var format := rd.texture_get_format(texture)
	for view in _views:
		var data := rd.texture_get_data(texture, view)
		var image_format := Image.FORMAT_RGBA8
		if format.format == RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT:
			image_format = Image.FORMAT_RGBAH
		var image := Image.create_from_data(format.width, format.height, false, image_format, data)
		if image_format != Image.FORMAT_RGBA8:
			image.convert(Image.FORMAT_RGBA8)
		var path := _out.path_join("%s_eye%d.png" % [name, view])
		if image.save_png(path) != OK:
			push_error("could not save " + path)
		else:
			print("saved ", path, " (", format.width, "x", format.height, " format ", format.format, ")")


func _finalize() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS))

