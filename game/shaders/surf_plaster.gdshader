shader_type spatial;
render_mode diffuse_burley;
// Lime plaster put on with a trowel: broad strokes, hair cracks, and dust where it has lost its skin.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float stroke = fbm(vec2(m.x * 2.1 + m.y, m.y * 6.0));
	n += (vec2(stroke, fbm(m * 5.0 + 8.0)) - 0.5) * 0.22;
	float crack = pow(1.0 - abs(fbm(m * 2.6 + 4.0) * 2.0 - 1.0), 40.0) * smoothstep(0.45, 0.65, fbm(m * 0.6 + 20.0));
	a *= (0.90 + 0.2 * stroke) * (1.0 - 0.55 * crack * near);
}
#include "surface.gdshaderinc"
