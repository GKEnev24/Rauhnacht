shader_type spatial;
render_mode diffuse_burley;
// Birch bark: white paper with black lines across it, peeling in thin rolls.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float dash = smoothstep(0.70, 0.78, vnoise(vec2(m.x * 7.0, m.y * 52.0))), scar = smoothstep(0.70, 0.80, fbm(m * vec2(3.0, 2.0) + 2.0));
	vec3 paper = vec3(0.52, 0.50, 0.46) * (0.8 + 0.4 * fbm(m * 9.0));
	a = mix(mix(paper, a * 0.5, scar), vec3(0.030, 0.027, 0.025), dash * 0.85);
	n.y += (vnoise(vec2(m.x * 5.0, m.y * 70.0)) - 0.5) * 0.4 * near;
}
#include "surface.gdshaderinc"
