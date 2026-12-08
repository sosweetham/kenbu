// What the far end of the view down the lanes shows once a map has turned them (game/world.gd): the
// sky's own gradient from the haze up to the zenith (game/env/sky_lane.gdshader), and round the
// turned lanes' end a soft glow of the portal's colour with a brighter ring round it, so the notes
// still come out of light rather than out of the dark. game/env/sky_lane.gdshader draws it on the sky, and kind.gdshaderinc fades
// the scenery standing in the turned view into exactly the same colour, so no edge shows where the
// scenery gives way to the sky. The glow's linear light at its heart is held by
// game/env/presets/gltf_preset.gd `lane_glow` under the cap where notes appear
// (game/env/presets/sight_line.gd CAP_S); it is wide and still, so it stays far under the limits on
// gradient and change too, and it fades in only as the lanes turn away from the portal (LANE_GLOW_IN
// radians), which then stays where it was built.
const float LANE_GLOW_WIDTH = 16.0;
const float LANE_GLOW_PITCH = 1.5;
const vec2 LANE_GLOW_IN = vec2(0.12, 0.45);
// A brighter ring round it, LANE_RIM_AT degrees out (past the view's corners), as a portal's lip.
const float LANE_RIM_AT = 30.0;
const float LANE_RIM_WIDTH = 7.0;
const float LANE_RIM = 3.0;

// `dir` a direction from the eye, `turn` the lanes' turn in radians (positive to the left, seen
// from above), `low` and `high` the sky's linear haze and zenith, `heart` the glow's light.
vec3 lane_end(vec3 dir, float turn, vec3 low, vec3 high, vec3 heart) {
	vec3 d = normalize(dir);
	vec3 shown = mix(low, high, smoothstep(0.0, 0.4, max(d.y, 0.0)));
	float c = cos(turn);
	float s = sin(turn);
	vec3 along = vec3(d.x * c - d.z * s, d.y, d.x * s + d.z * c);
	vec3 axis = vec3(0.0, sin(radians(LANE_GLOW_PITCH)), -cos(radians(LANE_GLOW_PITCH)));
	float off = degrees(acos(clamp(dot(along, axis), -1.0, 1.0)));
	float weight = smoothstep(LANE_GLOW_IN.x, LANE_GLOW_IN.y, abs(turn));
	float past_rim = (off - LANE_RIM_AT) / LANE_RIM_WIDTH;
	return shown + heart * weight * (exp(-(off * off) / (LANE_GLOW_WIDTH * LANE_GLOW_WIDTH)) + LANE_RIM * exp(-past_rim * past_rim));
}
