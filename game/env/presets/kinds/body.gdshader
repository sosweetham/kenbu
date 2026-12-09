// An environment preset's solid machinery: a dark surface lit from the sky above and edged by a rim
// where it turns away from the eye, its vertex colour the shading its generator baked in (corners
// and joints darker, edges lighter), and a share of the light its element gives off spilling on it.
// Unshaded, one texture-free pass: the preset's look comes from its lights, not from lighting. It
// takes the world's depth fog itself (kind.gdshaderinc `kind_air`).
// `glow_from` is the portal's light (game/env/presets/gltf_preset.gd), falling on the faces turned
// towards `glow_centre` within `glow_reach` metres, weighted by the vertex colour's alpha.
shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

#include "res://game/env/presets/kinds/kind.gdshaderinc"

uniform vec3 tone : source_color = vec3(0.03, 0.035, 0.05);
uniform vec3 rim_color : source_color = vec3(0.16, 0.2, 0.42);
uniform float rim = 0.35;
uniform float spill = 0.12;
uniform vec3 sky_direction = vec3(0.2, 1.0, 0.35);
uniform vec3 glow_from = vec3(0.0);
uniform vec3 glow_centre = vec3(0.0, 0.0, -320.0);
uniform float glow_reach = 260.0;

varying vec3 light_in;
varying vec3 world_normal;
varying vec3 world_vertex;

void vertex() {
	light_in = INSTANCE_CUSTOM.rgb;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = kind_position(PROJECTION_MATRIX, MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
}

void fragment() {
	float sky = 0.45 + 0.55 * max(dot(normalize(world_normal), normalize(sky_direction)), 0.0);
	float edge = 1.0 - abs(dot(NORMAL, VIEW));
	vec3 to_portal = glow_centre - world_vertex;
	float near = 1.0 - smoothstep(0.0, glow_reach, length(to_portal));
	float faces = 0.25 + 0.75 * max(dot(normalize(world_normal), normalize(to_portal)), 0.0);
	vec3 lit = kind_bloom(world_vertex, COLOR.rgb * (tone * sky + light_in * spill + glow_from * COLOR.a * near * faces)
		+ rim_color * rim * edge * edge * edge);
	ALBEDO = mix(kind_backdrop(world_vertex), kind_air(lit, length(VERTEX)), kind_lane(world_vertex));
}
