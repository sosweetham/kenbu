// Motes of light drifting up beside the runway: camera-facing specks placed and moved entirely
// here from each instance's random numbers (INSTANCE_CUSTOM), never from the CPU.
shader_type spatial;
render_mode unshaded, fog_disabled, blend_add, depth_draw_never, cull_disabled, skip_vertex_transform;

uniform vec4 first : source_color = vec4(1.0);
uniform vec4 second : source_color = vec4(1.0);
uniform vec3 extent = vec3(56.0, 20.0, 110.0);
uniform float clear_width = 3.0;
uniform float treble = 0.0;
// 1 while an environment preset keeps the view down the lanes clear: the motes stand outside its
// widening sides (game/env/presets/sight_line.gd SIDE) rather than a corridor of one width.
uniform float clear_cone = 0.0;
// The lanes' turn in radians (positive to the left, seen from above): the clear view turns with them.
uniform float lane_turn = 0.0;

varying vec4 speck;

void vertex() {
	vec4 seed = INSTANCE_CUSTOM;
	float rise = fract(seed.y + TIME * 0.012 * (0.5 + seed.w));
	vec3 at = vec3((seed.x - 0.5) * extent.x, rise * extent.y, 12.0 - seed.z * extent.z);
	// The lanes stay clear.
	at.x += sign(at.x) * clear_width;
	at.x += sin(TIME * 0.3 + seed.w * 20.0) * 0.6;
	if (clear_cone > 0.5) {
		float c = cos(lane_turn);
		float s = sin(lane_turn);
		vec3 turned = vec3(at.x * c - at.z * s, at.y, at.x * s + at.z * c);
		turned.x = sign(turned.x) * max(abs(turned.x), 0.354 * max(1.0 - turned.z, 0.0) + 1.5);
		at = vec3(turned.x * c + turned.z * s, turned.y, -turned.x * s + turned.z * c);
	}
	vec4 view = VIEW_MATRIX * vec4(at, 1.0);
	float size = 0.03 + 0.05 * seed.w;
	view.xy += VERTEX.xy * size;
	VERTEX = view.xyz;
	vec4 hue = seed.w > 0.5 ? first : second;
	float glint = 0.55 + 0.45 * sin(TIME * (1.0 + seed.x * 2.0) + seed.z * 30.0);
	speck = vec4(hue.rgb, hue.a * sin(rise * PI) * glint * (0.6 + 0.8 * treble));
}

void fragment() {
	float d = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0);
	ALBEDO = speck.rgb * 1.4;
	ALPHA = d * d * speck.a;
}
