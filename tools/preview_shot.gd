## The avatar beside the menu (avatar/showroom.gd, on Layers.PREVIEW, standing) seen from the
## player's eyes at given distances and from the front, the side and the back, the way the headset
## draws it: a multiview viewport through tools/stereo_xr.gd at the project's MSAA, as xr/rig.gd
## sets the headset's up (no headset or OpenXR runtime is touched). Godot compiles multiview shaders
## only with XR shaders on, and `--xr-mode off` turns them off, so OpenXR is turned off in
## override.cfg instead ("[xr] openxr/enabled=false, shaders/enabled=true"). Needs a window; the
## avatars are ones installed in this project's user:// (the game's own):
##   godot --resolution 1280x720 --path . --script res://tools/preview_shot.gd -- \
##     <out dir> <metres,metres,...> <avatar MD5>...
## Writes <out dir>/<MD5>_<metres>m_<front|side|back|mirror>.png: the left eye, cropped to the avatar.
extends SceneTree

const World = preload("res://game/world.gd")
const Showroom = preload("res://avatar/showroom.gd")
const Avatars = preload("res://content/avatars/avatars.gd")
const Layers = preload("res://game/layers.gd")
const DepthMsaaGuard = preload("res://xr/depth_msaa_guard.gd")
const StereoXR = preload("res://tools/stereo_xr.gd")

## About a Quest 3's eye buffer at the default render scale.
const EYE_SIZE: Vector2i = Vector2i(1832, 1920)
const EYES: float = 1.65
const SETTLE_MS: int = 1500
## How far the standing avatar is turned from facing the eyes; "mirror" shows it as the player's
## reflection (avatar/showroom.gd `mirror`).
const SIDES: Dictionary = {"front": 0.0, "side": PI * 0.5, "back": PI, "mirror": 0.0}

var _out: String = ""
var _distances: PackedFloat64Array = PackedFloat64Array()
var _viewport: SubViewport = null
var _xr: StereoXR = null
var _showroom: Showroom = null
var _head: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, EYES, 0.0))
var _left: Transform3D = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(15.0)), Vector3(-0.22, EYES - 0.52, -0.28))
var _right: Transform3D = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(15.0)), Vector3(0.22, EYES - 0.52, -0.28))


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() < 3:
		push_error("usage: -- <out dir> <metres,...> <avatar MD5>...")
		quit(2)
		return
	_out = args[0]
	for part in args[1].split(","):
		_distances.append(part.to_float())
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred(args.slice(2))


func _process(delta: float) -> bool:
	if _showroom == null:
		return false
	# Standing, it stays turned as placed; as a mirror, it reflects a player at the origin looking
	# ahead with their hands at their sides.
	_showroom.set(&"_turn", 0.0)
	_showroom.drive(_head, _left, _right, delta)
	return false


func _run(md5s: PackedStringArray) -> void:
	await process_frame
	root.add_child(World.new())
	_make_viewport()
	_showroom = Showroom.new()
	root.add_child(_showroom)
	_showroom.size_for(EYES, 0.0)
	for md5 in md5s:
		if not Avatars.is_installed(md5):
			print("preview_shot: %s is not installed" % md5)
			continue
		_showroom.show_avatar(md5)
		for metres in _distances:
			for side: String in SIDES:
				_showroom.mirror = side == "mirror"
				_showroom.place(Transform3D(Basis(Vector3.UP, PI + float(SIDES[side])), Vector3(0.0, 0.0, -metres)), Vector3.ZERO)
				await _shot("%s_%sm_%s.png" % [md5, str(metres), side], metres)
	_release()
	await process_frame
	await process_frame
	quit(0)


func _make_viewport() -> void:
	_viewport = SubViewport.new()
	_viewport.size = EYE_SIZE
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_viewport.msaa_3d = root.msaa_3d
	_viewport.world_3d = root.world_3d
	_viewport.audio_listener_enable_3d = false
	_xr = StereoXR.new()
	_xr.size = EYE_SIZE
	XRServer.add_interface(_xr)
	_xr.initialize()
	XRServer.primary_interface = _xr
	_viewport.use_xr = true
	DepthMsaaGuard.watch(_viewport)
	var origin := XROrigin3D.new()
	origin.position = Vector3(0.0, EYES - StereoXR.EYE_HEIGHT, 0.0)
	_viewport.add_child(origin)
	origin.current = true
	var camera := XRCamera3D.new()
	camera.cull_mask = Layers.HEADSET_MASK
	camera.near = 0.05
	camera.far = 500.0
	origin.add_child(camera)
	camera.current = true
	root.add_child(_viewport)


## Godot crashes on quitting while a script's XR interface is still registered.
func _release() -> void:
	_viewport.use_xr = false
	XRServer.primary_interface = null
	_xr.uninitialize()
	XRServer.remove_interface(_xr)


## Saves the left eye, cropped around an avatar `metres` away.
func _shot(file: String, metres: float) -> void:
	var until := Time.get_ticks_msec() + SETTLE_MS
	while Time.get_ticks_msec() < until or not _showroom.is_showing():
		await process_frame
		if Time.get_ticks_msec() > until + 60000:
			push_error("the avatar did not come on")
			return
	await RenderingServer.frame_post_draw
	var rd := RenderingServer.get_rendering_device()
	var texture := RenderingServer.texture_get_rd_texture(_viewport.get_texture().get_rid())
	var format := rd.texture_get_format(texture)
	var image_format := Image.FORMAT_RGBAH if format.format == RenderingDevice.DATA_FORMAT_R16G16B16A16_SFLOAT \
		else Image.FORMAT_RGBA8
	var image := Image.create_from_data(format.width, format.height, false, image_format, rd.texture_get_data(texture, 0))
	image.convert(Image.FORMAT_RGBA8)
	# The left eye's centre column sits OUTER / (OUTER + INNER) across; the avatar, 1.9 m tall
	# at most, spans the rows from the floor to above the head.
	var per_metre := float(format.height) / ((StereoXR.UP + StereoXR.DOWN) * metres)
	var cx := int(format.width * StereoXR.OUTER / (StereoXR.OUTER + StereoXR.INNER))
	var cy := int(format.height * StereoXR.UP / (StereoXR.UP + StereoXR.DOWN))
	var half := int(per_metre * 1.0)
	var top := clampi(cy - int(per_metre * (2.0 - EYES)), 0, format.height - 1)
	var bottom := clampi(cy + int(per_metre * EYES), top + 1, format.height)
	var rect := Rect2i(clampi(cx - half, 0, format.width - 1), top, mini(half * 2, format.width), bottom - top)
	rect = rect.intersection(Rect2i(0, 0, format.width, format.height))
	var crop := image.get_region(rect)
	var path := _out.path_join(file)
	if crop.save_png(path) == OK:
		print("saved ", path, " ", rect)
