// An environment preset's solid machinery: a dark surface lit from the sky above and edged by a rim
// where it turns away from the eye, its vertex colour the shading its generator baked in (corners
// and joints darker, edges lighter), and a share of the light its element gives off spilling on it.
// Unshaded, one texture-free pass: the preset's look comes from its lights, not from lighting.
shader_type spatial;
render_mode unshaded, cull_back;

#include "res://game/env/presets/kinds/kind.gdshaderinc"

uniform vec3 tone : source_color = vec3(0.03, 0.035, 0.05);
uniform vec3 rim_color : source_color = vec3(0.16, 0.2, 0.42);
uniform float rim = 0.35;
uniform float spill = 0.12;
uniform vec3 sky_direction = vec3(0.2, 1.0, 0.35);

varying vec3 light_in;
varying vec3 world_normal;

void vertex() {
	light_in = INSTANCE_CUSTOM.rgb;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	POSITION = kind_position(PROJECTION_MATRIX, MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}

void fragment() {
	float sky = 0.45 + 0.55 * max(dot(normalize(world_normal), normalize(sky_direction)), 0.0);
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	ALBEDO = COLOR.rgb * (tone * sky + light_in * spill) + rim_color * rim * edge * edge * edge;
}
