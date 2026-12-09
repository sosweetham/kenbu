## Turns MSAA off on the headset's viewport once a shader that reads the depth texture exists, on Metal.
##
## Godot 4.7.2's Mobile renderer copies the depth buffer for such shaders, and with MSAA on a renderer
## that cannot resolve depth in the render pass (Metal reports no SUPPORTS_FRAMEBUFFER_DEPTH_RESOLVE)
## it resolves each view from a slice of the multisampled depth (renderer_scene_render_rd.cpp
## `_render_buffers_copy_depth_texture`, `get_depth_msaa(v)`). For a multiview picture that is a 2D
## view of a 2D multisample array, which Metal refuses ("source texture textureType
## (MTLTextureType2DMultisampleArray) not compatible with texture view textureType
## (MTLTextureType2D)", a SIGABRT): Godot's Metal driver gives every 2D slice the plain 2D type
## (rendering_device_driver_metal.cpp `texture_create_shared_from_slice`). The renderer remembers
## for good that some shader read the depth texture (render_forward_mobile.cpp
## `global_surface_data.depth_texture_used`), so MSAA stays off for the rest of the run. A single view
## picture is not sliced, so the desktop and the spectator keep theirs.
extends RefCounted

static var _depth_read: bool = false
static var _viewports: Array[WeakRef] = []


## Keeps `viewport` (multiview: it renders XR) from MSAA while it would crash.
static func watch(viewport: Viewport) -> void:
	_viewports.append(weakref(viewport))
	if _depth_read:
		_apply()


## Notes a shader's code as it is compiled.
static func note(code: String) -> void:
	if _depth_read or not code.contains("hint_depth_texture"):
		return
	if RenderingServer.get_current_rendering_driver_name() != "metal":
		return
	_depth_read = true
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		_apply()
	else:
		_apply.call_deferred()


static func is_depth_read() -> bool:
	return _depth_read


static func _apply() -> void:
	for ref in _viewports:
		var viewport := ref.get_ref() as Viewport
		if viewport != null and viewport.msaa_3d != Viewport.MSAA_DISABLED:
			print("Kenbu: a shader reads the depth texture; the headset's picture goes without MSAA (Metal)")
			viewport.msaa_3d = Viewport.MSAA_DISABLED
