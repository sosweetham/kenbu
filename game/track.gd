## Kenbu's runway: a dark deck raised level with the player's stand (game/world.gd) running out
## under the lanes, with rails along the outer lane edges in the two blade colours and faint lane
## dividers laid on it, fading out towards the spawn point. It turns with the lanes (it hangs in the
## play frame's lane node); the stand, the ground and the rest of the environment are the world's.
extends MeshInstance3D

const Space = preload("res://game/space.gd")
const Meshes = preload("res://game/meshes.gd")
const Looks = preload("res://game/looks.gd")
const World = preload("res://game/world.gd")

## Height above the floor, clear of the environment's own floor lines.
const LIFT: float = 0.004
const RAIL_WIDTH: float = 0.03
const DIVIDER_WIDTH: float = 0.012
const NEAR: float = 1.0
## The deck: the lanes and their rails with a margin, from the stand's front edge out past where fog
## hides it, its top a hair under the stand's so the two never fight for a pixel.
const DECK_WIDTH: float = 4.0 * Space.LANE + 0.5
const DECK_LENGTH: float = 120.0
const DECK_DEPTH: float = 0.4
const DECK_BELOW: float = 0.002
const DECK_FROM: float = World.STAND_AT_Z - World.STAND_SIZE.z * 0.5


func setup(looks: Looks, length: float) -> void:
	# A Chroma map may remove the platform (game/chroma/stage.gd).
	add_to_group(&"kenbu_platform")
	var edge := Space.LANE * 2.0
	var divider := Color(looks.wall_color, 0.22)
	mesh = Meshes.runway(
		PackedFloat32Array([-edge, -Space.LANE, 0.0, Space.LANE, edge]),
		PackedFloat32Array([RAIL_WIDTH, DIVIDER_WIDTH, DIVIDER_WIDTH, DIVIDER_WIDTH, RAIL_WIDTH]),
		PackedColorArray([Color(looks.colors[0], 0.75), divider, divider, divider,
			Color(looks.colors[1], 0.75)]),
		NEAR, maxf(length, 4.0))
	material_override = looks.runway
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	position = Vector3(0.0, LIFT, 0.0)
	var size := Vector3(DECK_WIDTH, DECK_DEPTH, DECK_LENGTH)
	var box := BoxMesh.new()
	box.size = size
	var deck := MeshInstance3D.new()
	deck.name = "Deck"
	deck.mesh = box
	deck.material_override = World.slab_material(size, Vector2(1.0, 0.0))
	deck.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck.layers = layers
	deck.position = Vector3(0.0, -LIFT - DECK_DEPTH * 0.5 - DECK_BELOW, DECK_FROM - DECK_LENGTH * 0.5)
	add_child(deck)
