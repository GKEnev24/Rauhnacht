shader_type spatial;
render_mode diffuse_burley;
// Boards in a mine: splintered by barrows, with ore dust ground into them.
#define NEAR_FADE
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float dust = smoothstep(0.45, 0.70, fbm(m * vec2(1.6, 0.6) + 8.0));
	a = mix(a, vec3(0.11, 0.12, 0.13), dust * 0.55);
	o.g = mix(o.g, 0.55, dust * step(0.80, hash12(floor(m * 420.0))) * near);
	n.x += (vnoise(vec2(m.x * 160.0, m.y * 2.0)) - 0.5) * 0.7 * near;
}
#include "surface.gdshaderinc"
