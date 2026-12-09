// A soft disc of light around a lamp, added over what is behind it: UV's centre is the lamp, its
// edge dark. With `billboard` the quad turns to face each eye (and the desktop camera) on its own.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled;

#include "res://game/env/presets/kinds/kind.gdshaderinc"

uniform float gain = 0.6;
uniform float billboard = 1.0;
uniform float fog_end = 260.0;

varying vec3 light_in;
varying float fade;
varying vec3 world_vertex;

void vertex() {
	light_in = INSTANCE_CUSTOM.rgb;
	vec4 view_vertex = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (billboard > 0.5) {
		vec3 centre = (MODELVIEW_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
		float size = length(MODEL_MATRIX[0].xyz);
		view_vertex = vec4(centre + vec3(VERTEX.xy * size, 0.0), 1.0);
	}
	fade = kind_fog(length(view_vertex.xyz), fog_end);
	world_vertex = (INV_VIEW_MATRIX * view_vertex).xyz;
	POSITION = kind_position(PROJECTION_MATRIX, view_vertex);
}

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float soft = max(1.0 - r, 0.0);
	ALBEDO = kind_bloom(world_vertex, light_in * gain * soft * soft * fade * COLOR.rgb) * kind_lane(world_vertex);
}
