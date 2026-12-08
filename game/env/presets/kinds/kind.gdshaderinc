// What every environment preset kind shares (game/env/presets/gltf_preset.gd). Each instance of a
// preset's MultiMesh carries its light in INSTANCE_CUSTOM: rgb the linear light it gives off,
// already its colour times its brightness, so above 1 it blooms through the world's glow.
//
// `far` (an instance uniform, as game/env/moon.gdshader's) is 1 on a centrepiece a Chroma map hangs
// past the camera's far plane (game/chroma/stage.gd): far vertices are drawn nearer along their own
// sight line, so they keep their place on screen and their order in depth, with no depth written
// per pixel.
instance uniform float far = 0.0;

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

// Fades additive light with distance as the world's depth fog fades surfaces.
float kind_fog(float distance, float fog_end) {
	return 1.0 - smoothstep(fog_end * 0.45, fog_end * 1.4, distance);
}
