## What an installed BeatMods avatar adds to the body while it is worn (content/avatars/wear.gd
## makes it, avatar/avatar.gd calls it every frame): its tracked objects, its Dynamic Bones and its
## events.
##
## Tracked objects: CustomAvatars poses the avatar's "Head", "LeftHand" and "RightHand" objects at
## the headset and the controllers every frame (BeatSaberCustomAvatars@2ae7621b
## Avatar/AvatarPrefab.cs finds them by those names under the avatar's root), so whatever an avatar
## hangs under them (a floating head and hands, a held prop, controller models) follows the player.
## Beat Saber's controller pose is the saber's, avatar/bsor.gd's SABER_BELOW_GRIP under Kenbu's
## grip. Objects are posed in the axes the model keeps (Unity's, mirrored in X: a half turn about Y
## from Kenbu's world, content/space.gd) and at the avatar's size.
extends Node

const Model = preload("res://content/model.gd")
const DynamicBones = preload("res://content/avatars/dynamic_bones.gd")
const Events = preload("res://content/avatars/events.gd")

const HEAD: int = 0
const LEFT: int = 1
const RIGHT: int = 2
## Beat Saber's saber in the OpenXR grip's frame (avatar/bsor.gd: the saber lies 20 degrees under
## the grip on Touch controllers), and the turn from Kenbu's axes to the model's.
const SABER_IN_GRIP: Basis = Basis(Vector3.RIGHT, deg_to_rad(-20.0))
const MODEL_AXES: Basis = Basis(Vector3.UP, PI)

var model: Model = null
var events: Events = null
## content/avatars/dynamic_bones.gd, run in the skeleton's update; null without Dynamic Bones.
var dynamic_bones: DynamicBones = null
## Per HEAD, LEFT, RIGHT: the tracked object, or null when nothing hangs under it.
var trackers: Array[Node3D] = [null, null, null]
var size: float = 1.0


func _init() -> void:
	name = "Imported"


func setup(model_: Model, dynamic_bones_: DynamicBones, trackers_: Array[Node3D]) -> void:
	model = model_
	dynamic_bones = dynamic_bones_
	trackers = trackers_
	events = Events.new()
	events.setup(model)


## Poses the tracked objects at this frame's headset and grips (global poses, as avatar.gd's
## `drive` takes them) and runs the events.
func follow(head: Transform3D, left_grip: Transform3D, right_grip: Transform3D) -> void:
	_place_at(trackers[HEAD], head)
	_place_at(trackers[LEFT], Transform3D(left_grip.basis * SABER_IN_GRIP, left_grip.origin))
	_place_at(trackers[RIGHT], Transform3D(right_grip.basis * SABER_IN_GRIP, right_grip.origin))
	events.update()


func _place_at(node: Node3D, pose: Transform3D) -> void:
	if node != null and node.is_inside_tree():
		node.global_transform = Transform3D(pose.basis.orthonormalized() * MODEL_AXES * Basis.from_scale(Vector3.ONE * size), pose.origin)


## The avatar was sized `size_` times its model (content/avatars/wear.gd first brought the model
## to a person's size): its objects hang at the size of the rest of it.
func resize(size_: float) -> void:
	size = size_ * model.scene.scale.x


## The avatar is taken off: its Dynamic Bones stop, before its model is released.
func take_off() -> void:
	if dynamic_bones != null and is_instance_valid(dynamic_bones):
		dynamic_bones.release()
	dynamic_bones = null
	if events != null:
		events.watch(null)


## The body starts afresh: the Dynamic Bones too.
func reset() -> void:
	if dynamic_bones != null and is_instance_valid(dynamic_bones):
		dynamic_bones.reset()
