shader_type spatial;
render_mode diffuse_burley;
// A trodden floor: polished along the ways people walk, dull and dusty beside them.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float way = smoothstep(0.40, 0.62, fbm(w.xz * 0.55 + 2.0));
	o.g *= mix(1.05, 0.62, way);
	a *= mix(1.0, 0.86, way);
	n.y += (vnoise(vec2(m.x * 9.0, m.y * 220.0)) - 0.5) * 0.25 * near * (1.0 - 0.6 * way);
}
#include "surface.gdshaderinc"
