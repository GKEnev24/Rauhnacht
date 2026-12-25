shader_type spatial;
render_mode diffuse_burley;
// The cut end of a log: rings round a heart, and cracks that run out from it.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	vec2 c = fract(m / 0.6) - 0.5;
	float r = length(c) + (fbm(m * 6.0) - 0.5) * 0.05, ring = 0.5 + 0.5 * sin(r * 420.0);
	float ray = smoothstep(0.90, 0.97, vnoise(vec2(atan(c.y, c.x) * 9.0, 3.0))) * smoothstep(0.02, 0.12, r);
	a *= (0.80 + 0.30 * ring) * (1.0 - 0.6 * ray);
	o.g = 0.95;
}
#include "surface.gdshaderinc"
