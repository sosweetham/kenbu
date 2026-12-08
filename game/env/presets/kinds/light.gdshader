// An environment preset's lamps, light bars and lenses: opaque, and as bright as their element's
// light (kind.gdshaderinc), over a faint resting tint so an unlit lamp still reads as one. The
// vertex colour masks the light across the surface (a bar's ends, a lens's centre). Fog would wash a
// far lamp into the haze; instead it dims with distance and keeps its colour, as light through haze.
// With `flow` above 0 dashes run along UV.x towards its larger end, one a unit of UV.x a beat
// (`flow_phase`, the beats so far, game/env/presets/gltf_preset.gd), the strip between them dimmed
// by `flow`: light streaming down a line to the player.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

#include "res://game/env/presets/kinds/kind.gdshaderinc"

uniform float gain = 1.0;
uniform vec3 rest : source_color = vec3(0.02, 0.022, 0.035);
uniform float fog_end = 330.0;
uniform float flow = 0.0;
uniform float flow_duty = 0.35;
uniform float flow_phase = 0.0;

varying vec3 light_in;
varying float fade;
varying vec3 world_vertex;

void vertex() {
	light_in = INSTANCE_CUSTOM.rgb;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 view_vertex = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	fade = 0.4 + 0.6 * kind_fog(length(view_vertex.xyz), fog_end * 1.3);
	POSITION = kind_position(PROJECTION_MATRIX, view_vertex);
}

void fragment() {
	float dash = 1.0;
	if (flow > 0.0) {
		float along = fract(UV.x - flow_phase);
		dash = 1.0 - flow + flow * 1.8 * smoothstep(1.0 - flow_duty, 0.97, along) * (1.0 - smoothstep(0.97, 1.0, along));
	}
	ALBEDO = mix(lane_haze, kind_bloom(world_vertex, (rest + COLOR.rgb * light_in * gain * dash) * fade), kind_lane(world_vertex));
}
