// A map's video on its screen (game/cinema/screen.gd): planar YUV 4:2:0 frames from ffmpeg, BT.709
// limited range, turned into colour here; the map's colour correction and vignette (maps/cinema.gd)
// and the screen's fade. Premultiplied alpha draws it two ways: `blend` 1 lays the video over what is
// behind it as a screen blend would, dark parts letting the world through (the Cinema mod's soft
// additive blending), with alpha taken from the brightest channel; `blend` 0 is opaque.
shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, fog_disabled, depth_draw_never, shadows_disabled;

// Mipmapped (game/cinema/decoder.gd): a screen far away shrinks the frame, which shimmers without.
uniform sampler2D plane_y : filter_linear_mipmap, repeat_disable;
uniform sampler2D plane_u : filter_linear_mipmap, repeat_disable;
uniform sampler2D plane_v : filter_linear_mipmap, repeat_disable;
uniform float level = 0.0;
uniform float blend = 1.0;
uniform float bloom = 1.0;
uniform float brightness = 1.0;
uniform float contrast = 1.0;
uniform float saturation = 1.0;
uniform float hue = 0.0;
uniform float exposure = 1.0;
uniform float gamma = 1.0;
uniform bool vignette_elliptical = false;
uniform float vignette_radius = 1.0;
uniform float vignette_softness = 0.005;

// How far over 1.0 a white pixel goes at bloom 1, so the world's glow (threshold 1.0) halos it.
const float BLOOM_GAIN = 0.35;

vec3 yuv_to_rgb(vec3 yuv) {
	float y = (yuv.x - 16.0 / 255.0) * (255.0 / 219.0);
	float cb = (yuv.y - 128.0 / 255.0) * (255.0 / 224.0);
	float cr = (yuv.z - 128.0 / 255.0) * (255.0 / 224.0);
	return clamp(vec3(y + 1.5748 * cr, y - 0.1873 * cb - 0.4681 * cr, y + 1.8556 * cb), 0.0, 1.0);
}

// Rotates the hue about the grey axis (Rodrigues' formula).
vec3 turn_hue(vec3 c, float degrees) {
	float a = radians(degrees);
	vec3 k = vec3(0.57735);
	float cosa = cos(a);
	return c * cosa + cross(k, c) * sin(a) + k * dot(k, c) * (1.0 - cosa);
}

vec3 to_linear(vec3 c) {
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), c));
}

float vignette(vec2 uv) {
	vec2 p = abs(uv * 2.0 - 1.0);
	float d;
	if (vignette_elliptical) {
		// Radius 0 is an ellipse; up to 1 the corners round less and less.
		vec2 q = max(p - vec2(vignette_radius), 0.0) / max(1.0 - vignette_radius, 1e-4);
		d = vignette_radius >= 0.9999 ? max(p.x, p.y) : length(q);
		return 1.0 - smoothstep(1.0 - vignette_softness, 1.0, d);
	}
	d = max(p.x, p.y);
	return 1.0 - smoothstep(vignette_radius - vignette_softness, vignette_radius, d);
}

void fragment() {
	vec3 c = yuv_to_rgb(vec3(texture(plane_y, UV).r, texture(plane_u, UV).r, texture(plane_v, UV).r));
	c = turn_hue(c, hue);
	float grey = dot(c, vec3(0.2126, 0.7152, 0.0722));
	c = mix(vec3(grey), c, saturation);
	c = (c - 0.5) * contrast + 0.5;
	c = max(c * brightness, 0.0);
	c = pow(c, vec3(1.0 / max(gamma, 1e-3)));
	vec3 lin = to_linear(clamp(c, 0.0, 1.0)) * exposure;
	float lum = dot(lin, vec3(0.2126, 0.7152, 0.0722));
	lin *= 1.0 + bloom * BLOOM_GAIN * smoothstep(0.6, 1.0, lum);
	float shown = level * vignette(UV);
	vec3 premul = lin * shown;
	ALBEDO = premul;
	ALPHA = mix(shown, min(max(premul.r, max(premul.g, premul.b)), shown), blend);
}
