// An environment preset's portal: the still disc filling the hole of the machine at the far end of
// the lanes, the throat of light the notes seem to come out of (game/env/presets/sight_line.gd).
// Seen from the eye it is a tunnel: a glowing heart deep inside, the throat's colour deepening
// outwards round it, rings of light receding to it and flowing out of it, kindling to a bright lip
// where the machine's rims begin. `style` chooses its patterns and how it takes its colours from two
// light types, `shape` and `aperture` the outline of its hole (sight_line.gd `aperture_radius`);
// game/env/presets/gltf_preset.gd feeds every value it reads, eased, each frame.
//
// Inside the view down the lanes the shader holds itself to sight_line.gd's limits, which
// gltf_preset.gd writes here from that script (their defaults below are the same numbers). Every
// pattern is given its wavelength, apparent speed and how often it changes at each pixel, and is
// weakened until none is finer, faster or quicker than the limits allow; last the light is pressed
// smoothly under the brightness cap of the region the pixel lies in (where notes appear, the rest of
// the promised view, the guard's margin, outside it), keeping its hue: the notes stand out by being
// brighter. Regions come from the pixel's place in the world seen from the player's eye, turned
// with the lanes (`lane_turn`), so every camera sees the same picture. One opaque pass, no textures,
// no depth or screen reads; a faint fixed dither keeps the dark gradients from banding.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// 0 heat throat, 1 nebula eye, 2 light veil, 3 warp shells.
uniform int style = 0;
// 0 round, 1 octagon, 2 lancet, 3 squircle (sight_line.gd SHAPES); its half width, height above
// and below `centre` in metres, and its corner.
uniform int shape = 0;
uniform vec3 centre = vec3(0.0, 7.6, -319.0);
uniform vec4 aperture = vec4(140.0, 140.0, 140.0, 0.0);
// The lanes' turn about the player in radians (positive to the left, seen from above).
uniform float lane_turn = 0.0;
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

// How far from `centre` the hole reaches at `angle`, in metres (sight_line.gd `aperture_radius`).
float aperture_radius(float angle) {
	float c = max(abs(cos(angle)), 0.00001);
	float s = sin(angle);
	float w = aperture.x;
	float h = s >= 0.0 ? aperture.y : aperture.z;
	float a = max(abs(s), 0.00001);
	if (shape == 1) {
		float cut = clamp(aperture.w, 0.0, 1.0) * min(w, h);
		return min(min(w / c, h / a), (w + h - cut) / (c + a));
	}
	if (shape == 2) {
		if (s <= 0.0) {
			return min(w / c, h / a);
		}
		float radius = max(aperture.w, 1.0) * w;
		float k = radius - w;
		float spring = aperture.y - sqrt(max(radius * radius - k * k, 0.0));
		float b = k * c - spring * s;
		float t = -b + sqrt(max(b * b - (k * k + spring * spring - radius * radius), 0.0));
		return t * s >= spring ? t : w / c;
	}
	if (shape == 3) {
		float n = max(aperture.w, 2.0);
		return 1.0 / pow(pow(c / w, n) + pow(a / h, n), 1.0 / n);
	}
	return 1.0 / sqrt((c / w) * (c / w) + (a / h) * (a / h));
}

void fragment() {
	// The pixel seen from the eye in the lanes' frame: regions and caps follow the lanes.
	vec3 straight = world - eye;
	float turn_c = cos(lane_turn);
	float turn_s = sin(lane_turn);
	vec3 from_eye = vec3(straight.x * turn_c - straight.z * turn_s, straight.y, straight.x * turn_s + straight.z * turn_c);
	float depth = max(-from_eye.z, 1.0);
	float yaw = degrees(atan(from_eye.x, depth));
	float pitch = degrees(atan(from_eye.y, depth));
	vec3 from_apex = from_eye - vec3(0.0, 0.0, 1.0);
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

	// Polar degrees about the portal's axis as the eye sees it (the disc lies square to the lanes),
	// and how far the hole's lip lies along the same ray.
	float centre_depth = max(eye.z - centre.z, 1.0);
	vec2 across = world.xy - centre.xy;
	float metres = length(across);
	float theta = atan(across.y, across.x);
	float reach = aperture_radius(theta);
	float rho = degrees(atan(metres, centre_depth));
	float rho_lip = degrees(atan(reach, centre_depth));
	float lnr = log(rho + 1.0);
	float swirl = radians(swirl_phase);
	float spin = radians(swirl_rate);
	float clear = smoothstep(streak_clear, streak_clear + 5.0, rho);
	// Past the guard: patterns at their full strength there, tamed inside it.
	float beyond = outside;

	// The light: a heart glowing deep inside, brightest on the axis, the throat about it a little
	// dimmer, rising across the last of the hole to the lip's glow.
	float heart = exp(-(rho * rho) / 45.0);
	float throat = cap_s * mix(0.62, 1.0, heart);
	float rise = smoothstep(0.55, 1.0, metres / max(reach, 0.001));
	throat = mix(throat, cap_out * 0.16, rise * rise);
	float shine = mix(0.6, 1.0, level);
	float halo = cap_out * level * exp(-max(rho_lip - rho, 0.0) / HALO);
	float base = max(shine * throat + halo * 0.6, 0.00005);
	float swell = 1.0 + mix(breath, breath_fast, beyond);

	// Rings of light receding into the throat and flowing out of it (`band_ln` apart in log
	// radius), and each style's own term; each term's value is -1..1, its amplitude tamed inside the
	// guard and fuller past it. `shade` (0..1) moves the colour between the style's two hues without
	// touching the light, so it shows the pattern as colour where the light may barely change.
	float band_ln = style == 3 ? 0.3 : (style == 2 ? 0.5 : 0.42);
	float lambda = (rho + 1.0) * band_ln;
	float ring_wave = crest(lnr / band_ln + twist * theta / 6.2832 - flow_phase, beyond);
	float rings = 2.0 * ring_wave - 1.0;
	float terms = (style == 1 || style == 2) ? 2.0 : 1.0;
	float pattern = rings * mix(tame(0.25, lambda, lambda * flow_rate, flow_rate, base, terms), 0.4, beyond);
	float shade = 0.5;
	if (style == 0) {
		// Heat rising: the throat's colour pales in the rings as they flow out.
		shade = mix(0.35, 0.65, ring_wave);
	} else if (style == 1) {
		// Two spiral arms of a nebula turning slowly and drifting out, each in its own light's hue.
		float wind = 4.5;
		float arm_lambda = 6.2832 * (rho + 1.0) / sqrt(4.0 + wind * wind);
		float arm_phase = 2.0 * theta - wind * lnr - 2.0 * swirl + 3.1416 * flow_phase;
		float arms = sin(arm_phase) * clear;
		float changes = 2.0 * swirl_rate / 360.0 + flow_rate * 0.5;
		pattern += arms * mix(tame(0.22, arm_lambda, rho * spin + arm_lambda * flow_rate * 0.5, changes, base, terms), 0.3, beyond);
		shade = 0.5 + 0.5 * sin(arm_phase) * smoothstep(1.0, 6.0, rho);
	} else if (style == 2) {
		// Curtains of light hanging and drifting sideways, one light's hue below and the other's above.
		float sway = swirl_phase * 0.5;
		float curtains = sin(6.2832 * (yaw - sway) / 9.0) * 0.6 + sin(6.2832 * (yaw + sway * 0.7) / 14.0 + 1.7) * 0.4;
		pattern += curtains * mix(tame(0.22, 9.0, swirl_rate * 0.5, swirl_rate * 0.5 / 9.0, base, terms), 0.2, beyond);
		shade = smoothstep(-0.9, 0.9, across.y / max(reach, 0.001)) * 0.8 + 0.1 + 0.1 * curtains;
	} else {
		// Shells rushing out, each its own hue, and streaks rushing out past the guard between them.
		float streaks = 2.0 * crest(24.0 * theta / 6.2832 + 0.1 * sin(5.0 * theta + swirl), 1.0) - 1.0;
		pattern += streaks * 0.15 * beyond;
		shade = ring_wave;
	}
	float flash = rim_flash * 0.35 * cap_out * level * exp(-max(rho_lip - rho, 0.0) / (HALO * 1.5)) * beyond;

	// The colour, always saturated: the style's two hues (its own, leant a quarter towards the
	// lights', so each portal keeps its own colours whatever the map's), paler in the very heart as
	// hot things are, and turning to the lip's own pale hue only at its peak.
	vec3 one;
	vec3 two;
	vec3 lip_hue;
	if (style == 0) {
		one = deep(mix(hue(vec3(1.0, 0.32, 0.04)), tinted(core, vec3(1.0, 0.32, 0.04)), 0.25));
		two = deep(mix(hue(vec3(1.0, 0.07, 0.02)), tinted(rim, vec3(1.0, 0.07, 0.02)), 0.25));
		lip_hue = hue(vec3(1.0, 0.72, 0.38));
	} else if (style == 1) {
		one = deep(mix(hue(vec3(0.5, 0.12, 1.0)), tinted(core, vec3(0.5, 0.12, 1.0)), 0.3));
		two = deep(mix(hue(vec3(0.08, 0.7, 0.9)), tinted(rim, vec3(0.08, 0.7, 0.9)), 0.3));
		lip_hue = hue(vec3(1.0, 0.8, 0.45));
	} else if (style == 2) {
		one = deep(mix(hue(vec3(0.15, 0.3, 1.0)), tinted(core, vec3(0.15, 0.3, 1.0)), 0.3));
		two = deep(mix(hue(vec3(1.0, 0.3, 0.65)), tinted(rim, vec3(1.0, 0.3, 0.65)), 0.3));
		lip_hue = hue(vec3(1.0, 0.62, 0.85));
	} else {
		one = deep(mix(hue(vec3(0.1, 0.8, 1.0)), tinted(core, vec3(0.1, 0.8, 1.0)), 0.25));
		two = deep(mix(hue(vec3(0.35, 0.28, 1.0)), tinted(rim, vec3(0.35, 0.28, 1.0)), 0.25));
		lip_hue = hue(vec3(0.6, 1.0, 0.88));
	}
	vec3 tint = hue(mix(one, two, clamp(shade, 0.0, 1.0)));
	tint = mix(hue(mix(vec3(1.0), tint, 0.7)), tint, smoothstep(0.0, 6.0, rho));
	lip_hue = hue(mix(lip_hue, hue(rim), 0.2));
	float light = base * swell * max(1.0 + pattern, 0.0) + flash;
	tint = mix(tint, lip_hue, smoothstep(rho_lip - 2.5, rho_lip, rho) * smoothstep(0.25, 0.6, light));
	// Pressed smoothly under the cap: unchanged well below it, never reaching it.
	float x = light / max(cap, 0.00001);
	light = cap * x / pow(1.0 + x * x * x * x, 0.25);
	light *= 1.0 - 0.05 * hash(FRAGCOORD.xy);
	// Held under the world's glow threshold (1) near the guard, as kind.gdshaderinc `kind_bloom`
	// holds the lamps: a saturated colour at the rim's cap has a channel past 1, and the glow would
	// carry it into the view.
	vec3 shown = tint * light;
	float most = mix(0.95, 1.0e6, smoothstep(6.0, 12.0, g_out));
	float top = max(shown.r, max(shown.g, shown.b));
	ALBEDO = top > most ? shown * (most / top) : shown;
}
