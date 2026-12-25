shader_type spatial;
// Openings into the dark: black, but for a breath of cold that moves far inside.
#include "common.gdshaderinc"

void fragment() {
	vec2 q = SCREEN_UV * vec2(7.0, 4.0) + VERTEX.xy * 0.15;
	float air = fbm(q + vec2(TIME * 0.05, -TIME * 0.03));
	ALBEDO = vec3(0.004, 0.005, 0.008) + vec3(0.006, 0.008, 0.012) * smoothstep(0.45, 0.8, air);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
