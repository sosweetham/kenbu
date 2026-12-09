## A planar mirror for the game's environment "Mirror" (Beat Saber's MirrorRendererSO): a flat
## surface, black but for the world reflected in it. The world is drawn again from the eye mirrored
## below the surface into a picture REFLECTION_SIZE square, only while the mirror shows. One picture
## from the middle of the head serves both eyes: the reflections that matter lie far away, where the
## eyes' parallax is below a texel.
##
## A reflection camera clips the world at the mirror's plane (an oblique near plane, raised by a clip
## offset). Godot's cameras have none, so the clip is made in two ways: the near plane is put at the
## nearest the surface comes within the view, and world surfaces lying wholly below CLIP_OFFSET above
## the plane move to Layers.ON_MIRROR, which the reflection camera leaves out, while the mirror shows.
## Beat Saber's offset is not public; Lifelike lays its water 0.1 m above its mirror and the water is
## not in the reflection there.
extends MeshInstance3D

const Layers = preload("res://game/layers.gd")
const SHADER: Shader = preload("res://game/env/mirror.gdshader")
const SIZE: float = 2000.0
const REFLECTION_SIZE: int = 1024
## Wide enough to cover both eyes' views from the middle of the head.
const FOV: float = 120.0
const MIN_NEAR: float = 0.05
## Vivify worlds reach this far (game/vivify/post.gd FAR); Kenbu's own fits well inside.
const FAR: float = 5000.0
const CLIP_OFFSET: float = 0.15
## Kenbu's own score plates and panels are no part of the world the mirror shows.
const NOT_REFLECTED: int = Layers.ON_MIRROR | Layers.HUD | Layers.MENUS
## How much of the reflected light each environment's mirror material gives back. The game's mirror
## materials darken their reflection by amounts that are not public; Billie's is measured from 43a25
## Lifelike's footage at 76 s, where its water shows the reflected sunset at about a quarter of the
## sky's display brightness (a tenth in linear light), in the sky's hue.
const REFLECTANCES: Dictionary = {"BillieEnvironment": 0.1}

## The share of the reflected light shown, from REFLECTANCES.
var reflectance: float = 1.0

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _material: ShaderMaterial = null
var _eye_node: Node3D = null
var _eye_sought: bool = false
## The surfaces moved to Layers.ON_MIRROR, and the plane's height they were chosen for.
var _on_mirror: Array[GeometryInstance3D] = []
var _clipped_at: float = NAN


func _init(environment: String = "") -> void:
	name = "Mirror"
	reflectance = REFLECTANCES.get(environment, 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(SIZE, SIZE)
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_viewport = SubViewport.new()
	_viewport.name = "Reflection"
	_viewport.size = Vector2i(REFLECTION_SIZE, REFLECTION_SIZE)
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_camera = Camera3D.new()
	_camera.fov = FOV
	_camera.far = FAR
	_camera.set_meta(&"vivify_secondary", true)
	# A compositor of its own keeps the world's (a Vivify map's blits, game/vivify/post.gd) off the
	# reflection: Unity runs a camera's image effects only on the camera that has them, not on the
	# mirror's.
	_camera.compositor = Compositor.new()
	_viewport.add_child(_camera)
	add_child(_viewport)
	_material = ShaderMaterial.new()
	_material.shader = SHADER
	_material.set_shader_parameter(&"reflection", _viewport.get_texture())
	material_override = _material


func _notification(what: int) -> void:
	if what == NOTIFICATION_EXIT_TREE:
		_unclip()


func _process(_delta: float) -> void:
	var eye := _eye()
	var normal := global_basis.y.normalized()
	var height := normal.dot(eye.global_position - global_position) if eye != null else 0.0
	if eye == null or not is_visible_in_tree() or height <= 0.0:
		_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_material.set_shader_parameter(&"strength", 0.0)
		_unclip()
		return
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_material.set_shader_parameter(&"strength", reflectance)
	if global_position.y != _clipped_at:
		_clip()
	var view := eye.global_transform
	var at := view.origin - 2.0 * height * normal
	var forward := -view.basis.z
	forward -= 2.0 * forward.dot(normal) * normal
	var up := view.basis.y
	up -= 2.0 * up.dot(normal) * normal
	var camera := eye as Camera3D
	_camera.cull_mask = (camera.cull_mask if camera != null else Layers.HEADSET_MASK) & ~NOT_REFLECTED
	_camera.look_at_from_position(at, at + forward, up)
	_camera.near = _near(forward, normal, height)
	var inverse_view := Projection(_camera.global_transform.affine_inverse())
	_material.set_shader_parameter(&"reflect_view_projection", _camera.get_camera_projection() * inverse_view)


## The player's eyes (xr/rig.gd `head`): the headset camera in VR, the desktop's head node.
func _eye() -> Node3D:
	if not _eye_sought and is_inside_tree():
		_eye_sought = true
		for node in get_tree().root.find_children("*", "Node3D", true, false):
			if node.has_method(&"head") and node.has_method(&"pose_head"):
				_eye_node = node.call(&"head")
				break
	return _eye_node if is_instance_valid(_eye_node) else null


## Moves the world's surfaces that lie wholly below the clip plane out of the reflection. Runs when
## the mirror shows or moves, not every frame.
func _clip() -> void:
	_unclip()
	_clipped_at = global_position.y
	var top := global_position.y + CLIP_OFFSET
	var world := get_parent()
	while world != null and not world.has_node(^"Environment") and world.get_parent() != null:
		world = world.get_parent()
	for node in world.find_children("*", "GeometryInstance3D", true, false):
		var shown := node as GeometryInstance3D
		if shown == self or shown.layers & Layers.WORLD == 0:
			continue
		if (shown.global_transform * shown.get_aabb()).end.y <= top:
			shown.layers = (shown.layers & ~Layers.WORLD) | Layers.ON_MIRROR
			_on_mirror.append(shown)


func _unclip() -> void:
	for shown in _on_mirror:
		if is_instance_valid(shown) and shown.layers & Layers.ON_MIRROR != 0:
			shown.layers = (shown.layers & ~Layers.ON_MIRROR) | Layers.WORLD
	_on_mirror.clear()
	_clipped_at = NAN


## The least depth along `forward` at which a ray of the view meets the surface `height` above the
## camera. A ray at angle t off the axis, tilted towards the surface, meets it at depth
## height cos(t) / cos(a - t) (a: the axis's angle to the normal), which falls as t grows: the least
## is at the frustum's half-diagonal.
func _near(forward: Vector3, normal: Vector3, height: float) -> float:
	var diagonal := atan(tan(deg_to_rad(FOV * 0.5)) * sqrt(2.0))
	var axis_angle := acos(clampf(forward.dot(normal), -1.0, 1.0))
	var steepest := axis_angle - diagonal
	if steepest >= PI * 0.5:
		return MIN_NEAR
	return maxf(height * cos(diagonal) / cos(steepest) * 0.98, MIN_NEAR)
