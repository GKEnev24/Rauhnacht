shader_type spatial;
render_mode diffuse_burley;
// Hemp rope: twisted strands with loose hairs that stand off and catch the light.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float hair = vnoise(vec2((m.x + m.y) * 900.0, (m.x - m.y) * 90.0));
	a *= 0.75 + 0.5 * hair;
	a = mix(a, a * vec3(0.5, 0.47, 0.44), smoothstep(0.5, 0.75, fbm(m * 9.0)));
	n += (hair - 0.5) * 0.5 * near;
}
#include "surface.gdshaderinc"
