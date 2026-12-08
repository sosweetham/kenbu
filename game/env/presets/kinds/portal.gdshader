// An environment preset's portal: the still disc filling the hole of the machine at the far end of
// the lanes, the throat of light the notes seem to come out of (game/env/presets/sight_line.gd).
// Seen from the eye it is a lit tunnel: a calm, deep colour in its middle where the notes appear,
// its light rising smoothly and its colour brightening outwards to the style's own, to a glowing lip
// where the machine's rims begin, with no darker ring and nothing mottled anywhere. Its pattern
// (rings of light flowing out, wound into spiral arms or scalloped into petals) lives only in the
// hole's outer band, round the place notes appear. `style` chooses its colours and pattern and how
// they lean to two light types, `shape` and `aperture` the outline of its hole (sight_line.gd
// `aperture_radius`); game/env/presets/gltf_preset.gd feeds every value it reads, eased, each frame.
//
// Inside the view down the lanes the shader holds itself to sight_line.gd's limits, which
// gltf_preset.gd writes here from that script (their defaults below are the same numbers). Every
// pattern is given its wavelength, apparent speed and how often it changes at each pixel, and is
// weakened until none is finer, faster or quicker than the limits allow. The light is a share of a
// cap that changes smoothly and follows the hole, not the limits' boxes: where notes appear's over
// a wide round region about them (its colour also held there to the limit's saturation), easing
// out to the promised view's, and the rim's only on the lip; last it is pressed smoothly under that
// cap. No box of the limits' regions shows. Regions come from the pixel's place in the world seen
// from the player's eye, turned with the lanes (`lane_turn`), so every camera sees the same
// picture, and where the lanes turn away the portal fades into the sky's colour as the scenery
// does. One opaque pass, no textures, no depth or screen reads; a still dither of under one 8-bit
// step keeps its long gradients from banding.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled;

// 0 furnace rings, 1 nebula eye, 2 rose window, 3 warp rings.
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
uniform float cap_s = 0.150;
uniform float cap_s_rest = 0.150;
uniform float cap_n = 0.260;
uniform float cap_g = 0.340;
uniform float cap_out = 0.60;
uniform float wavelength = 4.0;
uniform float speed = 4.0;
uniform float pattern_share = 0.25;
uniform float streak_clear = 7.0;
uniform float rate = 0.10;
uniform float gradient = 0.035;
uniform vec3 eye = vec3(0.0, 1.7, 0.0);
uniform vec3 apex = vec3(0.0, 1.7, 1.0);
// The guard's sides, top and bottom (metres a metre), the promised view's and where notes appear
// (degrees either side, up, down).
uniform vec3 guard = vec3(0.354, 0.277, 0.24);
uniform vec3 view = vec3(18.0, 14.0, 12.0);
uniform vec3 spawn = vec3(8.0, 5.0, 9.0);

// The lanes' turn fading it into the sky's colour (kind.gdshaderinc, game/world.gd).
uniform float lane_mask = 0.0;
uniform vec3 lane_haze = vec3(0.012, 0.012, 0.018);
uniform vec3 lane_zenith = vec3(0.001, 0.001, 0.003);
uniform vec3 lane_glow = vec3(0.0);

#include "res://game/env/presets/kinds/lane_end.gdshaderinc"

const float LANE_FEATHER = 12.0;

varying vec3 world;

// How fast (degrees) the lip's glow fades inwards; how many degrees inside the lip the cap rises to
// the rim's; how many degrees round where notes appear the cap eases to the view's and the colour to
// its full saturation, and how saturated (linear: about half as shown) it may be there; the cap at
// the middle of where notes appear as a share of theirs; the light as a share of its cap; where
// (share of the lip's radius) the outer band begins and how deep its pattern may run; how far each
// style's hues turn towards the lights'.
const float HALO = 1.5;
const float LIP = 0.4;
const float SPAWN_FEATHER = 8.0;
const float NOTES_SATURATION = 0.76;
const float MIDDLE = 0.96;
const float RIM_SHARE = 0.96;
const float BAND = 0.6;
const float BAND_DEPTH = 0.25;
const float TINT = 0.08;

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

// `c` (luminance 1) mixed towards white, keeping its luminance, until its saturation is at most `most`.
vec3 held(vec3 c, float most) {
	float top = max(max(c.r, c.g), c.b);
	float low = min(min(c.r, c.g), c.b);
	float k = most / max(top - low + most * (1.0 - top), 0.0001);
	return mix(vec3(1.0), c, clamp(k, 0.0, 1.0));
}

// 1 where a point `from_apex` (in the lanes' frame, from sight_line.gd APEX) stands clear of the
// turned view down the lanes, 0 deep in it, as kind.gdshaderinc `kind_lane`; 1 while they are straight.
float lane_clear(vec3 from_apex) {
	if (lane_mask < 0.5) {
		return 1.0;
	}
	float d = max(-from_apex.z, 1.0);
	float p = degrees(atan(from_apex.y, d));
	vec3 g = degrees(atan(guard));
	vec2 past = vec2(degrees(atan(abs(from_apex.x), d)) - g.x, max(p - g.y, -g.z - p));
	return smoothstep(0.0, LANE_FEATHER, length(max(past, vec2(0.0))) + min(max(past.x, past.y), 0.0));
}

// `own` (any brightness) at luminance 1, its hue turned TINT of the way round the colour wheel
// towards light colour `light`'s (not at all as far as that is grey), its saturation kept, so the
// lean never greys it.
vec3 leaned(vec3 own, vec3 light) {
	vec3 a = max(own, vec3(0.0));
	vec3 b = max(light, vec3(0.0));
	vec4 p = b.g < b.b ? vec4(b.bg, -1.0, 2.0 / 3.0) : vec4(b.gb, 0.0, -1.0 / 3.0);
	vec4 q = b.r < p.x ? vec4(p.xyw, b.r) : vec4(b.r, p.yzx);
	float chroma = q.x - min(q.w, q.y);
	float light_h = abs(q.z + (q.w - q.y) / (6.0 * chroma + 1.0e-6));
	float light_s = chroma / (q.x + 1.0e-6);
	p = a.g < a.b ? vec4(a.bg, -1.0, 2.0 / 3.0) : vec4(a.gb, 0.0, -1.0 / 3.0);
	q = a.r < p.x ? vec4(p.xyw, a.r) : vec4(a.r, p.yzx);
	chroma = q.x - min(q.w, q.y);
	float h = abs(q.z + (q.w - q.y) / (6.0 * chroma + 1.0e-6));
	float s = chroma / (q.x + 1.0e-6);
	float turn = light_h - h;
	turn -= round(turn);
	h = fract(h + turn * TINT * smoothstep(0.3, 0.75, light_s));
	vec3 rgb = clamp(abs(fract(vec3(h) + vec3(1.0, 2.0 / 3.0, 1.0 / 3.0)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	return hue(mix(vec3(1.0), rgb, s));
}

// Colours `a` and `b` (any brightness) blended at equal peak channel, at luminance 1, so a deep blue
// and a bright amber meet through the hues between them rather than one swamping the other.
vec3 blend(vec3 a, vec3 b, float t) {
	vec3 x = max(a, vec3(0.0)) / max(max(a.r, max(a.g, a.b)), 0.0001);
	vec3 y = max(b, vec3(0.0)) / max(max(b.r, max(b.g, b.b)), 0.0001);
	return hue(mix(x, y, t));
}

float srgb(float c) {
	return c <= 0.0031308 ? c * 12.92 : 1.055 * pow(c, 1.0 / 2.4) - 0.055;
}

float linear(float c) {
	return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4);
}

// Linear `c` moved `noise` (-1..1) 8-bit steps as shown.
vec3 dithered(vec3 c, float noise) {
	vec3 out_c;
	for (int k = 0; k < 3; k++) {
		out_c[k] = linear(max(srgb(max(c[k], 0.0)) + noise / 255.0, 0.0));
	}
	return out_c;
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
	// Degrees outside the promised view and the guard (negative inside), and outside the ellipse
	// round where notes appear (the box's corners on it).
	float n_out = max(abs(yaw) - view.x, max(pitch - view.y, -view.z - pitch));
	float g_out = max(degrees(atan(abs(from_apex.x), guard_depth)) - guard_deg.x,
		max(guard_pitch - guard_deg.y, -guard_deg.z - guard_pitch));
	vec2 spawn_axes = vec2(spawn.x, (spawn.y + spawn.z) * 0.5) * 1.4142;
	vec2 spawn_at = vec2(yaw, pitch - (spawn.y - spawn.z) * 0.5) / spawn_axes;
	float s_out = (length(spawn_at) - 1.0) * min(spawn_axes.x, spawn_axes.y);
	float notes = 1.0 - smoothstep(0.0, SPAWN_FEATHER, s_out);

	// Polar degrees about the portal's axis as the eye sees it (the disc lies square to the lanes),
	// how far the hole's lip lies along the same ray, and the share of it reached (`u`).
	float centre_depth = max(eye.z - centre.z, 1.0);
	vec2 across = world.xy - centre.xy;
	float metres = length(across);
	float theta = atan(across.y, across.x);
	float reach = aperture_radius(theta);
	float rho = degrees(atan(metres, centre_depth));
	float rho_lip = degrees(atan(reach, centre_depth));
	float to_lip = max(rho_lip - rho, 0.0);
	float u = clamp(rho / max(rho_lip, 0.001), 0.0, 1.0);
	float lnr = log(rho + 1.0);
	float swirl = radians(swirl_phase);
	float spin = radians(swirl_rate);

	// The cap, changing smoothly: where notes appear's round them, a little lower at their middle
	// (and lower still, with the whole throat, for dark note colours), easing to the view's out to
	// the lip, and the rim's only across the last LIP degrees before the lip, which a fitted hole
	// (tools/env_presets.gd `_fit_aperture`) keeps outside the guard. Whatever the hole, the view's
	// and the guard's caps still hold.
	float dim = clamp(cap_s / max(cap_s_rest, 0.00001), 0.0, 1.0);
	float cap = cap_s * mix(MIDDLE, 1.0, smoothstep(0.0, 1.0, length(spawn_at)));
	cap = mix(cap, cap_n * dim, smoothstep(0.0, SPAWN_FEATHER, s_out));
	float lip = 1.0 - smoothstep(0.0, LIP, to_lip);
	cap = mix(cap, cap_out, lip);
	if (g_out < 0.0) {
		cap = min(cap, cap_g);
	}
	if (n_out < 0.0) {
		cap = min(cap, cap_n);
	}

	// The light: a share of the cap, so rising smoothly from the calm middle outwards as light down
	// a lit tunnel, and the lip's own glow.
	float shine = mix(0.75, 1.0, level);
	float base = max(cap * RIM_SHARE * shine, 0.00005);
	float halo = cap_out * level * exp(-to_lip / HALO) * 0.6;
	float swell = 1.0 + mix(breath, breath_fast, lip);

	// The outer band's pattern, gone round where notes appear and well clear of the axis: rings of
	// light flowing out to the lip, as down a tunnel, that only ever add to the throat's light so it
	// never darkens, their amplitude tamed everywhere in the hole as the view's limits ask (so it
	// is the same all round). `pattern` is the light the crests add as a share of the throat's,
	// `shade` (0..1) moves the colour towards the band's second hue, which shows them most.
	float band = smoothstep(BAND, BAND + 0.25, u) * smoothstep(0.0, 4.0, s_out) * smoothstep(streak_clear, streak_clear + 5.0, rho);
	float band_ln = style == 3 ? 0.3 : 0.36;
	float lambda = (rho + 1.0) * band_ln;
	float phase = lnr / band_ln + twist * theta / 6.2832 - flow_phase;
	float changes = flow_rate;
	float v = lambda * flow_rate;
	if (style == 1) {
		// Orrery: the rings wound into three spiral arms turning slowly, a nebula's eye.
		phase += 3.0 * (theta - swirl) / 6.2832;
		changes += 3.0 * swirl_rate / 360.0;
		v += rho * spin;
	}
	float rings = 0.5 + 0.5 * sin(6.2832 * phase);
	// A crest of share a peak to peak is a wave of a / 2 either way.
	float pattern = rings * 2.0 * tame(BAND_DEPTH, lambda, v, changes, base, 2.0);
	float shade = smoothstep(0.3, 0.8, rings);
	if (style == 2) {
		// Nave: a rose window's sixteen petals scalloping the rings, turning slowly.
		float petal_lambda = 6.2832 * (rho + 1.0) / 16.0;
		float petals = 0.5 + 0.5 * cos(16.0 * theta - swirl);
		pattern += petals * 2.0 * tame(BAND_DEPTH, petal_lambda, rho * spin, swirl_rate * 16.0 / 360.0, base, 2.0);
	}
	pattern *= band;
	shade *= band;
	float flash = rim_flash * 0.35 * cap_out * level * exp(-to_lip / (HALO * 1.5)) * lip;

	// The colour: each style's own hues (turned a little towards the lights', their saturation
	// kept, so each portal keeps its own colours whatever the map's): a deep hue in the middle that
	// stays clean when dim (rose, indigo, violet, cobalt; amber and gold turn brown there), the
	// style's bright hue outwards, the band's rings in its second hue, held to a low saturation
	// round where notes appear so a note never sits on its own colour, and turning to the lip's own
	// pale hue only at its peak.
	vec3 deep;
	vec3 one;
	vec3 two;
	vec3 lip_hue;
	if (style == 0) {
		deep = leaned(vec3(1.0, 0.1, 0.3), core);
		one = leaned(vec3(1.0, 0.17, 0.0), core);
		two = leaned(vec3(1.0, 0.32, 0.0), rim);
		lip_hue = vec3(1.0, 0.86, 0.62);
	} else if (style == 1) {
		deep = leaned(vec3(0.36, 0.3, 1.0), core);
		one = leaned(vec3(0.04, 0.8, 0.72), core);
		two = leaned(vec3(1.0, 0.48, 0.02), rim);
		lip_hue = vec3(1.0, 0.88, 0.6);
	} else if (style == 2) {
		deep = leaned(vec3(0.56, 0.28, 1.0), core);
		one = leaned(vec3(1.0, 0.3, 0.58), core);
		two = leaned(vec3(0.36, 0.45, 1.0), rim);
		lip_hue = vec3(1.0, 0.76, 0.88);
	} else {
		deep = leaned(vec3(0.14, 0.36, 1.0), core);
		one = leaned(vec3(0.04, 0.78, 1.0), core);
		two = leaned(vec3(0.1, 0.36, 1.0), rim);
		lip_hue = vec3(0.8, 1.0, 1.0);
	}
	vec3 tint = blend(deep, one, smoothstep(0.0, 0.9, u));
	tint = blend(tint, two, clamp(shade, 0.0, 1.0));
	tint = mix(tint, held(tint, NOTES_SATURATION), notes);
	lip_hue = hue(mix(hue(lip_hue), hue(rim), 0.2));
	float light = (base * (1.0 + pattern) + halo) * swell + flash;
	tint = mix(tint, lip_hue, smoothstep(rho_lip - 2.5, rho_lip, rho) * smoothstep(0.25, 0.6, light));
	// Pressed smoothly under the cap: unchanged well below it, never reaching it.
	float x = light / max(cap, 0.00001);
	float x4 = x * x * x * x;
	light = cap * x / pow(1.0 + x4 * x4, 0.125);
	// Held under the world's glow threshold (1) near the guard, as kind.gdshaderinc `kind_bloom`
	// holds the lamps: a saturated colour at the rim's cap has a channel past 1, and the glow would
	// carry it into the view. It is paled towards white, keeping its light, rather than dimmed, so
	// the band's hues passing never move the light; past the light of white at that level it dims.
	vec3 shown = tint * light;
	float most = mix(0.95, 1.0e6, smoothstep(6.0, 12.0, g_out));
	float top = max(shown.r, max(shown.g, shown.b));
	if (top > most) {
		float grey = min(light, most);
		shown = mix(vec3(grey), shown * (grey / max(light, 0.00001)), clamp((most - grey) / max(top * grey / max(light, 0.00001) - grey, 0.00001), 0.0, 1.0));
	}
	// A still dither of under one 8-bit step of the colour shown (triangular, so its mean is the
	// colour itself) keeps the throat's long, shallow gradients from banding.
	shown = dithered(shown, hash(FRAGCOORD.xy) + hash(FRAGCOORD.xy + vec2(37.0, 17.0)) - 1.0);
	// Where the lanes have turned away from it, it fades into the sky's colour there with the
	// scenery (kind.gdshaderinc).
	ALBEDO = mix(lane_end(world - eye, lane_turn, lane_haze, lane_zenith, lane_glow), shown, lane_clear(from_apex));
}
