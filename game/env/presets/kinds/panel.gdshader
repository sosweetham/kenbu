// A flip panel: its front face (the side its normal points to) is a light, its back the dark
// machinery (body.gdshader), so one mesh in one draw shows a wall of panels turning from dark to lit.
shader_type spatial;
render_mode unshaded, cull_disabled;

#include "res://game/env/presets/kinds/kind.gdshaderinc"

uniform vec3 tone : source_color = vec3(0.03, 0.035, 0.05);
uniform vec3 rim_color : source_color = vec3(0.16, 0.2, 0.42);
uniform float rim = 0.3;
uniform float gain = 1.0;
uniform vec3 rest : source_color = vec3(0.025, 0.028, 0.045);

varying vec3 light_in;

void vertex() {
	light_in = INSTANCE_CUSTOM.rgb;
	POSITION = kind_position(PROJECTION_MATRIX, MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}

void fragment() {
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	vec3 back = COLOR.rgb * tone + rim_color * rim * edge * edge * edge;
	vec3 front = rest + COLOR.rgb * light_in * gain;
	ALBEDO = FRONT_FACING ? front : back;
}
