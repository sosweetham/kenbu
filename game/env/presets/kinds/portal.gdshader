// An environment preset's portal: the still disc filling the hole of the machine at the far end of
// the lanes, the throat of light the notes seem to come out of (game/env/presets/sight_line.gd).
// Seen from the eye it is a tunnel: a soft pale heart deep inside, rings of light receding to it
// and flowing out of it, the throat's colour deepening outwards and kindling to a bright lip where
// the machine's rims begin, in the colours of two light types. `style` chooses the patterns on it;
// game/env/presets/gltf_preset.gd feeds every value it reads, eased, each frame.
//
// Inside the view down the lanes the shader holds itself to sight_line.gd's limits, which
// gltf_preset.gd writes here from that script (their defaults below are the same numbers). The
// light is laid out round the portal's axis under the least of those limits at each distance from
// it, so they never cut a shape into it; every pattern is given its wavelength, apparent speed and
// how often it changes at each pixel, and is weakened until none is finer, faster or quicker than
// the limits allow; last the colour is pressed smoothly under the brightness cap of the region the
// pixel lies in (where notes appear, the rest of the promised view, the guard's margin, outside
// it). Regions come from the pixel's place in the world seen from the player's eye, so every
// camera sees the same picture. One opaque pass, no textures, no depth or screen reads; a faint
// fixed dither keeps the dark gradients from banding.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// 0 heat throat, 1 nebula eye, 2 light veil, 3 warp shells.
uniform int style = 0;
uniform vec3 centre = vec3(0.0, 7.6, -319.0);
uniform float lip = 177.0;
// Linear colours; only their hue is taken.
uniform vec3 core = vec3(1.0, 0.55, 0.25);
uniform vec3 rim = vec3(1.0, 0.35, 0.1);
uniform vec3 haze = vec3(0.02, 0.022, 0.04);
uniform float level = 0.7;
// The bass's swell inside the view (slow) and outside it.
uniform float breath = 0.0;
uniform float breath_fast = 0.0;
// Bands leaving the lip: how many so far, and how many a second now.
uniform float flow_phase = 0.0;
uniform float flow_rate = 0.25;
// The pattern's turn in degrees, and degrees a second now.
uniform float swirl_phase = 0.0;
uniform float swirl_rate = 1.0;
uniform float twist = 0.0;
uniform float rim_flash = 0.0;

// sight_line.gd's limits. `cap_s` is CAP_S (`cap_s_rest`) or less for dark note colours
// (NOTE_SHARE); the whole throat dims with it.
uniform float cap_s = 0.030;
uniform float cap_s_rest = 0.030;
uniform float cap_n = 0.050;
uniform float cap_g = 0.080;
uniform float cap_out = 0.60;
uniform float spawn_saturation = 0.5;
uniform float feather = 3.0;
uniform float wavelength = 4.0;
uniform float speed = 4.0;
uniform float pattern_share = 0.25;
uniform float streak_clear = 7.0;
uniform float rate = 0.04;
uniform float gradient = 0.016;
uniform vec3 eye = vec3(0.0, 1.7, 0.0);
uniform vec3 apex = vec3(0.0, 1.7, 1.0);
// The guard's sides, top and bottom (metres a metre), the promised view's and where notes appear
// (degrees either side, up, down).
uniform vec3 guard = vec3(0.354, 0.277, 0.24);
uniform vec3 view = vec3(18.0, 14.0, 12.0);
uniform vec3 spawn = vec3(8.0, 5.0, 9.0);

varying vec3 world;

// How fast (degrees) the lip's glow fades inwards.
const float HALO = 1.5;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float lum(vec3 c) {
	return dot(c, vec3(0.2126, 0.7152, 0.0722));
}

// `c` scaled to luminance 1.
vec3 hue(vec3 c) {
	return max(c, vec3(0.0)) / max(lum(c), 0.0001);
}

// `c`'s hue, or `own` (the style's own) as far as `c` is grey.
vec3 tinted(vec3 c, vec3 own) {
	vec3 h = max(c, vec3(0.0));
	float top = max(max(h.r, h.g), h.b);
	float saturation = top > 0.0001 ? (top - min(min(h.r, h.g), h.b)) / top : 0.0;
	return hue(mix(own, hue(c), smoothstep(0.3, 0.75, saturation)));
}

// `c`'s hue made deeper and purer (its weaker channels pressed down), at luminance 1.
vec3 deep(vec3 c) {
	vec3 h = max(c, vec3(0.0));
	h /= max(max(h.r, h.g), max(h.b, 0.0001));
	return hue(h * h + vec3(0.002));
}

// The amplitude a pattern term may have inside the view, as a share of `base`: none finer than
// `wavelength`, its strength cut by how much faster than `speed` it moves, and small enough that
// with TERMS terms the brightness changes no faster than `rate` a second nor steeper than
// `gradient` a degree. `lambda` its wavelength and `v` its speed there in degrees, `f` how many
// times a second it changes there, `terms` how many such terms are summed.
float tame(float a, float lambda, float v, float f, float base, float terms) {
	float fine = clamp((lambda - wavelength) / wavelength, 0.0, 1.0);
	float slow = min(1.0, speed / max(v, 0.0001));
	float steep = gradient * lambda / (6.2832 * base * terms);
	float quick = rate * 0.5 / (6.2832 * max(f, 0.0001) * base * terms);
	return min(min(a, pattern_share) * fine * slow, min(steep, quick));
}

// 0..1 crests of a wave of phase `x` (cycles), round inside the view and sharper past it.
float crest(float x, float sharp) {
	float s = 0.5 + 0.5 * sin(6.2832 * x);
	return mix(s, s * s * 1.3, sharp);
}

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec3 from_eye = world - eye;
	float depth = max(-from_eye.z, 1.0);
	float yaw = degrees(atan(from_eye.x, depth));
	float pitch = degrees(atan(from_eye.y, depth));
	vec3 from_apex = world - apex;
	float guard_depth = max(-from_apex.z, 1.0);
	float guard_pitch = degrees(atan(from_apex.y, guard_depth));
	vec3 guard_deg = degrees(atan(guard));
	// Degrees outside where notes appear, the promised view and the guard (negative inside).
	float s_out = max(abs(yaw) - spawn.x, max(pitch - spawn.y, -spawn.z - pitch));
	float n_out = max(abs(yaw) - view.x, max(pitch - view.y, -view.z - pitch));
	float g_out = max(degrees(atan(abs(from_apex.x), guard_depth)) - guard_deg.x,
		max(guard_pitch - guard_deg.y, -guard_deg.z - guard_pitch));
	float outside = smoothstep(0.0, feather, g_out);
	float cap = mix(cap_s, cap_n, smoothstep(0.0, 3.0, s_out));
	if (n_out > 0.0) {
		cap = mix(cap_n, cap_g, clamp(n_out / max(n_out - g_out, 0.001), 0.0, 1.0));
	}
	if (g_out > 0.0) {
		cap = mix(cap_g, cap_out, outside);
	}

	// Polar degrees about the portal's axis as the eye sees it, and the farthest each region
	// reaches from it: where notes appear, the promised view, the guard.
	vec3 to_centre = centre - eye;
	float centre_depth = max(-to_centre.z, 1.0);
	vec2 axis = vec2(degrees(atan(to_centre.x, centre_depth)), degrees(atan(to_centre.y, centre_depth)));
	vec2 at = vec2(yaw, pitch) - axis;
	float rho = length(at);
	float theta = atan(at.y, at.x);
	float rho_lip = degrees(atan(lip, centre_depth));
	float r_s = length(vec2(spawn.x + abs(axis.x), max(spawn.y - axis.y, spawn.z + axis.y)));
	float r_n = length(vec2(view.x + abs(axis.x), max(view.y - axis.y, view.z + axis.y)));
	float r_g = length(vec2(guard_deg.x + abs(axis.x), max(guard_deg.y - axis.y, guard_deg.z + axis.y)));
	float lnr = log(rho + 1.0);
	float swirl = radians(swirl_phase);
	float spin = radians(swirl_rate);
	float clear = smoothstep(streak_clear, streak_clear + 5.0, rho);
	// Past the guard's farthest corner all round: the patterns are judged by this, a circle, so no
	// region's bounds show in them; the caps alone follow the regions' own shapes.
	float beyond = smoothstep(r_g, r_g + feather, rho);

	// The light laid out under the least cap at each distance from the axis: a pale heart brighter
	// than the ring about it, the throat rising across the guard's margin, and the lip's glow fading
	// in from the rim.
	float dim = clamp(cap_s / max(cap_s_rest, 0.0001), 0.0, 1.0);
	float heart = exp(-(rho * rho) / 30.0);
	float throat = cap_s * mix(0.58, 0.96, heart);
	throat = mix(throat, cap_s * 0.75, smoothstep(r_s * 0.6, r_n, rho));
	throat = mix(throat, cap_g * 0.65, smoothstep(r_n - 2.0, r_g + 1.0, rho));
	throat = mix(throat, cap_out * 0.12, smoothstep(r_g + 1.0, rho_lip, rho));
	float shine = mix(0.6, 1.0, level);
	float halo = cap_out * level * exp(-max(rho_lip - rho, 0.0) / HALO);
	float base = max(shine * throat + halo * 0.6, 0.00005);
	float swell = 1.0 + mix(breath, breath_fast, beyond);

	// Rings of light receding into the throat and flowing out of it (`band_ln` apart in log
	// radius), and each style's own term; each term's value is -1..1, its amplitude tamed inside the
	// guard and fuller past it.
	float band_ln = style == 3 ? 0.3 : (style == 2 ? 0.5 : 0.42);
	float lambda = (rho + 1.0) * band_ln;
	float rings = 2.0 * crest(lnr / band_ln + twist * theta / 6.2832 - flow_phase, beyond) - 1.0;
	float terms = (style == 1 || style == 2) ? 2.0 : 1.0;
	float pattern = rings * mix(tame(0.25, lambda, lambda * flow_rate, flow_rate, base, terms), 0.4, beyond);
	if (style == 1) {
		// Two spiral arms of a nebula turning slowly and drifting out.
		float wind = 4.5;
		float arm_lambda = 6.2832 * (rho + 1.0) / sqrt(4.0 + wind * wind);
		float arms = sin(2.0 * theta - wind * lnr - 2.0 * swirl + 3.1416 * flow_phase) * clear;
		float changes = 2.0 * swirl_rate / 360.0 + flow_rate * 0.5;
		pattern += arms * mix(tame(0.22, arm_lambda, rho * spin + arm_lambda * flow_rate * 0.5, changes, base, terms), 0.3, beyond);
	} else if (style == 2) {
		// Curtains of light hanging and drifting sideways.
		float sway = swirl_phase * 0.5;
		float curtains = sin(6.2832 * (yaw - sway) / 9.0) * 0.6 + sin(6.2832 * (yaw + sway * 0.7) / 14.0 + 1.7) * 0.4;
		pattern += curtains * mix(tame(0.22, 9.0, swirl_rate * 0.5, swirl_rate * 0.5 / 9.0, base, terms), 0.2, beyond);
	} else if (style == 3) {
		// Streaks rushing out past the guard between the shells.
		float streaks = 2.0 * crest(24.0 * theta / 6.2832 + 0.1 * sin(5.0 * theta + swirl), 1.0) - 1.0;
		pattern += streaks * 0.15 * beyond;
	}
	float flash = rim_flash * 0.35 * cap_out * level * exp(-max(rho_lip - rho, 0.0) / (HALO * 1.5)) * beyond;

	// The colour: paler in the heart, the core light's hue about it deepening outwards, turning to
	// the rim light's towards the lip and paling as it brightens there, as hot metal does.
	vec3 own = style == 0 ? vec3(1.0, 0.12, 0.05) : (style == 1 ? vec3(0.55, 0.2, 1.0)
		: (style == 2 ? vec3(0.2, 0.75, 1.0) : vec3(0.15, 0.4, 1.0)));
	vec3 inner = deep(tinted(core, own));
	vec3 tint = mix(hue(mix(vec3(1.0), inner, 0.75)), inner, smoothstep(1.0, r_s, rho));
	tint = mix(tint, hue(rim), smoothstep(r_g, rho_lip - 0.5, rho));
	// Where notes appear (a round about it holding the whole of it) the light is held half grey,
	// greyed towards the haze's hue.
	float plain = 1.0 - smoothstep(r_s, r_s + 4.0, rho);
	vec3 grey = hue(mix(vec3(1.0), hue(haze), 0.35));
	tint = mix(tint, mix(grey, tint, spawn_saturation), plain);
	float light = base * swell * max(1.0 + pattern, 0.0) + flash;
	tint = mix(tint, hue(mix(vec3(1.0), hue(rim), 0.35)), smoothstep(0.08, 0.6, light));
	// Pressed smoothly under the cap: unchanged well below it, never reaching it.
	float x = light / max(cap, 0.00001);
	light = cap * x / pow(1.0 + x * x * x * x, 0.25);
	light *= 1.0 - 0.05 * hash(FRAGCOORD.xy);
	ALBEDO = tint * light;
}
