shader_type spatial;
render_mode diffuse_burley;
// Dressed blocks: the comb of the mason's chisel runs slanting over every face.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float comb = vnoise(vec2((m.x + m.y * 0.6) * 130.0, (m.y - m.x * 0.6) * 5.0));
	n += vec2(1.0, 0.6) * (comb - 0.5) * 0.50 * near;
	a *= 0.92 + 0.16 * comb * near;
	a *= mix(vec3(1.0), vec3(0.66, 0.62, 0.56), smoothstep(0.55, 0.75, fbm(m * 0.9 + 15.0)) * 0.7);
}
#include "surface.gdshaderinc"
