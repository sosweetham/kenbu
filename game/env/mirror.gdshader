// A planar mirror (game/env/mirror.gd): black but for what it reflects. Each point looks itself up
// in the reflection camera's picture through that camera's projection, so the picture's own
// orientation does not matter and both eyes read the one picture.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back, depth_draw_opaque;

uniform sampler2D reflection : source_color, filter_linear, repeat_disable;
uniform mat4 reflect_view_projection;
uniform float strength = 1.0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec4 clip = reflect_view_projection * vec4(world, 1.0);
	vec3 col = vec3(0.0);
	if (clip.w > 0.0) {
		vec2 uv = clip.xy / clip.w * 0.5 + 0.5;
		uv.y = 1.0 - uv.y;
		if (all(greaterThanEqual(uv, vec2(0.0))) && all(lessThanEqual(uv, vec2(1.0)))) {
			col = texture(reflection, uv).rgb * strength;
		}
	}
	ALBEDO = col;
}
