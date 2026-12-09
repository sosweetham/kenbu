// The player's stand and the runway deck in front of it: dark slabs raised above the ground, whose
// top edges carry a thin line of the ground lights' glow so their outline reads against the drop.
// The mesh is a BoxMesh `size` across, centred on its node (game/world.gd `_build_stand`).
shader_type spatial;
render_mode unshaded;

uniform vec3 size = vec3(1.0);
uniform vec3 base : source_color = vec3(0.01, 0.012, 0.03);
uniform vec3 line : source_color = vec3(0.03, 0.04, 0.12);
uniform vec4 ground : source_color = vec4(0.0);
// Which top edges carry a rim: x the left and right sides, y the near and far ends.
uniform vec2 rims = vec2(1.0, 1.0);
uniform float rim_width = 0.03;
// Metres between the top's seams across and along.
uniform vec2 seam = vec2(0.6, 1.2);

varying vec3 local;
varying vec3 normal_local;

void vertex() {
	local = VERTEX;
	normal_local = NORMAL;
}

void fragment() {
	vec3 glow = ground.rgb * ground.a;
	vec2 half_size = size.xz * 0.5;
	vec2 to_edge = half_size - abs(local.xz);
	float top = step(0.5, normal_local.y);
	// On the sides, the distance down from the top edge.
	float below = size.y * 0.5 - local.y;
	vec2 near = to_edge / max(rim_width, 0.001);
	float rim_top = max(rims.x * (1.0 - smoothstep(0.0, 1.0, near.x)), rims.y * (1.0 - smoothstep(0.0, 1.0, near.y)));
	float rim_side = 1.0 - smoothstep(0.0, rim_width * 2.0, below);
	float rim = mix(rim_side, rim_top, top);
	vec3 rim_color = line * 3.0 + glow * 0.9;
	// The top carries faint seams a lane apart, so it reads as a surface underfoot; the sides catch a
	// little of the line colour under the rim and fall off into the dark below, so the slab reads as
	// standing over a drop.
	vec2 seam_at = abs(fract(local.xz / seam + 0.5) - 0.5) * seam;
	vec2 seam_w = max(fwidth(local.xz), vec2(0.0001));
	vec2 seams = (1.0 - min(seam_at / (seam_w * 1.5), 1.0)) * clamp(0.02 / seam_w, 0.0, 1.0);
	// The top is a lit deck, lighter than the ground far below, which has the grid.
	vec3 top_face = base + line * 0.25 + glow * 0.04 + (line * 0.5 + glow * 0.1) * max(seams.x, seams.y);
	// Each upright edge carries a line that fades down the drop, so a tall stand reads as a column
	// over open space from the eyes and from behind.
	float across = abs(normal_local.x) > 0.5 ? to_edge.y : to_edge.x;
	float edge = (1.0 - smoothstep(0.0, rim_width * 2.0, across)) * exp(-below * 0.12);
	vec3 side_face = base * 0.8 + line * (0.7 * exp(-below * 1.5) + 0.25 * exp(-below * 0.2));
	ALBEDO = mix(side_face + rim_color * 0.8 * edge, top_face, top) + rim_color * rim;
}
