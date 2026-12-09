## A map's video on a screen in Kenbu's world, where its config puts it (maps/cinema.gd): curved
## around the player as the Cinema mod bends it, with the config's copies, colour correction,
## vignette and bloom, a black body behind it when the map turns transparency off, and fading in and
## out with the video. game/world.gd builds it for a song and hands it the song time each frame;
## game/cinema/decoder.gd decodes the frames. docs/ARCHITECTURE.md, "Map videos".
extends Node3D

const Cinema = preload("res://maps/cinema.gd")
const Decoder = preload("res://game/cinema/decoder.gd")
const SCREEN_SHADER: Shader = preload("res://game/cinema/screen.gdshader")

## The body stands this share of the screen's distance behind it, at least BODY_GAP metres, so it
## never fights the screen for depth however far away the screen is (ScreenController.cs).
const BODY_SHARE: float = 1.0 / 250.0
const BODY_GAP: float = 0.05
## Where the eyes are, about, when the screen is placed: over the stand's top, the world's origin.
const EYE := Vector3(0.0, 1.7, 0.0)
## Video lines decoded per degree of view the screen spans: a little over the ~20 pixels per degree
## a Quest 3 eye shows, so the frame is never shrunk much. More lines would be shrunk away, cost
## upload time every frame and, shrunk without care, shimmer.
const LINES_PER_DEGREE: float = 24.0
const MIN_LINES: int = 360

var cinema: Cinema = null
var decoder: Decoder = null
## The screen's brightness last frame, 0..1.
var level: float = 0.0

var _material: ShaderMaterial = null
var _body: StandardMaterial3D = null
var _tex_y: ImageTexture = null
var _tex_u: ImageTexture = null
var _tex_v: ImageTexture = null


## Builds the screens for `cinema`'s video at `path` (described by `info`, Decoder.probe) and starts
## decoding it with `ffmpeg` from the video time of song time `song_time`.
func setup(config: Cinema, path: String, info: Dictionary, ffmpeg: String, song_time: float) -> void:
	name = "CinemaScreen"
	cinema = config
	decoder = Decoder.new()
	decoder.open(ffmpeg, path, info, maxf(config.video_time(maxf(song_time, 0.0)), 0.0),
		lines_for(config))
	_material = ShaderMaterial.new()
	_material.shader = SCREEN_SHADER
	_material.render_priority = 1
	for item: Array in [["blend", 1.0 if config.color_blending else 0.0], ["bloom", config.bloom],
			["brightness", config.brightness], ["contrast", config.contrast],
			["saturation", config.saturation], ["hue", config.hue], ["exposure", config.exposure],
			["gamma", config.gamma], ["vignette_elliptical", config.vignette_elliptical],
			["vignette_radius", config.vignette_radius],
			["vignette_softness", config.vignette_softness]]:
		_material.set_shader_parameter(item[0], item[1])
	if not config.transparency:
		_body = StandardMaterial3D.new()
		_body.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_body.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_body.albedo_color = Color(0, 0, 0, 0)
		_body.disable_fog = true
		_body.cull_mode = BaseMaterial3D.CULL_DISABLED
	var aspect := float(decoder.width) / float(decoder.height)
	var mesh := curved_mesh(config.width(aspect), config.height, config, config.subsurfaces)
	_add_screen(mesh, Transform3D(Basis(config.rotation), config.position))
	for extra: Dictionary in config.extra_screens:
		_add_screen(mesh, Transform3D(Basis(extra["rotation"] as Quaternion).scaled_local(extra["scale"]),
			extra["position"]))


## Shows the frame of song time `t`; call once per frame.
func advance(t: float) -> void:
	var length := decoder.length
	var at := cinema.frame_time(t, length)
	level = cinema.level(t, length)
	# Before the video starts the decoder waits on its first frame, so it shows the moment it is due.
	var wanted := at if at >= 0.0 else maxf(cinema.video_time(maxf(t, 0.0)), 0.0)
	var changed := decoder.take(wanted)
	if not _make_textures():
		_material.set_shader_parameter(&"level", 0.0)
		if _body != null:
			_body.albedo_color.a = 0.0
		return
	if changed:
		_tex_y.update(decoder.plane_y)
		_tex_u.update(decoder.plane_u)
		_tex_v.update(decoder.plane_v)
	if decoder.shown_time < 0.0 or (at >= 0.0 and decoder.ended_before(at)):
		level = 0.0
	_material.set_shader_parameter(&"level", level)
	if _body != null:
		_body.albedo_color.a = level


## The lines to decode for `config`'s screens as seen from EYE: the screen that looks tallest wants
## the most. The default screen (25 m tall, 68 m away) spans 21 degrees: 500 lines.
static func lines_for(config: Cinema) -> int:
	var degrees := _degrees_tall(config.height, config.position)
	for extra: Dictionary in config.extra_screens:
		degrees = maxf(degrees, _degrees_tall(config.height * absf((extra["scale"] as Vector3).y),
			extra["position"]))
	return clampi(ceili(degrees * LINES_PER_DEGREE), MIN_LINES, Decoder.MAX_LINES)


static func _degrees_tall(tall: float, at: Vector3) -> float:
	var distance := maxf(at.distance_to(EYE), 0.01)
	return rad_to_deg(2.0 * atan(tall / 2.0 / distance))


## Makes the planes' textures one a frame, as advance first runs: uploading a 1080-line plane takes
## near 20 ms, which on the frame the play is built would freeze the headset (docs/ARCHITECTURE.md,
## "Scene flow"). True once all three are made; the screen stays dark until then.
func _make_textures() -> bool:
	if _tex_y == null:
		_tex_y = ImageTexture.create_from_image(decoder.plane_y)
		_material.set_shader_parameter(&"plane_y", _tex_y)
		return false
	if _tex_u == null:
		_tex_u = ImageTexture.create_from_image(decoder.plane_u)
		_material.set_shader_parameter(&"plane_u", _tex_u)
		return false
	if _tex_v == null:
		_tex_v = ImageTexture.create_from_image(decoder.plane_v)
		_material.set_shader_parameter(&"plane_v", _tex_v)
		return false
	return true


## Stops decoding. The node frees itself.
func finish() -> void:
	if decoder != null:
		decoder.close()
	queue_free()


func _exit_tree() -> void:
	if decoder != null:
		decoder.close()


func _add_screen(mesh: ArrayMesh, place: Transform3D) -> void:
	var screen := MeshInstance3D.new()
	screen.mesh = mesh
	screen.material_override = _material
	screen.transform = place
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(screen)
	if _body != null:
		var body := MeshInstance3D.new()
		body.name = "Body"
		body.mesh = mesh
		body.material_override = _body
		body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		body.position.z = -maxf(BODY_GAP, place.origin.length() * BODY_SHARE)
		screen.add_child(body)


## A screen `w` by `h` metres facing +z, bent through `config`'s arc into `strips` strips about an
## axis on its +z side: the middle stays at the origin and the edges come towards the viewer
## (CurvedSurface.cs, in Godot's frame). UV (0, 0) is the video's top left.
static func curved_mesh(w: float, h: float, config: Cinema, strips: int) -> ArrayMesh:
	var along := h if config.curve_y else w
	var arc := deg_to_rad(maxf(config.arc_degrees(along), Cinema.MIN_CURVATURE))
	var radius := along / arc
	var points := PackedVector3Array()
	var uvs := PackedVector2Array()
	var indices := PackedInt32Array()
	for i in strips + 1:
		var s := float(i) / float(strips)
		var theta := (s - 0.5) * arc
		var across := sin(theta) * radius
		var depth := radius - cos(theta) * radius
		if config.curve_y:
			points.append(Vector3(-w / 2.0, -across, depth))
			points.append(Vector3(w / 2.0, -across, depth))
			uvs.append(Vector2(0.0, s))
			uvs.append(Vector2(1.0, s))
		else:
			points.append(Vector3(across, h / 2.0, depth))
			points.append(Vector3(across, -h / 2.0, depth))
			uvs.append(Vector2(s, 0.0))
			uvs.append(Vector2(s, 1.0))
		if i < strips:
			var a := i * 2
			indices.append_array([a, a + 1, a + 2, a + 2, a + 1, a + 3])
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uvs
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
