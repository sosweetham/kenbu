// What every environment preset kind shares (game/env/presets/gltf_preset.gd). Each instance of a
// preset's MultiMesh carries its light in INSTANCE_CUSTOM: rgb the linear light it gives off,
// already its colour times its brightness, so above 1 it blooms through the world's glow.
//
// `far` (an instance uniform, as game/env/moon.gdshader's) is 1 on a centrepiece a Chroma map hangs
// past the camera's far plane (game/chroma/stage.gd): far vertices are drawn nearer along their own
// sight line, so they keep their place on screen and their order in depth, with no depth written
// per pixel.
instance uniform float far = 0.0;

// While a map turns the lanes (game/world.gd), the view down them turns with them: `lane_turn` is
// their turn about the player in radians (positive to the left, seen from above) and `lane_mask` 1.
// Whatever stands in that turned view (game/env/presets/sight_line.gd's guard, feathered over
// LANE_FEATHER degrees) fades into the haze, as Kenbu's presets keep the straight view by their
// build. 0 leaves every surface as it is.
uniform float lane_turn = 0.0;
uniform float lane_mask = 0.0;
uniform vec3 lane_haze = vec3(0.012, 0.012, 0.018);

const float FAR_KNEE = 380.0;
const float FAR_REACH = 160.0;

vec4 kind_position(mat4 projection, vec4 view_vertex) {
	if (far > 0.5) {
		float d = length(view_vertex.xyz);
		if (d > FAR_KNEE) {
			float past = d - FAR_KNEE;
			view_vertex.xyz *= (FAR_KNEE + past / (1.0 + past / FAR_REACH)) / d;
		}
	}
	return projection * view_vertex;
}

const float LANE_FEATHER = 4.0;

// 1 where `world` (a point in the world) stands clear of the turned view down the lanes, 0 deep in it.
float kind_lane(vec3 world) {
	if (lane_mask < 0.5) {
		return 1.0;
	}
	vec3 v = world - vec3(0.0, 1.7, 1.0);
	float c = cos(lane_turn);
	float s = sin(lane_turn);
	vec3 turned = vec3(v.x * c - v.z * s, v.y, v.x * s + v.z * c);
	float depth = -turned.z;
	if (depth < 2.0) {
		return 1.0;
	}
	float yaw = degrees(atan(abs(turned.x), depth));
	float pitch = degrees(atan(turned.y, depth));
	float inside = min(19.5 - yaw, min(15.5 - pitch, pitch + 13.5));
	return 1.0 - smoothstep(-LANE_FEATHER, 0.0, inside);
}

// `colour` held under the world's glow threshold (game/world.gd, 1) where it stands within
// BLOOM_CLEAR degrees outside the (turned) view down the lanes, easing to its full light by twice
// that: the glow spreads a lamp's light over the screen round it, so a lamp at the view's edge
// would brighten the view past the portal's caps (sight_line.gd) though nothing stands in it.
const float BLOOM_CLEAR = 6.0;
const float BLOOM_HELD = 0.95;

vec3 kind_bloom(vec3 world, vec3 colour) {
	vec3 v = world - vec3(0.0, 1.7, 1.0);
	float c = cos(lane_turn);
	float s = sin(lane_turn);
	vec3 turned = vec3(v.x * c - v.z * s, v.y, v.x * s + v.z * c);
	float depth = -turned.z;
	if (depth < 2.0) {
		return colour;
	}
	float yaw = degrees(atan(abs(turned.x), depth));
	float pitch = degrees(atan(turned.y, depth));
	float outside = max(yaw - 19.5, max(pitch - 15.5, -13.5 - pitch));
	float most = mix(BLOOM_HELD, 1.0e6, smoothstep(BLOOM_CLEAR, 2.0 * BLOOM_CLEAR, outside));
	float top = max(colour.r, max(colour.g, colour.b));
	return top > most ? colour * (most / top) : colour;
}

// Fades additive light with distance as the world's depth fog fades surfaces.
float kind_fog(float distance, float fog_end) {
	return 1.0 - smoothstep(fog_end * 0.45, fog_end * 1.4, distance);
}
