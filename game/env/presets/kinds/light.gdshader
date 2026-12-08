// An environment preset's lamps, light bars and lenses: opaque, and as bright as their element's
// light (kind.gdshaderinc), over a faint resting tint so an unlit lamp still reads as one. The
// vertex colour masks the light across the surface (a bar's ends, a lens's centre). Fog would wash a
// far lamp into the haze; instead it dims with distance and keeps its colour, as light through haze.
// With `flow` above 0 dashes run along UV.x towards its larger end, one a unit of UV.x a beat
// (`flow_phase`, the beats so far, game/env/presets/gltf_preset.gd), the strip between them dimmed
// by `flow`: light streaming down a line to the player. With `shade` above 0 it is a lit body: that
// share of its light falls off across a terminator from the side facing `sun` (a point in the
// world) and darkens towards its limb, so a sphere reads as a globe.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

#include "res://game/env/presets/kinds/kind.gdshaderinc"

uniform float gain = 1.0;
uniform vec3 rest : source_color = vec3(0.02, 0.022, 0.035);
uniform float fog_end = 330.0;
uniform float flow = 0.0;
uniform float flow_duty = 0.35;
uniform float flow_phase = 0.0;
uniform float shade = 0.0;
uniform vec3 sun = vec3(0.0, 200.0, 0.0);

varying vec3 light_in;
varying float fade;
varying vec3 world_vertex;
varying vec3 world_normal;

void vertex() {
	light_in = INSTANCE_CUSTOM.rgb;
	world_vertex = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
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
	if (shade > 0.0) {
		float day = smoothstep(-0.15, 0.55, dot(normalize(world_normal), normalize(sun - world_vertex)));
		float limb = 1.0 - abs(dot(NORMAL, VIEW));
		dash *= mix(1.0, (0.08 + 0.92 * day) * (1.0 - 0.6 * limb * limb), shade);
	}
	ALBEDO = mix(kind_backdrop(world_vertex), kind_bloom(world_vertex, (rest + COLOR.rgb * light_in * gain * dash) * fade), kind_lane(world_vertex));
}
