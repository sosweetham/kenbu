## A stand-in headset for tools/vr_shot.gd: an XR interface with two views shaped like a Quest 3's
## (each eye's frustum leans outwards, 64 mm apart), the head EYE_HEIGHT above the XR origin. Godot
## renders a viewport that uses it multiview, as it does for OpenXR, with no runtime involved.
extends XRInterfaceExtension

const EYE_HEIGHT: float = 1.65
const IPD: float = 0.064
## tan of each eye's half-angles, left eye (the right eye mirrors left and right): outer, inner, up, down.
const OUTER: float = 1.19
const INNER: float = 0.84
const UP: float = 0.97
const DOWN: float = 1.19

var size: Vector2i = Vector2i(960, 1000)
var _initialized: bool = false


func _get_name() -> StringName:
	return &"KenbuStereo"


func _get_capabilities() -> int:
	return XRInterface.XR_STEREO


func _is_initialized() -> bool:
	return _initialized


func _initialize() -> bool:
	_initialized = true
	return true


func _uninitialize() -> void:
	_initialized = false


func _get_render_target_size() -> Vector2:
	return Vector2(size)


func _get_view_count() -> int:
	return 2


func _get_camera_transform() -> Transform3D:
	return Transform3D(Basis(), Vector3(0.0, EYE_HEIGHT, 0.0))


func _get_transform_for_view(view: int, cam_transform: Transform3D) -> Transform3D:
	var side := -0.5 if view == 0 else 0.5
	return cam_transform * Transform3D(Basis(), Vector3(side * IPD, EYE_HEIGHT, 0.0))


func _get_projection_for_view(view: int, _aspect: float, z_near: float, z_far: float) -> PackedFloat64Array:
	var left := -OUTER if view == 0 else -INNER
	var right := INNER if view == 0 else OUTER
	var p := Projection.create_frustum(left * z_near, right * z_near, -DOWN * z_near, UP * z_near, z_near, z_far)
	var out := PackedFloat64Array()
	for c in 4:
		for r in 4:
			out.append(p[c][r])
	return out
