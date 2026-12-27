shader_type spatial;
render_mode cull_disabled;
// The dog's hair: the hide drawn over and over, each time a little further out, and of each layer only the hairs are left.
#include "dog.gdshaderinc"

void fragment() {
	vec2 id;
	float off;
	float tall = strands(id, off);
	if (shell > tall || off > 0.64 * (1.0 - 0.92 * shell / tall)) discard;
	vec4 made = texture(paint_c, UV);
	if (bare(made.rgb) > 0.35) discard;
	float band = hash12(id + 51.0) * 0.6 + 0.4 * vnoise(vec2(at.z * 300.0, at.y * 300.0 + at.x * 200.0));
	vec3 c = dye(made, band);
	float clump = fbm(vec2(at.z * 13.0, at.y * 11.0 + at.x * 7.0));
	c *= mix(0.38, 1.12, smoothstep(0.0, 0.85, shell / tall)) * (0.82 + 0.36 * clump);
	float white = snow * smoothstep(0.72, 1.0, up) * 0.7 * smoothstep(0.55, 0.85, clump + shell * 0.30);
	ALBEDO = mix(c, vec3(0.62, 0.66, 0.72), white);
	ROUGHNESS = 0.62;
	SPECULAR = 0.32;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	RIM = 0.22;
	RIM_TINT = 0.75;
}
