// A ray of light from a lamp, added over what is behind it: crossed quads running from the lamp
// (UV.y 0) to the ray's end (UV.y 1), brightest along their middle (UV.x 0.5). Each quad fades as it
// turns edge-on to the eye, so the ray reads as a shaft from any side and never as a thin line;
// that fade is taken per view, so each eye and the desktop camera are each right. Nothing here
// reads the depth buffer.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled;

#include "res://game/env/presets/kinds/kind.gdshaderinc"

uniform float gain = 0.5;
uniform float taper = 1.6;
uniform float fog_end = 260.0;

varying vec3 light_in;
varying float fade;
varying vec3 world_vertex;

void vertex() {
	light_in = INSTANCE_CUSTOM.rgb;
	vec4 view_vertex = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	fade = kind_fog(length(view_vertex.xyz), fog_end);
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = kind_position(PROJECTION_MATRIX, view_vertex);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = pow(1.0 - UV.y, taper) * smoothstep(0.0, 0.04, UV.y);
	float facing = abs(dot(NORMAL, VIEW));
	ALBEDO = kind_bloom(world_vertex, light_in * gain * across * across * along * facing * fade * COLOR.rgb) * kind_lane(world_vertex);
}
