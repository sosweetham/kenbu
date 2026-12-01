## Close-ups of cut notes (game/debris.gd), for visual checks: a note cut off-centre straight across,
## one cut on the diagonal, a diagonal note cut across, and a chain link, each at the cut and as its
## pieces part, then from the side as they fly on past the player. Needs a window (it renders):
##   godot --xr-mode off --audio-driver Dummy --resolution 1400x900 --path . \
##     --script res://tools/cut_shot.gd -- <out dir>
extends SceneTree

const Difficulty = preload("res://maps/difficulty.gd")
const Looks = preload("res://game/looks.gd")
const Debris = preload("res://game/debris.gd")
const Palette = preload("res://game/palette.gd")

const STEP: float = 1.0 / 90.0
const AT: Vector3 = Vector3(0.0, 1.3, -1.2)

var _out: String = "."
var _debris: Debris = null
var _camera: Camera3D = null
var _t: float = 0.0


func _initialize() -> void:
	if not OS.get_cmdline_user_args().is_empty():
		_out = OS.get_cmdline_user_args()[0]
	DirAccess.make_dir_recursive_absolute(_out)
	var world := Node3D.new()
	root.add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Palette.INDIGO
	env.environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment.glow_enabled = true
	env.environment.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.environment.glow_hdr_threshold = 1.0
	env.environment.glow_intensity = 0.8
	env.environment.glow_strength = 1.1
	world.add_child(env)
	var looks := Looks.new(Difficulty.new())
	_debris = Debris.new()
	world.add_child(_debris)
	_debris.setup(looks, 12.0)
	_camera = Camera3D.new()
	_camera.fov = 60.0
	world.add_child(_camera)
	_camera.current = true
	_run.call_deferred()


func _run() -> void:
	var cases: Array[Dictionary] = [
		{"name": "across_high", "direction": Vector2.RIGHT, "offset": 0.1, "roll": 0.0, "link": false},
		{"name": "diagonal", "direction": Vector2(1.0, -1.0).normalized(), "offset": -0.05, "roll": 0.0,
			"link": false},
		{"name": "rolled_note", "direction": Vector2.DOWN, "offset": 0.08, "roll": PI * 0.25, "link": false},
		{"name": "link", "direction": Vector2(0.3, -1.0).normalized(), "offset": 0.0, "roll": 0.0, "link": true},
	]
	for c in cases:
		_camera.look_at_from_position(Vector3(0.0, 1.45, 0.0), AT)
		_debris.clear()
		_debris.split(AT, c.direction, c.offset, c.roll, 1, c.link, _t)
		await _advance(0)
		await _shoot("%s_0_cut" % c.name)
		await _advance(6)
		await _shoot("%s_1_parting" % c.name)
	_camera.look_at_from_position(Vector3(2.6, 1.4, -0.4), Vector3(0.0, 1.2, -0.4))
	_debris.clear()
	_debris.split(AT, Vector2(1.0, -1.0).normalized(), 0.0, 0.0, 0, false, _t)
	for k in 4:
		await _advance(9)
		await _shoot("side_%d" % k)
	quit(0)


func _advance(frames: int) -> void:
	for i in frames:
		_t += STEP
		_debris.update(_t)
		await process_frame
	_debris.update(_t)
	await process_frame


func _shoot(name: String) -> void:
	await RenderingServer.frame_post_draw
	var path := _out.path_join(name + ".png")
	var image := root.get_texture().get_image()
	if image == null or image.save_png(path) != OK:
		push_error("could not save " + path)
		quit(1)
		return
	print("saved ", path)
