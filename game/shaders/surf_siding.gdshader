shader_type spatial;
render_mode diffuse_burley;
// Larch boards on a weather wall: grey where the rain reaches, red-brown under the nail heads and in the knots.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float fibre = vnoise(vec2(m.x * 7.0, m.y * 260.0));
	a *= 1.0 + (fibre - 0.5) * 0.35 * near;
	a = mix(a, vec3(dot(a, vec3(0.333))) * vec3(1.04, 1.02, 0.98), 0.55 * smoothstep(0.35, 0.65, fbm(m * vec2(0.5, 1.6))));
	n.y += (fibre - 0.5) * 0.35 * near;
}
#include "surface.gdshaderinc"
