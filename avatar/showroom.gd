## An avatar on show beside the menu panel in the headset (main.gd places it and says which): the
## one picked on the models page's Avatars tab, or the one chosen in settings. The player never
## sees their own body (game/layers.gd HEADSET_MASK), so this is where they see an avatar before
## and after they wear it. Two ways to show it (ui/settings.gd AVATAR_PREVIEWS):
## - standing: it stands on its spot facing the player, hands at rest, turning slowly;
## - mirror: it is the player's reflection in a mirror halfway between them and the spot: their
##   head and grips reflected, their left hand its right, as a mirror shows a person.
## It is an avatar/avatar.gd of its own on Layers.PREVIEW, sized as the player wears it (their eye
## height times the avatar's own height setting, ui/settings.gd `avatar_height`, which main.gd
## passes on as it changes), so the solver that moves the player's body moves it too and the player
## sees the setting take hold; a disc on the floor marks its spot.
extends Node3D

const Avatar = preload("res://avatar/avatar.gd")
const Avatars = preload("res://content/avatars/avatars.gd")
const Layers = preload("res://game/layers.gd")
const Style = preload("res://ui/style.gd")

## No avatar asked for; "" is Kenbu's own.
const NONE: String = "-"
## One turn of a standing avatar takes this long.
const TURN_SECONDS: float = 24.0
## A standing avatar's hands rest here from its eyes, in the frame of its heading, holding their
## grips tilted up by REST_TILT (main.gd's resting hand).
const REST_HAND := Vector3(0.22, -0.52, -0.28)
const REST_TILT: float = deg_to_rad(15.0)
## It stands this far past the right edge of the menu panel, metres.
const GAP: float = 0.55
const DISC_RADIUS: float = 0.45
const DISC_HEIGHT: float = 0.01

## Shows the player's reflection instead of a standing avatar.
var mirror: bool = false
## The avatar on show; null until one is first asked for.
var avatar: Node3D = null

var _asked: String = NONE
var _worn: bool = false
## The spot's floor point, its -Z towards the viewer, and the viewer's floor point.
var _spot: Transform3D = Transform3D.IDENTITY
var _viewer: Vector3 = Vector3.ZERO
## The mirror's plane: a point on it and its normal, from the viewer towards the spot.
var _plane_point: Vector3 = Vector3.ZERO
var _plane_normal: Vector3 = Vector3.FORWARD
var _turn: float = 0.0
var _eyes: float = 0.0
var _span: float = 0.0
var _disc: MeshInstance3D = null


func _init() -> void:
	name = "Showroom"
	visible = false


func _ready() -> void:
	_disc = MeshInstance3D.new()
	_disc.name = "Disc"
	var mesh := CylinderMesh.new()
	mesh.top_radius = DISC_RADIUS
	mesh.bottom_radius = DISC_RADIUS
	mesh.height = DISC_HEIGHT
	mesh.radial_segments = 48
	var look := StandardMaterial3D.new()
	look.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	look.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	look.albedo_color = Color(Style.TIDE, 0.22)
	mesh.material = look
	_disc.mesh = mesh
	_disc.layers = Layers.PREVIEW
	_disc.position.y = DISC_HEIGHT * 0.5
	add_child(_disc)


## Shows the installed avatar `md5`, "" for Kenbu's own (also for one that is no longer installed).
## It appears once it is worn; one already worn shows at once.
func show_avatar(md5: String) -> void:
	if not md5.is_empty() and not Avatars.is_installed(md5):
		md5 = ""
	visible = true
	if avatar == null:
		avatar = Avatar.new()
		avatar.name = "ShowroomAvatar"
		avatar.connect(&"worn", _on_worn)
		# Asked for before it enters the tree, an imported avatar is the only one read: entering it
		# with nothing asked, the avatar would read Kenbu's own body first.
		if not md5.is_empty():
			_asked = md5
			avatar.visible = false
			avatar.call(&"wear_imported", Avatars.dir_of(md5))
		add_child(avatar)
		if not md5.is_empty():
			return
	avatar.process_mode = Node.PROCESS_MODE_INHERIT
	if md5 == _asked:
		if _worn:
			avatar.call(&"reset")
		return
	_asked = md5
	_worn = false
	avatar.visible = false
	if not md5.is_empty():
		avatar.call(&"wear_imported", Avatars.dir_of(md5))
	elif avatar.get(&"model") != null and avatar.get(&"imported") == null:
		# Kenbu's own body is already on: wear_default has nothing to load and says nothing.
		_on_worn(true, "")
	else:
		avatar.call(&"wear_default")


## Hides the avatar and stops moving it; the model stays loaded to show again at once.
func hide_avatar() -> void:
	visible = false
	if avatar != null and _worn:
		avatar.process_mode = Node.PROCESS_MODE_DISABLED
		avatar.visible = false


## The installed avatar asked for ("" for Kenbu's own), or NONE.
func asked() -> String:
	return _asked


## Whether the avatar asked for is on and showing.
func is_showing() -> bool:
	return visible and _worn


## Stands the avatar on the floor to the right of a panel `width` metres wide at `panel`, turned
## to `viewer`, the floor point the player looks from.
func place_beside(panel: Transform3D, width: float, viewer: Vector3) -> void:
	var spot := panel.origin + panel.basis.x.normalized() * (width * 0.5 + GAP)
	spot.y = viewer.y
	var towards := viewer - spot
	towards.y = 0.0
	var facing := Basis.looking_at(towards) if towards.length_squared() > 0.0001 else panel.basis.orthonormalized()
	place(Transform3D(facing, spot), viewer)


## Stands the avatar on `spot` (a floor point whose -Z faces the viewer), seen from `viewer`, the
## viewer's floor point; the mirror lies halfway between the two.
func place(spot: Transform3D, viewer: Vector3) -> void:
	_spot = spot
	_viewer = viewer
	global_transform = spot
	var across := spot.origin - viewer
	across.y = 0.0
	_plane_normal = across.normalized() if across.length_squared() > 0.0001 else -spot.basis.z
	_plane_point = (spot.origin + viewer) * 0.5


## Sizes the avatar to stand with its eyes `eyes` metres high, arms spanning `span` (0 unknown).
func size_for(eyes: float, span: float) -> void:
	if is_equal_approx(eyes, _eyes) and is_equal_approx(span, _span):
		return
	_eyes = eyes
	_span = span
	if _worn:
		avatar.call(&"calibrate", _eyes, _span)


## Poses the avatar for this frame from the player's head and grips (global poses). The avatar is
## drawn from its first pose on: shown or put on after a frame's drive, it would be drawn in its
## rest pose or the one it had when last hidden.
func drive(head: Transform3D, left_grip: Transform3D, right_grip: Transform3D, delta: float) -> void:
	if not visible or not _worn:
		return
	if mirror:
		avatar.call(&"drive", reflect(head), reflect(right_grip), reflect(left_grip), delta)
	else:
		_turn = fmod(_turn + delta * TAU / TURN_SECONDS, TAU)
		var facing := _spot.basis * Basis(Vector3.UP, _turn)
		var eyes := Transform3D(facing, _spot.origin + Vector3.UP * _eyes)
		avatar.call(&"drive", eyes, _resting(eyes, -1.0), _resting(eyes, 1.0), delta)
	avatar.visible = true


## `pose` seen in the mirror: its place reflected in the mirror's plane and its axes with it,
## left and right swapped so it stays a right-handed frame (a left hand's frame becomes a right
## hand's).
func reflect(pose: Transform3D) -> Transform3D:
	return reflect_in(pose, _plane_point, _plane_normal)


static func reflect_in(pose: Transform3D, point: Vector3, normal: Vector3) -> Transform3D:
	var flip := Basis(
		Vector3.RIGHT - 2.0 * normal.x * normal,
		Vector3.UP - 2.0 * normal.y * normal,
		Vector3.BACK - 2.0 * normal.z * normal)
	var origin := pose.origin - 2.0 * (pose.origin - point).dot(normal) * normal
	return Transform3D(flip * pose.basis * Basis.from_scale(Vector3(-1.0, 1.0, 1.0)), origin)


func _resting(eyes: Transform3D, side: float) -> Transform3D:
	return Transform3D(eyes.basis * Basis(Vector3.RIGHT, REST_TILT),
		eyes.origin + eyes.basis * Vector3(REST_HAND.x * side, REST_HAND.y, REST_HAND.z))


## Every part of the model on show to every camera, but what Unity kept for the wearer's own eyes
## (a first-person-only part such as a floating pair of hands).
func _on_worn(ok: bool, _message: String) -> void:
	# A model that cannot be worn falls back to Kenbu's own: it says so once it has loaded, or not at
	# all when it was on already.
	if not ok and avatar.get(&"imported") != null:
		return
	var model := avatar.get(&"model") as Node3D
	if model == null:
		return
	_show_layers(model)
	_worn = true
	if _eyes > 0.0:
		avatar.call(&"calibrate", _eyes, _span)
	if not visible:
		avatar.process_mode = Node.PROCESS_MODE_DISABLED


static func _show_layers(node: Node) -> void:
	var visual := node as VisualInstance3D
	if visual != null:
		visual.layers = 0 if visual.layers & Layers.FIRST_PERSON_ONLY != 0 else Layers.PREVIEW
	for child in node.get_children():
		_show_layers(child)
