shader_type spatial;
render_mode diffuse_burley;
// Spruce bark: scales that curl at their edges, resin in the cracks, green on the weather side.
#define OWN
#include "common.gdshaderinc"

void own(inout vec3 a, inout vec2 n, inout vec3 o, inout float metal_, vec2 m, vec3 w, float near) {
	float scale_ = vnoise(m * vec2(34.0, 15.0));
	n += (vec2(scale_, vnoise(m * vec2(34.0, 15.0) + 50.0)) - 0.5) * 0.6 * near;
	a = mix(a, a * vec3(0.62, 0.86, 0.46), smoothstep(0.50, 0.75, fbm(m * vec2(2.0, 0.7))) * 0.45);
	float resin = smoothstep(0.84, 0.90, vnoise(m * vec2(22.0, 3.0) + 13.0));
	a = mix(a, vec3(0.30, 0.20, 0.08), resin * 0.5 * near);
	o.g *= 1.0 - 0.6 * resin * near;
}
#include "surface.gdshaderinc"
