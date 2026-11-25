## Screenshots of the avatar beside the menu (avatar/showroom.gd) as the headset shows it: the
## settings page on xr/panel.gd's quad, the avatar standing on its spot to the right, seen from the
## player's eyes turned towards it. Three pictures: Kenbu's own standing, an installed avatar
## standing, and the same avatar as a mirror while the player raises their left hand. Needs a
## window; the avatar is one installed in this project's user:// (the game's own):
##   godot --xr-mode off --resolution 1600x900 --path . --script res://tools/showroom_shot.gd -- \
##     <out dir> [avatar MD5]
extends SceneTree

const Settings = preload("res://ui/settings.gd")
const Menu = preload("res://ui/menu.gd")
const World = preload("res://game/world.gd")
const WorldPanel = preload("res://xr/panel.gd")
const StandInRig = preload("res://tools/shot_panel_rig.gd")
const Showroom = preload("res://avatar/showroom.gd")
const Avatars = preload("res://content/avatars/avatars.gd")

const SETTINGS_PATH: String = "user://showroom_shot_settings.cfg"
const DISTANCE: float = 2.1
const EYES: float = 1.65
## The eyes turn this far to the right, towards the avatar.
const TURN: float = deg_to_rad(-24.0)
const SETTLE_MS: int = 2500

var _out: String = ""
var _md5: String = ""
var _showroom: Showroom = null
var _head: Transform3D = Transform3D.IDENTITY
var _left: Transform3D = Transform3D.IDENTITY
var _right: Transform3D = Transform3D.IDENTITY


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: -- <out dir> [avatar MD5]")
		quit(2)
		return
	_out = args[0]
	if args.size() > 1:
		_md5 = args[1]
	else:
		for info: Dictionary in Avatars.installed():
			_md5 = String(info.get("md5", ""))
			break
	DirAccess.make_dir_recursive_absolute(_out)
	_run.call_deferred()


func _process(delta: float) -> bool:
	if _showroom != null:
		_showroom.drive(_head, _left, _right, delta)
	return false


func _run() -> void:
	await process_frame
	root.add_child(World.new())
	var rig := StandInRig.new()
	root.add_child(rig)
	rig.pose_head(Transform3D(Basis.IDENTITY, Vector3(0.0, EYES, 0.0)))
	var eyes := Camera3D.new()
	eyes.fov = 80.0
	eyes.cull_mask = (load("res://game/layers.gd") as Script).get(&"HEADSET_MASK")
	root.add_child(eyes)
	eyes.global_transform = Transform3D(Basis(Vector3.UP, TURN) * Basis(Vector3.RIGHT, deg_to_rad(-8.0)),
		Vector3(0.0, EYES, 0.0))
	eyes.current = true
	var settings := Settings.new(SETTINGS_PATH)
	settings.can_measure = true
	var menu := Menu.new()
	var panel := WorldPanel.new()
	panel.set_rig(rig)
	root.add_child(panel)
	panel.set_control(menu)
	menu.set_xr(true)
	menu.set_settings(settings)
	menu.set_songs([])
	menu.show_page("settings")
	panel.place_in_front(Transform3D(Basis.IDENTITY, Vector3(0.0, EYES, 0.0)), DISTANCE)
	panel.show_panel()
	_showroom = Showroom.new()
	root.add_child(_showroom)
	_showroom.place_beside(panel.global_transform, panel.width, Vector3.ZERO)
	_showroom.size_for(EYES, 0.0)
	_rest_hands(false)

	_showroom.show_avatar("")
	await _shot("showroom_own.png")
	if _md5.is_empty() or not Avatars.is_installed(_md5):
		print("no installed avatar to show; only Kenbu's own")
	else:
		_showroom.show_avatar(_md5)
		await _shot("showroom_standing.png")
		_showroom.mirror = true
		_rest_hands(true)
		await _shot("showroom_mirror.png")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	quit(0)


## The player's head looking ahead and hands at their sides; `wave` raises the left one.
func _rest_hands(wave: bool) -> void:
	_head = Transform3D(Basis.IDENTITY, Vector3(0.0, EYES, 0.0))
	_right = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(15.0)), Vector3(0.22, EYES - 0.52, -0.28))
	_left = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(15.0)), Vector3(-0.22, EYES - 0.52, -0.28))
	if wave:
		_left = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(80.0)), Vector3(-0.35, EYES + 0.35, -0.25))


func _shot(file: String) -> void:
	var until := Time.get_ticks_msec() + SETTLE_MS
	while Time.get_ticks_msec() < until or not _showroom.is_showing():
		await process_frame
		if Time.get_ticks_msec() > until + 30000:
			push_error("the avatar did not come on")
			break
	await RenderingServer.frame_post_draw
	var path := _out.path_join(file)
	if root.get_texture().get_image().save_png(path) == OK:
		print("saved ", path)
