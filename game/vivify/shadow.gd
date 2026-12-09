## The main light's shadow for a Vivify bundle's translated ForwardBase passes, played as Unity's
## built-in pipeline draws it when SetRenderingSettings turns qualitySettings.shadows on: the
## brightest directional Light, when its m_Shadows.m_Type is not None, shadows what lies within
## shadowDistance of the camera, hard (shadows 1, or a light with hard shadows) or soft.
##
## Unity draws the casters' ShadowCaster passes into cascaded shadow maps and collects them into a
## screen-space mask the ForwardBase pass samples (SHADOWS_SCREEN). Here one depth picture is taken
## from the light, an orthographic camera that sees the world layer, over the sphere of shadowDistance
## around the player's eyes; each translated pass works the mask out at its pixel from it (kenbu-shader
## builtins.rs SHADOW_HELPERS, through project.godot's shader globals); the forward pass fades it out
## over the last part of shadowDistance itself (`FADE_START`). What casts is what the
## camera draws into depth: the bundle's passes that write depth, with their own vertex programs and
## discards, not their ShadowCaster passes. Casters reach CASTER_REACH x shadowDistance towards the
## light (Unity pancakes casters from any distance onto the near plane).
##
## The picture keeps to whole texels of the light's view as the eyes move, as Unity's stable fit does,
## so the shadows' edges stand still.
extends Node3D

const Layers = preload("res://game/layers.gd")
const ShadowDepth = preload("res://game/vivify/shadow_depth.gd")

## Unity's QualitySettings.shadows.
enum Quality { DISABLE, HARD_ONLY, ALL }
## Unity's LightShadows (Light.m_Shadows.m_Type).
enum Kind { NONE, HARD, SOFT }

## Texels across the picture for QualitySettings.shadowResolution Low .. VeryHigh. Unity's directional
## maps are 512 .. 4096 texels shared by up to four cascades; one picture over the whole distance gets
## at least the texels Unity's nearest cascade has.
const SIZES: PackedInt32Array = [1024, 1024, 2048, 2048]
const CASTER_REACH: float = 2.0
const LEAST_REACH: float = 10.0
const NEAR: float = 0.05
## Unity's shadow fade: the shadow fades out over the last part of shadowDistance (_LightShadowData.zw).
const FADE_START: float = 0.8
## Depth bias and normal offset in texels, at Unity's default Light bias (0.05) and normal bias (0.4)
## scale (UnityShadowLibrary.cginc UnityApplyLinearShadowBias, UnityClipSpaceShadowCasterPos).
const BIAS_TEXELS: float = 1.5
const NORMAL_TEXELS: float = 1.0

const VIEW: StringName = &"kenbu_shadow_view"
const FRAME: StringName = &"kenbu_shadow_frame"
const DEPTH: StringName = &"kenbu_shadow_depth"
const DATA: StringName = &"kenbu_shadow_data"
const FADE: StringName = &"kenbu_shadow_fade"
const MAP: StringName = &"kenbu_shadow_map"

var _viewport: SubViewport = null
var _camera: Camera3D = null
var _depth: ShadowDepth = null
var _on: bool = false
var _size: int = 0
## Whether the shader global MAP holds this picture.
var _bound: bool = false


func _init() -> void:
	name = "KenbuShadow"
	_viewport = SubViewport.new()
	_viewport.name = "LightView"
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewport.msaa_3d = Viewport.MSAA_DISABLED
	_viewport.positional_shadow_atlas_size = 0
	_camera = Camera3D.new()
	_camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	_camera.cull_mask = Layers.WORLD
	_camera.set_meta(&"vivify_secondary", true)
	var environment := Environment.new()
	environment.background_mode = Environment.BG_CLEAR_COLOR
	environment.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	_camera.environment = environment
	_depth = ShadowDepth.new()
	var compositor := Compositor.new()
	compositor.compositor_effects = [_depth]
	_camera.compositor = compositor
	_viewport.add_child(_camera)
	add_child(_viewport)


func _exit_tree() -> void:
	if _on:
		turn_off()
	# The global holds the picture, whose texture goes with this node's effect: a later map's
	# receivers must not bind a freed texture.
	if _bound:
		_bound = false
		RenderingServer.global_shader_parameter_set(MAP, null)


## Takes the picture this frame: `eye` is where the player sees from, `light` the direction the light
## shines (Godot's world), `distance` the shadow distance, `quality` the setting and `kind` the
## light's, `strength` its m_Shadows.m_Strength, `resolution` QualitySettings.shadowResolution,
## `sphere` true for StableFit (the fade by distance from the eye) and false for CloseFit (by depth).
func show_shadow(eye: Vector3, light: Vector3, distance: float, quality: int, kind: int, strength: float,
		resolution: int, sphere: bool) -> void:
	var size := SIZES[clampi(resolution, 0, SIZES.size() - 1)]
	if size != _size:
		_size = size
		_viewport.size = Vector2i(size, size)
		_depth.resize(size)
	var reach := maxf(distance * CASTER_REACH, LEAST_REACH)
	var forward := light.normalized()
	var up := Vector3.UP if absf(forward.y) < 0.99 else Vector3.FORWARD
	var basis := Basis.looking_at(forward, up)
	var texel := 2.0 * distance / float(size)
	# Whole texels of the light's view: the eye's place across the light, rounded.
	var across := basis.inverse() * eye
	across.x = roundf(across.x / texel) * texel
	across.y = roundf(across.y / texel) * texel
	var centre := basis * across
	_camera.global_transform = Transform3D(basis, centre - forward * reach)
	_camera.size = 2.0 * distance
	_camera.near = NEAR
	_camera.far = reach + distance
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var soft := quality == Quality.ALL and kind == Kind.SOFT
	var view := Projection(_camera.global_transform.affine_inverse())
	RenderingServer.global_shader_parameter_set(VIEW, view)
	RenderingServer.global_shader_parameter_set(FRAME, Vector4(1.0, 1.0 if soft else 0.0, distance, texel * NORMAL_TEXELS))
	RenderingServer.global_shader_parameter_set(DEPTH, Vector4(_camera.near, _camera.far, texel * BIAS_TEXELS, 0.0))
	var fade_z := 1.0 / maxf(distance * (1.0 - FADE_START), 1e-4)
	RenderingServer.global_shader_parameter_set(DATA, Vector4(1.0 - clampf(strength, 0.0, 1.0), 0.0, fade_z, -FADE_START * distance * fade_z))
	# Unity's world is Godot's with z negated (content/space.gd).
	RenderingServer.global_shader_parameter_set(FADE, Vector4(eye.x, eye.y, -eye.z, 1.0 if sphere else 0.0))
	if not _on:
		_on = true
	if not _bound:
		_bound = true
		RenderingServer.global_shader_parameter_set(MAP, _depth.texture)


## No shadow: every receiver reads lit.
func turn_off() -> void:
	_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if not _on:
		return
	_on = false
	RenderingServer.global_shader_parameter_set(FRAME, Vector4(0.0, 0.0, 1.0, 0.0))
	RenderingServer.global_shader_parameter_set(DATA, Vector4(1.0, 0.0, 0.0, 0.0))
	RenderingServer.global_shader_parameter_set(FADE, Vector4.ZERO)


func is_on() -> bool:
	return _on


## The light's depth picture (game/vivify/shadow_depth.gd), for tools and tests.
func picture() -> Texture2D:
	return _depth.texture
