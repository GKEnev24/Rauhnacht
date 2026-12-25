shader_type spatial;
render_mode diffuse_burley;
// Homespun: thick and thin threads by turns, faded along the folds.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float warp = vnoise(vec2(m.x * 640.0, m.y * 14.0)), weft = vnoise(vec2(m.x * 14.0, m.y * 640.0));
	a *= 0.78 + 0.22 * warp + 0.22 * weft;
	a = mix(a, vec3(dot(a, vec3(0.333))) * 1.2, 0.35 * smoothstep(0.45, 0.7, fbm(m * 2.4)));
	n += (vec2(warp, weft) - 0.5) * 0.30 * near;
}
#include "surface.gdshaderinc"
