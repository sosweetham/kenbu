// One piece of a cut note or link: the whole body (note.gdshader's look) clipped to one side of the
// cut, keeping what lies at dot(local.xy, clip.xy) >= clip.z. Through the open cut the body's inside
// shows, drawn as the glowing cut face, so the face always fits the cross-section exactly whatever
// the cut's angle and offset. A Chroma colour (`chroma`, alpha 0 for none) replaces `tint`.
shader_type spatial;
render_mode unshaded, cull_disabled;

uniform vec4 tint : source_color = vec4(1.0);
uniform float spawn_z = -1000.0;
uniform float flare_length = 7.0;
uniform float face_energy = 2.2;
uniform float face_wash = 0.5;
instance uniform vec4 chroma : source_color = vec4(0.0);
instance uniform vec3 clip = vec3(0.0);

varying float flare;
varying vec3 local;

void vertex() {
	local = VERTEX;
	flare = clamp((flare_length - (MODEL_MATRIX[3].z - spawn_z)) / flare_length, 0.0, 1.0);
}

void fragment() {
	if (dot(local.xy, clip.xy) < clip.z) {
		discard;
	}
	vec3 base = chroma.a > 0.0 ? chroma.rgb : tint.rgb;
	if (!FRONT_FACING) {
		ALBEDO = mix(base, vec3(1.0), face_wash) * face_energy;
	} else {
		vec3 n = normalize(NORMAL);
		float facing = clamp(dot(n, normalize(VIEW)), 0.0, 1.0);
		float lit = 0.5 + 0.5 * dot(n, normalize(vec3(0.25, 0.85, 0.45)));
		vec3 col = base * (0.2 + 0.5 * lit);
		col += mix(base, vec3(1.0), 0.25) * pow(1.0 - facing, 2.0) * 1.2;
		col += mix(base, vec3(1.0), 0.5) * flare * flare * 1.6;
		ALBEDO = col;
	}
}
